import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/cerebro/versos.dart';
import 'package:hipbot/voz/flujo.dart' hide lugares;
import 'package:hipbot/voz/pistas.dart';
import 'package:hipbot/voz/rapeo.dart';
import 'package:hipbot/voz/rivales.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  List<double> lugares(String verso) =>
      calzar([for (final s in cantar(palabras(verso))) s.acento]);

  group('el flow', () {
    test('la rima cae en el cuarto golpe, sea cual sea su acento', () {
      for (final (verso, lugar) in [
        ('yo rimo de pie', -1),
        ('soy el rey de la calle', -2),
        ('mi flow es fantástico', -3),
      ]) {
        final l = lugares(verso);
        expect(l[l.length + lugar], 12, reason: verso);
      }
    });

    test('cada remate cabe en su compás y ninguna sílaba pisa a otra', () {
      for (final r in remates) {
        final l = lugares(r);
        expect(l.first, greaterThanOrEqualTo(0), reason: r);
        expect(l.last, lessThan(16), reason: r);
        for (var i = 1; i < l.length; i++) {
          expect(l[i] - l[i - 1], greaterThan(0.7), reason: r);
        }
      }
    });

    test('une las vocales vecinas, menos al entrar a la rima', () {
      String unir(String v) => [
        for (final s in cantar(palabras(v)))
          s.sonidos.map((f) => f.sonido).join(),
      ].join('-');
      expect(unir('perdido que un gato'), 'per-di-do-keun-ga-to');
      expect(unir('yo no uso ese aire'), 'yo-no-u-soe-se-ai-re');
    });
  });

  test('la cuenta cae en los tiempos 2, 3 y 4, y se entra en el 1', () {
    final silabas = cantar(palabras(textoCuenta));
    expect(silabas, hasLength(lugaresCuenta.length));
    expect(
      [
        for (final (i, s) in silabas.indexed)
          if (s.acento) lugaresCuenta[i],
      ],
      [4, 8, 12],
    );
  });

  test('las baquetas marcan los cuatro golpes, aunque falte la voz', () async {
    final estudio = Estudio(MockClient((_) async => http.Response('', 500)));
    for (final pista in Pista.values) {
      final onda = await estudio.cuenta(Rival.dora, pista);
      for (var golpe = 0; golpe < 4; golpe++) {
        final c = ((adelanto + golpe * 60 / pista.bpm) * hzVoz).round();
        double pico(int a, int b) =>
            onda.sublist(a, b).fold(0, (p, v) => max(p, v.abs()));
        expect(pico(c - 1500, c), 0, reason: '$pista $golpe');
        expect(pico(c, c + 120), greaterThan(0.2), reason: '$pista $golpe');
      }
    }
  });

  test('una consonante larga entra antes de su golpe', () {
    expect(ataque('ˈu'), 0);
    expect(ataque('ðˈos'), closeTo(0.01, 1e-9));
    // La i de «tiempo» ya es voz.
    expect(ataque('tjˈem'), closeTo(0.01, 1e-9));
  });

  test('ajustar pone cada vocal en su segundo', () {
    // Tres pulsos en vez de vocales, a destiempo.
    final salida = Float32List(hzVoz * 2);
    const metas = [0.4, 0.7, 1.5];
    ajustar(
      Toma(_pulsos(const [0.1, 0.3, 0.5]), const [0.1, 0.3, 0.5]),
      metas,
      salida,
    );
    for (final m in metas) {
      _hayPulso(salida, m);
    }
  });

  group('el estudio', () {
    test('pide el verso con sus sílabas y lo pone en el compás', () async {
      Uri? pedido;
      final estudio = Estudio(
        MockClient((p) async {
          pedido = p.url;
          final toma = jsonDecode(p.url.queryParameters['toma']!) as Map;
          final n = (toma['silabas'] as List).length;
          final vocales = [for (var i = 0; i < n; i++) 0.1 + 0.2 * i];
          return http.Response.bytes(_respuesta(vocales), 200);
        }),
      );
      final onda = await estudio.grabar(
        'Rimo contigo',
        Rival.dora,
        Pista.boombap,
      );
      expect(pedido!.path, '/api/voz');
      expect(pedido!.queryParameters['voz'], 'dora');
      expect(jsonDecode(pedido!.queryParameters['toma']!), {
        'silabas': ['rˈi', 'mo', 'kon', 'tˈi', 'ɣo'],
        'palabra': [0, 0, 1, 1, 1],
        'lugares': lugares('rimo contigo'),
        'golpe': false,
      });
      _hayPulso(onda, adelanto + Pista.boombap.momento(12) + ataque('tˈi'));
    });

    test('pide de a uno, y olvida lo que ya no hace falta', () async {
      final pedidos = <Uri>[];
      final listos = <Completer<void>>[];
      final estudio = Estudio(
        MockClient((p) async {
          pedidos.add(p.url);
          final listo = Completer<void>();
          listos.add(listo);
          await listo.future;
          return http.Response.bytes(_respuesta(const [0.1]), 200);
        }),
      );
      estudio.adelantar(['sol', 'mar'], Rival.dora);
      await pumpEventQueue();
      expect(pedidos, hasLength(1));
      estudio.adelantar(['sol', 'pan'], Rival.dora);
      listos.single.complete();
      await pumpEventQueue();
      expect(pedidos, hasLength(2));
      expect(pedidos.last.queryParameters['toma'], contains('pˈan'));
    });

    test('un verso que falló se vuelve a pedir', () async {
      var veces = 0;
      final estudio = Estudio(
        MockClient((p) async {
          veces++;
          return veces == 1
              ? http.Response('', 500)
              : http.Response.bytes(_respuesta(const [0.1]), 200);
        }),
      );
      Future<void> pedir() => estudio.grabar('sol', Rival.dora, Pista.trap);
      await expectLater(pedir(), throwsA(isA<http.ClientException>()));
      await pedir();
      await pedir();
      expect(veces, 2);
    });
  });
}

/// Un sonido con un pulso en cada segundo de [donde].
Float32List _pulsos(List<double> donde) {
  final x = Float32List(((donde.last + 0.2) * hzVoz).ceil());
  for (final v in donde) {
    for (var i = 0; i < 1500; i++) {
      x[(v * hzVoz).round() + i] = 0.9 * sin(i * 0.2) * exp(-i / 500);
    }
  }
  return x;
}

void _hayPulso(Float32List x, double segundo) {
  final c = (segundo * hzVoz).round();
  double pico(int a, int b) =>
      x.sublist(a, b).fold(0, (p, v) => max(p, v.abs()));
  expect(pico(c - 200, c + 700), greaterThan(0.5), reason: '$segundo');
  expect(pico(c - 1500, c - 500), lessThan(0.2), reason: '$segundo');
}

/// Lo que contesta api/voz.py.
Uint8List _respuesta(List<double> vocales) {
  final indice = utf8.encode(
    jsonEncode([for (final v in vocales) (v * 1000).round()]),
  );
  final x = _pulsos(vocales);
  final datos = ByteData(4 + indice.length + 2 * x.length)
    ..setUint32(0, indice.length, Endian.little);
  for (var i = 0; i < x.length; i++) {
    datos.setInt16(
      4 + indice.length + 2 * i,
      (x[i] * 32767).round(),
      Endian.little,
    );
  }
  return datos.buffer.asUint8List()..setAll(4, indice);
}
