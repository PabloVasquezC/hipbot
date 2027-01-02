/// El puntaje de cada verso: suma por lo que se puede comprobar en el texto y
/// dice por qué dio cada punto.
///
/// La metáfora y la ironía no suman, porque ninguna regla las reconoce con
/// seguridad. El doble sentido, solo con las palabras de trucos.dart.
library;

import 'dart:math';

import 'fonetica.dart';
import 'opuestos.dart';
import 'rimario.dart';
import 'trucos.dart';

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
  (
    _sentido,
    'Doble sentido: una palabra repetida con otro significado. Solo reconozco '
        'algunas',
  ),
  (_retruecano, 'Retruécano: las mismas palabras en el orden contrario'),
  (
    _parecidas,
    'Paronomasia: palabras casi iguales. Cada una más suma 1, hasta '
        '$_topeParecidas puntos',
  ),
  (_anagrama, 'Anagrama: las mismas letras en otro orden'),
  (_antitesis, 'Antítesis: dos palabras opuestas'),
  (
    _aliteracion,
    'Aliteración: tres palabras seguidas parten con el mismo sonido',
  ),
  (_comparacion, 'Comparación: con «como un» o «igual que»'),
  (_derivacion, 'Derivación: dos palabras de la misma raíz'),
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
const _sentido = 4;
const _retruecano = 4;
const _parecidas = 3;
const _topeParecidas = 6;
const _comparacion = 2;
const _derivacion = 1;

/// Una razón por la que el verso ganó puntos.
class Merito {
  const Merito(this.puntos, this.motivo, [this.donde = const []]);

  final int puntos;
  final String motivo;

  /// Las palabras que arman el recurso, para señalarlas en la letra.
  final List<Lugar> donde;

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

/// Lo que hay que señalar en el verso [linea]: las palabras de sus recursos, que
/// pueden completarse en otro verso.
List<Lugar> marcasDe(List<Puntaje> puntajes, int linea) => [
  for (final p in puntajes)
    for (final m in p.meritos)
      for (final l in m.donde)
        if (l.linea == linea) l,
];

int sumar(Iterable<Puntaje> puntajes) =>
    puntajes.fold(0, (n, p) => n + p.puntos);

class _Linea {
  _Linea(this.texto, this.lugar, Tildar tildar)
    : dichas = dichasDe(texto, lugar, tildar);

  final String texto;

  /// Qué verso del turno es. Los del rival van con -1.
  final int lugar;
  final List<Dicha> dichas;
  late final ps = [for (final d in dichas) d.texto];
  late final silabas = silabasDeVerso(ps);

  /// Las palabras con acento propio.
  late final llenas = [
    for (final (i, d) in dichas.indexed)
      if (i == dichas.length - 1 || !atonas.contains(d.texto)) d,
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
  final mias = [for (final (i, l) in lineas.indexed) _Linea(l, i, tildar)];
  final suyas = [for (final l in rival) _Linea(l, -1, tildar)];
  final rimario = buscarRimas([...rival, ...lineas], tildar: tildar);
  // Un verso repetido no suma, así que tampoco arma trucos.
  final dichos = <String>{};
  final trucos = buscarTrucos([
    for (final l in mias)
      if (dichos.add(l.ps.join(' '))) l.dichas,
  ]);
  return [
    for (final (i, linea) in mias.indexed)
      _puntuar(
        linea,
        trucos: trucos.where((t) => t.linea == i),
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
  required Iterable<Truco> trucos,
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
    for (final t in trucos)
      Merito(
        switch (t.nombre) {
          'Doble sentido' => _sentido,
          'Retruécano' => _retruecano,
          'Paronomasia' => min(_topeParecidas, _parecidas + t.cuantas - 2),
          'Comparación' => _comparacion,
          _ => _derivacion,
        },
        '${t.nombre}: ${t.detalle}',
        t.donde,
      ),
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
        TipoRima.consonante => Merito(_consonante, 'Rima consonante con «$b»'),
        TipoRima.asonante => Merito(_asonante, 'Rima asonante con «$b»'),
      },
      if (silabas > 2)
        Merito(
          min(_topeSilabas, (silabas - 2) * _porSilaba),
          'Multisilábica: coinciden $silabas sílabas seguidas',
        ),
      if ([a, b].every(
        (p) => analizar(p).acentuacion.index >= Acentuacion.esdrujula.index,
      ))
        Merito(_esdrujula, 'Esdrújula con esdrújula'),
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
  for (final Dicha(texto: p) in linea.llenas) {
    final clave = analizar(p).consonante;
    // Con una sola vocal, como en «está» y «va», calza cualquier frase.
    if (clave.length > 1) familias.putIfAbsent(clave, () => {}).add(p);
  }
  var quedan = _topeAdentro;
  for (final f in familias.values) {
    final puntos = min(quedan, (f.length - 1) * _adentro);
    if (puntos < 1) continue;
    quedan -= puntos;
    yield Merito(puntos, 'Riman adentro del verso: ${citar(f)}');
  }
}

Merito? _calambur(_Linea linea, List<Pareja> juegos) {
  for (final j in juegos) {
    for (final suyo in [j.una, j.otra]) {
      final inicio = linea.texto.indexOf(suyo);
      if (inicio < 0) continue;
      return Merito(_juego, 'Juego de palabras: ${citar([j.una, j.otra])}', [
        (linea: linea.lugar, inicio: inicio, fin: inicio + suyo.length),
      ]);
    }
  }
  return null;
}

/// Un par de palabras, una de esta línea y otra de esta misma o de la anterior,
/// que cumple [vale].
(Dicha, Dicha)? _par(
  _Linea linea,
  _Linea? previa,
  bool Function(String a, String b) vale,
) {
  for (final (i, b) in linea.llenas.indexed) {
    for (final a in [...?previa?.llenas, ...linea.llenas.take(i)]) {
      if (vale(a.texto, b.texto)) return (a, b);
    }
  }
  return null;
}

Merito _dePar(int puntos, String nombre, (Dicha, Dicha) par) => Merito(
  puntos,
  '$nombre: ${citar([par.$1.texto, par.$2.texto])}',
  [par.$1.lugar, par.$2.lugar],
);

Merito? _deLetras(_Linea linea, _Linea? previa) {
  String letras(String p) => (sinTildes(p).split('')..sort()).join();
  final par = _par(
    linea,
    previa,
    (a, b) =>
        a.length > 3 && sinTildes(a) != sinTildes(b) && letras(a) == letras(b),
  );
  if (par == null) return null;
  return _dePar(_anagrama, 'Anagrama', par);
}

Merito? _opuestas(_Linea linea, _Linea? previa) {
  final par = _par(linea, previa, sonOpuestas);
  if (par == null) return null;
  return _dePar(_antitesis, 'Antítesis', par);
}

/// Tres palabras distintas y seguidas que parten con la misma consonante.
Merito? _mismoSonido(_Linea linea) {
  var racha = <Dicha>[];
  String? sonido;
  for (final p in linea.llenas) {
    final f = analizar(p.texto).silabas.first.first;
    final suyo = f.vocal ? null : f.sonido;
    if (suyo == null || suyo != sonido) {
      if (racha.length > 2) break;
      racha = [];
    }
    sonido = suyo;
    if (suyo != null && racha.every((d) => d.texto != p.texto)) racha.add(p);
  }
  if (racha.length < 3) return null;
  return Merito(
    _aliteracion,
    'Aliteración: ${citar(racha.map((d) => d.texto))}',
    [for (final d in racha) d.lugar],
  );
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
  return Merito(
    _anafora,
    'Anáfora: repite el comienzo «${iguales.join(' ')}»',
    [
      for (final l in [previa, linea])
        for (final d in l.dichas.take(iguales.length)) d.lugar,
    ],
  );
}
