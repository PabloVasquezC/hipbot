/// Recursos literarios. Cada uno propone respuestas y el cerebro elige la mejor.
///
/// Para sumar antítesis, calambur o anagrama: crear una clase que extienda
/// [Recurso] y agregarla a [recursos].
library;

import 'dart:math';

import 'fonetica.dart';
import 'temas.dart';

/// Lo que el cerebro entendió de la línea del usuario.
class Lectura {
  const Lectura({
    required this.texto,
    required this.palabraFinal,
    required this.sonido,
    required this.cierre,
    required this.silabas,
    required this.crisis,
  });

  /// La línea limpia, con las tildes repuestas.
  final String texto;
  final String palabraFinal;
  final Sonido sonido;

  /// Las últimas vocales y el acento, que la respuesta tiene que repetir.
  final Cierre cierre;

  /// Largo del verso en sílabas métricas.
  final int silabas;

  /// El usuario habla de hacerse daño: aquí no se rima.
  final bool crisis;
}

class Propuesta {
  /// Un remate, que ya viene escrito entero.
  Propuesta.remate(Remate r, this.puntos, this.rima)
    : palabraFinal = r.palabraFinal,
      sonido = r.sonido,
      cierre = r.cierre,
      molde = null,
      apertura = null,
      _texto = r.texto;

  /// La frase con hueco [m] rellenada con [e], detrás de la [apertura] si hay.
  Propuesta.molde(Molde m, Entrada e, this.puntos, this.rima, [this.apertura])
    : palabraFinal = e.palabra,
      sonido = e.sonido,
      cierre = m.cierreCon(e),
      molde = m.texto,
      _texto = null;

  final String palabraFinal;
  final Sonido sonido;
  final Cierre cierre;
  final double puntos;
  final TipoRima rima;

  /// La frase con hueco de la que salió, o null si es un remate.
  final String? molde;

  /// El comienzo que nombra el tema de la batalla.
  final String? apertura;
  final String? _texto;

  // Se proponen miles y se dicen pocas: la frase se arma al pedirla.
  late final String texto =
      _texto ??
      [
        ?apertura,
        molde!.replaceFirst(RegExp(r'\{\w+\}'), palabraFinal),
      ].join(' ');
}

typedef Remate = ({
  String texto,
  String palabraFinal,
  Sonido sonido,
  Cierre cierre,
});
typedef Entrada = ({String palabra, String clase, int puesto, Sonido sonido});

/// Una frase con hueco al final: «hoy no te salva ni el {nm}».
class Molde {
  Molde(this.texto) : clase = RegExp(r'\{(\w+)\}').firstMatch(texto)![1]! {
    final antes = palabras(texto.substring(0, texto.indexOf('{')));
    _previa = antes.last;
    final vocales = vocalesDeVerso(antes, cierra: false);
    _vocales = vocales.sublist(max(0, vocales.length - 3));
  }

  final String texto;
  final String clase;
  late final String _previa;
  late final List<String> _vocales;

  Cierre cierreCon(Entrada e) {
    final suyas = e.sonido.vocales;
    // Una palabra larga trae sola todas las vocales que se comparan.
    if (suyas.length > 3) return Cierre.con(e.sonido, suyas);
    if (e.sonido.tonica > 0 && seUnen(_previa, e.palabra)) {
      return Cierre.con(e.sonido, [
        ..._vocales.take(_vocales.length - 1),
        ...suyas,
      ]);
    }
    return Cierre.con(e.sonido, [..._vocales, ...suyas]);
  }
}

/// Los versos y palabras del bot, ordenados por cómo riman.
class Saber {
  final List<Remate> remates = [];
  final Map<String, List<Molde>> moldes = {};

  /// Los moldes que van detrás de una apertura.
  final Map<String, List<Molde>> colas = {};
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
      yield Propuesta.remate(r, base + 30, tipo);
    }
  }
  for (final e in lexico) {
    // Las palabras menos comunes pierden puntos de a poco.
    final puntos = base - min(14, e.puesto / 90);
    for (final molde in saber.moldes[e.clase] ?? const <Molde>[]) {
      yield Propuesta.molde(molde, e, puntos, tipo);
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

/// Lo que el bot sabe decir de un [Motivo], ordenado para buscar rimas.
class SaberDeMotivo {
  SaberDeMotivo(this.motivo, this.remates, this.entradas);

  final Motivo motivo;
  final List<Remate> remates;
  final List<Entrada> entradas;
}

/// Versos que hablan de un motivo, con la misma rima que daría [Rima].
class RimaConMotivo extends Recurso {
  const RimaConMotivo(this.tema, this.apertura);

  final SaberDeMotivo tema;

  /// Con cuál de sus aperturas empiezan los versos armados.
  final String apertura;

  /// Hablar del motivo vale más que la rima consonante, y menos que respetar
  /// las vocales y el acento del usuario.
  static const _base = 180.0;

  @override
  Iterable<Propuesta> proponer(Lectura lectura, Saber saber) sync* {
    final suyo = lectura.sonido;
    final esdrujula = suyo.acentuacion.index >= Acentuacion.esdrujula.index;
    TipoRima? tipo(Sonido s) {
      if (s.consonante == suyo.consonante) return TipoRima.consonante;
      final asonante =
          s.asonante == suyo.asonante ||
          esdrujula && s.vocalesFinales == suyo.vocalesFinales;
      return asonante ? TipoRima.asonante : null;
    }

    double base(TipoRima t) => t == TipoRima.consonante ? _base + 70 : _base;

    for (final r in tema.remates) {
      if (tipo(r.sonido) case final t?) {
        yield Propuesta.remate(r, base(t) + 40, t);
      }
    }
    for (final e in tema.entradas) {
      if (tipo(e.sonido) case final t?) {
        for (final m in saber.moldes[e.clase] ?? const <Molde>[]) {
          yield Propuesta.molde(m, e, base(t) + 20, t);
        }
        // «Desde mi barco te quito el barco» no.
        if (palabras(apertura).contains(e.palabra)) continue;
        for (final m in saber.colas[e.clase] ?? const <Molde>[]) {
          yield Propuesta.molde(m, e, base(t) + 30, t, apertura);
        }
      }
    }
    final comunes = {
      ...?saber.porConsonante[suyo.consonante],
      ...?saber.porAsonante[suyo.asonante],
      if (esdrujula) ...?saber.porVocales[suyo.vocalesFinales],
    };
    for (final e in comunes) {
      final t = tipo(e.sonido)!;
      var puntos = base(t) - min(14, e.puesto / 90);
      // «Tu rima trajo» queda en el aire: mejor un nombre, si lo hay.
      if (const {'v3', 'vi', 'vp'}.contains(e.clase)) puntos -= 80;
      for (final m in saber.colas[e.clase] ?? const <Molde>[]) {
        yield Propuesta.molde(m, e, puntos, t, apertura);
      }
    }
  }
}
