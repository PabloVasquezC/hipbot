/// Escribe un verso en el alfabeto que lee la voz.
library;

import 'flujo.dart';

const _simples = {
  'rr': 'r', 'r': 'ɾ', 'y': 'ʝ', 'ch': 'ʧ', 'ñ': 'ɲ', 'j': 'x', //
};
const _diptongos = {'ai': 'I', 'au': 'W', 'ei': 'A', 'ou': 'O', 'oi': 'Y'};

/// Los sonidos de cada sílaba como los espera la voz.
List<String> fonetico(List<SilabaCantada> silabas) {
  final todos = [
    for (final (i, s) in silabas.indexed)
      for (final f in s.sonidos) (i, f),
  ];
  final salida = [for (final _ in silabas) StringBuffer()];
  final golpe = [for (final s in silabas) s.acento];
  for (var k = 0; k < todos.length; k++) {
    final (i, f) = todos[k];
    final previo = k > 0 ? todos[k - 1].$2 : null;
    final sigue = k + 1 < todos.length ? todos[k + 1] : null;
    final s = f.sonido;
    if (f.vocal) {
      final junta = sigue != null && sigue.$1 == i && sigue.$2.vocal;
      if (junta && 'iu'.contains(s) && !f.tilde) {
        salida[i].write(s == 'i' ? 'j' : 'w');
        continue;
      }
      if (golpe[i]) {
        salida[i].write('ˈ');
        golpe[i] = false;
      }
      final par = junta && !sigue.$2.tilde
          ? _diptongos[s + sigue.$2.sonido]
          : null;
      if (par != null) k++;
      salida[i].write(par ?? s);
      continue;
    }
    final trasNasal =
        previo == null || const {'n', 'm', 'ñ'}.contains(previo.sonido);
    salida[i].write(switch (s) {
      'b' => trasNasal ? 'b' : 'β',
      'd' => trasNasal || previo.sonido == 'l' ? 'd' : 'ð',
      'g' => trasNasal ? 'ɡ' : 'ɣ',
      'n' when const {'k', 'g', 'j'}.contains(sigue?.$2.sonido) => 'ŋ',
      'n' when const {'b', 'p', 'm'}.contains(sigue?.$2.sonido) => 'm',
      _ => _simples[s] ?? s,
    });
  }
  return [for (final b in salida) '$b'];
}
