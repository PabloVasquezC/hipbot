/// El puntaje de cada verso: suma por lo que se puede comprobar en el texto y
/// dice por qué dio cada punto.
///
/// La metáfora, la ironía y el doble sentido no suman, porque ninguna regla los
/// reconoce con seguridad.
library;

import 'dart:math';

import 'fonetica.dart';
import 'opuestos.dart';
import 'rimario.dart';

/// Lo que se explica al usuario. Los puntos salen de aquí mismo.
const reglasDelPuntaje = [
  (_asonante, 'Rima asonante: coinciden las vocales'),
  (_consonante, 'Rima consonante: suena todo igual'),
  (
    _porSilaba,
    'Cada sílaba más que rima, desde la tercera, hasta $_topeSilabas puntos',
  ),
  (_esdrujula, 'Esdrújula con esdrújula'),
  (
    _adentro,
    'Cada palabra que rima adentro del verso, hasta $_topeAdentro puntos',
  ),
  (_juego, 'Juego de palabras: suena igual y se corta distinto'),
  (_anagrama, 'Anagrama: las mismas letras en otro orden'),
  (_antitesis, 'Antítesis: dos palabras opuestas'),
  (
    _aliteracion,
    'Aliteración: tres palabras seguidas parten con el mismo sonido',
  ),
  (_anafora, 'Anáfora: empieza igual que el verso anterior'),
];

const _asonante = 2;
const _consonante = 3;
const _porSilaba = 1;
const _topeSilabas = 5;
const _esdrujula = 2;
const _adentro = 1;
const _topeAdentro = 3;
const _juego = 4;
const _anagrama = 3;
const _antitesis = 2;
const _aliteracion = 2;
const _anafora = 1;

/// Una razón por la que el verso ganó puntos.
typedef Merito = ({int puntos, String motivo});

extension ConRecurso on Merito {
  /// El recurso que se usó, o null si es la rima del cierre. Su motivo parte con
  /// el nombre: «Anagrama: …».
  String? get recurso {
    final corte = motivo.indexOf(':');
    return corte < 0 ? null : motivo.substring(0, corte);
  }
}

class Puntaje {
  const Puntaje(this.meritos, [this.nota]);

  final List<Merito> meritos;

  /// Por qué no sumó nada, si no sumó.
  final String? nota;

  int get puntos => meritos.fold(0, (n, m) => n + m.puntos);
}

int sumar(Iterable<Puntaje> puntajes) =>
    puntajes.fold(0, (n, p) => n + p.puntos);

class _Linea {
  _Linea(this.texto, Tildar tildar)
    : ps = [
        for (final p in palabras(texto).map(tildar))
          // Lo que no tiene vocales no se pronuncia.
          if (analizar(p).vocales.isNotEmpty) p,
      ];

  final String texto;
  final List<String> ps;
  late final silabas = silabasDeVerso(ps);

  /// Las palabras con acento propio.
  late final llenas = [
    for (final (i, p) in ps.indexed)
      if (i == ps.length - 1 || !atonas.contains(p)) p,
  ];
}

/// Puntúa cada una de las [lineas] de un turno. [rival] es lo último que dijo el
/// otro: seguirle la rima también vale. Con [alcance] solo riman entre sí los
/// versos que están a esa distancia o menos: en una letra larga no se oye más.
List<Puntaje> puntuar(
  List<String> lineas, {
  int? alcance,
  List<String> rival = const [],
  Tildar tildar = ponerTilde,
}) {
  final mias = [for (final l in lineas) _Linea(l, tildar)];
  final suyas = [for (final l in rival) _Linea(l, tildar)];
  final rimario = buscarRimas([...rival, ...lineas], tildar: tildar);
  return [
    for (final (i, linea) in mias.indexed)
      _puntuar(
        linea,
        anteriores: mias.sublist(0, i),
        otras: [
          for (final (j, otra) in mias.indexed)
            if (j != i && (j - i).abs() <= (alcance ?? mias.length)) otra,
          ...suyas,
        ],
        juego: rimario.tramos[rival.length + i].any((t) => t.juego)
            ? rimario.juegos
            : const [],
      ),
  ];
}

Puntaje _puntuar(
  _Linea linea, {
  required List<_Linea> anteriores,
  required List<_Linea> otras,
  required List<Pareja> juego,
}) {
  if (linea.ps.isEmpty) return const Puntaje([]);
  final frase = linea.ps.join(' ');
  if (anteriores.any((l) => l.ps.join(' ') == frase)) {
    return const Puntaje([], 'Repite un verso anterior.');
  }
  final previa = anteriores.lastOrNull;
  final meritos = [
    ..._final(linea, otras),
    ..._internas(linea),
    ?_calambur(linea, juego),
    ?_deLetras(linea, previa),
    ?_opuestas(linea, previa),
    ?_mismoSonido(linea),
    ?_mismoComienzo(linea, previa),
  ];
  if (meritos.isNotEmpty) return Puntaje(meritos);
  final repite = otras.any((o) => o.ps.lastOrNull == linea.ps.last);
  return Puntaje(
    const [],
    repite
        ? 'Cierra con una palabra repetida, y eso no es rimar.'
        : otras.isEmpty
        ? 'Abre la batalla: todavía no hay con qué rimar.'
        : 'Queda suelto: no rima con ningún otro verso.',
  );
}

/// Los puntos de la rima del cierre, con la línea que más dé.
List<Merito> _final(_Linea linea, List<_Linea> otras) {
  var mejor = <Merito>[];
  var record = 0;
  for (final otra in otras) {
    if (otra.ps.isEmpty) continue;
    final a = linea.ps.last, b = otra.ps.last;
    if (a == b) continue;
    final tipo = tipoDeRima(a, b);
    if (tipo == null) continue;
    final silabas = _silabasQueRiman(linea, otra);
    final meritos = <Merito>[
      switch (tipo) {
        TipoRima.consonante => (
          puntos: _consonante,
          motivo: 'Rima consonante con «$b»',
        ),
        TipoRima.asonante => (
          puntos: _asonante,
          motivo: 'Rima asonante con «$b»',
        ),
      },
      if (silabas > 2)
        (
          puntos: min(_topeSilabas, (silabas - 2) * _porSilaba),
          motivo: 'Multisilábica: coinciden $silabas sílabas seguidas',
        ),
      if ([a, b].every(
        (p) => analizar(p).acentuacion.index >= Acentuacion.esdrujula.index,
      ))
        (puntos: _esdrujula, motivo: 'Esdrújula con esdrújula'),
    ];
    final total = meritos.fold(0, (n, m) => n + m.puntos);
    if (total > record) (mejor, record) = (meritos, total);
  }
  return mejor;
}

/// Las sílabas seguidas con la misma vocal, desde el final y hasta la primera
/// palabra que las dos líneas repiten.
int _silabasQueRiman(_Linea a, _Linea b) {
  final x = a.silabas, y = b.silabas;
  var n = 0;
  while (n < x.length && n < y.length) {
    final s = x[x.length - 1 - n], t = y[y.length - 1 - n];
    if (s.vocal != t.vocal || s.palabra == t.palabra) break;
    n++;
  }
  return n;
}

/// Palabras del mismo verso con rima consonante: «la letra completa y concreta».
Iterable<Merito> _internas(_Linea linea) sync* {
  final familias = <String, Set<String>>{};
  for (final p in linea.llenas) {
    final clave = analizar(p).consonante;
    // Con una sola vocal, como en «está» y «va», calza cualquier frase.
    if (clave.length > 1) familias.putIfAbsent(clave, () => {}).add(p);
  }
  var quedan = _topeAdentro;
  for (final f in familias.values) {
    final puntos = min(quedan, (f.length - 1) * _adentro);
    if (puntos < 1) continue;
    quedan -= puntos;
    yield (puntos: puntos, motivo: 'Riman adentro del verso: ${_citar(f)}');
  }
}

Merito? _calambur(_Linea linea, List<Pareja> juegos) {
  for (final j in juegos) {
    if (linea.texto.contains(j.una) || linea.texto.contains(j.otra)) {
      return (
        puntos: _juego,
        motivo: 'Juego de palabras: ${_citar([j.una, j.otra])}',
      );
    }
  }
  return null;
}

/// Un par de palabras, una de esta línea y otra de esta misma o de la anterior,
/// que cumple [vale].
(String, String)? _par(
  _Linea linea,
  _Linea? previa,
  bool Function(String a, String b) vale,
) {
  for (final (i, b) in linea.llenas.indexed) {
    for (final a in [...?previa?.llenas, ...linea.llenas.take(i)]) {
      if (vale(a, b)) return (a, b);
    }
  }
  return null;
}

Merito? _deLetras(_Linea linea, _Linea? previa) {
  String letras(String p) => (sinTildes(p).split('')..sort()).join();
  final par = _par(
    linea,
    previa,
    (a, b) =>
        a.length > 3 && sinTildes(a) != sinTildes(b) && letras(a) == letras(b),
  );
  if (par == null) return null;
  return (puntos: _anagrama, motivo: 'Anagrama: ${_citar([par.$1, par.$2])}');
}

Merito? _opuestas(_Linea linea, _Linea? previa) {
  final par = _par(linea, previa, sonOpuestas);
  if (par == null) return null;
  return (puntos: _antitesis, motivo: 'Antítesis: ${_citar([par.$1, par.$2])}');
}

/// Tres palabras distintas y seguidas que parten con la misma consonante.
Merito? _mismoSonido(_Linea linea) {
  var racha = <String>{};
  String? sonido;
  for (final p in linea.llenas) {
    final f = analizar(p).silabas.first.first;
    final suyo = f.vocal ? null : f.sonido;
    if (suyo == null || suyo != sonido) {
      if (racha.length > 2) break;
      racha = {};
    }
    sonido = suyo;
    if (suyo != null) racha.add(p);
  }
  if (racha.length < 3) return null;
  return (puntos: _aliteracion, motivo: 'Aliteración: ${_citar(racha)}');
}

Merito? _mismoComienzo(_Linea linea, _Linea? previa) {
  if (previa == null) return null;
  final iguales = <String>[];
  for (var i = 0; i < min(linea.ps.length, previa.ps.length); i++) {
    if (linea.ps[i] != previa.ps[i]) break;
    iguales.add(linea.ps[i]);
  }
  // Dos versos que parten con «en la» no lo hacen por gusto.
  if (iguales.every(atonas.contains)) return null;
  return (
    puntos: _anafora,
    motivo: 'Anáfora: repite el comienzo «${iguales.join(' ')}»',
  );
}

String _citar(Iterable<String> ps) {
  final citas = [for (final p in ps) '«$p»'];
  return '${citas.take(citas.length - 1).join(', ')} y ${citas.last}';
}
