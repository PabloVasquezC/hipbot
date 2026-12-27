import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/cerebro/temas.dart';
import 'package:hipbot/widgets/consigna.dart';

void main() {
  final cerebro = Cerebro(
    File('assets/lexico.json').readAsStringSync(),
    azar: Random(7),
  );
  const turno = [
    'yo vengo de abajo', 'me mato en el trabajo', //
    'traigo una canción', 'rimo muy rapido',
  ];

  void respeta(String verso) => expect(
    turno.any(
      (l) =>
          Cierre.de(l, tildar: cerebro.tildar).respetadoPor(Cierre.de(verso)),
    ),
    isTrue,
    reason: verso,
  );

  test('con un concepto todas las líneas hablan de él y riman', () {
    for (final m in conceptos) {
      final r = cerebro.contestar(turno, [], 4, Consigna(Modo.concepto, [m]));
      expect(r.versos, hasLength(4));
      for (final v in r.versos) {
        expect(v.motivo, m, reason: v.texto);
        expect(metrica(v.texto), lessThanOrEqualTo(14), reason: v.texto);
        respeta(v.texto);
      }
      final aperturas = [for (final v in r.versos) ?v.apertura];
      expect(aperturas.toSet(), hasLength(aperturas.length));
    }
  });

  test('el bot mete todos los objetos sin perder la rima', () {
    for (var i = 0; i < objetos.length; i += 2) {
      final dos = objetos.sublist(i, i + 2);
      final r = cerebro.contestar(turno, [], 4, Consigna(Modo.objetos, dos));
      expect(r.versos, hasLength(4));
      for (final o in dos) {
        expect(r.versos.any((v) => nombra(v.texto, o)), isTrue);
      }
      for (final v in r.versos) {
        respeta(v.texto);
      }
    }
  });

  test('una crisis se atiende también con tema', () {
    final r = cerebro.contestar(
      ['me quiero morir'],
      [],
      null,
      Consigna(Modo.concepto, [conceptos.first]),
    );
    expect(r.crisis, isTrue);
  });

  test('sortea según el formato y no repite lo anterior', () {
    final azar = Random(1);
    for (final (lineas, cuantos) in [(null, 1), (4, 2), (8, 4)]) {
      final a = Consigna.al(azar, Modo.objetos, lineas: lineas);
      final b = Consigna.al(azar, Modo.objetos, lineas: lineas, anterior: a);
      expect(a.motivos, hasLength(cuantos));
      expect(a.motivos.toSet().intersection(b.motivos.toSet()), isEmpty);
    }
    expect(Consigna.al(azar, Modo.concepto).motivos, hasLength(1));
  });

  test('reconoce el objeto en plural y sin tilde', () {
    Motivo objeto(String n) => objetos.firstWhere((o) => o.nombre == n);
    expect(nombra('saco dos lapices', objeto('lápiz')), isTrue);
    expect(nombra('miro los relojes', objeto('reloj')), isTrue);
    expect(nombra('abro mi paraguas', objeto('paraguas')), isTrue);
    expect(nombra('pego un pelotazo', objeto('pelota')), isFalse);
  });

  test('el repertorio cabe en el compás y cada objeto tiene dibujo', () {
    for (final m in [...conceptos, ...objetos]) {
      for (final v in m.remates) {
        expect(metrica(v), inInclusiveRange(7, 14), reason: v);
      }
    }
    expect({for (final o in objetos) o.nombre}, iconosDeObjetos.keys.toSet());
  });
}
