import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/estrofa.dart';
import 'package:hipbot/duelo/compases.dart';
import 'package:hipbot/duelo/duelo.dart';
import 'package:hipbot/duelo/sonido.dart';
import 'package:hipbot/pantalla_encendida/pantalla_encendida.dart';
import 'package:hipbot/pantallas/duelo.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:hipbot/tema.dart';
import 'package:hipbot/voz/pistas.dart';
import 'package:hipbot/voz/rapeo.dart';
import 'package:hipbot/voz/rivales.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo/duelo_falso.dart';

void main() {
  final cerebro = Cerebro(File('assets/lexico.json').readAsStringSync());

  group('el reparto', () {
    for (final pista in Pista.values) {
      for (final conBots in [false, true]) {
        test('${pista.nombre}, bots: $conBots: la voz tiene plazo igual en los '
            'dos sentidos', () {
          final r = Reparto(
            lineas: 4,
            pasadas: 2,
            conBots: conBots,
            compas: pista.compas,
          );
          final a = r.tramos(primero: true), b = r.tramos(primero: false);
          expect(a.length, conBots ? 8 : 4);
          expect(r.desfase, greaterThanOrEqualTo(Reparto.holgura));
          for (var i = 0; i < a.length; i++) {
            // El instante real en que cada uno lo vive.
            final enA = a[i].desde * r.compas;
            final enB = b[i].desde * r.compas + r.desfase;
            expect(
              a[i].delPrimero ? enB - enA : enA - enB,
              closeTo(r.desfase, 1e-9),
            );
            if (i == 0) continue;
            expect(a[i].desde - a[i - 1].hasta, anyOf(0, r.paso));
            expect(b[i].desde - b[i - 1].hasta, anyOf(0, r.paso));
          }
        });
      }
    }
  });

  group('la voz', () {
    /// Un tono que entra por el micrófono en entregas de 2048.
    List<Trozo> cortar(double hz, double Function(double t) onda) {
      final salida = <Trozo>[];
      final cortador = Cortador(golpe: 10, dura: 2, alCortar: salida.add);
      for (var n = (9 * hz).round(); !cortador.cerrado; n += 2048) {
        cortador.oir(
          n / hz,
          Float32List.fromList([
            for (var i = 0; i < 2048; i++) onda((n + i) / hz - 10),
          ]),
          hz,
        );
      }
      return salida;
    }

    for (final hz in [48000.0, 44100.0, 16000.0]) {
      test('a $hz llega completa, sin costuras y en su lugar', () {
        double onda(double t) => 0.5 * sin(2 * pi * 300 * t);
        final trozos = cortar(hz, onda);
        expect(trozos.first.desde, -(orilla * hzVoz).round());
        int? sigue;
        var error = 0.0, n = 0;
        for (final trozo in trozos) {
          final (desde, x) = estirar(Trozo.leer(trozo.anotar()), 48000);
          if (sigue != null) expect(desde, sigue);
          sigue = desde + x.length;
          for (var i = 0; i < x.length; i++) {
            final t = (desde + i) / 48000;
            if (t < 0 || t > 2) continue;
            error = max(error, (x[i] - onda(t)).abs());
            n++;
          }
        }
        expect(n, greaterThan(95000));
        expect(error, lessThan(0.06));
      });
    }

    test('un trozo se abre aunque falte el anterior', () {
      final trozos = cortar(48000, (t) => 0.5 * sin(2 * pi * 200 * t));
      final x = trozos[4].abrir();
      for (var i = 0; i < x.length; i++) {
        final t = (trozos[4].desde + i) / hzVoz;
        expect(x[i], closeTo(0.5 * sin(2 * pi * 200 * t), 0.05));
      }
    });

    test('un trozo incompleto no se abre', () {
      final malo = {'d': 0, 'n': 6000, 'p': 0, 'i': 0, 'm': 'AAAA'};
      expect(() => Trozo.leer(malo).abrir(), throwsFormatException);
    });

    for (final hz in [48000, 44100]) {
      test('las palmas dicen cuánto demora el equipo, a $hz', () {
        final golpes = [for (var i = 0; i < 6; i++) 0.5 + i * 0.6];
        Float32List grabar(double Function(int i) demora) {
          final azar = Random(2);
          final x = Float32List(hz * 5);
          for (var i = 0; i < x.length; i++) {
            x[i] = (azar.nextDouble() - 0.5) * 0.01;
          }
          for (final (i, g) in golpes.indexed) {
            final n = ((g + demora(i)) * hz).round();
            for (var j = 0; j < 2000; j++) {
              x[n + j] += 0.6 * exp(-j / 400) * (azar.nextDouble() - 0.5);
            }
          }
          return x;
        }

        final medida = medirPalmas(
          grabar((i) => 0.18 + (i.isEven ? 0.01 : -0.01)),
          hz.toDouble(),
          golpes,
        );
        expect(medida, closeTo(0.18, 0.011));
        expect(
          medirPalmas(grabar((i) => i * 0.07), hz.toDouble(), golpes),
          isNull,
        );
        expect(medirPalmas(Float32List(hz * 5), hz.toDouble(), golpes), isNull);
      });
    }
  });

  group('dos teléfonos', () {
    /// Deja pasar el tiempo de a poco, para que los relojes sean de verdad.
    Future<void> pasar(WidgetTester t, double segundos) async {
      for (var i = 0; i < segundos * 50; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    Future<Float32List> grabar(String v, Rival r, Pista p) async =>
        Float32List(((adelanto + p.compas) * hzVoz).ceil())
          ..[(adelanto * hzVoz).round()] = 1;

    /// Cierra los duelos y deja llegar lo que iba en camino.
    Future<void> despedir(WidgetTester t, List<Duelo> duelos) async {
      for (final d in duelos) {
        d.dispose();
      }
      await pasar(t, 1);
    }

    late RedFalsa red;
    late CabinaFalsa cabinaA, cabinaB;
    late Duelo a, b;

    Future<void> juntar(
      WidgetTester t,
      Reglas reglas, {
      int base = 150,
      int varia = 100,
    }) async {
      DateTime ahora() => t.binding.clock.now();
      red = RedFalsa(ahora, base: base, varia: varia);
      cabinaA = CabinaFalsa(ahora, corrido: 3);
      cabinaB = CabinaFalsa(ahora, corrido: 71.3, hz: 44100);
      a = Duelo(
        yo: const Mc('Ana', Rival.dora),
        soyAnfitrion: true,
        codigo: 'ABC234',
        cerebro: cerebro,
        cabina: cabinaA,
        enlace: await red.abrir('ABC234'),
        grabar: grabar,
        hora: () => t.binding.clock.now(),
        reglas: reglas,
      );
      b = Duelo(
        yo: const Mc('Beto', Rival.bruno),
        soyAnfitrion: false,
        codigo: 'ABC234',
        cerebro: cerebro,
        cabina: cabinaB,
        enlace: await red.abrir('ABC234'),
        grabar: grabar,
        hora: () => t.binding.clock.now(),
      );
      await pasar(t, 1.5);
      expect(a.paso, Paso.sala);
      expect(b.paso, Paso.sala);
    }

    Future<void> empezar(WidgetTester t) async {
      b.estoyListo();
      await pasar(t, 1);
      expect(a.otroListo, isTrue);
      a.estoyListo();
      await pasar(t, 3);
      expect(a.paso, Paso.batalla);
      expect(b.paso, Paso.batalla);
    }

    /// Cuánto se aparta del golpe cada palmada del otro, según la pista de quien
    /// escucha.
    List<double> desvios(Duelo d, CabinaFalsa c) {
      final (pista, cero) = c.puestas.last;
      final golpe = pista.compas / 4;
      final x = <int, double>{};
      for (final (cuando, onda) in c.sonidos) {
        // Las baquetas y los bots también suenan: solo cuenta la voz.
        if (onda.length > c.hz * 0.3) continue;
        for (var i = 0; i < onda.length; i++) {
          x[(cuando * c.hz).round() + i] = onda[i];
        }
      }
      final salida = <double>[];
      for (final t in d.tramos.where((t) => !d.esMio(t) && !t.bot)) {
        for (var g = 0; g < t.lineas * 4; g++) {
          final meta = cero + pista.compas * (t.desde + 1) + g * golpe;
          final n = (meta * c.hz).round();
          var mejor = 0, fuerza = 0.0;
          for (var i = -4000; i < 4000; i++) {
            final v = (x[n + i] ?? 0).abs();
            if (v > fuerza) {
              fuerza = v;
              mejor = i;
            }
          }
          expect(fuerza, greaterThan(0.3), reason: 'golpe $g de ${t.desde}');
          salida.add(mejor / c.hz);
        }
      }
      return salida;
    }

    for (final (base, varia) in [(40, 20), (150, 100), (350, 200)]) {
      testWidgets(
        'con $base a ${base + varia} ms de demora se oyen en el golpe',
        (t) async {
          await juntar(t, const Reglas(pasadas: 1), base: base, varia: varia);
          await empezar(t);
          await pasar(t, 30);
          expect(a.paso, Paso.fin);
          expect(b.paso, Paso.fin);
          for (final (d, c) in [(a, cabinaA), (b, cabinaB)]) {
            expect(d.tarde, 0);
            expect(d.aTiempo, greaterThan(40));
            final van = desvios(d, c);
            expect(van, hasLength(16));
            expect(van.map((v) => v.abs()).reduce(max), lessThan(0.003));
          }
          await despedir(t, [a, b]);
        },
      );
    }

    testWidgets(
      'con bots, los dos saben lo mismo y cada voz cae en su compás',
      (t) async {
        await juntar(t, const Reglas(pasadas: 2, conBots: true));
        await empezar(t);
        final bots = a.tramos.where((t) => t.bot).toList();
        expect(bots, hasLength(4));
        for (final (i, tramo) in bots.indexed) {
          final suyo = b.tramos.where((t) => t.bot).toList()[i];
          expect(a.versosDe(tramo), hasLength(4));
          expect(a.versosDe(tramo), b.versosDe(suyo));
          expect(a.quien(tramo), b.quien(suyo));
        }
        await pasar(t, 100);
        expect(a.paso, Paso.fin);
        for (final (d, c) in [(a, cabinaA), (b, cabinaB)]) {
          final (pista, cero) = c.puestas.last;
          final oidos = [
            for (final (cuando, x) in c.sonidos)
              if (x.length > c.hz * 2 && x.length < c.hz * 3.2)
                ((cuando + adelanto - cero) / pista.compas - 1),
          ];
          final esperados = [
            for (final t in d.tramos.where((t) => t.bot))
              for (var i = 0; i < 4; i++) t.desde + i,
          ];
          expect(oidos, hasLength(16));
          for (final (i, v) in oidos.indexed) {
            expect(v, closeTo(esperados[i], 0.001));
          }
        }
        await despedir(t, [a, b]);
      },
    );

    testWidgets('cambiar las reglas exige volver a estar listo', (t) async {
      await juntar(t, const Reglas());
      b.estoyListo();
      await pasar(t, 1);
      a.cambiarReglas(a.reglas.con(formato: Formato.ocho, pista: Pista.drill));
      expect(a.otroListo, isFalse);
      await pasar(t, 1);
      expect(b.yoListo, isFalse);
      expect(b.reglas.formato, Formato.ocho);
      expect(b.reglas.pista, Pista.drill);
      expect(a.empiezoYo, isNot(b.empiezoYo));
      await despedir(t, [a, b]);
    });

    testWidgets('si uno corta, el otro se entera y vuelven a la sala', (
      t,
    ) async {
      await juntar(t, const Reglas());
      await empezar(t);
      a.cortar();
      await pasar(t, 1);
      expect(b.paso, Paso.sala);
      expect(b.aviso, 'Ana cortó la batalla.');
      // Y se puede batallar de nuevo.
      await empezar(t);
      a.dispose();
      await pasar(t, 1);
      expect(b.paso, Paso.cerrado);
      expect(b.aviso, 'Ana se fue de la sala.');
      await despedir(t, [b]);
    });

    testWidgets('si la conexión muere a mitad de batalla, avisa', (t) async {
      await juntar(t, const Reglas(formato: Formato.ocho));
      await empezar(t);
      red.muerta = true;
      await pasar(t, 11);
      expect(b.paso, Paso.cerrado);
      expect(b.aviso, contains('Se perdió la conexión con Ana'));
      await despedir(t, [a, b]);
    });

    testWidgets('la revancha la empieza el otro', (t) async {
      await juntar(t, const Reglas(pasadas: 1));
      final antes = a.empiezoYo;
      await empezar(t);
      await pasar(t, 30);
      a.revancha();
      await pasar(t, 1);
      expect(a.empiezoYo, !antes);
      expect(b.empiezoYo, antes);
      await empezar(t);
      await despedir(t, [a, b]);
    });

    testWidgets('un tercero no entra', (t) async {
      await juntar(t, const Reglas());
      final c = Duelo(
        yo: const Mc('Caro', Rival.alex),
        soyAnfitrion: false,
        codigo: 'ABC234',
        cerebro: cerebro,
        cabina: CabinaFalsa(() => t.binding.clock.now(), corrido: 0),
        enlace: await red.abrir('ABC234'),
        grabar: grabar,
        hora: () => t.binding.clock.now(),
      );
      await pasar(t, 1.5);
      expect(c.paso, Paso.cerrado);
      expect(c.aviso, contains('ya hay dos personas'));
      expect(a.otro!.nombre, 'Beto');
      await despedir(t, [a, b, c]);
    });
  });

  testWidgets('la pantalla: crear la sala, acordar y batallar', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final perfil = await Perfil.abrir();
    final encendida = <bool>[];
    final original = PantallaEncendida.encender;
    PantallaEncendida.encender = (si) async => encendida.add(si);
    addTearDown(() => PantallaEncendida.encender = original);
    DateTime ahora() => t.binding.clock.now();
    final red = RedFalsa(ahora);
    await t.pumpWidget(
      MaterialApp(
        theme: crearTema(Color(Rival.hipbot.escenario)),
        home: PantallaDuelo(
          cerebro: cerebro,
          perfil: perfil,
          abrir: red.abrir,
          crearCabina: () => CabinaFalsa(ahora, corrido: 0),
          grabar: (_, _, p) async => Float32List(1000),
        ),
      ),
    );
    await t.enterText(find.byType(TextField).last, 'AB');
    await t.tap(find.text('Entrar'));
    await t.pump();
    expect(find.text('El código tiene 6 letras y números.'), findsOneWidget);

    await t.enterText(find.byType(TextField).first, 'Ana');
    await t.ensureVisible(find.text('Crear una sala'));
    await t.tap(find.text('Crear una sala'));
    await t.pump();
    await t.pump();
    final codigo = t.widget<SelectableText>(find.byType(SelectableText)).data!;
    final otro = Duelo(
      yo: const Mc('Beto', Rival.bruno),
      soyAnfitrion: false,
      codigo: codigo,
      cerebro: cerebro,
      cabina: CabinaFalsa(ahora, corrido: 5),
      enlace: await red.abrir(codigo),
      grabar: (_, _, p) async => Float32List(1000),
    );
    Future<void> pasar(int decimas) async {
      for (var i = 0; i < decimas; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await pasar(10);
    expect(find.text('Ana contra Beto'), findsOneWidget);
    await t.tap(find.text('Cada uno con su bot'));
    await pasar(5);
    expect(otro.reglas.conBots, isTrue);
    otro.estoyListo();
    await pasar(10);
    await t.ensureVisible(find.text('Empezar la batalla'));
    await t.tap(find.text('Empezar la batalla'));
    await pasar(70);
    expect(otro.paso, Paso.batalla);
    expect(find.text('Cortar la batalla'), findsOneWidget);
    expect(encendida, [true]);
    expect(t.takeException(), isNull);
    await pasar(1200);
    expect(find.text('Se acabó la batalla'), findsOneWidget);
    expect(encendida, [true, false]);
    await t.tap(find.text('Revancha'));
    await pasar(5);
    expect(find.text('Ana contra Beto'), findsOneWidget);
    otro.dispose();
    await pasar(10);
    expect(find.text('Beto se fue de la sala.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
