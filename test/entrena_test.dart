import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/entrena/calza.dart';
import 'package:hipbot/entrena/marcas.dart';
import 'package:hipbot/entrena/minuto.dart';
import 'package:hipbot/main.dart';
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

  group('terminaciones', () {
    test('cada ejemplo cumple la suya y alcanzan para todo el nivel', () {
      for (final MapEntry(key: nivel, value: lista) in terminaciones.entries) {
        expect(lista.length, greaterThanOrEqualTo(nivel.notas / nivel.grupo));
        for (final t in lista) {
          for (final e in t.ejemplos) {
            expect(cerebro.tildar(e), e);
            expect(t.calza(e), TipoRima.consonante, reason: '$e en ${t.texto}');
            expect(sinMarcas(e), endsWith(sinMarcas(t.texto)));
          }
        }
      }
    });

    test('pide el golpe de voz en su lugar y una palabra de verdad', () {
      final on = Terminacion('ón', 'canción corazón');
      expect(on.calza('con'), isNull);
      expect(on.calza('ón'), isNull);
      expect(on.calza('amor'), TipoRima.asonante);
      final ado = Terminacion('ado', 'cansado');
      expect(ado.calza('mano'), TipoRima.asonante);
      expect(ado.calza('rápido'), isNull);
      // Las vocales calzan, el acento no.
      expect(ado.calza('clásico'), isNull);
    });
  });

  group('el juego', () {
    JuegoDeCalzar crear({bool hablando = false}) => JuegoDeCalzar(
      Nivel.medio,
      segundosPorCompas: 2.5,
      tildar: cerebro.tildar,
      hablando: hablando,
      azar: Random(3),
    );

    /// Dice [cuantas] palabras correctas, cada una [tarde] segundos después.
    void jugar(JuegoDeCalzar j, int cuantas, double tarde) {
      final dichas = <String>[], llegadas = <double>[];
      for (final (i, n) in j.notas.take(cuantas).indexed) {
        dichas.add(n.terminacion.ejemplos[i % 2]);
        llegadas.add(n.compas + tarde / 2.5);
        j
          ..pasar(llegadas.last)
          ..oir(dichas, llegadas);
      }
    }

    test('calzar todo a tiempo da todas las estrellas y multiplica', () {
      final j = crear();
      jugar(j, j.notas.length, 0);
      expect(j.calzadas, 20);
      expect(j.aTiempo, 20);
      expect(j.estrellas, 3);
      // 4 simples, 5 dobles y 11 triples, de 4 puntos.
      expect(j.puntos, 4 * (4 + 10 + 33));
    });

    test('hablando descuenta la demora del micrófono', () {
      final j = crear(hablando: true);
      jugar(j, 20, 1);
      expect(j.calzadas, 20);
      // La primera todavía no sabe cuánto demora.
      expect(j.aTiempo, 19);
    });

    test('no vale repetir, y lo que pasa corta la racha', () {
      final j = crear();
      final [a, b, ...] = j.notas;
      final palabra = a.terminacion.ejemplos.first;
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
      j.oir([n.terminacion.ejemplos.first], [n.compas - 1.5]);
      expect(j.calzadas, 0);
    });
  });

  group('el análisis', () {
    test('los compases en silencio no cuentan como versos', () {
      const uno = 'soy el rey de toda la calle';
      const dos = 'cuido siempre cada detalle';
      final llegadas = [
        for (var i = 0; i < 7; i++) 0.2 + i * 0.1,
        // Cuatro compases callado.
        for (var i = 0; i < 4; i++) 5.2 + i * 0.2,
      ];
      expect(partirMinuto('$uno\n$dos', llegadas), [uno, dos]);
      expect(partirMinuto('  ', const []), isEmpty);
    });

    test('un minuto rapeado de corrido se separa por compases', () {
      const versos = [
        'vengo de la calle con el corazón',
        'traigo en la garganta toda una canción',
        'nadie me detiene cuando tomo vuelo',
        'subo la montaña para ver el cielo',
      ];
      final llegadas = <double>[];
      for (final (i, v) in versos.indexed) {
        final n = v.split(' ').length;
        for (var j = 0; j < n; j++) {
          llegadas.add(i + 0.25 + 0.75 * j / (n - 1));
        }
      }
      expect(partirMinuto(versos.join(' '), llegadas), versos);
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
      await t.tap(find.text('Entrena'));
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
      expect(voz.pista, Pista.boombap);
      final compas = Pista.boombap.compas;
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
        ['soy el rey de la calle', 'cuido cada detalle'],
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
      expect(perfil.marca(marcaDeMinuto(30)), puntos);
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
      final compas = Pista.boombap.compas;
      // Las fichas de Fácil tocan la línea cada dos compases, desde el 2,75.
      await correr(t, compas * 3.75);
      for (var i = 0; i < 12; i++) {
        final ficha = find.bySemanticsLabel(RegExp('^Viene -'));
        final pide = t
            .getSemantics(ficha)
            .label
            .split('\n')
            .first
            .replaceFirst('Viene -', '');
        final terminacion = terminaciones[Nivel.facil]!.firstWhere(
          (e) => e.texto == pide,
        );
        final palabra = terminacion.ejemplos.firstWhere(usadas.add);
        await t.enterText(find.byType(TextField), palabra);
        await t.testTextInput.receiveAction(TextInputAction.send);
        await correr(t, compas * 2);
      }
      await t.pumpAndSettle();
      expect(t.widget<Estrellas>(find.byType(Estrellas)).ganadas, 3);
      expect(find.textContaining('Calzaste 12 de 12'), findsOneWidget);
      expect(perfil.marca(Nivel.facil.marca), greaterThan(12 * 3));
      expect(voz.verso, isNull);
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
