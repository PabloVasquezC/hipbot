/// Recursos literarios. Cada uno propone respuestas y el cerebro elige la mejor.
///
/// Para sumar antítesis, calambur o anagrama: crear una clase que extienda
/// [Recurso] y agregarla a [recursos].
library;

import 'dart:math';

import 'fonetica.dart';
import 'versos.dart';

/// Lo que el cerebro entendió de la línea del usuario.
class Lectura {
  const Lectura({
    required this.texto,
    required this.palabraFinal,
    required this.sonido,
    required this.silabas,
    required this.intencion,
    required this.tema,
    required this.crisis,
  });

  /// La línea limpia, con las tildes repuestas.
  final String texto;
  final String palabraFinal;
  final Sonido sonido;

  /// Largo del verso en sílabas métricas.
  final int silabas;
  final Intencion? intencion;

  /// Una palabra de la línea que el bot puede retomar.
  final String? tema;

  /// El usuario habla de hacerse daño: aquí no se rima.
  final bool crisis;
}

class Propuesta {
  const Propuesta(this.texto, this.palabraFinal, this.puntos, this.rima);

  final String texto;
  final String palabraFinal;
  final double puntos;
  final TipoRima rima;
}

typedef Remate = ({String texto, String palabraFinal, Sonido sonido});
typedef Entrada = ({String palabra, String clase, int puesto});

/// Los versos y palabras del bot, ordenados por cómo riman.
class Saber {
  final List<Remate> remates = [];
  final Map<String, List<String>> moldes = {};
  final Map<String, List<Entrada>> porConsonante = {};
  final Map<String, List<Entrada>> porAsonante = {};

  /// Solo esdrújulas y sobresdrújulas, por todas sus vocales: á-i-o.
  final Map<String, List<Entrada>> porVocales = {};
}

abstract class Recurso {
  const Recurso();

  Iterable<Propuesta> proponer(Lectura lectura, Saber saber);
}

/// Versos y palabras del bot que cumplen una clave de rima.
Iterable<Propuesta> _buscar(
  Saber saber, {
  required TipoRima tipo,
  required double base,
  required bool Function(Sonido) coincide,
  required Iterable<Entrada> lexico,
}) sync* {
  for (final r in saber.remates) {
    if (coincide(r.sonido)) {
      // Un remate escrito a mano vale más que un molde rellenado.
      yield Propuesta(r.texto, r.palabraFinal, base + 30, tipo);
    }
  }
  for (final e in lexico) {
    // Las palabras menos comunes pierden puntos de a poco.
    final puntos = base - min(14, e.puesto / 90);
    for (final molde in saber.moldes[e.clase] ?? const <String>[]) {
      yield Propuesta(
        molde.replaceFirst('{${e.clase}}', e.palabra),
        e.palabra,
        puntos,
        tipo,
      );
    }
  }
}

/// La misma terminación desde la vocal acentuada, o al menos sus vocales.
class Rima extends Recurso {
  const Rima(this.tipo, this.base);

  final TipoRima tipo;
  final double base;

  @override
  Iterable<Propuesta> proponer(Lectura lectura, Saber saber) {
    final esConsonante = tipo == TipoRima.consonante;
    String clave(Sonido s) => esConsonante ? s.consonante : s.asonante;
    final buscada = clave(lectura.sonido);
    final lexico = esConsonante ? saber.porConsonante : saber.porAsonante;
    return _buscar(
      saber,
      tipo: tipo,
      base: base,
      coincide: (s) => clave(s) == buscada,
      lexico: lexico[buscada] ?? const [],
    );
  }
}

/// Esdrújula con esdrújula repitiendo todas las vocales: rápido y acuático.
class RimaEsdrujula extends Recurso {
  const RimaEsdrujula(this.base);

  final double base;

  @override
  Iterable<Propuesta> proponer(Lectura lectura, Saber saber) {
    final suyo = lectura.sonido;
    if (suyo.acentuacion.index < Acentuacion.esdrujula.index) return const [];
    return _buscar(
      saber,
      tipo: TipoRima.asonante,
      base: base,
      coincide: (s) => s.vocalesFinales == suyo.vocalesFinales,
      lexico: saber.porVocales[suyo.vocalesFinales] ?? const [],
    );
  }
}

const recursos = <Recurso>[
  Rima(TipoRima.consonante, 100),
  RimaEsdrujula(85),
  Rima(TipoRima.asonante, 30),
];
