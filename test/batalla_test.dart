import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/aprende/lecciones.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/main.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:hipbot/voz/pistas.dart';
import 'package:hipbot/voz/rivales.dart';
import 'package:hipbot/voz/tempo.dart';
import 'package:hipbot/voz/voz.dart';
import 'package:hipbot/widgets/rapero.dart';
import 'package:hipbot/widgets/consigna.dart';
import 'package:hipbot/widgets/escenario.dart';
import 'package:hipbot/widgets/marcha.dart';
import 'package:hipbot/widgets/verso.dart';
import 'package:material_ui/material_ui.dart';

/// Anota lo que suena y deja que la prueba haga de usuario.
class VozFalsa implements Voz {
  final dichos = <String>[];
  var adelantados = <String>[];
  double? faltan;
  Completer<String?>? _corte;
  Pista? pista;
  Rival? rival;
  Completer<String?>? verso;
  void Function(String)? alOir;
  var cuentas = 0;

  /// Los turnos del usuario que empezaron y los que cortó el reloj.
  var turnos = 0, cortes = 0;

  /// El reloj de la prueba.
  DateTime Function() ahora = DateTime.now;
  Falla? sinPermiso;

  @override
  var puedeEscuchar = true;
  @override
  Future<bool> sonarPista(Pista p) async {
    if (sinPista) return false;
    pista = p;
    desdePista ??= ahora();
    return true;
  }

  /// El navegador no dejó sonar la pista.
  var sinPista = false;
  DateTime? desdePista;
  final guardadas = <String>{};
  @override
  double? get avance => pista == null
      ? null
      : ahora().difference(desdePista!).inMicroseconds / 1e6;
  @override
  bool marcarGolpes = false;
  @override
  bool get puedeMarcarGolpes => true;
  Huella? huella;
  @override
  Future<Huella?> leerPista(Uint8List bytes) async => huella;
  @override
  Future<void> guardarPista(String id, Uint8List bytes) async =>
      guardadas.add(id);
  @override
  Future<void> conservarPistas(Set<String> ids) async =>
      guardadas.retainAll(ids);
  @override
  bool get puedeYoutube => true;
  @override
  Widget? video(Pista pista) =>
      pista.youtube == null ? null : Placeholder(key: ValueKey(pista.youtube!));
  @override
  String? tituloDelVideo;
  @override
  void pararPista() => pista = desdePista = null;
  @override
  void preparar(Rival rival, Pista pista) {}
  @override
  Future<Pulso> contar(Rival rival, Pista pista) async {
    cuentas++;
    return _desdeAhora();
  }

  Pulso _desdeAhora() {
    final desde = ahora();
    return () => ahora().difference(desde).inMicroseconds / 1e6;
  }

  @override
  Future<Pulso> rapear(
    Future<String?> Function(int i) verso,
    Rival rival,
    Pista pista, {
    double faltan = 0,
    void Function(Pulso pulso)? alEmpezar,
  }) async {
    this.rival = rival;
    this.faltan = faltan;
    final corte = _corte = Completer();
    for (var i = 0; ; i++) {
      final v = await Future.any([verso(i), corte.future]);
      if (corte.isCompleted || v == null) break;
      dichos.add(v);
      if (i == 0) alEmpezar?.call(_desdeAhora());
    }
    return _desdeAhora();
  }

  @override
  void adelantar(List<String> versos, Rival rival) => adelantados = versos;
  @override
  Future<void> decir(String texto) async => dichos.add(texto);
  @override
  Future<String?> escuchar(
    void Function(String) alOir, {
    required bool conReloj,
    String recien = '',
    void Function()? alAbrir,
  }) async {
    if (sinPermiso case final falla?) throw FallaDeVoz(falla);
    this.alOir = alOir;
    final oido = verso = Completer();
    alAbrir?.call();
    return oido.future;
  }

  @override
  void tuTurno() => turnos++;
  @override
  void cerrarVerso() => cortes++;
  @override
  void callar() {
    if (_corte case final c? when !c.isCompleted) c.complete(null);
    final v = verso;
    verso = null;
    if (v != null && !v.isCompleted) v.complete(null);
  }
}

void main() {
  final lexico = File('assets/lexico.json').readAsStringSync();

  late Perfil perfil;
  late VozFalsa voz;
  setUp(() {
    perfil = Perfil();
    voz = VozFalsa();
  });

  Future<void> abrir(WidgetTester tester, {bool animada = false}) {
    voz.ahora = tester.binding.clock.now;
    // El tamaño de un teléfono.
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Mientras suena la pista el escenario no para de moverse, y pumpAndSettle
    // esperaría para siempre.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: !animada);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    return tester.pumpWidget(
      HipbotApp(
        cerebro: Cerebro(lexico, azar: Random(7)),
        perfil: perfil,
        voz: voz,
      ),
    );
  }

  Future<void> esperarRespuesta(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  /// El globo del bot: trae solo la rima, sin otra línea ni etiqueta.
  String rimaDelBot(WidgetTester t) {
    final globo = find.ancestor(
      of: find.byType(Verso).last,
      matching: find.byType(Column),
    );
    final textos = t.widgetList<Text>(
      find.descendant(of: globo.first, matching: find.byType(Text)),
    );
    expect(find.byType(Verso), findsNWidgets(2));
    expect(find.textContaining('Rima '), findsNothing);
    return textos.single.textSpan!.toPlainText();
  }

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.ensureVisible(find.text(texto));
    await t.pumpAndSettle();
    await t.tap(find.text(texto));
  }

  Future<void> tirarEjemplo(WidgetTester t) =>
      tocar(t, 'Soy el rey de la calle');

  /// Las líneas que se ven en la batalla, del usuario y del bot.
  List<String> versos(WidgetTester t) => [
    for (final v in t.widgetList<Verso>(find.byType(Verso))) v.texto,
  ];

  Future<void> escribir(WidgetTester t, String texto) async {
    await t.enterText(find.byType(TextField), texto);
    await t.tap(find.text('Rimar'));
    await esperarRespuesta(t);
  }

  const cuarteta =
      'soy el rey de la calle\nvengo a ganarte\n'
      'cuido cada detalle\nno puedes alcanzarme';

  testWidgets('el usuario tira un verso, recibe rima y pide otra', (t) async {
    await abrir(t);
    await t.enterText(find.byType(TextField), 'traigo una canción');
    await t.tap(find.text('Rimar'));
    await t.pump();
    expect(find.text('Buscando la rima…'), findsOneWidget);
    await esperarRespuesta(t);
    final primera = rimaDelBot(t);

    await t.tap(find.text('Otra rima'));
    await esperarRespuesta(t);
    expect(rimaDelBot(t), isNot(primera));
  });

  testWidgets('destaca la rima aunque falte la tilde', (t) async {
    await abrir(t);
    await t.enterText(find.byType(TextField), 'traigo una cancion');
    await t.tap(find.text('Rimar'));
    await esperarRespuesta(t);
    final linea = t.widget<Text>(
      find.textContaining('traigo una cancion', findRichText: false),
    );
    final partes = (linea.textSpan! as TextSpan).children!.cast<TextSpan>();
    final pintadas = [
      for (final p in partes)
        if (p.style != null) p.text,
    ];
    expect(pintadas.last, 'cion');
  });

  testWidgets('cada turno muestra su puntaje y por qué', (t) async {
    await abrir(t);
    await escribir(t, 'soy el rey de la calle\nle doy cada detalle');
    expect(find.textContaining(RegExp(r'^\d+ puntos?$')), findsNWidgets(2));
    final mios = find.textContaining(RegExp(r'^\d+ puntos?$')).first;
    await t.ensureVisible(mios);
    await t.pumpAndSettle();
    await t.tap(mios);
    await t.pumpAndSettle();
    expect(find.text('Rima consonante con «detalle»'), findsOneWidget);
    expect(find.text('Qué da puntos'), findsOneWidget);
  });

  testWidgets('una línea vacía no crea un turno', (t) async {
    await abrir(t);
    await t.tap(find.text('Rimar'));
    await t.pump();
    expect(find.text('Buscando la rima…'), findsNothing);
  });

  testWidgets('empezar de nuevo se puede deshacer', (t) async {
    await abrir(t);
    await tirarEjemplo(t);
    await esperarRespuesta(t);
    await t.tap(find.text('Nueva batalla'));
    await t.pumpAndSettle();
    expect(find.text('Otra rima'), findsNothing);
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(find.text('Otra rima'), findsOneWidget);
  });

  testWidgets('guarda en el perfil un verso mío y uno del bot', (t) async {
    await abrir(t);
    await tirarEjemplo(t);
    await esperarRespuesta(t);
    for (final boton in ['Guardar mi verso', 'Guardar la rima de Hipbot']) {
      await t.ensureVisible(find.byTooltip(boton));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip(boton));
    }
    await t.pumpAndSettle();
    expect(perfil.rimas.map((r) => r.delBot), [true, false]);
    expect((perfil.batallas, perfil.versos), (1, 1));

    // Pedir otra rima no suma versos.
    await tocar(t, 'Otra rima');
    await esperarRespuesta(t);
    expect(perfil.versos, 1);

    await t.tap(find.text('Mi perfil'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Mías (1)'));
    await t.tap(find.text('Mías (1)'));
    await t.pumpAndSettle();
    expect(find.text('Yo'), findsOneWidget);
    await t.ensureVisible(find.byTooltip('Quitar de guardadas').last);
    await t.tap(find.byTooltip('Quitar de guardadas').last);
    await t.pumpAndSettle();
    expect(perfil.rimas, hasLength(1));
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(perfil.rimas, hasLength(2));
  });

  testWidgets('una crisis no se anota ni se puede guardar', (t) async {
    await abrir(t);
    await t.enterText(find.byType(TextField), 'me quiero morir');
    await t.tap(find.text('Rimar'));
    await esperarRespuesta(t);
    expect(perfil.vacio, isTrue);
    expect(find.byTooltip('Guardar mi verso'), findsNothing);
    expect(find.textContaining('punto'), findsNothing);
  });

  testWidgets('el nombre de MC se elige y saluda en la batalla', (t) async {
    await abrir(t);
    await t.tap(find.text('Mi perfil'));
    await t.pumpAndSettle();
    await t.tap(find.text('Elegir nombre de MC'));
    await t.pumpAndSettle();
    await t.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      ' MC Prueba ',
    );
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(perfil.nombre, 'MC Prueba');
    await t.tap(find.text('Batalla'));
    await t.pumpAndSettle();
    expect(find.textContaining('MC Prueba, rapea'), findsOneWidget);
  });

  testWidgets('aprobar una lección la marca en el perfil', (t) async {
    await abrir(t);
    await t.tap(find.text('Aprende'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Calambur'));
    await t.tap(find.text('Calambur'));
    await t.pumpAndSettle();

    final campos = find.byType(TextField);
    await t.ensureVisible(campos.first);
    await t.enterText(campos.at(0), 'plátano es');
    await t.enterText(campos.at(1), 'plata no es');
    await t.ensureVisible(find.text('Revisar'));
    await t.tap(find.text('Revisar'));
    await t.pumpAndSettle();
    expect(find.textContaining('Es un calambur'), findsOneWidget);

    Future<void> responder(String opcion) async {
      await t.ensureVisible(find.text(opcion));
      await t.tap(find.text(opcion));
      await t.pumpAndSettle();
    }

    await responder('Amor / Roma');
    expect(find.textContaining('Esa no es'), findsOneWidget);
    await responder('Condados / con dados');
    expect(perfil.aprendio('calambur'), isFalse);
    await responder('El reino muere');
    expect(perfil.aprendio('calambur'), isTrue);

    await responder('Volver a las lecciones');
    expect(
      find.text('1 de ${lecciones.length} lecciones aprobadas'),
      findsOneWidget,
    );
  });

  group('formatos', () {
    testWidgets('en libre contesta con las mismas líneas', (t) async {
      await abrir(t);
      await escribir(t, cuarteta);
      expect(versos(t), hasLength(8));
      expect(perfil.versos, 4);
      expect(perfil.batallas, 1);
      await t.ensureVisible(find.byTooltip('Guardar mi verso'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Guardar mi verso'));
      await t.pumpAndSettle();
      await t.tap(find.text('Todas'));
      await t.pumpAndSettle();
      await t.tap(find.text('Guardar 4 líneas'));
      await t.pumpAndSettle();
      expect(perfil.rimas.single.texto, cuarteta);
    });

    testWidgets('de varias líneas se guardan solo las elegidas', (t) async {
      await abrir(t);
      await escribir(t, cuarteta);
      Future<void> abrirHoja(String marcador) async {
        await t.ensureVisible(find.byTooltip(marcador));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip(marcador));
        await t.pumpAndSettle();
      }

      Future<void> marcar(String linea) async {
        await t.tap(find.widgetWithText(CheckboxListTile, linea));
        await t.pumpAndSettle();
      }

      await abrirHoja('Guardar mi verso');
      expect(find.text('Elige al menos una'), findsOneWidget);
      await marcar('vengo a ganarte');
      await marcar('no puedes alcanzarme');
      await t.tap(find.text('Guardar 2 líneas'));
      await t.pumpAndSettle();
      expect(
        perfil.rimas.single.texto,
        'vengo a ganarte\nno puedes alcanzarme',
      );

      // Al volver a abrirla está marcado lo guardado, y se puede cambiar.
      await abrirHoja('Cambiar lo guardado');
      await marcar('vengo a ganarte');
      await t.tap(find.text('Guardar 1 línea'));
      await t.pumpAndSettle();
      expect(perfil.rimas.single.texto, 'no puedes alcanzarme');

      await abrirHoja('Cambiar lo guardado');
      await marcar('no puedes alcanzarme');
      await t.tap(find.text('Quitar de guardadas'));
      await t.pumpAndSettle();
      expect(perfil.rimas, isEmpty);

      final delBot = versos(t)[5];
      await abrirHoja('Guardar la rima de Hipbot');
      await marcar(delBot);
      await t.tap(find.text('Guardar 1 línea'));
      await t.pumpAndSettle();
      expect(perfil.rimas.single, RimaGuardada(delBot, delBot: true));
    });

    testWidgets('dos pasadas de 4x4 y se acaba', (t) async {
      await abrir(t);
      await tocar(t, '4x4');
      await t.pumpAndSettle();
      expect(find.text('Rapea 4 líneas y te devuelvo 4'), findsOneWidget);

      await escribir(t, 'soy el rey de la calle\nvengo a ganarte');
      expect(find.text('El 4x4 es de 4 líneas: te faltan 2.'), findsOneWidget);
      expect(find.text('2 de 4 líneas'), findsOneWidget);
      expect(versos(t), isEmpty);

      await escribir(t, cuarteta);
      expect(versos(t), hasLength(8));
      expect(find.textContaining('pasada 2 de 2'), findsOneWidget);
      await escribir(t, cuarteta);
      expect(find.text('Se acabó el 4x4'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await t.tap(find.text('Otra pasada'));
      await t.pumpAndSettle();
      expect(find.textContaining('pasada 3 de 3'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('un 8x8 hablado termina solo', (t) async {
      await abrir(t);
      await tocar(t, '8x8');
      await t.pumpAndSettle();
      await tocar(t, '1');
      await t.pumpAndSettle();
      await tocar(t, 'Batallar con la voz');
      await t.pumpAndSettle();
      expect((voz.turnos, voz.cortes), (1, 1));
      expect(find.text('Le toca a Hipbot'), findsOneWidget);
      voz.verso!.complete('$cuarteta\n$cuarteta');
      voz.verso = null;
      await t.pumpAndSettle(const Duration(milliseconds: 600));
      expect(voz.dichos, hasLength(8));
      expect(voz.verso, isNull);
      expect(voz.pista, isNull);
      expect(find.text('Se acabó el 8x8'), findsOneWidget);
    });

    testWidgets('cuenta 3, 2, 1 y muestra el tiempo que queda', (t) async {
      await abrir(t);
      await tocar(t, '4x4');
      await t.pumpAndSettle();
      await tocar(t, 'Batallar con la voz');
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      // El micrófono ya oye, pero el turno espera a la cuenta.
      expect(voz.verso, isNotNull);
      const golpe = Duration(microseconds: 60000000 ~/ 90);
      for (final palabra in ['3', '2', '1', '¡Tiempo!']) {
        expect(
          find.descendant(
            of: find.byType(Marcha),
            matching: find.text(palabra),
          ),
          findsOneWidget,
        );
        expect(voz.turnos, 0);
        await t.pump(golpe ~/ 2);
        await t.pump(golpe ~/ 2);
      }
      expect(voz.turnos, 1);
      expect(find.text('Línea 1 de 4'), findsOneWidget);
      expect(find.text('11 s'), findsOneWidget);
      await t.pump(golpe * 12);
      expect(find.text('Línea 4 de 4'), findsOneWidget);
      await t.pump(golpe * 4);
      expect(find.text('¡Tiempo!'), findsOneWidget);
      // Medio golpe de más, por si la rima se estira.
      expect(voz.cortes, 0);
      await t.pump(golpe * 0.6);
      expect(voz.cortes, 1);

      // Aunque llegue de corrido, son cuatro y cuatro.
      voz.verso!.complete(cuarteta.replaceAll('\n', ' '));
      voz.verso = null;
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(versos(t), hasLength(8));
      // La cuenta va solo al principio: el segundo turno llega con la pista.
      expect(voz.cuentas, 1);
      expect(voz.turnos, 2);
      await t.pumpAndSettle();
    });

    testWidgets('prepara la respuesta mientras el usuario rapea', (t) async {
      await abrir(t);
      await tocar(t, '4x4');
      await t.pumpAndSettle();
      await tocar(t, 'Batallar con la voz');
      await t.pump();
      const compas = Duration(microseconds: 60000000 * 4 ~/ 90);
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(compas);
      expect(voz.turnos, 1);
      // Cada palabra llega medio segundo después de dicha.
      final lineas = cuarteta.split('\n');
      var oido = '';
      Future<void> rapear(String linea) async {
        final ps = linea.split(' ');
        for (final p in ps) {
          await t.pump(compas ~/ ps.length);
          oido = '$oido $p'.trim();
          voz.alOir!(oido);
        }
      }

      await t.pump(const Duration(milliseconds: 300));
      await rapear(lineas[0]);
      expect(voz.adelantados, isEmpty);
      await rapear(lineas[1]);
      await rapear(lineas[2]);
      expect(voz.adelantados, hasLength(greaterThanOrEqualTo(1)));
      await rapear(lineas[3]);
      expect(voz.adelantados, hasLength(2));
      // El rival ya está entrando, aunque falte la última palabra.
      expect(voz.dichos, voz.adelantados);
      expect(voz.faltan, inInclusiveRange(0, 4 / 3));
      voz.verso!.complete(oido);
      voz.verso = null;
      await t.pump();
      await t.pump();
      expect(voz.dichos, hasLength(4));
      expect(versos(t), [...lineas, ...voz.dichos]);
      await t.tap(find.text('Terminar'));
      await t.pumpAndSettle();
    });

    testWidgets('terminar durante la cuenta apaga el micrófono', (t) async {
      await abrir(t);
      await tocar(t, 'Batallar con la voz');
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('Terminar'));
      await t.pump(const Duration(seconds: 5));
      expect(voz.verso, isNull);
      expect(voz.turnos, 0);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('una crisis no gasta la pasada', (t) async {
      await abrir(t);
      await tocar(t, '4x4');
      await t.pumpAndSettle();
      await escribir(t, 'hola\nme quiero morir\nno sé\nadiós');
      expect(find.text(mensajeCrisis), findsOneWidget);
      expect(find.textContaining('pasada 1 de 2'), findsOneWidget);
      expect(perfil.vacio, isTrue);
    });
  });

  group('batalla hablada', () {
    Future<void> empezar(WidgetTester t) async {
      await abrir(t);
      await tocar(t, 'Batallar con la voz');
      await t.pumpAndSettle();
    }

    testWidgets('oye el verso, responde hablando y devuelve el turno', (
      t,
    ) async {
      await empezar(t);
      expect(voz.pista, Pista.boombap);
      expect(find.text('Te escucho, tira tu verso'), findsOneWidget);

      voz.alOir!('traigo una');
      await t.pump();
      expect(find.text('traigo una'), findsOneWidget);
      final primero = voz.verso!..complete('traigo una canción');
      await t.pumpAndSettle(const Duration(milliseconds: 600));

      expect(voz.dichos, [rimaDelBot(t)]);
      expect(perfil.versos, 1);
      expect(voz.verso, isNot(primero));
      expect(find.text('Te escucho, tira tu verso'), findsOneWidget);

      await t.tap(find.text('Terminar'));
      await t.pumpAndSettle();
      expect(voz.pista, isNull);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('si no oye nada o no hay permiso, lo dice y para', (t) async {
      await empezar(t);
      voz.verso!.complete(null);
      await t.pumpAndSettle();
      expect(find.textContaining('No te escuché'), findsOneWidget);
      expect(voz.pista, isNull);

      await t.tap(find.byTooltip('Batallar con la voz'));
      await t.pumpAndSettle();
      voz.verso!.completeError(const FallaDeVoz(Falla.servicio));
      await t.pumpAndSettle();
      expect(find.text(Falla.servicio.mensaje), findsOneWidget);

      // Sin permiso ni siquiera empieza la cuenta.
      final cuentas = voz.cuentas;
      voz.sinPermiso = Falla.permiso;
      await t.tap(find.byTooltip('Batallar con la voz'));
      await t.pumpAndSettle();
      expect(find.text(Falla.permiso.mensaje), findsOneWidget);
      expect(voz.cuentas, cuentas);
    });

    testWidgets('una crisis apaga la pista y no sigue la batalla', (t) async {
      await empezar(t);
      voz.verso!.complete('me quiero morir');
      voz.verso = null;
      await t.pumpAndSettle(const Duration(milliseconds: 600));
      expect(voz.dichos.last, mensajeCrisis);
      expect(voz.pista, isNull);
      expect(voz.verso, isNull);
      expect(perfil.vacio, isTrue);
    });

    testWidgets('cambiar de módulo la detiene', (t) async {
      await empezar(t);
      await t.tap(find.text('Aprende'));
      await t.pumpAndSettle();
      expect(voz.pista, isNull);
      expect(voz.verso, isNull);
    });

    testWidgets('el escenario se mueve solo mientras suena la pista', (
      t,
    ) async {
      await abrir(t, animada: true);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Poner la pista'));
      await t.pump();
      await t.pump();
      expect(
        t.widget<Escenario>(find.byType(Escenario).first).golpe,
        Duration(microseconds: 60000000 ~/ Pista.boombap.bpm),
      );
      expect(t.hasRunningAnimations, isTrue);
      await t.tap(find.byTooltip('Apagar la pista'));
      await t.pumpAndSettle();
      expect(t.hasRunningAnimations, isFalse);
    });

    testWidgets('respeta la pista apagada', (t) async {
      await abrir(t);
      await t.tap(find.byTooltip('Poner la pista'));
      await t.pump();
      expect(voz.pista, Pista.boombap);
      await t.tap(find.byTooltip('Apagar la pista'));
      await t.pump();
      await tocar(t, 'Batallar con la voz');
      await t.pumpAndSettle();
      expect(voz.pista, isNull);
    });

    testWidgets('una respuesta escrita se puede escuchar', (t) async {
      await abrir(t);
      await tirarEjemplo(t);
      await esperarRespuesta(t);
      expect(voz.dichos, isEmpty);
      await t.tap(find.text('Escuchar'));
      await t.pumpAndSettle();
      expect(voz.dichos, [rimaDelBot(t)]);
    });

    testWidgets('cada rival sale a escena con su propio avatar', (t) async {
      await abrir(t);
      for (final r in Rival.values) {
        await t.ensureVisible(find.byType(Retrato).at(r.index));
        await t.pumpAndSettle();
        await t.tap(find.byType(Retrato).at(r.index));
        await t.pumpAndSettle();
        expect(
          find.bySemanticsLabel('${r.nombre}, ${r.aspecto}'),
          findsOneWidget,
        );
      }
      expect(find.byType(Retrato), findsNWidgets(Rival.values.length));
    });

    testWidgets('un link de YouTube pide marcar el pulso y queda guardado', (
      t,
    ) async {
      await abrir(t);
      Future<void> tocar(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tocar(find.text('Usar un link de YouTube'));
      final link = find.widgetWithText(TextField, 'Link del video');
      await t.enterText(link, 'hola');
      await tocar(find.text('Usar'));
      expect(find.textContaining('no parece un link'), findsOneWidget);
      await t.enterText(link, 'https://youtu.be/M7lc1UVf-VE?t=3');
      await tocar(find.text('Usar'));

      // El video se ve, y sin pulso no se puede usar.
      expect(find.byKey(const ValueKey('M7lc1UVf-VE')), findsOneWidget);
      expect(find.text('Falta el pulso'), findsOneWidget);
      voz.tituloDelVideo = 'Base de rap 92.5 BPM';
      await t.tap(find.text('Escuchar'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1000));
      for (var i = 0; i < 12; i++) {
        await t.tap(find.textContaining(RegExp('Toca aquí|Sigue|toques. M')));
        await t.pump(const Duration(milliseconds: 650));
      }
      await t.pump(const Duration(seconds: 3));
      expect(voz.marcarGolpes, isTrue);
      await t.ensureVisible(find.text('Usar esta pista'));
      await t.pump();
      await t.tap(find.text('Usar esta pista'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));

      final pista = perfil.pista;
      expect(
        (pista.nombre, pista.youtube, pista.bpm),
        ('Base de rap 92.5 BPM', 'M7lc1UVf-VE', 92.5),
      );
      // El primer toque fue en el segundo uno.
      final resto = (1 - pista.primerGolpe) % pista.compas;
      expect(min(resto, pista.compas - resto), lessThan(0.03));
      expect(voz.pista, pista);
      expect(voz.marcarGolpes, isFalse);
      expect(find.byKey(const ValueKey('M7lc1UVf-VE')), findsOneWidget);
      await t.tap(find.byTooltip('Apagar la pista'));
      await t.pump();
    });

    testWidgets('si la pista no suena, lo dice y no sigue', (t) async {
      perfil.guardarPista(
        const Pista.propia(
          id: 'x',
          nombre: 'Mía',
          bpm: 90,
          youtube: 'M7lc1UVf-VE',
        ),
      );
      voz.sinPista = true;
      await abrir(t);
      await t.tap(find.byTooltip('Poner la pista'));
      await t.pumpAndSettle();
      expect(find.textContaining('Toca su play'), findsOneWidget);
      expect(find.byTooltip('Poner la pista'), findsOneWidget);
    });

    testWidgets('se elige rival y pista, y quedan guardados', (t) async {
      await abrir(t);
      await tocar(t, 'Don Bruno');
      await t.pumpAndSettle();
      expect(voz.rival, Rival.bruno);
      expect(voz.dichos, [Rival.bruno.saludo]);

      await tocar(t, 'Trap');
      await t.pumpAndSettle();
      expect(voz.pista, Pista.trap);

      await escribir(t, 'traigo una canción');
      expect(find.text('Contra Don Bruno'), findsOneWidget);
      await t.tap(find.text('Escuchar'));
      await t.pumpAndSettle();
      expect((voz.rival, voz.pista), (Rival.bruno, Pista.trap));

      String? datos;
      Perfil(guardar: (d) async => datos = d)
        ..rival = perfil.rival
        ..pista = perfil.pista;
      final otro = Perfil(datos: datos);
      expect((otro.rival, otro.pista), (Rival.bruno, Pista.trap));
    });

    testWidgets('sin reconocimiento de voz queda el texto', (t) async {
      voz.puedeEscuchar = false;
      await abrir(t);
      expect(find.text('Batallar con la voz'), findsNothing);
      expect(find.textContaining('no entiende la voz'), findsOneWidget);
    });
  });

  test('une lo que el micrófono entrega por partes', () {
    expect(unirPartes(['hola ', '', ' qué tal']), 'hola\nqué tal');
    // Chrome en Android repite lo anterior en cada parte.
    expect(
      unirPartes(['soy', 'soy el', 'soy el rey', 'y gano']),
      'soy el rey\ny gano',
    );
  });

  test('quita la cuenta que se coló en el micrófono', () {
    expect(sinCuenta('tiempo soy el rey'), 'soy el rey');
    expect(sinCuenta('3 2 1 tiempo soy el rey'), 'soy el rey');
    expect(sinCuenta('uno tiempo'), '');
    expect(sinCuenta('uno de los dos cae'), 'uno de los dos cae');
    // Lo que ya se había oído al empezar el turno no es del usuario.
    expect(
      sinCuenta('tres dos uno tiempo soy el rey', 'tres dos'),
      'soy el rey',
    );
    expect(
      sinCuenta('no tiene final soy el rey', 'no tiene final'),
      'soy el rey',
    );
    expect(sinCuenta('tres dos uno', 'tres dos uno'), '');
    // Ni el final de lo que dijo el rival, que el micrófono entrega tarde.
    expect(
      sinCuenta('tu pie soy el rey', '', 'yo rimo a tu pie'),
      'soy el rey',
    );
    expect(sinCuenta('tiempos difíciles'), 'tiempos difíciles');
  });

  test('prefiere una voz latinoamericana', () {
    String? elegir(List<String> v) => elegirVoz(v, (x) => x);
    expect(elegir(['en-US', 'es-ES', 'es_MX']), 'es_MX');
    expect(elegir(['en-US', 'es-ES']), 'es-ES');
    expect(elegir(['en-US']), isNull);
  });

  testWidgets('con un concepto se ve el tema y dura toda la batalla', (
    t,
  ) async {
    await abrir(t);
    await tocar(t, 'Concepto');
    await t.pumpAndSettle();
    expect(find.text('Soy el rey de la calle'), findsNothing);
    final tarjeta = t.widget<TarjetaDeConsigna>(find.byType(TarjetaDeConsigna));
    final tema = tarjeta.consigna.motivos.single.nombre;
    await escribir(t, 'traigo una canción');
    expect(find.text('Concepto: $tema', findRichText: true), findsOneWidget);
    await escribir(t, 'vengo de abajo');
    expect(find.text('Concepto: $tema', findRichText: true), findsOneWidget);
  });

  testWidgets('los objetos se marcan al nombrarlos y cambian de turno', (
    t,
  ) async {
    await abrir(t);
    await tocar(t, '4x4');
    await t.pumpAndSettle();
    await tocar(t, 'Objetos');
    await t.pumpAndSettle();
    List<String> pedidos() => [
      for (final m
          in t
              .widget<TiraDeConsigna>(find.byType(TiraDeConsigna))
              .consigna
              .motivos)
        m.nombre,
    ];
    final primeros = [
      for (final m
          in t
              .widget<TarjetaDeConsigna>(find.byType(TarjetaDeConsigna))
              .consigna
              .motivos)
        m.nombre,
    ];
    expect(primeros, hasLength(2));
    await escribir(t, cuarteta);
    final dichos = versos(t).skip(4).join(' ');
    expect(primeros.every(dichos.contains), isTrue, reason: dichos);

    final segundos = pedidos();
    expect(segundos.toSet().intersection(primeros.toSet()), isEmpty);
    expect(find.byIcon(Icons.check), findsNothing);
    await t.enterText(find.byType(TextField), 'traigo mi ${segundos.first}');
    await t.pump();
    expect(find.byIcon(Icons.check), findsOneWidget);
  });
}
