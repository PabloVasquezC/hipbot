/// Cómo se reparten los compases de un duelo para que el retraso de la conexión
/// no se oiga.
///
/// La voz demora en llegar al otro teléfono, así que los dos no pueden oír lo mismo
/// en el mismo instante. En vez de correr para que llegue antes, la pista del segundo
/// empieza [Reparto.desfase] después que la del primero. Así él oye al primero con
/// calma, a tiempo con su propia pista, y entra apenas termina. De vuelta pasa lo
/// mismo: cuando el primero termina, su pista sigue un compás de paso y recién
/// entonces se oye al segundo. El retraso queda convertido en compases enteros.
library;

/// Un bloque de versos seguidos: quién rapea y desde qué compás.
class Tramo {
  const Tramo({
    required this.desde,
    required this.lineas,
    required this.delPrimero,
    required this.bot,
    required this.pasada,
  });

  /// El compás en que empieza, en la pista de quien mira. La cuenta va en el -1.
  final int desde;
  final int lineas;

  /// Si es del equipo que empieza.
  final bool delPrimero;

  /// Si rapea el bot del equipo.
  final bool bot;

  /// Cuántas pasadas van completas.
  final int pasada;

  int get hasta => desde + lineas;
}

class Reparto {
  const Reparto({
    required this.lineas,
    required this.pasadas,
    required this.conBots,
    required this.compas,
  });

  final int lineas;
  final int pasadas;
  final bool conBots;

  /// Lo que dura un compás, en segundos.
  final double compas;

  /// Lo que puede demorar la voz en llegar, como mínimo: se junta un cuarto de
  /// segundo antes de mandarla, y el resto es para la conexión.
  static const holgura = 0.9;

  /// Los compases de paso de cada uno por pasada.
  int get paso => (2 * holgura / compas).ceil();

  /// Cuánto después empieza la pista del segundo. Es el plazo que tiene la voz
  /// para llegar, en los dos sentidos.
  double get desfase => paso * compas / 2;

  /// Los tramos como los vive el primero o el segundo.
  List<Tramo> tramos({required bool primero}) {
    final salida = <Tramo>[];
    var compas = 0;
    for (var p = 0; p < pasadas; p++) {
      for (final delPrimero in [true, false]) {
        for (final bot in [false, if (conBots) true]) {
          salida.add(
            Tramo(
              desde: compas,
              lineas: lineas,
              delPrimero: delPrimero,
              bot: bot,
              pasada: p,
            ),
          );
          compas += lineas;
        }
        if (delPrimero == primero) compas += paso;
      }
    }
    return salida;
  }
}
