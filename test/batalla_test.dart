import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/aprende/lecciones.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/jurado.dart';
import 'package:hipbot/evento/evento.dart';
import 'package:hipbot/main.dart';
import 'package:hipbot/pantalla_encendida/pantalla_encendida.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:hipbot/voz/pistas.dart';
import 'package:hipbot/voz/rivales.dart';
import 'package:hipbot/voz/voz.dart';
import 'package:hipbot/widgets/rapero.dart';
import 'package:hipbot/widgets/consigna.dart';
import 'package:hipbot/widgets/escenario.dart';
import 'package:hipbot/widgets/evento.dart';
import 'package:hipbot/widgets/marcha.dart';
import 'package:hipbot/widgets/tornamesa.dart';
import 'package:hipbot/widgets/verso.dart';
import 'package:material_ui/material_ui.dart';

import 'apoyo/voz_falsa.dart';

void main() {
  final lexico = File('assets/lexico.json').readAsStringSync();

  late Perfil perfil;
  late VozFalsa voz;
  setUp(() {
    perfil = Perfil();
    voz = VozFalsa();
  });

  /// Abre la app, que parte en el menú, y entra por [entrada]. Con [armar] se
  /// queda eligiendo cómo es la batalla; si no, empieza a escribir.
  Future<void> abrir(
    WidgetTester tester, {
    bool animada = false,
    bool armar = false,
    String entrada = 'Batalla',
  }) async {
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
    await tester.pumpWidget(
      HipbotApp(
        cerebro: Cerebro(lexico, azar: Random(7)),
        perfil: perfil,
        voz: voz,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(entrada).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(entrada).first);
    await tester.pumpAndSettle();
    if (entrada != 'Batalla' || armar) return;
    await tester.tap(find.text('Escribiendo'));
    await tester.pumpAndSettle();
  }

  Future<void> volver(WidgetTester t) async {
    await t.tap(find.byTooltip('Volver al menú'));
    await t.pumpAndSettle();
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
    // El menú repite nombres de la barra, que va después.
    final donde = find.text(texto).first;
    await t.ensureVisible(donde);
    await t.pumpAndSettle();
    await t.tap(donde);
  }

  Future<void> tirarEjemplo(WidgetTester t) =>
      tocar(t, 'Soy el rey de la calle');

  /// Las líneas que se ven en la batalla, del usuario y del bot.
  List<String> versos(WidgetTester t) => [
    for (final v in t.widgetList<Verso>(find.byType(Verso))) v.texto,
  ];

  Future<void> escribir(WidgetTester t, String texto) async {
    if (find.text('Escribiendo').evaluate().isNotEmpty) {
      await t.tap(find.text('Escribiendo'));
      await t.pumpAndSettle();
    }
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

  testWidgets('parte en el menú, que lleva a cada módulo', (t) async {
    await abrir(t, armar: true);
    expect(find.text('Arma tu batalla'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    // El botón de volver del teléfono hace lo mismo que la flecha.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Arma tu batalla'), findsNothing);
    for (final (modulo, titulo) in [
      ('Ser el DJ', 'Tú eres el DJ'),
      ('Etapas', 'Debutante'),
      ('Entrena', 'Calza la rima'),
      ('Mi perfil', 'Mi progreso'),
    ]) {
      await tocar(t, modulo);
      await t.pumpAndSettle();
      expect(find.text(titulo), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Ser el DJ'), findsOneWidget);
    }
  });

  testWidgets('una batalla a medias se retoma desde el menú', (t) async {
    await abrir(t, armar: true);
    await tocar(t, '4x4');
    await t.pumpAndSettle();
    await escribir(t, cuarteta);
    final dichos = versos(t);
    await volver(t);
    expect(find.text('Contra Hipbot. 4x4, pasada 2 de 2'), findsOneWidget);
    await tocar(t, 'Seguir la batalla');
    await t.pumpAndSettle();
    expect(versos(t), dichos);
    expect(find.byType(TextField), findsOneWidget);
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

    await volver(t);
    await t.tap(find.text('Mi perfil').last);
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
    await abrir(t, entrada: 'Mi perfil');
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
    await t.tap(find.text('Inicio'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Batalla'));
    await t.tap(find.text('Batalla'));
    await t.pumpAndSettle();
    await t.tap(find.text('Escribiendo'));
    await t.pumpAndSettle();
    expect(find.textContaining('MC Prueba, rapea'), findsOneWidget);
  });

  testWidgets('aprobar una lección la marca en el perfil', (t) async {
    await abrir(t, entrada: 'Aprende');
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
      await abrir(t, armar: true);
      await tocar(t, '4x4');
      await t.pumpAndSettle();

      await escribir(t, 'soy el rey de la calle\nvengo a ganarte');
      expect(find.text('Rapea 4 líneas y te devuelvo 4'), findsOneWidget);
      expect(find.text('El 4x4 es de 4 líneas: te faltan 2.'), findsOneWidget);
      expect(find.text('2 de 4 líneas'), findsOneWidget);
      expect(versos(t), isEmpty);

      await escribir(t, cuarteta);
      expect(versos(t), hasLength(8));
      expect(find.textContaining('pasada 2 de 2'), findsOneWidget);
      await escribir(t, cuarteta);
      expect(find.text('Se acabó el 4x4'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      // Los jueces hablan cuando se les pide, para alcanzar a leer al rival.
      expect(find.byType(VistaDelFallo), findsNothing);
      await t.tap(find.text('Ver el fallo'));
      await t.pumpAndSettle();
      for (final j in Juez.values) {
        expect(find.textContaining(j.nombre), findsOneWidget);
      }
      expect(find.text('Otra rima'), findsNothing);

      await t.tap(find.textContaining(RegExp('Otra pasada|Ir a la réplica')));
      await t.pumpAndSettle();
      expect(find.byType(VistaDelFallo), findsNothing);
      expect(find.textContaining('pasada 3 de 3'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('en libre el fallo se pide, y se puede seguir o deshacer', (
      t,
    ) async {
      await abrir(t);
      await escribir(t, 'traigo una canción');
      expect(find.text('Terminar y ver el fallo'), findsNothing);
      await escribir(t, 'vengo de abajo');
      await t.tap(find.text('Terminar y ver el fallo'));
      await t.pumpAndSettle();
      expect(find.byType(VistaDelFallo), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await t.tap(find.text('Nueva batalla'));
      await t.pumpAndSettle();
      expect(find.byType(VistaDelFallo), findsNothing);
      expect(find.text('Arma tu batalla'), findsOneWidget);
      await t.tap(find.text('Deshacer'));
      await t.pumpAndSettle();
      expect(find.byType(VistaDelFallo), findsOneWidget);

      await t.tap(
        find.textContaining(RegExp('Seguir batallando|Ir a la réplica')),
      );
      await t.pumpAndSettle();
      await escribir(t, 'otro verso más');
      expect(find.byType(VistaDelFallo), findsNothing);
      expect(perfil.versos, 3);
    });

    testWidgets('el lugar se elige, lo dice la host y queda guardado', (
      t,
    ) async {
      await abrir(t, armar: true);
      expect(find.textContaining('en el club'), findsOneWidget);
      await tocar(t, 'La azotea');
      await t.pumpAndSettle();
      expect(find.textContaining('en la azotea'), findsOneWidget);
      expect(
        t.widget<Escenario>(find.byType(Escenario).first).lugar,
        Lugar.azotea.imagen,
      );
      String? datos;
      Perfil(guardar: (d) async => datos = d).lugar = perfil.lugar;
      expect(Perfil(datos: datos).lugar, Lugar.azotea);
    });

    testWidgets('un 8x8 hablado termina solo', (t) async {
      await abrir(t, armar: true);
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
      // Los ocho versos del rival, y la host con el resultado.
      expect(voz.dichos, hasLength(9));
      expect(voz.dichos.last, contains('!'));
      expect(find.byType(VistaDelFallo), findsOneWidget);
      expect(voz.verso, isNull);
      expect(voz.pista, isNull);
      expect(find.text('Se acabó el 8x8'), findsOneWidget);
    });

    testWidgets('cuenta 3, 2, 1 y muestra el tiempo que queda', (t) async {
      await abrir(t, armar: true);
      await tocar(t, '4x4');
      await t.pumpAndSettle();
      await tocar(t, 'Batallar con la voz');
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      // El micrófono ya oye, pero el turno espera a la cuenta.
      expect(voz.verso, isNotNull);
      final golpe = Duration(microseconds: 60000000 ~/ Pista.inicial.bpm);
      for (final (i, palabra) in ['', '3', '2', '1', '¡Tiempo!'].indexed) {
        expect(
          find.descendant(
            of: find.byType(Marcha),
            matching: find.text(palabra),
          ),
          findsOneWidget,
        );
        // «¡Tiempo!» es el primer golpe del usuario.
        expect(voz.turnos, i < 4 ? 0 : 1);
        await t.pump(golpe ~/ 2);
        await t.pump(golpe ~/ 2);
      }
      expect(voz.turnos, 1);
      expect(find.text('Línea 1 de 4'), findsOneWidget);
      expect(find.text('11 s'), findsOneWidget);
      await t.pump(golpe * 11);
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
      await abrir(t, armar: true);
      await tocar(t, '4x4');
      await t.pumpAndSettle();
      await tocar(t, 'Batallar con la voz');
      await t.pump();
      final compas = Duration(microseconds: 60000000 * 4 ~/ Pista.inicial.bpm);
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

    testWidgets('si el usuario entra tarde, espera su última rima', (t) async {
      await abrir(t, armar: true);
      await tocar(t, '4x4');
      await t.pumpAndSettle();
      await tocar(t, 'Batallar con la voz');
      await t.pump();
      final compas = Duration(microseconds: 60000000 * 4 ~/ Pista.inicial.bpm);
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(compas);
      // Empieza medio compás después.
      await t.pump(compas ~/ 2);
      var oido = '';
      for (final linea in cuarteta.split('\n')) {
        final ps = linea.split(' ');
        for (final p in ps) {
          await t.pump(compas * (0.8 / ps.length));
          oido = '$oido $p'.trim();
          voz.alOir!(oido);
        }
        // A los cuatro compases y medio todavía lo escucha.
        expect(voz.cortes, 0);
        await t.pump(compas * 0.2);
      }
      for (var i = 0; i < 10; i++) {
        await t.pump(compas ~/ 20);
      }
      expect(voz.cortes, 1);
      // El rival entró al comienzo de un compás, el quinto.
      expect(voz.faltan, inInclusiveRange(0, 0.3 * 8 / 3));
      voz.verso!.complete(oido);
      voz.verso = null;
      await t.pump();
      await t.pump();
      expect(versos(t).take(4), cuarteta.split('\n'));
      expect(voz.dichos, hasLength(4));
      await t.tap(find.text('Terminar'));
      await t.pumpAndSettle();
    });

    testWidgets('terminar durante la cuenta apaga el micrófono', (t) async {
      await abrir(t, armar: true);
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
      await abrir(t, armar: true);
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
      await abrir(t, armar: true);
      await tocar(t, 'Batallar con la voz');
      await t.pumpAndSettle();
    }

    testWidgets('oye el verso, responde hablando y devuelve el turno', (
      t,
    ) async {
      await empezar(t);
      expect(voz.pista, Pista.inicial);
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
      final pantalla = <bool>[];
      final original = PantallaEncendida.encender;
      PantallaEncendida.encender = (si) async => pantalla.add(si);
      addTearDown(() => PantallaEncendida.encender = original);
      await empezar(t);
      expect(pantalla, [true]);
      // Sin versos, un paso atrás vuelve a las opciones.
      await t.tap(find.byTooltip('Volver a las opciones'));
      await t.pumpAndSettle();
      expect(find.text('Arma tu batalla'), findsOneWidget);
      expect(pantalla, [true, false]);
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
        Duration(microseconds: 60000000 ~/ Pista.inicial.bpm),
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
      expect(voz.pista, Pista.inicial);
      await t.tap(find.byTooltip('Apagar la pista'));
      await t.pump();
      await t.tap(find.byTooltip('Batallar con la voz'));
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
      await abrir(t, armar: true);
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
      await abrir(t, armar: true);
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
      await tocar(find.text('Parar'));
      await t.pump();
    });

    testWidgets('sin tempo en el título, el pulso se marca en tres partes', (
      t,
    ) async {
      await abrir(t, armar: true);
      await t.ensureVisible(find.text('Usar un link de YouTube'));
      await t.pumpAndSettle();
      await t.tap(find.text('Usar un link de YouTube'));
      await t.pumpAndSettle();
      await t.enterText(
        find.widgetWithText(TextField, 'Link del video'),
        'https://youtu.be/M7lc1UVf-VE',
      );
      await t.ensureVisible(find.text('Usar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Usar'));
      await t.pumpAndSettle();
      voz.tituloDelVideo = 'Base de rap';
      await t.tap(find.text('Escuchar'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));

      // Una base a 80: un golpe cada 750 milésimas.
      Future<void> marcar(int toques) async {
        // Se espera hasta un golpe de la pista, que empieza en el segundo uno.
        final resto = (voz.avance! - 1) % 0.75;
        await t.pump(Duration(microseconds: ((0.75 - resto) * 1e6).round()));
        for (var i = 0; i < toques; i++) {
          if (i > 0) await t.pump(const Duration(milliseconds: 750));
          await t.tap(
            find.textContaining(RegExp('Toca aquí|Sigue|toques. M|Otra vez')),
          );
        }
        await t.pump(const Duration(seconds: 3));
      }

      await marcar(10);
      expect(find.textContaining('al menos 16'), findsOneWidget);
      await marcar(16);
      expect(voz.saltos, [15]);
      expect(find.text('Otra vez: parte 2 de 3'), findsOneWidget);
      expect(find.text('Falta el pulso'), findsOneWidget);
      expect(voz.marcarGolpes, isFalse);
      await marcar(8);
      expect(voz.saltos, [15, 45]);
      await marcar(8);
      expect(voz.marcarGolpes, isTrue);
      expect(voz.pista!.bpm, 80);
      expect((voz.pista!.primerGolpe - 1) % 0.75, closeTo(0, 0.02));
      await t.ensureVisible(find.text('Parar'));
      await t.pump();
      await t.tap(find.text('Parar'));
      await t.pump();
    });

    testWidgets('un video guardado se elige de la lista y se borra', (t) async {
      const video = Pista.propia(
        id: 'x',
        nombre: 'Base pesada',
        bpm: 92,
        youtube: 'M7lc1UVf-VE',
      );
      perfil
        ..guardarPista(video)
        ..pista = Pista.inicial;
      await abrir(t, armar: true);
      await tocar(t, 'Base pesada');
      await t.pumpAndSettle();
      expect(voz.pista, video);
      expect(find.byType(Tornamesa), findsNothing);
      await tocar(t, 'Parar');
      await t.pumpAndSettle();
      expect(voz.pista, isNull);

      // Pegar el mismo link usa la guardada, sin marcar el pulso otra vez.
      await tocar(t, 'Lo-fi');
      await t.pumpAndSettle();
      await tocar(t, 'Usar un link de YouTube');
      await t.pumpAndSettle();
      await t.enterText(
        find.widgetWithText(TextField, 'Link del video'),
        'https://youtu.be/M7lc1UVf-VE',
      );
      await tocar(t, 'Usar');
      await t.pumpAndSettle();
      expect(voz.pista, video);

      final borrar = find.byTooltip('Borrar Base pesada');
      await t.ensureVisible(borrar);
      await t.pumpAndSettle();
      await t.tap(borrar);
      await t.pumpAndSettle();
      expect(voz.pista, isNull);
      expect(find.text('Base pesada'), findsNothing);
      await t.tap(find.text('Deshacer'));
      await t.pumpAndSettle();
      expect(perfil.pistas, [video]);
    });

    testWidgets('la perilla cambia la velocidad y el vinilo se scratchea', (
      t,
    ) async {
      await abrir(t, entrada: 'Ser el DJ');
      final perilla = find.bySemanticsLabel('Velocidad de la pista');
      await t.ensureVisible(find.byType(Tornamesa));
      await t.pumpAndSettle();
      await t.tap(find.byType(Tornamesa));
      await t.pumpAndSettle();
      expect(voz.pista, Pista.inicial);

      await t.drag(perilla, const Offset(0, -60));
      await t.pumpAndSettle();
      expect(voz.pista!.velocidad, inInclusiveRange(1.05, 1.2));
      expect(voz.pista, perfil.pista);
      expect(
        voz.pista!.compas,
        closeTo(Pista.inicial.compas / voz.pista!.velocidad, 1e-9),
      );

      // Un cuarto de vuelta de la mano, desde la derecha hacia abajo.
      final t0 = t.getTopLeft(find.byType(Tornamesa));
      final u = t.getSize(find.byType(Tornamesa)).width / 4.5;
      final eje = t0 + Offset(1.7, 1.75) * u;
      final mano = await t.startGesture(eje + Offset(u, 0));
      await mano.moveTo(eje + Offset(u * 0.7, u * 0.7));
      await mano.moveTo(eje + Offset(0, u));
      expect(voz.mano!.last, closeTo(1.8 / 4, 0.01));
      await mano.moveTo(eje + Offset(u, 0));
      expect(voz.mano!.last, closeTo(0, 0.01));
      expect(voz.sueltas, 0);
      await mano.up();
      expect(voz.sueltas, 1);
      // La pista no paró.
      expect(voz.pista, isNotNull);

      // Al salir se apaga, y para rapear vuelve a su velocidad.
      await t.ensureVisible(find.byTooltip('Volver al menú'));
      await volver(t);
      expect(voz.pista, isNull);
      expect(perfil.pista, Pista.inicial);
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
      await abrir(t, armar: true);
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
      await abrir(t, armar: true);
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
    // Al final también puede oír cómo entra el rival, y entenderlo a medias.
    const rival = 'mi flow te deja en la ruina';
    expect(sinRival('soy el rey mi flou te', rival), 'soy el rey');
    expect(sinRival('soy el rey', rival), 'soy el rey');
    expect(sinRival('', rival), '');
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
    await abrir(t, armar: true);
    await tocar(t, 'Con concepto');
    await t.pumpAndSettle();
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
    await abrir(t, armar: true);
    await tocar(t, '4x4');
    await t.pumpAndSettle();
    await tocar(t, 'Con objetos');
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
