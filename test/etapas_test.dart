import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/aprende/lecciones.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/cerebro/taller.dart';
import 'package:hipbot/etapas/etapas.dart';
import 'package:hipbot/pantallas/partida.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:hipbot/tema.dart';
import 'package:material_ui/material_ui.dart';

import 'batalla_test.dart' show VozFalsa;

void main() {
  final cerebro = Cerebro(File('assets/lexico.json').readAsStringSync());
  int lugarDe(String id) => etapas.indexWhere((e) => e.id == id);

  test('cada reto se puede superar con su ejemplo', () {
    expect({for (final e in etapas) e.id}, hasLength(etapas.length));
    for (final e in etapas) {
      expect(lecciones.map((l) => l.id), contains(e.leccion));
      for (final t in e.tandas) {
        expect(t.retos.length, greaterThanOrEqualTo(t.cuantas));
        for (final reto in t.retos) {
          final ronda = (regla: t.regla, reto: reto);
          final muestras = t.regla.juego ? reto.soluciones : [reto.ejemplo];
          for (final m in muestras) {
            final j = juzgar(cerebro, ronda, m);
            expect(
              j.fallo,
              Fallo.ninguno,
              reason: '${e.id}: ${reto.linea} / $m: ${j.mensaje}',
            );
            if (t.regla.juego) {
              final textos = [reto.linea, m];
              expect(
                revisarAnagrama(textos, ponerTilde).logrado ||
                    revisarCalambur(textos, ponerTilde).logrado,
                isTrue,
                reason: '$textos',
              );
            }
          }
        }
      }
    }
  });

  test('cada regla rechaza lo que no la cumple', () {
    (Fallo, String) juicio(
      String etapa,
      String linea,
      String verso, [
      Set<String> usadas = const {},
    ]) {
      final regla = etapas[lugarDe(etapa)].tandas.first.regla;
      final reto = regla.juego ? Reto.juego(linea, const []) : Reto(linea, '');
      final j = juzgar(
        cerebro,
        (regla: regla, reto: reto),
        verso,
        usadas: usadas,
      );
      return (j.fallo, j.mensaje);
    }

    const calle = 'Soy el que manda en la calle';
    void espera((Fallo, String) j, Fallo fallo, String mensaje) {
      expect(j.$1, fallo, reason: j.$2);
      expect(j.$2, contains(mensaje));
    }

    espera(juicio('primera-rima', calle, ' '), Fallo.leve, 'Escribe');
    espera(juicio('primera-rima', calle, 'detalle'), Fallo.leve, 'Muy corto');
    espera(
      juicio('primera-rima', calle, 'vivo en la calle'),
      Fallo.leve,
      'mi palabra',
    );
    espera(
      juicio('primera-rima', calle, 'cuido el detalle', {'detalle'}),
      Fallo.leve,
      'Ya cerraste',
    );
    espera(
      juicio('primera-rima', calle, 'soy el que manda en la valle'),
      Fallo.leve,
      'otro final',
    );
    espera(
      juicio('primera-rima', calle, 'yo tengo un perro'),
      Fallo.grave,
      'no rima',
    );
    espera(
      juicio('consonante', calle, 'yo vengo de madre'),
      Fallo.grave,
      'solo comparten',
    );
    espera(
      juicio('medida', calle, 'cuido hasta el más pequeño y mínimo detalle'),
      Fallo.grave,
      'mide',
    );
    espera(
      juicio('esdrujulas', 'Yo rimo tan rápido', 'yo rimo y te canto'),
      Fallo.grave,
      'golpe de voz',
    );
    espera(
      juicio('multisilabica', 'Salgo a la calle mojada', 'la base pesada'),
      Fallo.grave,
      'calzan 2',
    );
    espera(juicio('anagramas', 'amor', 'aomr'), Fallo.leve, 'no reconozco');
    espera(juicio('anagramas', 'amor', 'perro'), Fallo.grave, 'No es eso');
    espera(juicio('anagramas', 'amor', 'amor'), Fallo.leve, 'lo mismo');
    // La crisis va antes que cualquier regla.
    for (final e in ['primera-rima', 'anagramas']) {
      espera(juicio(e, calle, 'me quiero morir'), Fallo.crisis, 'daño');
    }
  });

  test('un perfil anterior a las etapas conserva sus datos', () {
    final viejo = jsonEncode({
      'nombre': 'MC Prueba',
      'batallas': 2,
      'versos': 9,
      'acentos': {'llana': 9},
      'lecciones': ['rima'],
      'rimas': <Object>[],
    });
    String? guardado;
    final p = Perfil(datos: viejo, guardar: (d) async => guardado = d);
    expect((p.nombre, p.versos), ('MC Prueba', 9));
    expect((p.abierta(0), p.abierta(1)), (true, false));

    p
      ..superarEtapa(etapas.first.id, 2)
      ..superarEtapa(etapas.first.id, 1);
    final otro = Perfil(datos: guardado);
    expect(otro.estrellas(etapas.first.id), 2);
    expect((otro.abierta(1), otro.abierta(2)), (true, false));
  });

  group('partida', () {
    late Perfil perfil;
    late VozFalsa voz;
    late int? siguiente;
    setUp(() {
      perfil = Perfil();
      voz = VozFalsa();
      siguiente = null;
    });

    Future<void> tocar(WidgetTester t, String texto) async {
      await t.ensureVisible(find.text(texto));
      await t.tap(find.text(texto));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
    }

    Future<void> abrir(WidgetTester t, String id) async {
      t.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: crearTema(Brightness.dark),
          home: Partida(
            lugar: lugarDe(id),
            cerebro: cerebro,
            perfil: perfil,
            voz: voz,
            azar: Random(3),
            onLeccion: (_) {},
            onSiguiente: () => siguiente = 1,
          ),
        ),
      );
      await tocar(t, 'Empezar');
    }

    Reto enPantalla(String id) =>
        [for (final t in etapas[lugarDe(id)].tandas) ...t.retos]
            .firstWhere((r) => find.text(r.linea).evaluate().isNotEmpty);

    Future<void> responder(WidgetTester t, String verso) async {
      await t.enterText(find.byType(TextField), verso);
      await tocar(t, 'Responder');
    }

    testWidgets('se supera con un fallo y da 2 estrellas', (t) async {
      const id = 'primera-rima';
      await abrir(t, id);
      await responder(t, 'detalle');
      expect(find.textContaining('Muy corto'), findsOneWidget);
      expect(find.bySemanticsLabel('Quedan 3 vidas'), findsOneWidget);
      await responder(t, 'esto no tiene remedio brutus');
      expect(find.bySemanticsLabel('Quedan 2 vidas'), findsOneWidget);
      await tocar(t, 'Intentar de nuevo');
      for (var i = 1; i <= 3; i++) {
        expect(find.text('Ronda $i de 3'), findsOneWidget);
        await responder(t, enPantalla(id).ejemplo);
        await tocar(t, i < 3 ? 'Siguiente ronda' : 'Ver resultado');
      }
      expect(find.text('Etapa superada'), findsOneWidget);
      expect(perfil.estrellas(id), 2);
      expect((perfil.versos, perfil.batallas), (3, 0));
      await tocar(t, 'Siguiente etapa');
      expect(siguiente, 1);
    });

    testWidgets('el reloj quita vidas y la etapa se pierde', (t) async {
      await abrir(t, 'reloj');
      await t.pump(const Duration(seconds: 29));
      expect(find.text('1 s'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await t.pump(const Duration(seconds: 30));
        expect(find.text('Se acabó el tiempo.'), findsOneWidget);
        // Mientras se lee el juicio no corre.
        await t.pump(const Duration(seconds: 60));
        await tocar(t, 'Intentar de nuevo');
      }
      await t.pump(const Duration(seconds: 31));
      expect(find.text('Esta la gané yo'), findsOneWidget);
      expect(find.textContaining('Podía ser'), findsOneWidget);
      expect(perfil.vacio, isTrue);
    });

    testWidgets('al acabarse el tiempo vale lo que alcanzó a escribir', (
      t,
    ) async {
      await abrir(t, 'reloj');
      await t.enterText(find.byType(TextField), enPantalla('reloj').ejemplo);
      await t.pump(const Duration(seconds: 31));
      expect(find.text('Siguiente ronda'), findsOneWidget);
    });

    testWidgets('el verso dictado se revisa solo al enviarlo', (t) async {
      await abrir(t, 'primera-rima');
      await t.ensureVisible(find.byTooltip('Decir mi verso'));
      await t.tap(find.byTooltip('Decir mi verso'));
      await t.pump();
      voz.verso!.complete(enPantalla('primera-rima').ejemplo);
      await t.pump();
      expect(find.text('Siguiente ronda'), findsNothing);
      await tocar(t, 'Responder');
      expect(find.text('Siguiente ronda'), findsOneWidget);
    });

    testWidgets('una crisis detiene el juego y el reloj', (t) async {
      await abrir(t, 'reloj');
      await responder(t, 'me quiero morir');
      await t.pump(const Duration(seconds: 90));
      expect(find.text(mensajeCrisis), findsOneWidget);
      expect(find.text('Responder'), findsNothing);
      expect(perfil.vacio, isTrue);
    });
  });
}
