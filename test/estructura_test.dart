import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/aprende/lecciones.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/estrofa.dart';
import 'package:hipbot/cerebro/estructura.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/cerebro/taller.dart';

void main() {
  final tildar = Cerebro(File('assets/lexico.json').readAsStringSync()).tildar;
  Leccion leccion(String id) => lecciones.firstWhere((l) => l.id == id);

  test('los ejemplos riman y miden lo que dice su lección', () {
    const formas = {
      'decima': Forma.decima,
      'pareado': Forma.pareado,
      'redondilla': Forma.cuarteta,
      'quintilla': Forma.quintilla,
      'sextilla': Forma.sextilla,
      'copla': Forma.copla,
      'seguidilla': Forma.seguidilla,
      'romance': Forma.romance,
      'haiku': Forma.haiku,
    };
    formas.forEach((id, forma) {
      for (final e in leccion(id).ejemplos) {
        final (esquema, problemas) = forma.revisar(lineasDe(e.texto), tildar);
        expect(esquema, e.esquema, reason: e.texto);
        // «Estraordinaria» se canta con una sílaba menos.
        problemas.removeWhere((p) => e.texto.contains('estraordinaria'));
        expect(problemas, isEmpty, reason: e.texto);
      }
    });
  });

  test('el esquema de cada estrofa tiene una letra por verso', () {
    for (final l in lecciones) {
      for (final e in l.ejemplos) {
        if (e.esquema case final esquema?) {
          final versos = lineasDe(e.texto);
          expect(esquema.length, versos.length, reason: e.texto);
          if (!esquema.contains('-')) {
            expect(detectarEsquema(versos, tildar), esquema);
          }
        }
      }
    }
    for (final e in leccion('soneto').ejemplos) {
      for (final v in lineasDe(e.texto)) {
        final (minimo, maximo) = rangoMetrico(v);
        expect(11, inInclusiveRange(minimo, maximo), reason: v);
      }
    }
  });

  test('explica qué falla', () {
    final buena = leccion('decima').taller!.campos.first.ejemplo;
    String revisar(String t) => revisarDecima([t], tildar).mensaje;
    expect(revisar(buena), contains('Es una décima'));
    expect(
      revisar(buena.replaceFirst('amenaza', 'persigue')),
      contains('El verso 5 («persigue») debería rimar con el 1 («plaza»)'),
    );
    expect(
      revisar(buena.replaceFirst('la décima es', 'la décima siempre es')),
      contains('El verso 9 mide 10 y debería medir 8'),
    );
    expect(
      revisar(buena.replaceFirst('se abraza', 'da plaza')),
      contains('terminan en la misma palabra, «plaza»'),
    );
    expect(revisar('uno\ndos'), contains('lleva 10 versos y escribiste 2'));
    expect(revisarDecima(['$buena\nsobra'], tildar).estrofa, hasLength(11));
    expect(revisar(' \n '), contains('Completa'));
  });

  test('acepta que se separen las vocales para calzar la medida', () {
    expect(rangoMetrico('cuando hace la calor'), (7, 8));
    final romance = leccion('romance').ejemplos.first.texto;
    expect(
      revisarRomance([romance], tildar).estrofa.map((v) => v.silabas),
      everyElement(8),
    );
  });

  test('un verso que no rima queda sin pintar', () {
    final r = revisarCuarteta(['tengo\nviejo\nespejo\nplaza'], tildar);
    expect(r.estrofa.map((v) => v.tramos.length), [0, 1, 1, 0]);
  });

  test('los palíndromos se leen igual al revés', () {
    for (final p in ['Reconocer', 'Anita lava la tina', 'radar', 'oso']) {
      expect(revisarPalindromo([p], tildar).logrado, isTrue, reason: p);
    }
    expect(revisarPalindromo(['amor'], tildar).mensaje, contains('«roma»'));
  });
}
