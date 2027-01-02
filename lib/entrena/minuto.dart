/// El análisis de un rato rapeando solo: separa los versos, los puntúa y resume
/// qué funcionó y qué practicar.
library;

import 'dart:math';

import '../cerebro/estrofa.dart';
import '../cerebro/fonetica.dart';
import '../cerebro/puntaje.dart';
import '../cerebro/rimario.dart';

/// Un silencio más largo que esto, en compases, separa dos tandas de versos.
const _silencio = 1.3;

/// Hasta cuántos versos de distancia se oye que dos finales riman.
const _alcance = 4;

/// Separa en versos lo rapeado sobre la pista. [llegadas] dice en qué compás se
/// oyó cada palabra. Los compases en silencio no cuentan como versos.
List<String> partirMinuto(String texto, List<double> llegadas) {
  final ps = texto.trim().split(RegExp(r'\s+'));
  if (palabras(texto).isEmpty) return const [];
  // Escrito, cada renglón es un verso.
  if (llegadas.isEmpty) {
    return [
      for (final v in partirVersos(texto))
        if (palabras(v).isNotEmpty) v,
    ];
  }
  double llega(int i) => llegadas[min(i, llegadas.length - 1)];
  final versos = <String>[];
  var desde = 0;
  for (var i = 1; i <= ps.length; i++) {
    if (i < ps.length && llega(i) - llega(i - 1) <= _silencio) {
      continue;
    }
    final tanda = ps.sublist(desde, i).join(' ');
    // Cada tanda empieza con su primera palabra, como un turno libre.
    final salida = llega(desde) - 0.23;
    versos.addAll(
      partirATiempo(tanda, [
        for (var j = desde; j < i; j++) llega(j) - salida,
      ], contarVersos(tanda, llega(i - 1) - llega(desde))),
    );
    desde = i;
  }
  return [
    for (final v in versos)
      if (palabras(v).isNotEmpty) v,
  ];
}

class Analisis {
  Analisis(this.lineas, {required Tildar tildar})
    : puntajes = puntuar(lineas, tildar: tildar, alcance: _alcance),
      rimario = buscarRimas(lineas, tildar: tildar) {
    final dichas = [for (final l in lineas) palabras(l).map(tildar).toList()];
    final finales = [for (final ps in dichas) ps.lastOrNull ?? ''];
    for (var i = 0; i < finales.length; i++) {
      for (
        var j = max(0, i - _alcance);
        j < min(finales.length, i + _alcance + 1);
        j++
      ) {
        if (finales[i] == finales[j]) continue;
        if (tipoDeRima(finales[i], finales[j]) == null) continue;
        conRima++;
        break;
      }
    }
    final veces = <String, int>{};
    for (final p in dichas.expand((ps) => ps)) {
      if (p.length > 2 && !atonas.contains(p)) {
        veces[p] = (veces[p] ?? 0) + 1;
      }
    }
    for (final MapEntry(key: palabra, value: n) in veces.entries) {
      if (n >= 3 && n > (repetida?.$2 ?? 0)) repetida = (palabra, n);
    }
    for (final m in puntajes.expand((p) => p.meritos)) {
      final recurso = m.recurso;
      if (recurso != null) recursos[recurso] = (recursos[recurso] ?? 0) + 1;
    }
  }

  final List<String> lineas;
  final List<Puntaje> puntajes;
  final Rimario rimario;

  /// Cuántos versos riman al cerrar con otro cercano.
  var conRima = 0;

  /// La palabra que más se repite y cuántas veces, si son tres o más.
  (String, int)? repetida;

  /// Los recursos usados y cuántas veces.
  final recursos = <String, int>{};

  int get total => sumar(puntajes);

  /// La rima de más sílabas, si hay una multisilábica.
  Pareja? get masLarga => rimario.multisilabicas.firstOrNull;

  /// Lo que más conviene practicar.
  String get consejo {
    final sueltos = lineas.length - conRima;
    if (sueltos * 2 > lineas.length) {
      return sueltos == 1
          ? 'Tu verso quedó suelto. Busca cerrar cada dos versos con la misma '
                'terminación.'
          : '$sueltos versos quedaron sueltos. Busca cerrar cada dos con la '
                'misma terminación.';
    }
    if (repetida case (final palabra, final n) when n >= 4) {
      return 'Dijiste «$palabra» $n veces. Cámbiala por otra que rime y suma '
          'variedad.';
    }
    if (masLarga == null) {
      return 'Ya cierras con rima. Ahora prueba multisilábicas: que calcen tres '
          'o más sílabas seguidas.';
    }
    if (recursos.keys.every((r) => r == 'Multisilábica')) {
      return 'Tus rimas son largas. Súmales un recurso, como una antítesis o una '
          'rima adentro del verso.';
    }
    return 'Rimas bien y usas recursos. Prueba una pista más rápida o un minuto '
        'más largo.';
  }
}
