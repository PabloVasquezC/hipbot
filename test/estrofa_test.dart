import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/estrofa.dart';
import 'package:hipbot/cerebro/fonetica.dart';

void main() {
  final cerebro = Cerebro(
    File('assets/lexico.json').readAsStringSync(),
    azar: Random(7),
  );

  test('corta donde rima lo que se dicta de corrido', () {
    const dictado =
        'vengo desde abajo con todo mi trabajo nadie me regala nada '
        'yo gané cada jornada';
    const versos = [
      'vengo desde abajo', 'con todo mi trabajo', 'nadie me regala nada',
      'yo gané cada jornada', //
    ];
    expect(partirVersos(dictado, lineas: 4), versos);
    // Lo que ya viene separado no se toca.
    expect(partirVersos(versos.join('\n')), versos);
    expect(partirVersos('soy el rey de la calle'), hasLength(1));
    // Con tan poco no se inventan cuatro versos.
    expect(partirVersos('soy el rey', lineas: 4), hasLength(1));
    expect(partirVersos(' \n🎤\n'), isEmpty);
  });

  test('une los trozos que dejó una pausa a mitad de verso', () {
    expect(
      partirVersos(
        'traigo rimas\nde fuego\nmi flow viene del cielo\n'
        'no le tengo miedo\na nada en este suelo',
        lineas: 4,
      ).first,
      'traigo rimas de fuego',
    );
  });

  test('copia el esquema de rimas', () {
    expect(esquema(['calle', 'detalle', 'gano', 'mano'], 4), [0, 1, 2, 3]);
    expect(esquema(['noche', 'mar', 'coche', 'cantar'], 4), [0, 1, 2, 3]);
    // Las sueltas toman la rima de su vecina.
    expect(esquema(['contento', 'mochila', 'helado', 'veloz'], 4), [
      1, 1, 3, 3, //
    ]);
    expect(esquema(['calle'], 4), [0, 0, 0, 0]);
  });

  test('devuelve la misma cantidad de líneas, sin repetir', () {
    for (final n in [1, 2, 3, 4, 8]) {
      final lineas = [
        'soy el rey de la calle', 'cuido cada detalle', 'me gusta la noche',
        'me subo a mi coche', 'vengo con mi hermano', 'levanto la mano',
        'traigo una canción', 'desde el corazón', //
      ].take(n).toList();
      final r = cerebro.contestar(lineas);
      expect(r.versos, hasLength(n));
      expect({for (final v in r.versos) v.texto}, hasLength(n));
      expect(r.colores, hasLength(2 * n));
      if (n.isOdd) continue;
      for (var i = 0; i < n; i += 2) {
        expect(
          tipoDeRima(r.versos[i].palabraFinal!, r.versos[i + 1].palabraFinal!),
          isNotNull,
        );
      }
    }
  });

  test('completa el formato y se detiene ante una crisis', () {
    expect(cerebro.contestar(['soy el rey'], const [], 4).versos, hasLength(4));
    final r = cerebro.contestar(['hola', 'me quiero', 'morir'], const [], 4);
    expect(r.crisis, isTrue);
    expect(r.versos, hasLength(1));
  });

  group('lo dictado', () {
    const versos = [
      'soy el rey de la calle', 'vengo a ganarte', 'cuido cada detalle',
      'no podrás alcanzarme', //
    ];

    test('una pausa a mitad de verso no lo corta', () {
      const conAire =
          'soy el rey\nde la calle vengo\na ganarte\n'
          'cuido cada detalle no podrás alcanzarme';
      expect(partirDictado(conAire, 4), versos);
      expect(partirDictado(versos.join(' '), 4), versos);
      expect(partirDictado('', 4), isEmpty);
      // Con pocas palabras igual son cuatro.
      expect(partirDictado('yo vengo a rapear', 4), hasLength(4));
    });

    test('sobre la pista, cada verso es un compás', () {
      final corrido = versos.join(' ');
      final llegadas = [
        for (final (i, v) in versos.indexed)
          for (final (j, _) in v.split(' ').indexed)
            i + 0.2 + 0.8 * (j + 1) / v.split(' ').length,
      ];
      expect(partirATiempo(corrido, llegadas, versos.length), versos);
      // A mitad de la tercera línea ya se conocen las dos primeras.
      final van = llegadas.where((l) => l < 2.5).length;
      expect(
        partirATiempo(
          corrido.split(' ').take(van).join(' '),
          llegadas.take(van).toList(),
          2,
          ahora: 2.5,
        ),
        versos.take(2),
      );
      // Lo que ya se contestó no se vuelve a repartir.
      expect(
        partirATiempo(corrido, const [], 4, fijas: [versos.first]).first,
        versos.first,
      );
    });

    test('en vivo copia el esquema sin conocer el final', () {
      List<int> elegir(List<String> finales) {
        final d = <int>[];
        for (var i = 0; i < 4; i++) {
          final conocidas = finales.take(i + 2).toList();
          d.add(destinoEnVivo(conocidas, d, 4));
        }
        return d;
      }

      expect(elegir(['calle', 'detalle', 'ganarte', 'arte']), [0, 1, 2, 3]);
      expect(elegir(['calle', 'ganarte', 'detalle', 'arte']), [0, 1, 2, 3]);
      expect(elegir(['calle', 'ganarte', 'arte', 'detalle']), [0, 1, 2, 3]);
      // Sin rimas, el bot arma sus propias parejas.
      expect(elegir(['calle', 'flow', 'ritmo', 'pan']), [0, 0, 2, 2]);
    });

    test('en libre cuenta los compases', () {
      final corrido = versos.join(' ');
      expect(contarVersos(corrido, 3.6), 4);
      expect(contarVersos(versos.first, 0.7), 1);
      // Hablar lento no inventa versos.
      expect(contarVersos('soy el rey', 6), 1);
      expect(contarVersos(versos.join('\n'), null), 4);
    });
  });

  test('completa las cuatro líneas aunque nada rime', () {
    const raras = [
      'hoy vi un reloj',
      'dame un sándwich',
      'traje un álbum',
      'soy un zigzag',
    ];
    for (final lineas in [raras, raras.take(1).toList()]) {
      final r = cerebro.contestar(lineas, const [], 4);
      expect(r.versos, hasLength(4));
      expect(r.versos.where((v) => v.rima == null).length, lessThan(2));
    }
    final r = cerebro.contestar(['traje un álbum'], const [], 4);
    expect(r.versos, hasLength(4));
  });
}
