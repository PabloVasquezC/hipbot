import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/compases.dart';
import 'package:hipbot/cerebro/fonetica.dart';

void main() {
  const letra = [
    'Pero yo no pierdo mis principios para llegar al fin',
    'Así es como lo digo esto para mí es un vicio',
    'Y es tan fino es un ejercicio',
    'Es un camino propicio',
    'Para el que quiere llegar a su oficio',
    'Oficialmente mi mente es un desquicio',
    'Y voy paso a paso por mi piso',
    'Yo sé por dónde piso por donde paso',
  ];

  /// Cuándo se oye cada palabra de [versos] si entra en el compás [entra], con
  /// la voz atrasada en [atraso]. El micrófono entrega de a [lote] compases.
  List<double> oir(
    List<String> versos, {
    int entra = 0,
    double atraso = 0.2,
    double lote = 0,
  }) {
    final salida = <double>[];
    for (final (k, v) in versos.indexed) {
      final ps = v.split(' ');
      final silabas = [
        for (final p in ps) analizar(palabras(p).single).silabas.length,
      ];
      final total = silabas.reduce((a, b) => a + b);
      var van = 0;
      for (final s in silabas) {
        van += s;
        final t = entra + k + 0.9 * van / total + atraso;
        salida.add(lote == 0 ? t : (t / lote).ceil() * lote);
      }
    }
    return salida;
  }

  String corrido(List<String> versos) => versos.join(' ').toLowerCase();

  test('cada verso cierra con su compás, sin frases colgando', () {
    for (final atraso in [0.1, 0.25, 0.4]) {
      for (final lote in [0.0, 0.15]) {
        expect(
          ordenarPorCompases(
            corrido(letra),
            oir(letra, atraso: atraso, lote: lote),
          ).versos,
          letra,
          reason: 'atraso $atraso, lotes de $lote',
        );
      }
    }
  });

  test('las estrofas siguen las vueltas de cuatro compases', () {
    final texto = corrido(letra);
    expect(ordenarPorCompases(texto, oir(letra)).pausas, {4});
    // Aunque empiece a rapear más adelante.
    expect(ordenarPorCompases(texto, oir(letra, entra: 4)).pausas, {4});
  });

  test('un silencio largo cierra el verso y la estrofa', () {
    const versos = [
      'Soy el rey de toda la calle',
      'Cuido siempre cada detalle',
    ];
    final llegadas = oir(versos);
    final l = ordenarPorCompases(corrido(versos), [
      for (final (i, t) in llegadas.indexed) i < 7 ? t : t + 4,
    ]);
    expect(l.versos, versos);
  });

  test('no pierde palabras, lleguen como lleguen', () {
    final azar = Random(3);
    final texto = corrido(letra);
    for (var vuelta = 0; vuelta < 20; vuelta++) {
      var t = 0.0;
      final llegadas = [
        for (final _ in texto.split(' ')) t += azar.nextDouble() * 0.4,
      ];
      final l = ordenarPorCompases(texto, llegadas);
      expect(corrido(l.versos), texto);
      expect(l.pausas.every((p) => p > 0 && p < l.versos.length), isTrue);
    }
    // Todo de una vez, o con menos tiempos que palabras.
    for (final llegadas in [
      List.filled(texto.split(' ').length, 0.1),
      [0.5, 1.0],
    ]) {
      expect(corrido(ordenarPorCompases(texto, llegadas).versos), texto);
    }
    expect(ordenarPorCompases(' ', const [1]).versos, isEmpty);
  });

  test('quita las mayúsculas que el micrófono puso en medio', () {
    final l = ordenarPorCompases('así lo digo Esto es para Chile', [
      for (var i = 0; i < 7; i++) 0.3 + i * 0.13,
    ]);
    expect(l.versos, ['Así lo digo esto es para Chile']);
  });

  group('escrita', () {
    test('un renglón en blanco separa estrofas', () {
      const texto = 'soy el rey\nde la calle\n\ncuido\ncada detalle';
      final l = leerLetra(texto);
      expect(l.pausas, {2});
      expect(escribirLetra(l.versos, l.pausas), texto);
    });

    test('sin renglones en blanco se agrupa de a cuatro', () {
      expect(leerLetra(letra.join('\n')).pausas, {4});
      expect(pausasDeEstrofa(letra.take(4).toList()), isEmpty);
    });

    test('no separa dos versos que riman', () {
      const versos = [
        'llega la noche', 'soy el rey de la calle', 'cuido cada detalle',
        'traigo una canción', 'desde el corazón', 'vengo con mi hermano',
        'levanto la mano', //
      ];
      expect(pausasDeEstrofa(versos).intersection({2, 4, 6}), isEmpty);
    });
  });
}
