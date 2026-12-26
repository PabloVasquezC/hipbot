import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/aprende/lecciones.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/cerebro/taller.dart';

void main() {
  final tildar = Cerebro(File('assets/lexico.json').readAsStringSync()).tildar;
  void revisa(Revisar revisar, List<String> textos, bool logrado, [String? m]) {
    final r = revisar(textos, tildar);
    expect(r.logrado, logrado, reason: '$textos: ${r.mensaje}');
    if (m != null) expect(r.mensaje, contains(m));
  }

  test('las lecciones están completas', () {
    expect({for (final l in lecciones) l.id}, hasLength(lecciones.length));
    for (final l in lecciones) {
      expect(l.ejemplos.length, greaterThanOrEqualTo(2), reason: l.id);
      for (final e in l.ejemplos) {
        // Los asteriscos van en pares.
        expect(e.texto.split('*').length.isOdd, isTrue, reason: e.texto);
        expect(e.texto.contains('*') || e.esquema != null, isTrue);
      }
      for (final p in l.preguntas) {
        expect(p.opciones.length, 3);
        expect(p.correcta, inInclusiveRange(0, 2));
      }
    }
  });

  test('los ejemplos sugeridos en cada taller funcionan', () {
    for (final l in lecciones) {
      if (l.taller case final t?) {
        revisa(t.revisar, [for (final c in t.campos) c.ejemplo], true);
        revisa(t.revisar, [for (final _ in t.campos) ' '], false, 'Completa');
      }
    }
  });

  test('lo que afirman las lecciones es cierto', () {
    revisa(revisarRima, ['calle', 'detalle'], true, 'consonante');
    revisa(revisarRima, ['mano', 'canto'], true, 'asonante');
    revisa(revisarRima, ['camino', 'destino'], true, 'consonante');
    revisa(revisarRima, ['camino', 'amigo'], true, 'asonante');
    revisa(revisarRima, ['camino', 'camisa'], false);
    revisa(revisarRima, ['fuego', 'cielo'], true, 'asonante');

    for (final p in ['acuático', 'rápido', 'púrpura', 'sabado', 'plátano']) {
      revisa(revisarAcento, [p], true, 'es esdrújula');
    }
    revisa(revisarAcento, ['cántamelo'], true, 'sobresdrújula');
    expect(
      analizar('plátano').vocalesFinales,
      analizar('sábado').vocalesFinales,
    );

    revisa(
      revisarMultisilabica,
      ['salgo a la calle mojada', 'con esta base cortada'],
      true,
      '6 sílabas',
    );
    revisa(
      revisarMultisilabica,
      ['la rima perfecta', 'la vida secreta'],
      true,
      '6 sílabas',
    );
    revisa(revisarMultisilabica, ['boca cerrada', 'bronca pesada'], true, '5');
    revisa(revisarMultisilabica, ['una canción', 'un camión'], false);
    revisa(revisarMultisilabica, ['boca cerrada', 'puerta abierta'], false);

    revisa(revisarMetrica, ['Traigo una rima que quema'], true, 'mide 8');
    revisa(revisarMetrica, ['Vengo de la capital'], true, 'mide 8');

    revisa(revisarCalambur, ['sincero', 'sin cero'], true);
    revisa(revisarCalambur, ['plátano es', 'plata no es'], true);
    revisa(revisarCalambur, ['escoja', 'es coja'], true);
    revisa(revisarCalambur, ['condados', 'con dados'], true);
    revisa(revisarCalambur, ['el rey no muere', 'el reino muere'], true);
    revisa(revisarCalambur, ['reyes', 'rey es'], true);
    revisa(revisarCalambur, ['casa', 'caza'], false, 'homófonos');
    revisa(revisarCalambur, ['amor', 'Roma'], false);

    revisa(revisarAnagrama, ['amor', 'Roma'], true);
    revisa(revisarAnagrama, ['mira', 'rima'], true);
    revisa(revisarAnagrama, ['Salvador Dalí', 'Avida Dollars'], true);
    revisa(revisarAnagrama, ['ropa', 'proa'], true);
    revisa(revisarAnagrama, ['ropa', 'copa'], false, 'Solo en el segundo: c');
    revisa(revisarAnagrama, ['Roma', 'roma'], false, 'Es lo mismo');
  });
}
