import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/mente.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Contesta lo que se le deje preparado, en orden.
class MenteFalsa implements Mente {
  MenteFalsa(this.ideas);

  final List<Idea?> ideas;
  final pedidos = <Pedido>[];

  @override
  Future<Idea?> pensar(Pedido pedido, Duration espera) async {
    pedidos.add(pedido);
    return ideas.removeAt(0);
  }
}

Idea idea(List<String> versos) => (versos: versos, crisis: false);

void main() {
  final cerebro = Cerebro(
    File('assets/lexico.json').readAsStringSync(),
    azar: Random(7),
  );
  const lineas = ['Soy el rey de la calle', 'Cuido cada detalle'];

  List<String> textos(Contestacion c) => [for (final v in c.versos) v.texto];

  test('usa los versos del modelo si pasan la revisión', () async {
    final mente = MenteFalsa([
      idea(['Rey sin corona, que alguien te ampare en el valle', 'cállate']),
      idea([
        'Un rey de verdad no grita en el valle',
        'Reinas y no hay quien se calle',
      ]),
    ]);
    final r = await pensarRespuesta(cerebro, mente, lineas);
    expect(mente.pedidos.first.rimas, ['calle', 'detalle']);
    // El primer intento no rimaba completo, así que se corrige una vez.
    expect(mente.pedidos, hasLength(2));
    expect(mente.pedidos.last.rechazados.last.motivo, contains('acento'));
    expect(textos(r), [
      'Un rey de verdad no grita en el valle',
      'Reinas y no hay quien se calle',
    ]);
    expect(r.colores, hasLength(4));
    expect(r.colores.every((c) => c.isNotEmpty), isTrue);
  });

  test('cambia solo el verso que sigue sin rimar', () async {
    final a = idea(['Un rey de verdad no grita en el valle', 'Eres un perro']);
    final r = await pensarRespuesta(cerebro, MenteFalsa([a, a]), lineas);
    expect(r.versos.first.texto, a.versos.first);
    expect(r.versos.last.texto, isNot(a.versos.last));
    expect(r.versos.last.rima, isNotNull);
  });

  test('rechaza lo repetido, lo largo y la misma palabra', () {
    String? motivo(String verso, [List<Respuesta> dicho = const []]) => cerebro
        .revisar(['Soy el rey de la calle'], [verso], dicho)
        .rechazos
        .firstOrNull
        ?.motivo;
    const bueno = 'Un rey de verdad no grita en el valle';
    expect(motivo(bueno), isNull);
    expect(motivo(bueno, [const Respuesta(texto: bueno)]), contains('dicho'));
    expect(motivo('Yo mando en la calle'), contains('misma palabra'));
    expect(motivo('Yo mando en la esquina'), contains('no rima'));
    expect(motivo(''), contains('falta'));
    expect(
      motivo(
        'Tú vienes diciendo que mandas aquí y nadie te encuentra en el valle',
      ),
      contains('largo'),
    );
  });

  test('sin modelo contestan las reglas', () async {
    for (final mente in [
      null,
      MenteFalsa([null]),
      MenteFalsa([idea([]), null]),
    ]) {
      final r = await pensarRespuesta(cerebro, mente, lineas);
      expect(r.versos, hasLength(2));
      expect(r.versos.every((v) => v.rima != null), isTrue);
    }
  });

  test(
    'una crisis no se consulta, y si el modelo la nota se detiene',
    () async {
      final mente = MenteFalsa([(versos: <String>[], crisis: true)]);
      final propia = await pensarRespuesta(cerebro, mente, ['me quiero morir']);
      expect(propia.crisis, isTrue);
      expect(mente.pedidos, isEmpty);
      expect((await pensarRespuesta(cerebro, mente, lineas)).crisis, isTrue);
    },
  );

  group('servicio', () {
    const pedido = Pedido(lineas: lineas, rimas: ['calle', 'detalle']);
    const espera = Duration(seconds: 1);
    MenteRemota remota(Future<http.Response> Function(http.Request) atender) =>
        MenteRemota(
          cliente: MockClient(atender),
          direccion: Uri.parse('https://x/api/versos'),
        );

    test('entiende la respuesta con tildes', () async {
      final mente = remota((s) async {
        expect((jsonDecode(s.body) as Map)['lineas'], lineas);
        return http.Response.bytes(
          utf8.encode('{"crisis":false,"versos":["canción"]}'),
          200,
        );
      });
      expect((await mente.pensar(pedido, espera))!.versos, ['canción']);
    });

    test('apagado, no insiste en cada turno', () async {
      var veces = 0;
      final mente = remota((_) async {
        veces++;
        return http.Response('{}', 503);
      });
      expect(await mente.pensar(pedido, espera), isNull);
      expect(await mente.pensar(pedido, espera), isNull);
      expect(veces, 1);
    });

    test('ni una página rara ni la falta de red lo rompen', () async {
      final rara = remota((_) async => http.Response('<html>', 200));
      expect(await rara.pensar(pedido, espera), isNull);
      final sinRed = remota((_) async => throw http.ClientException('sin red'));
      expect(await sinRed.pensar(pedido, espera), isNull);
    });
  });
}
