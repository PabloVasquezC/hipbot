/// Encuentra las rimas de una letra completa, también las de adentro del verso,
/// y le da a cada sílaba que participa el color de su sonido.
///
/// Para que algo cuente como rima tiene que cumplir una de estas reglas:
///
/// 1. Dos palabras distintas riman desde su vocal acentuada, con el golpe de
///    voz en el mismo lugar. Al final del verso pueden estar a varios versos de
///    distancia; adentro tienen que estar cerca, y si son agudas asonantes
///    también debe coincidir la vocal anterior.
/// 2. Cuatro o más sílabas seguidas repiten vocales y acentos, aunque se repartan
///    entre varias palabras.
/// 3. Tres o más sílabas seguidas suenan idénticas. Si además las palabras se
///    cortan en otro lugar, es un juego de palabras.
///
/// Repetir la misma palabra no es rimar, y las palabras sin acento propio («de»,
/// «la», «que») solo cuentan cuando acompañan a otra.
library;

import 'dart:math';

import 'fonetica.dart';
import 'pares.dart';

/// Hasta cuántos versos de distancia se oye una rima de final de verso.
const _alcanceFinal = 4;

/// Y una de adentro del verso.
const _alcanceInterno = 1;

/// Desde cuántas sílabas seguidas se oye que se repiten las vocales. Con tres
/// calza cualquier texto por casualidad.
const _minimoVocales = 4;

/// Y desde cuántas se nota que suenan idénticas.
const _minimoIdenticas = 3;

/// Desde cuántas sílabas una rima es multisilábica.
const _minimoMultisilabica = 3;

/// Palabras que se dicen apoyadas en la siguiente. Las que cambian con la tilde
/// («tú», «sí», «qué») no están: escritas así sí llevan acento.
const _atonas = {
  'a', 'al', 'aunque', 'como', 'con', 'cuando', 'de', 'del', 'desde', 'donde',
  'e', 'el', 'en', 'entre', 'es', 'ha', 'han', 'has', 'hasta', 'he', 'la',
  'las', 'le', 'les', 'lo', 'los', 'me', 'mi', 'mis', 'ni', 'no', 'nos', 'o',
  'para', 'pero', 'por', 'porque', 'que', 'se', 'si', 'sin', 'son', 'su',
  'sus', 'te', 'tu', 'tus', 'u', 'un', 'una', 'y', //
};

/// Dos trozos de la letra que suenan parecido.
typedef Pareja = ({String una, String otra, int silabas});

class Rimario {
  const Rimario({
    required this.tramos,
    this.consonantes = const [],
    this.asonantes = const [],
    this.multisilabicas = const [],
    this.juegos = const [],
  });

  /// Lo que se pinta en cada verso, en el orden en que se lee.
  final List<List<Tramo>> tramos;

  /// Familias de palabras que riman entre sí.
  final List<List<String>> consonantes;
  final List<List<String>> asonantes;

  /// De la más larga a la más corta.
  final List<Pareja> multisilabicas;
  final List<Pareja> juegos;

  bool get vacio => tramos.every((t) => t.isEmpty);
}

class _Silaba {
  _Silaba(this.palabra, this.inicio, this.fin, this.nucleo, this.vocal);

  final _Palabra palabra;
  final int inicio;
  final int fin;
  final String nucleo;
  final String vocal;
  bool tonica = false;
}

class _Palabra {
  _Palabra(this.texto, this.linea, this.sonido, this.primera);

  final String texto;
  final int linea;
  final Sonido sonido;

  /// Lugar de su primera sílaba en el verso.
  final int primera;
  bool cierra = false;

  bool get atona => !cierra && _atonas.contains(texto);
  int get tonica => primera + sonido.tonica;
  int get ultima => primera + sonido.silabas.length - 1;

  /// Sílabas desde la acentuada hasta el final.
  int get cola => sonido.silabas.length - sonido.tonica;
}

class _Verso {
  _Verso(this.texto, int linea, Tildar tildar) {
    for (final m in trozoDeTexto.allMatches(texto)) {
      for (final p in palabras(m[0]!)) {
        final escrita = tildar(p), sonido = analizar(escrita);
        if (sonido.vocales.isEmpty) continue;
        final palabra = _Palabra(escrita, linea, sonido, silabas.length);
        final cortes = escrita.length == m[0]!.length
            ? cortesDeSilaba(escrita)
            : null;
        for (final (i, silaba) in sonido.silabas.indexed) {
          silabas.add(
            _Silaba(
              palabra,
              m.start + (cortes?[i] ?? 0),
              cortes != null && i + 1 < cortes.length
                  ? m.start + cortes[i + 1]
                  : m.end,
              nucleoDe(silaba),
              sonido.vocales[i],
            ),
          );
          for (final f in silaba) {
            sonidos.add((
              sonido: f.sonido,
              silaba: silabas.length - 1,
              vocal: f.vocal,
            ));
          }
        }
        suyas.add(palabra);
      }
    }
    if (suyas.isEmpty) return;
    suyas.last.cierra = true;
    for (final p in suyas) {
      if (!p.atona) silabas[p.tonica].tonica = true;
    }
    // «Con padre» suena «compadre».
    for (var i = 0; i + 1 < sonidos.length; i++) {
      final f = sonidos[i];
      if (f.sonido == 'n' && 'pb'.contains(sonidos[i + 1].sonido)) {
        sonidos[i] = (sonido: 'm', silaba: f.silaba, vocal: false);
      }
    }
  }

  final String texto;
  final suyas = <_Palabra>[];
  final silabas = <_Silaba>[];
  final sonidos = <({String sonido, int silaba, bool vocal})>[];

  /// Si de una sílaba a otra solo hay palabras completas.
  bool enteras(int a, int b) =>
      silabas[a].palabra.primera == a && silabas[b].palabra.ultima == b;

  /// El texto que va de una sílaba a otra, inclusive.
  String entre(int a, int b) =>
      texto.substring(silabas[a].inicio, silabas[b].fin);
}

/// Busca las rimas de [versos]. [alcance] es cuántos versos puede haber entre
/// dos finales que riman. Con [esquema] («abba») solo se miran los finales, y
/// solo entre versos de la misma letra.
Rimario buscarRimas(
  List<String> versos, {
  Tildar tildar = ponerTilde,
  int alcance = _alcanceFinal,
  String? esquema,
}) {
  final busqueda = _Busqueda([
    for (final (i, v) in versos.indexed) _Verso(v, i, tildar),
  ]);
  if (esquema != null) {
    busqueda.finales(esquema);
  } else {
    busqueda
      ..palabras(alcance)
      ..repartidas()
      ..identicas(max(alcance, _alcanceFinal));
  }
  return busqueda.cerrar();
}

class _Busqueda {
  _Busqueda(this.versos);

  final List<_Verso> versos;

  /// Con qué sílabas suena cada una.
  final _uniones = <_Silaba, Set<_Silaba>>{};

  /// Las que riman de lleno y tienen que verse del mismo color.
  final _firmes = <_Silaba, Set<_Silaba>>{};
  final _enJuego = <_Silaba>{};
  final _consonantes = <String, Set<String>>{};
  final _asonantes = <String, Set<String>>{};
  final _multisilabicas = <Pareja>[];
  final _juegos = <Pareja>[];

  void _unir(_Silaba a, _Silaba b, {bool firme = false}) {
    for (final mapa in [_uniones, if (firme) _firmes]) {
      mapa.putIfAbsent(a, () => {}).add(b);
      mapa.putIfAbsent(b, () => {}).add(a);
    }
  }

  /// El color de una sílaba. Un diptongo lleva el suyo si suena con otro igual,
  /// salvo que rime de lleno con otra cosa: «canción» y «corazón» van en o.
  Timbre _timbre(_Silaba s) {
    final familia = {s}, porVer = [s];
    while (porVer.isNotEmpty) {
      for (final otra in _firmes[porVer.removeLast()] ?? const <_Silaba>{}) {
        if (familia.add(otra)) porVer.add(otra);
      }
    }
    final vecinas = _uniones[s]!;
    final mezclada = familia.any((f) => f.nucleo != s.nucleo);
    return Timbre.de([
      for (final f
          in mezclada
              ? familia
              : vecinas.any((v) => v.nucleo == s.nucleo)
              ? {s}
              : {s, ...vecinas})
        (f.nucleo, f.vocal),
    ]);
  }

  /// Une las sílabas de dos palabras que riman, desde la acentuada.
  void _unirColas(_Palabra a, _Palabra b, {required bool firme}) {
    final x = versos[a.linea].silabas, y = versos[b.linea].silabas;
    _unir(x[a.tonica], y[b.tonica], firme: firme);
    if (a.cola > 1 && b.cola > 1) {
      _unir(x[a.ultima], y[b.ultima], firme: firme);
    }
    if (a.cola != b.cola) return;
    // Lo del medio de una esdrújula puede cambiar.
    for (var i = 1; i < a.cola - 1; i++) {
      final s = x[a.tonica + i], t = y[b.tonica + i];
      if (s.vocal == t.vocal) _unir(s, t, firme: firme);
    }
  }

  /// Los finales que un esquema de rima pone en pareja.
  void finales(String esquema) {
    for (var j = 0; j < min(versos.length, esquema.length); j++) {
      for (var i = 0; i < j; i++) {
        if (esquema[i] == '-' || esquema[i] != esquema[j]) continue;
        final a = versos[i].suyas.lastOrNull, b = versos[j].suyas.lastOrNull;
        if (a == null || b == null) continue;
        if (tipoDeRima(a.texto, b.texto) != null) _unirColas(a, b, firme: true);
      }
    }
  }

  /// Regla 1: palabras que riman.
  void palabras(int alcance) {
    final todas = [for (final v in versos) ...v.suyas.where((p) => !p.atona)];
    for (final (n, b) in todas.indexed) {
      for (final a in todas.take(n)) {
        if (a.texto == b.texto) continue;
        final cierran = a.cierra && b.cierra;
        final lejos = b.linea - a.linea;
        if (lejos > (cierran ? alcance : _alcanceInterno)) continue;
        final consonante = a.sonido.consonante == b.sonido.consonante;
        if (!consonante && a.sonido.asonante != b.sonido.asonante) continue;
        if (a.cola != b.cola && !(cierran && min(a.cola, b.cola) > 1)) continue;

        // Hacia atrás la rima sigue mientras calcen las vocales.
        final x = versos[a.linea].silabas, y = versos[b.linea].silabas;
        var atras = 0;
        if (a.cola == b.cola) {
          while (a.tonica - atras > 0 &&
              b.tonica - atras > (lejos == 0 ? a.ultima + 1 : 0) &&
              x[a.tonica - atras - 1].vocal == y[b.tonica - atras - 1].vocal) {
            atras++;
          }
        }
        if (!cierran && !consonante && a.cola == 1 && atras == 0) continue;

        _unirColas(a, b, firme: consonante);
        for (var k = 1; k <= atras; k++) {
          _unir(x[a.tonica - k], y[b.tonica - k]);
        }
        final familia = consonante ? _consonantes : _asonantes;
        familia
            .putIfAbsent(
              consonante ? a.sonido.consonante : a.sonido.asonante,
              () => {},
            )
            .addAll([a.texto, b.texto]);
        final pareja = (
          una: versos[a.linea].entre(a.tonica - atras, a.ultima),
          otra: versos[b.linea].entre(b.tonica - atras, b.ultima),
          silabas: atras + a.cola,
        );
        final seguidas = [
          for (var i = 0; i < a.cola && a.cola == b.cola; i++)
            x[a.tonica + i].vocal == y[b.tonica + i].vocal,
        ];
        if (pareja.silabas >= _minimoMultisilabica &&
            seguidas.isNotEmpty &&
            !seguidas.contains(false)) {
          _multisilabicas.add(pareja);
        }
      }
    }
  }

  /// Recorre los versos cercanos de a dos, cada uno también consigo mismo.
  Iterable<(_Verso, _Verso)> _vecinos(int alcance) sync* {
    for (var j = 0; j < versos.length; j++) {
      for (var i = max(0, j - alcance); i <= j; i++) {
        yield (versos[i], versos[j]);
      }
    }
  }

  /// Regla 2: vocales y acentos que se repiten sin importar dónde se cortan las
  /// palabras.
  void repartidas() {
    for (final (v, w) in _vecinos(_alcanceInterno)) {
      final x = v.silabas, y = w.silabas;
      _tramosIguales(
        x.length,
        y.length,
        mismo: identical(v, w),
        (i, j) => x[i].vocal == y[j].vocal && x[i].tonica == y[j].tonica,
        (i, j, largo) {
          var distintas = 0, golpes = 0;
          for (var k = 0; k < largo; k++) {
            if (x[i + k].palabra.texto != y[j + k].palabra.texto) distintas++;
            if (x[i + k].tonica) golpes++;
          }
          if (distintas < _minimoVocales || golpes == 0) return;
          for (var k = 0; k < largo; k++) {
            _unir(x[i + k], y[j + k]);
          }
          // Un trozo cortado a mitad de palabra se pinta, pero no se entiende
          // en una lista.
          if (!v.enteras(i, i + largo - 1) || !w.enteras(j, j + largo - 1)) {
            return;
          }
          _multisilabicas.add((
            una: v.entre(i, i + largo - 1),
            otra: w.entre(j, j + largo - 1),
            silabas: largo,
          ));
        },
      );
    }
  }

  /// Regla 3: los mismos sonidos seguidos.
  void identicas(int alcance) {
    for (final (v, w) in _vecinos(alcance)) {
      final x = v.sonidos, y = w.sonidos;
      _tramosIguales(
        x.length,
        y.length,
        mismo: identical(v, w),
        (i, j) => x[i].sonido == y[j].sonido && x[i].vocal == y[j].vocal,
        (i, j, largo) {
          // Una sílaba que empieza distinto no suena igual: «la» y «ya».
          bool empieza(_Verso v, int i) =>
              i == 0 || v.sonidos[i].silaba != v.sonidos[i - 1].silaba;
          while (largo > 0 && !(empieza(v, i) && empieza(w, j))) {
            i++;
            j++;
            largo--;
          }
          // Las sílabas cuya vocal quedó dentro, y dónde empieza cada palabra.
          final deV = <int>{}, deW = <int>{};
          final cortesV = <int>{}, cortesW = <int>{};
          final parejas = <(int, int)>{};
          for (var k = 0; k < largo; k++) {
            final a = x[i + k], b = y[j + k];
            if (k > 0) {
              if (v.silabas[a.silaba].palabra !=
                  v.silabas[x[i + k - 1].silaba].palabra) {
                cortesV.add(k);
              }
              if (w.silabas[b.silaba].palabra !=
                  w.silabas[y[j + k - 1].silaba].palabra) {
                cortesW.add(k);
              }
            }
            if (!a.vocal) continue;
            deV.add(a.silaba);
            deW.add(b.silaba);
            if (v.silabas[a.silaba].vocal == w.silabas[b.silaba].vocal) {
              parejas.add((a.silaba, b.silaba));
            }
          }
          final distintas = parejas
              .where(
                (p) =>
                    v.silabas[p.$1].palabra.texto !=
                    w.silabas[p.$2].palabra.texto,
              )
              .length;
          if (distintas < _minimoIdenticas) return;
          for (final (a, b) in parejas) {
            _unir(v.silabas[a], w.silabas[b]);
          }
          if (cortesV.length == cortesW.length &&
              cortesV.containsAll(cortesW)) {
            return;
          }
          for (final (a, b) in parejas) {
            _enJuego.addAll([v.silabas[a], w.silabas[b]]);
          }
          _juegos.add((
            una: v.entre(deV.reduce(min), deV.reduce(max)),
            otra: w.entre(deW.reduce(min), deW.reduce(max)),
            silabas: distintas,
          ));
        },
      );
    }
  }

  Rimario cerrar() {
    List<Pareja> ordenar(List<Pareja> parejas) {
      final vistas = <String>{};
      return [
        for (final p in [
          ...parejas,
        ]..sort((a, b) => b.silabas.compareTo(a.silabas)))
          if (vistas.add('${p.una}|${p.otra}'.toLowerCase())) p,
      ];
    }

    return Rimario(
      tramos: [
        for (final v in versos)
          [
            for (final s in v.silabas)
              if (_uniones.containsKey(s))
                (
                  inicio: s.inicio,
                  fin: s.fin,
                  timbre: _timbre(s),
                  juego: _enJuego.contains(s),
                ),
          ],
      ],
      consonantes: [for (final f in _consonantes.values) f.toList()],
      asonantes: [for (final f in _asonantes.values) f.toList()],
      multisilabicas: ordenar(_multisilabicas),
      juegos: ordenar(_juegos),
    );
  }
}

/// Recorre los trozos seguidos más largos en que [iguales] se cumple entre dos
/// listas de [n] y [m] elementos. Si son la [mismo] lista, los dos trozos no se
/// pisan.
void _tramosIguales(
  int n,
  int m,
  bool Function(int i, int j) iguales,
  void Function(int i, int j, int largo) hallado, {
  required bool mismo,
}) {
  for (var d = mismo ? 1 : 1 - n; d < m; d++) {
    var i = max(0, -d);
    while (i < n && i + d < m) {
      var largo = 0;
      while (i + largo < n &&
          i + d + largo < m &&
          !(mismo && largo >= d) &&
          iguales(i + largo, i + d + largo)) {
        largo++;
      }
      if (largo > 0) hallado(i, i + d, largo);
      i += max(1, largo);
    }
  }
}
