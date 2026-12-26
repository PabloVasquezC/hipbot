/// Estructuras poéticas: qué versos riman y cuánto miden.
library;

import 'fonetica.dart';
import 'pares.dart';

/// Un verso dentro de su estrofa.
class VersoDeEstrofa {
  const VersoDeEstrofa(this.texto, this.letra, this.silabas, this.tramos);

  final String texto;

  /// Los versos con la misma letra riman; el guion es un verso suelto.
  final String letra;
  final int silabas;

  /// La rima, pintada igual en todos los versos de la misma letra.
  final List<Tramo> tramos;
}

List<String> separarVersos(String texto) => [
  for (final linea in texto.split('\n'))
    if (palabras(linea).isNotEmpty) linea.trim(),
];

/// La última palabra que se pronuncia.
String? _final(String verso, Tildar tildar) =>
    palabras(verso)
        .map(tildar)
        .where((p) => analizar(p).vocales.isNotEmpty)
        .lastOrNull;

/// Letra a letra, qué versos riman entre sí: «abba». El guion es suelto.
String detectarEsquema(List<String> versos, Tildar tildar) {
  final finales = [for (final v in versos) _final(v, tildar)];
  final grupo = List<int?>.filled(versos.length, null);
  // Primero las consonantes: así una asonancia casual no les quita la pareja.
  for (final tipos in [
    {TipoRima.consonante},
    {TipoRima.consonante, TipoRima.asonante},
  ]) {
    for (var i = 0; i < versos.length; i++) {
      for (var j = 0; j < i; j++) {
        final a = finales[i], b = finales[j];
        if (grupo[i] != null || a == null || b == null) continue;
        if (tipos.contains(tipoDeRima(a, b))) {
          grupo[i] = grupo[j] ??= j;
        }
      }
    }
  }
  final letras = <int, String>{};
  return [
    for (final g in grupo)
      g == null
          ? '-'
          : letras.putIfAbsent(
              g,
              () => String.fromCharCode(97 + letras.length % 26),
            ),
  ].join();
}

/// Mide cada verso y pinta su rima según [esquema]. Si sobran versos, quedan
/// sueltos. Con [medidas], un verso que calza separando vocales muestra la
/// medida pedida.
List<VersoDeEstrofa> medirEstrofa(
  List<String> versos,
  String esquema,
  Tildar tildar, {
  List<int> medidas = const [],
}) {
  final finales = [for (final v in versos) _final(v, tildar)];
  String letra(int i) => i < esquema.length ? esquema[i] : '-';
  // Un verso que debería rimar y no lo hace queda sin pintar.
  bool rima(int i) =>
      [
        for (var j = 0; j < versos.length; j++)
          if (j != i && letra(j) == letra(i)) j,
      ].any((j) {
        final a = finales[i], b = finales[j];
        return a != null && b != null && tipoDeRima(a, b) != null;
      });

  return [
    for (final (i, verso) in versos.indexed)
      () {
        final (minimo, maximo) = rangoMetrico(
          palabras(verso).map(tildar).join(' '),
        );
        final pide = medidas.isEmpty ? minimo : medidas[i % medidas.length];
        return VersoDeEstrofa(
          verso,
          letra(i),
          pide >= minimo && pide <= maximo ? pide : minimo,
          letra(i) == '-' || !rima(i)
              ? const []
              : _pintarRima(verso, letra(i).codeUnitAt(0) - 97, tildar),
        );
      }(),
  ];
}

List<Tramo> _pintarRima(String verso, int par, Tildar tildar) {
  final trozo = RegExp(
    '[a-záéíóúüñ]+|[0-9]+',
    caseSensitive: false,
  ).allMatches(verso).lastOrNull;
  final palabra = _final(verso, tildar);
  if (trozo == null || palabra == null) return const [];
  final corte = palabra.length == trozo[0]!.length ? inicioDeRima(palabra) : 0;
  return [(inicio: trozo.start + corte, fin: trozo.end, par: par)];
}

/// Una estructura fija que se puede revisar.
enum Forma {
  pareado(
    'El pareado',
    ['aa'],
    [],
    'Es un pareado: dos versos seguidos que riman.',
    asonante: true,
  ),
  cuarteta(
    'La estrofa',
    ['abba', 'abab'],
    [8],
    'Está completa: cuatro octosílabos con la rima en su lugar.',
  ),
  quintilla(
    'La quintilla',
    ['ababa', 'abbab', 'abaab', 'aabab', 'aabba'],
    [8],
    'Es una quintilla: cinco octosílabos con solo dos rimas.',
  ),
  sextilla(
    'La sextilla',
    ['-aabba', 'aabccb', 'ababab', 'abbccb', 'abcabc'],
    [8],
    'Es una sextilla: seis octosílabos con la rima en su lugar.',
  ),
  decima(
    'La décima',
    ['abbaaccddc'],
    [8],
    'Es una décima espinela: diez octosílabos con rima ABBAACCDDC.',
  ),
  copla(
    'La copla',
    ['-a-a'],
    [8],
    'Es una copla: cuatro octosílabos que riman en el 2 y el 4.',
    asonante: true,
  ),
  seguidilla(
    'La seguidilla',
    ['-a-a'],
    [7, 5],
    'Es una seguidilla: 7, 5, 7 y 5 sílabas, con rima en los cortos.',
    asonante: true,
  ),
  romance(
    'El romance',
    ['-a'],
    [8],
    'Es un romance: octosílabos con la misma asonancia en los pares.',
    asonante: true,
    seRepite: true,
  ),
  haiku('El haiku', ['---'], [5, 7, 5], 'Es un haiku: 5, 7 y 5 sílabas.'),
  cuarteto(
    'El cuarteto',
    ['abba'],
    [11],
    'Es un cuarteto de soneto: cuatro endecasílabos con rima ABBA.',
  );

  const Forma(
    this.nombre,
    this.esquemas,
    this.medidas,
    this.logro, {
    this.asonante = false,
    this.seRepite = false,
  });

  final String nombre;

  /// Los órdenes de rima que se aceptan.
  final List<String> esquemas;

  /// Cuánto mide cada verso; se repite en ciclo. Vacío si da lo mismo.
  final List<int> medidas;
  final String logro;

  /// Si basta con que coincidan las vocales.
  final bool asonante;

  /// Si el esquema se repite cuantas veces se quiera.
  final bool seRepite;

  /// El esquema que mejor calza y lo que falta corregir.
  (String, List<String>) revisar(List<String> versos, Tildar tildar) {
    final n = versos.length;
    final cuantos = esquemas.first.length;
    final opciones = seRepite
        ? [
            for (final e in esquemas)
              List.filled(n ~/ e.length + 1, e).join().substring(0, n),
          ]
        : esquemas;
    final problemas = <String>[
      if (seRepite && (n < 4 || n.isOdd))
        '$nombre lleva una cantidad par de versos, desde 4. Escribiste $n.'
      else if (!seRepite && n != cuantos)
        '$nombre lleva $cuantos versos y escribiste $n. Pon cada uno en su '
            'renglón.',
    ];

    final finales = [for (final v in versos) _final(v, tildar)];
    var mejor = opciones.first;
    var rimas = _fallasDeRima(mejor, finales);
    for (final e in opciones.skip(1)) {
      final suyas = _fallasDeRima(e, finales);
      if (suyas.length < rimas.length) (mejor, rimas) = (e, suyas);
    }
    problemas.addAll(rimas);

    if (medidas.isNotEmpty) {
      for (final (i, verso) in versos.indexed) {
        if (!seRepite && i >= cuantos) break;
        final (minimo, maximo) = rangoMetrico(
          palabras(verso).map(tildar).join(' '),
        );
        final pide = medidas[i % medidas.length];
        if (pide < minimo || pide > maximo) {
          problemas.add(
            'El verso ${i + 1} mide $minimo y debería medir $pide.',
          );
        }
      }
    }
    return (mejor, problemas);
  }

  List<String> _fallasDeRima(String esquema, List<String?> finales) {
    bool calzan(String? a, String? b) {
      if (a == null || b == null || a == b) return false;
      final tipo = tipoDeRima(a, b);
      return tipo == TipoRima.consonante || (asonante && tipo != null);
    }

    final fallas = <String>[];
    for (final letra in esquema.split('').toSet().difference({'-'})) {
      final suyos = [
        for (var i = 0; i < finales.length && i < esquema.length; i++)
          if (esquema[i] == letra) i,
      ];
      if (suyos.length < 2) continue;
      int parejas(int i) =>
          suyos.where((j) => calzan(finales[i], finales[j])).length;
      // El que más parejas tiene manda; los demás se comparan con él.
      final guia = suyos.reduce((a, b) => parejas(b) > parejas(a) ? b : a);
      final vistos = <String?, int>{};
      for (final i in suyos) {
        final repetido = vistos.putIfAbsent(finales[i], () => i);
        if (repetido != i) {
          fallas.add(
            'Los versos ${repetido + 1} y ${i + 1} terminan en la misma '
            'palabra, «${finales[i]}».',
          );
        } else if (i != guia &&
            finales[i] != finales[guia] &&
            !calzan(finales[i], finales[guia])) {
          fallas.add(
            'El verso ${i + 1} («${finales[i]}») debería rimar con el '
            '${guia + 1} («${finales[guia]}»).',
          );
        }
      }
    }
    return fallas;
  }
}
