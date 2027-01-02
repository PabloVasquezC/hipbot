/// Quién ganó la batalla, según tres jueces. Cada uno mira una sola cosa que se
/// puede comprobar en el texto, vota y dice por qué.
///
/// Los puntos salen de puntaje.dart. Se comparan por verso, para que tirar más
/// líneas no dé ventaja.
library;

import 'dart:math';

import 'fonetica.dart';
import 'puntaje.dart';

enum Juez {
  rima('Elvira Verso', 'Cuánto rima cada cierre'),
  ingenio('Nando Doblez', 'Los recursos que usa cada uno'),
  medida('Ciro Compás', 'Que los versos midan parecido');

  const Juez(this.nombre, this.mira);

  final String nombre;

  /// En qué se fija.
  final String mira;
}

enum Voto { usuario, rival, replica }

typedef Fallo = ({Juez juez, Voto voto, String motivo});

/// Lo que tiró alguien en un turno.
class Tirada {
  const Tirada(this.lineas, this.puntajes, {this.abre = false});

  final List<String> lineas;
  final List<Puntaje> puntajes;

  /// Un solo verso que abrió la batalla: no tenía con qué rimar.
  final bool abre;
}

class Resultado {
  const Resultado(this.fallos);

  final List<Fallo> fallos;

  int votos(Voto v) => fallos.where((f) => f.voto == v).length;

  /// Quien tiene más votos. Con los mismos, hay réplica.
  Voto get ganador {
    final mios = votos(Voto.usuario), suyos = votos(Voto.rival);
    if (mios == suyos) return Voto.replica;
    return mios > suyos ? Voto.usuario : Voto.rival;
  }
}

// Con menos diferencia que esta, el juez pide réplica.
const _margenRima = 0.25;
const _margenIngenio = 0.1;
const _margenMedida = 0.25;

/// El fallo sobre lo que tiraron el usuario y [rival], que es su nombre.
Resultado juzgar(
  List<Tirada> mias,
  List<Tirada> suyas, {
  required String rival,
  Tildar tildar = ponerTilde,
}) => Resultado([
  _rima(mias, suyas, rival),
  _ingenio(mias, suyas, rival),
  _medida(mias, suyas, rival, tildar),
]);

Voto _votar(double ventaja, double margen) => ventaja.abs() < margen
    ? Voto.replica
    : ventaja > 0
    ? Voto.usuario
    : Voto.rival;

Fallo _rima(List<Tirada> mias, List<Tirada> suyas, String rival) {
  double? nota(List<Tirada> tiradas) => _promedio([
    for (final t in tiradas)
      if (!t.abre)
        for (final p in t.puntajes) _sumar(p, deRecurso: false),
  ]);
  final a = nota(mias), b = nota(suyas);
  if (a == null || b == null) {
    return (
      juez: Juez.rima,
      voto: Voto.replica,
      motivo: 'Falta otro verso tuyo para comparar.',
    );
  }
  return (
    juez: Juez.rima,
    voto: _votar(a - b, _margenRima),
    motivo: 'Puntos de rima por verso: tú ${_cifra(a)}; $rival ${_cifra(b)}.',
  );
}

Fallo _ingenio(List<Tirada> mias, List<Tirada> suyas, String rival) {
  double nota(List<Tirada> tiradas) =>
      _promedio([
        for (final t in tiradas)
          for (final p in t.puntajes) _sumar(p, deRecurso: true),
      ]) ??
      0;
  String detalle(List<Tirada> tiradas) {
    final nombres = {
      for (final t in tiradas)
        for (final p in t.puntajes)
          for (final m in p.meritos)
            if (_esRecurso(m)) _nombre(m),
    };
    final puntos = _cifra(nota(tiradas));
    return nombres.isEmpty ? '0' : '$puntos (${nombres.join(', ')})';
  }

  return (
    juez: Juez.ingenio,
    voto: _votar(nota(mias) - nota(suyas), _margenIngenio),
    motivo:
        'Puntos por recursos en cada verso: tú ${detalle(mias)}; '
        '$rival ${detalle(suyas)}.',
  );
}

Fallo _medida(
  List<Tirada> mias,
  List<Tirada> suyas,
  String rival,
  Tildar tildar,
) {
  // Cuántas sílabas se aparta cada verso de lo que mide el promedio.
  double? desvio(List<Tirada> tiradas) {
    final largos = [
      for (final t in tiradas)
        for (final l in t.lineas)
          metrica(palabras(l).map(tildar).join(' ')).toDouble(),
    ];
    if (largos.length < 2) return null;
    final medio = _promedio(largos)!;
    return _promedio([for (final n in largos) (n - medio).abs()]);
  }

  final a = desvio(mias), b = desvio(suyas);
  if (a == null || b == null) {
    return (
      juez: Juez.medida,
      voto: Voto.replica,
      motivo: 'Con un solo verso no hay qué medir.',
    );
  }
  return (
    juez: Juez.medida,
    voto: _votar(b - a, _margenMedida),
    motivo:
        'Sílabas de diferencia entre versos: tú ${_cifra(a)}; '
        '$rival ${_cifra(b)}. Gana la menor.',
  );
}

/// Lo que no es la rima del cierre.
bool _esRecurso(Merito m) => switch (m.recurso) {
  null || 'Multisilábica' => m.motivo.startsWith(_interna),
  _ => true,
};

const _interna = 'Riman adentro';

String _nombre(Merito m) =>
    m.motivo.startsWith(_interna) ? 'rima interna' : m.recurso!.toLowerCase();

double _sumar(Puntaje p, {required bool deRecurso}) => p.meritos
    .where((m) => _esRecurso(m) == deRecurso)
    .fold(0, (n, m) => n + m.puntos);

double? _promedio(List<double> ns) =>
    ns.isEmpty ? null : ns.reduce((a, b) => a + b) / max(1, ns.length);

/// Con un decimal y coma, sin el «,0».
String _cifra(double n) =>
    n.toStringAsFixed(1).replaceFirst('.0', '').replaceFirst('.', ',');
