import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/entrena/calza.dart';
import 'package:hipbot/entrena/marcas.dart';
import 'package:hipbot/entrena/minuto.dart';
import 'package:hipbot/entrena/retos.dart';
import 'package:hipbot/main.dart';
import 'package:hipbot/pantalla_encendida/pantalla_encendida.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:hipbot/voz/pistas.dart';
import 'package:hipbot/voz/voz.dart';
import 'package:hipbot/widgets/estrellas.dart';
import 'package:hipbot/widgets/verso.dart';
import 'package:material_ui/material_ui.dart';

import 'apoyo/voz_falsa.dart';

void main() {
  final lexico = File('assets/lexico.json').readAsStringSync();
  final cerebro = Cerebro(lexico);

  /// Cómo juzga [reto] lo que se dice, palabra por palabra.
  Calce? juzgar(Reto reto, String dicho) {
    final ps = palabras(dicho).map(cerebro.tildar).toList();
    Calce? calce;
    for (var i = 0; i < ps.length; i++) {
      calce ??= reto.juzgar(ps, i);
    }
    return calce;
  }

  group('los retos', () {
    test('cada ejemplo cumple el suyo y alcanzan para todo el nivel', () {
      for (final MapEntry(key: nivel, value: lista) in terminaciones.entries) {
        expect(lista.length, greaterThanOrEqualTo(nivel.grupos));
        for (final t in lista) {
          expect(t.ejemplos.length, greaterThanOrEqualTo(2));
          for (final e in t.ejemplos) {
            expect(cerebro.tildar(e), e);
            expect(juzgar(t, e)?.pleno, isTrue, reason: '$e en ${t.texto}');
            expect(sinMarcas(e), endsWith(sinMarcas(t.cola)));
          }
        }
      }
      for (final r in recursosDelJuego.values.expand(
        (f) => f.expand((r) => r),
      )) {
        for (final e in r.ejemplos) {
          expect(juzgar(r, e)?.pleno, isTrue, reason: '$e en ${r.texto}');
        }
      }
    });

    test('pide el golpe de voz en su lugar y una palabra de verdad', () {
      final on = Terminacion('ón', 'canción corazón');
      expect(juzgar(on, 'con'), isNull);
      expect(juzgar(on, 'ón'), isNull);
      expect(juzgar(on, 'amor')?.pleno, isFalse);
      final ado = Terminacion('ado', 'cansado');
      expect(juzgar(ado, 'mano')?.pleno, isFalse);
      expect(juzgar(ado, 'rápido'), isNull);
      // Las vocales calzan, el acento no.
      expect(juzgar(ado, 'clásico'), isNull);
    });

    test('los recursos no se cumplen con cualquier cosa', () {
      expect(juzgar(Antitesis('noche', 'día'), 'tarde'), isNull);
      expect(juzgar(Esdrujula(), 'canción'), isNull);
      expect(juzgar(Anagrama('roma', 'amor ramo'), 'roma'), isNull);
      expect(juzgar(Medida(4, 'caminante'), 'camino'), isNull);

      final erre = Aliteracion('R', 'rima rota');
      expect(juzgar(erre, 'rima'), isNull);
      expect(juzgar(erre, 'rima rima'), isNull);
      expect(juzgar(erre, 'rima lenta rota'), isNull);
      expect(juzgar(erre, 'la rima de la rabia')?.dicho, 'rima rabia');

      expect(juzgar(Simil(), 'como'), isNull);
      expect(juzgar(Simil(), 'como el'), isNull);
      expect(juzgar(Simil(), 'corro como el viento')?.dicho, 'como el viento');
      expect(juzgar(Simil(), 'corro como loco y salto')?.dicho, 'como loco');
    });
  });

  group('el juego', () {
    JuegoDeCalzar crear({
      bool hablando = false,
      Practica practica = Practica.terminaciones,
    }) => JuegoDeCalzar(
      Nivel.medio,
      practica: practica,
      segundosPorCompas: 2.5,
      tildar: cerebro.tildar,
      hablando: hablando,
      azar: Random(3),
    );

    /// Dice [cuantas] palabras correctas, cada una [tarde] segundos después.
    void jugar(JuegoDeCalzar j, int cuantas, double tarde) {
      final dichas = <String>[], llegadas = <double>[];
      for (final (i, n) in j.notas.take(cuantas).indexed) {
        dichas.add(n.reto.ejemplos[i % 2]);
        llegadas.add(n.compas + tarde / 2.5);
        j
          ..pasar(llegadas.last)
          ..oir(dichas, llegadas);
      }
    }

    test('calzar todo a tiempo da todas las estrellas y multiplica', () {
      final j = crear();
      jugar(j, j.notas.length, 0);
      expect(j.calzadas, 16);
      expect(j.aTiempo, 16);
      expect(j.estrellas, 3);
      // 4 simples, 5 dobles y 7 triples, de 4 puntos.
      expect(j.puntos, 4 * (4 + 10 + 21));
    });

    test('de todo mezcla rimas y recursos en todos los niveles', () {
      for (final nivel in Nivel.values) {
        for (final practica in Practica.values) {
          for (var semilla = 0; semilla < 20; semilla++) {
            final j = JuegoDeCalzar(
              nivel,
              practica: practica,
              segundosPorCompas: 2.5,
              tildar: cerebro.tildar,
              hablando: false,
              azar: Random(semilla),
            );
            final recursos = j.notas.where((n) => n.reto is Recurso).length;
            expect(recursos > 0, practica != Practica.terminaciones);
            expect(recursos < j.notas.length, practica != Practica.recursos);
            // Siempre en orden y en el segundo o cuarto golpe.
            for (var i = 0; i < j.notas.length; i++) {
              expect(j.notas[i].compas * 2 % 1, 0.5);
              if (i > 0) {
                expect(j.notas[i].compas, greaterThan(j.notas[i - 1].compas));
              }
            }
          }
        }
      }
    });

    test('un recurso se cumple con varias palabras y vale más', () {
      final j = crear(practica: Practica.recursos);
      final n = j.notas.firstWhere((n) => n.reto is Aliteracion);
      final dichas = n.reto.ejemplos.first.split(' ');
      j
        ..pasar(n.compas - 0.1)
        ..oir(dichas, [for (final _ in dichas) n.compas]);
      expect(n.calzada, isTrue);
      expect(n.puntos, puntosPorRecurso + puntosATiempo);
    });

    test('hablando descuenta la demora del micrófono', () {
      final j = crear(hablando: true);
      jugar(j, 16, 1);
      expect(j.calzadas, 16);
      // La primera todavía no sabe cuánto demora.
      expect(j.aTiempo, 15);
    });

    test('no vale repetir, y lo que pasa corta la racha', () {
      final j = crear();
      final [a, b, ...] = j.notas;
      final palabra = a.reto.ejemplos.first;
      j.oir([palabra], [a.compas]);
      // El reconocimiento repite lo anterior en cada entrega.
      j.oir([palabra, palabra], [a.compas, b.compas]);
      expect(j.calzadas, 1);
      expect(j.racha, 1);
      expect(j.pasar(b.compas + 0.1), isFalse);
      expect(j.pasar(b.compas + 1), isTrue);
      expect(b.perdida, isTrue);
      expect(j.racha, 0);
    });

    test('una palabra lejos de su ficha no cuenta', () {
      final j = crear();
      final n = j.notas[4];
      j.oir([n.reto.ejemplos.first], [n.compas - 1.5]);
      expect(j.calzadas, 0);
    });
  });

  group('el análisis', () {
    test('los compases en silencio no cuentan como versos', () {
      const uno = 'Soy el rey de toda la calle';
      const dos = 'Cuido siempre cada detalle';
      final llegadas = [
        for (var i = 0; i < 7; i++) 0.2 + i * 0.1,
        // Cuatro compases callado.
        for (var i = 0; i < 4; i++) 5.2 + i * 0.2,
      ];
      expect(partirMinuto('$uno\n$dos', llegadas).versos, [uno, dos]);
      expect(partirMinuto('  ', const []).versos, isEmpty);
    });

    test('escrito, cada renglón es un verso', () {
      const letra = [
        'hoy vengo a contar mi camino',
        'voy paso a paso por mi piso',
        'pese al peso de lo que pasa',
        'yo sigo escribiendo el destino',
      ];
      expect(partirMinuto(letra.join('\n'), const []).versos, letra);
    });

    test('un minuto rapeado de corrido se separa por compases', () {
      const versos = [
        'Vengo de la calle con el corazón',
        'Traigo en la garganta toda una canción',
        'Nadie me detiene cuando tomo vuelo',
        'Subo la montaña para ver el cielo',
      ];
      final llegadas = <double>[];
      for (final (i, v) in versos.indexed) {
        final n = v.split(' ').length;
        for (var j = 0; j < n; j++) {
          llegadas.add(i + 0.25 + 0.75 * j / (n - 1));
        }
      }
      expect(partirMinuto(versos.join(' '), llegadas).versos, versos);
    });

    test('solo riman los versos que están cerca', () {
      final a = Analisis([
        'soy de la calle',
        'vengo del norte',
        'tengo un amigo',
        'suena la música',
        'miro el camión',
        'cuido el detalle',
      ], tildar: cerebro.tildar);
      expect(a.conRima, 0);
      expect(a.total, 0);
      expect(a.consejo, contains('sueltos'));
    });

    test('resume rimas, recursos y palabras repetidas', () {
      final a = Analisis([
        'mi flow es de noche y de día',
        'mi flow te quita la alegría',
        'mi flow va cantando en la calle',
        'mi flow cuida cada detalle',
      ], tildar: cerebro.tildar);
      expect(a.conRima, 4);
      expect(a.repetida, ('flow', 4));
      expect(a.recursos['Antítesis'], 1);
      expect(a.recursos['Anáfora'], 3);
      expect(a.total, greaterThan(12));
      expect(a.consejo, contains('flow'));
    });
  });

  test('el perfil guarda solo los récords', () {
    String? datos;
    final p = Perfil(guardar: (d) async => datos = d);
    expect(p.anotarMarca('minuto-60', 0), isFalse);
    expect(p.anotarMarca('minuto-60', 12), isTrue);
    expect(p.anotarMarca('minuto-60', 9), isFalse);
    expect(Perfil(datos: datos).marca('minuto-60'), 12);
    p.borrarTodo();
    expect(Perfil(datos: datos).marca('minuto-60'), 0);
  });

  group('en pantalla', () {
    late Perfil perfil;
    late VozFalsa voz;

    Future<void> abrir(WidgetTester t, String modo) async {
      perfil = Perfil();
      voz = VozFalsa()..ahora = t.binding.clock.now;
      t.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await t.pumpWidget(HipbotApp(cerebro: cerebro, perfil: perfil, voz: voz));
      await t.tap(find.text('Entrena').last);
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(modo));
      await t.pumpAndSettle();
      await t.tap(find.text(modo));
      await t.pumpAndSettle();
    }

    Future<void> tocar(WidgetTester t, String texto) async {
      // Al medio, para que no quede detrás de la barra.
      await Scrollable.ensureVisible(
        t.element(find.text(texto)),
        alignment: 0.5,
      );
      await t.pumpAndSettle();
      await t.tap(find.text(texto));
      await t.pump();
    }

    /// Deja correr la pista de a pedazos, como los cuadros de verdad.
    Future<void> correr(WidgetTester t, double segundos) async {
      for (var i = 0; i < segundos * 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('un minuto hablado termina en su análisis', (t) async {
      await abrir(t, 'Minuto libre');
      await tocar(t, '30 s');
      await tocar(t, 'Empezar');
      expect(voz.pista, Pista.inicial);
      final compas = Pista.inicial.compas;
      await correr(t, compas + 0.5);
      expect(voz.turnos, 1);
      voz.alOir!('soy el rey de la calle');
      await correr(t, compas * 1.5);
      voz.alOir!('soy el rey de la calle cuido cada detalle');
      await t.pump();
      expect(find.textContaining('cada detalle'), findsOneWidget);
      // Nadie lo corta antes de tiempo.
      await correr(t, 20);
      expect(voz.cortes, 0);
      while (voz.cortes == 0) {
        await correr(t, 0.1);
      }
      voz.verso!.complete('soy el rey de la calle cuido cada detalle');
      await t.pumpAndSettle();
      expect(voz.pista, isNull);
      expect(
        [for (final v in t.widgetList<Verso>(find.byType(Verso))) v.texto],
        [
          // Primero la mejor línea con la que rima, y después la letra.
          for (var i = 0; i < 2; i++) ...[
            'Soy el rey de la calle',
            'Cuido cada detalle',
          ],
        ],
      );
      expect(
        t.getTopLeft(find.text('Tu mejor línea')).dy,
        lessThan(t.getTopLeft(find.textContaining(' puntos').first).dy),
      );
      expect(find.text('2 de 2'), findsOneWidget);
      final puntos = perfil.marca(marcaDeMinuto(30));
      expect(puntos, greaterThanOrEqualTo(6));
      expect(find.text('$puntos puntos'), findsOneWidget);
      expect(perfil.versos, 2);

      await tocar(t, 'Corregir la letra');
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'soy el rey\nsin rima');
      await tocar(t, 'Volver a contar');
      await t.pumpAndSettle();
      expect(find.text('0 puntos'), findsOneWidget);
      // Si nada sumó, no se inventa un elogio.
      expect(find.text('Tu mejor línea'), findsNothing);
      expect(perfil.marca(marcaDeMinuto(30)), puntos);
    });

    testWidgets('los recursos se señalan en la letra y se explican', (t) async {
      await abrir(t, 'Minuto libre');
      await tocar(t, 'Escribiendo');
      await tocar(t, 'Empezar');
      await correr(t, 4);
      await t.enterText(
        find.byType(TextField),
        'voy paso a paso por mi piso\npese al peso de lo que pasa',
      );
      await t.tap(find.text('Terminar y ver mi puntaje'));
      await t.pumpAndSettle();
      final versos = t.widgetList<Verso>(find.byType(Verso)).toList();
      expect(versos.every((v) => v.marcas.isNotEmpty), isTrue);
      final sello = find.widgetWithText(ActionChip, 'Paronomasia');
      await Scrollable.ensureVisible(t.element(sello), alignment: 0.5);
      await t.pumpAndSettle();
      await t.tap(sello);
      await t.pumpAndSettle();
      expect(find.textContaining('Palabras que suenan'), findsOneWidget);
      // En la frase de la mejor línea y en la explicación.
      expect(find.textContaining('«piso»'), findsNWidgets(2));
      await t.tap(find.text('Ver la lección'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Volver a tu letra'), findsOneWidget);
    });

    testWidgets('sin voz ni permiso vuelve al comienzo y explica', (t) async {
      await abrir(t, 'Minuto libre');
      voz.sinPermiso = Falla.permiso;
      await tocar(t, 'Empezar');
      await t.pumpAndSettle();
      expect(find.text(Falla.permiso.mensaje), findsOneWidget);
      expect(voz.pista, isNull);

      voz.sinPermiso = null;
      await tocar(t, 'Empezar');
      await correr(t, 4);
      await t.tap(find.text('Terminar y ver mi puntaje'));
      voz.verso!.complete(null);
      await t.pumpAndSettle();
      expect(find.textContaining('No te escuché'), findsOneWidget);
    });

    testWidgets('una señal de crisis para el entrenamiento', (t) async {
      await abrir(t, 'Minuto libre');
      await tocar(t, 'Empezar');
      await correr(t, 4);
      await t.tap(find.text('Terminar y ver mi puntaje'));
      voz.verso!.complete('ya no quiero vivir');
      await t.pumpAndSettle();
      expect(find.text(mensajeCrisis), findsOneWidget);
      expect(find.textContaining('puntos'), findsNothing);
    });

    testWidgets('calzar escribiendo suma puntos y guarda el récord', (t) async {
      await abrir(t, 'Calza la rima');
      await tocar(t, 'Escribiendo');
      await tocar(t, 'Empezar');
      await t.pump();
      final usadas = <String>{};
      final compas = Pista.inicial.compas;
      // Las fichas de Fácil tocan la línea cada dos compases, desde el 2,75.
      await correr(t, compas * 3.75);
      for (var i = 0; i < 12; i++) {
        final ficha = find.bySemanticsLabel(RegExp('^Viene '));
        final pide = t
            .getSemantics(ficha)
            .label
            .split('\n')
            .first
            .replaceFirst('Viene ', '');
        final reto = [
          ...terminaciones[Nivel.facil]!,
          for (final f in recursosDelJuego[Nivel.facil]!) ...f,
        ].firstWhere((e) => e.texto == pide);
        final palabra = reto.ejemplos.firstWhere(usadas.add);
        await t.enterText(find.byType(TextField), palabra);
        await t.testTextInput.receiveAction(TextInputAction.send);
        await correr(t, compas * 2);
      }
      await t.pumpAndSettle();
      expect(t.widget<Estrellas>(find.byType(Estrellas)).ganadas, 3);
      expect(find.textContaining('Cumpliste 12 de 12'), findsOneWidget);
      expect(
        perfil.marca(marcaDeCalza(Nivel.facil, Practica.todo)),
        greaterThan(12 * 3),
      );
      expect(voz.verso, isNull);
    });

    testWidgets('la pantalla no se apaga mientras se rapea', (t) async {
      final pedidos = <bool>[];
      final original = PantallaEncendida.encender;
      PantallaEncendida.encender = (si) async => pedidos.add(si);
      addTearDown(() => PantallaEncendida.encender = original);
      await abrir(t, 'Minuto libre');
      await tocar(t, '30 s');
      expect(pedidos, isEmpty);
      await tocar(t, 'Empezar');
      expect(pedidos, [true]);
      await correr(t, 25);
      expect(pedidos, [true]);
      while (voz.cortes == 0) {
        await correr(t, 0.1);
      }
      voz.verso!.complete('soy el rey de la calle cuido cada detalle');
      await t.pumpAndSettle();
      expect(pedidos, [true, false]);
    });

    testWidgets('salir a mitad de la pista la apaga', (t) async {
      await abrir(t, 'Calza la rima');
      await tocar(t, 'Empezar');
      await correr(t, 5);
      expect(voz.pista, isNotNull);
      await t.tap(find.byTooltip('Dejar de rapear'));
      await t.pumpAndSettle();
      expect(voz.pista, isNull);
      expect(find.text('Empezar'), findsOneWidget);
    });
  });
}
