/// Revisa lo que el usuario practica en las lecciones, con las mismas reglas
/// que usa el bot para rimar.
library;

import 'fonetica.dart';
import 'pares.dart';

class Revision {
  const Revision(this.logrado, this.mensaje, {this.lineas = const []});

  final bool logrado;
  final String mensaje;

  /// Lo que escribió el usuario, con las sílabas que riman.
  final List<(String, List<Tramo>)> lineas;
}

/// Repone la tilde de una palabra escrita sin ella.
typedef Tildar = String Function(String palabra);
typedef Revisar = Revision Function(List<String> textos, Tildar tildar);

const _falta = Revision(false, 'Completa el texto para revisarlo.');

bool _mismaLista(List<String> a, List<String> b) => a.join(' ') == b.join(' ');

String _cuantas(int n) => n == 1 ? '1 sílaba' : '$n sílabas';

List<(String, List<Tramo>)> _pintar(List<String> textos, Tildar tildar) {
  final a = textos[0].trim(), b = textos[1].trim();
  final (tramosA, tramosB) = parear(a, b, tildar: tildar);
  return [(a, tramosA), (b, tramosB)];
}

Revision revisarRima(List<String> textos, Tildar tildar) {
  final finales = [for (final t in textos) palabras(t).map(tildar).lastOrNull];
  final a = finales[0], b = finales[1];
  if (a == null || b == null) return _falta;
  if (a == b) {
    return const Revision(false, 'Es la misma palabra. Busca otra que rime.');
  }
  return switch (tipoDeRima(a, b)) {
    TipoRima.consonante => Revision(
      true,
      '«$a» y «$b» tienen rima consonante: suenan igual desde la vocal '
      'acentuada, «${a.substring(inicioDeRima(a))}».',
      lineas: _pintar(textos, tildar),
    ),
    TipoRima.asonante => Revision(
      true,
      '«$a» y «$b» tienen rima asonante: coinciden las vocales, pero no las '
      'consonantes.',
      lineas: _pintar(textos, tildar),
    ),
    null => Revision(
      false,
      '«$a» y «$b» no riman. Fíjate en las vocales desde el golpe de voz.',
    ),
  };
}

Revision revisarAcento(List<String> textos, Tildar tildar) {
  final palabra = palabras(textos[0]).map(tildar).lastOrNull;
  if (palabra == null) return _falta;
  final sonido = analizar(palabra);
  if (sonido.vocales.isEmpty) {
    return const Revision(false, 'Eso no tiene vocales. Prueba otra palabra.');
  }
  if (sonido.silabas.length == 1) {
    return Revision(
      true,
      '«$palabra» tiene una sola sílaba, así que rima como una aguda.',
    );
  }
  final lugar = switch (sonido.acentuacion) {
    Acentuacion.aguda => 'en la última sílaba',
    Acentuacion.llana => 'en la penúltima sílaba',
    Acentuacion.esdrujula => 'en la antepenúltima sílaba',
    Acentuacion.sobresdrujula => 'antes de la antepenúltima sílaba',
  };
  return Revision(
    true,
    '«$palabra» es ${sonido.acentuacion.nombre}: el golpe de voz va $lugar. '
    'Para rimarla, cuida todo desde «${palabra.substring(inicioDeRima(palabra))}».',
  );
}

Revision revisarMultisilabica(List<String> textos, Tildar tildar) {
  final a = palabras(textos[0]).map(tildar).toList();
  final b = palabras(textos[1]).map(tildar).toList();
  if (a.isEmpty || b.isEmpty) return _falta;
  if (a.last == b.last) {
    return const Revision(
      false,
      'Las dos líneas terminan en la misma palabra. Cambia una.',
    );
  }
  if (tipoDeRima(a.last, b.last) == null) {
    return Revision(
      false,
      '«${a.last}» y «${b.last}» no riman. Empieza por el final y avanza '
      'hacia atrás.',
    );
  }
  final n = vocalesEnComun(a.join(' '), b.join(' '));
  if (n >= 3) {
    return Revision(
      true,
      'Es multisilábica: coinciden las vocales de las últimas ${_cuantas(n)}.',
      lineas: _pintar(textos, tildar),
    );
  }
  return Revision(
    false,
    'Riman, pero solo ${n == 1 ? 'coincide' : 'coinciden'} ${_cuantas(n)} '
    'al final. Con 3 ya es multisilábica.',
    lineas: _pintar(textos, tildar),
  );
}

Revision revisarMetrica(List<String> textos, Tildar tildar) {
  final ps = palabras(textos[0]).map(tildar).toList();
  if (ps.isEmpty) return _falta;
  final total = metrica(ps.join(' '));
  final ajuste = switch (analizar(ps.last).acentuacion) {
    Acentuacion.aguda => 'Se sumó 1 porque termina en aguda.',
    Acentuacion.llana => 'Termina en llana, así que no se suma ni se resta.',
    Acentuacion.esdrujula => 'Se restó 1 porque termina en esdrújula.',
    Acentuacion.sobresdrujula => 'Se restó 2 porque termina en sobresdrújula.',
  };
  return Revision(
    true,
    'Tu línea mide ${_cuantas(total)}'
    '${total == 8 ? ', un octosílabo' : ''}. $ajuste',
  );
}

/// Las letras de un texto en orden alfabético. La ñ cuenta como otra letra.
List<String> _letras(String texto) =>
    palabras(texto)
        .join()
        .split('')
        .map((l) => l == 'ñ' ? l : sinMarcas(l))
        .toList()
      ..sort();

Revision revisarAnagrama(List<String> textos, Tildar _) {
  final a = _letras(textos[0]), b = _letras(textos[1]);
  if (a.isEmpty || b.isEmpty) return _falta;
  if (_mismaLista(
    palabras(textos[0]).map(sinMarcas).toList(),
    palabras(textos[1]).map(sinMarcas).toList(),
  )) {
    return const Revision(false, 'Es lo mismo. Cambia el orden de las letras.');
  }
  final sobranA = [...a], sobranB = <String>[];
  for (final l in b) {
    if (!sobranA.remove(l)) sobranB.add(l);
  }
  if (sobranA.isEmpty && sobranB.isEmpty) {
    return const Revision(
      true,
      'Es un anagrama: usaste las mismas letras en otro orden.',
    );
  }
  return Revision(
    false,
    [
      'Todavía no.',
      if (sobranA.isNotEmpty) 'Solo en el primero: ${sobranA.join(', ')}.',
      if (sobranB.isNotEmpty) 'Solo en el segundo: ${sobranB.join(', ')}.',
    ].join(' '),
  );
}

/// Los sonidos de una frase dicha de corrido y dónde empieza cada palabra.
(String, List<int>) _deCorrido(List<String> ps) {
  final sonidos = <String>[], cortes = <int>[];
  for (final p in ps) {
    final suyos = analizar(p).silabas.expand((s) => s).toList();
    if (suyos.isEmpty) continue;
    // «Rey es» suena «reyes»: la y final se apoya en la vocal que sigue.
    if (cortes.isNotEmpty &&
        suyos.first.vocal &&
        ps[cortes.length - 1].length > 1 &&
        ps[cortes.length - 1].endsWith('y')) {
      sonidos.last = 'y';
    }
    cortes.add(sonidos.length);
    sonidos.addAll(suyos.map((f) => f.sonido));
  }
  // «Con padre» suena «compadre».
  for (var i = 0; i + 1 < sonidos.length; i++) {
    if (sonidos[i] == 'n' && 'pb'.contains(sonidos[i + 1])) sonidos[i] = 'm';
  }
  return (sonidos.join(' '), cortes);
}

Revision revisarCalambur(List<String> textos, Tildar _) {
  final a = palabras(textos[0]), b = palabras(textos[1]);
  if (a.isEmpty || b.isEmpty) return _falta;
  if (_mismaLista(a.map(sinMarcas).toList(), b.map(sinMarcas).toList())) {
    return const Revision(
      false,
      'Es lo mismo. Corta las palabras en otro lugar.',
    );
  }
  final (sonidosA, cortesA) = _deCorrido(a);
  final (sonidosB, cortesB) = _deCorrido(b);
  if (sonidosA != sonidosB) {
    return const Revision(
      false,
      'No suenan igual todavía. Dilas de corrido y en voz alta para oír dónde '
      'cambian.',
    );
  }
  if (cortesA.join(' ') == cortesB.join(' ')) {
    return const Revision(
      false,
      'Suenan igual, pero las cortaste en el mismo lugar. Eso son homófonos; '
      'para el calambur, mueve el corte.',
    );
  }
  return const Revision(
    true,
    'Es un calambur: suena igual y dice otra cosa al cortarlo distinto.',
  );
}
