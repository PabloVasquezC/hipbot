/// El juego de calzar terminaciones: llegan por la pista como en Guitar Hero y
/// hay que decir una palabra que rime cuando tocan la línea.
library;

import 'dart:math';

import '../cerebro/fonetica.dart';
import '../cerebro/pares.dart';
import '../cerebro/rimario.dart';

/// Cómo termina la palabra que se pide.
class Terminacion {
  Terminacion(this.texto, String ejemplos) : ejemplos = ejemplos.split(' ');

  /// Sin guion: «ado».
  final String texto;
  final List<String> ejemplos;

  late final Sonido sonido = analizar(ejemplos.first);

  /// Su color y su carril: la vocal del golpe de voz.
  late final Timbre timbre = Timbre.values.byName(
    sonido.vocales[sonido.tonica],
  );

  /// Cómo calza [palabra], ya con sus tildes, o null si no calza. La asonante
  /// pide también el golpe de voz en el mismo lugar.
  TipoRima? calza(String palabra) {
    if (atonas.contains(palabra) || sinMarcas(palabra) == sinMarcas(texto)) {
      return null;
    }
    final suyo = analizar(palabra);
    if (suyo.vocales.isEmpty) return null;
    if (suyo.consonante == sonido.consonante) return TipoRima.consonante;
    return suyo.asonante == sonido.asonante &&
            suyo.acentuacion == sonido.acentuacion
        ? TipoRima.asonante
        : null;
  }
}

/// Las terminaciones de cada nivel, con palabras que las cumplen.
final terminaciones = {
  Nivel.facil: [
    Terminacion('ado', 'cansado callado pecado'),
    Terminacion('ido', 'sonido latido perdido'),
    Terminacion('ente', 'valiente gente frente'),
    Terminacion('ón', 'canción corazón razón'),
    Terminacion('ar', 'ganar soñar lugar'),
    Terminacion('ero', 'dinero obrero sincero'),
    Terminacion('ía', 'alegría poesía día'),
    Terminacion('or', 'amor calor valor'),
    Terminacion('ura', 'locura altura cultura'),
    Terminacion('ada', 'mirada nada parada'),
    Terminacion('ento', 'viento momento talento'),
    Terminacion('illo', 'brillo cuchillo bolsillo'),
    Terminacion('oso', 'famoso hermoso peligroso'),
    Terminacion('ad', 'verdad ciudad libertad'),
    Terminacion('uda', 'duda ayuda desnuda'),
  ],
  Nivel.medio: [
    Terminacion('alle', 'calle detalle valle'),
    Terminacion('ombre', 'hombre nombre asombre'),
    Terminacion('undo', 'mundo segundo profundo'),
    Terminacion('orte', 'norte corte deporte'),
    Terminacion('igo', 'amigo castigo testigo'),
    Terminacion('ego', 'juego fuego ciego'),
    Terminacion('ista', 'artista pista vista'),
    Terminacion('ora', 'ahora hora señora'),
    Terminacion('anza', 'confianza lanza esperanza'),
    Terminacion('erra', 'tierra guerra sierra'),
    Terminacion('ina', 'esquina rutina cocina'),
    Terminacion('ante', 'elegante diamante gigante'),
    Terminacion('ucho', 'mucho lucho escucho'),
    Terminacion('ela', 'escuela abuela novela'),
    Terminacion('oche', 'noche coche derroche'),
    Terminacion('ío', 'río frío vacío'),
    Terminacion('unto', 'punto junto asunto'),
    Terminacion('aña', 'montaña hazaña maraña'),
  ],
  Nivel.dificil: [
    Terminacion('ático', 'acuático fanático dramático'),
    Terminacion('ónico', 'icónico irónico electrónico'),
    Terminacion('ística', 'artística mística estadística'),
    Terminacion('ético', 'poético atlético magnético'),
    Terminacion('ótico', 'robótico exótico caótico'),
    Terminacion('órico', 'histórico eufórico teórico'),
    Terminacion('estro', 'maestro nuestro secuestro'),
    Terminacion('ujo', 'lujo dibujo brujo'),
    Terminacion('arco', 'barco marco charco'),
    Terminacion('isco', 'disco risco mordisco'),
    Terminacion('erso', 'verso universo disperso'),
    Terminacion('ugo', 'jugo verdugo yugo'),
  ],
};

enum Nivel {
  facil('Fácil', cada: 2, grupo: 2, notas: 12, vista: 3),
  medio('Medio', cada: 1, grupo: 2, notas: 20, vista: 2.5),
  dificil('Difícil', cada: 0.5, grupo: 4, notas: 32, vista: 2);

  const Nivel(
    this.nombre, {
    required this.cada,
    required this.grupo,
    required this.notas,
    required this.vista,
  });

  final String nombre;

  /// Cada cuántos compases llega una terminación.
  final double cada;

  /// Cuántas veces seguidas se pide la misma, para que de verdad rimen entre sí.
  final int grupo;
  final int notas;

  /// Con cuántos compases de anticipo se ve venir.
  final double vista;

  /// Con qué nombre guarda su récord el perfil.
  String get marca => 'calza-$name';
}

/// Una terminación que llega a la línea.
class Nota {
  Nota(this.terminacion, this.compas);

  final Terminacion terminacion;

  /// El momento en que toca la línea, en compases desde que empieza.
  final double compas;

  /// La palabra con que se calzó, o null.
  String? palabra;
  TipoRima? tipo;
  var aTiempo = false;

  /// Cuándo se resolvió, en compases.
  double? resuelta;
  bool get calzada => palabra != null;
  bool get perdida => resuelta != null && !calzada;
}

/// Hasta cuántos segundos de su golpe una palabra está a tiempo. El
/// reconocimiento entrega las palabras a saltos: no se puede pedir más.
const _holgura = 0.35;

const puntosATiempo = 1;
const _puntosPorTipo = {TipoRima.consonante: 3, TipoRima.asonante: 2};

class JuegoDeCalzar {
  JuegoDeCalzar(
    this.nivel, {
    required this.segundosPorCompas,
    required this.tildar,
    required this.hablando,
    Random? azar,
  }) : _demora = hablando ? 0.5 : 0 {
    final sorteo = [...terminaciones[nivel]!]..shuffle(azar);
    notas = [
      for (var i = 0; i < nivel.notas; i++)
        // La rima cae en el cuarto golpe, como en la batalla. Con dos por
        // compás, también en el segundo.
        Nota(
          sorteo[i ~/ nivel.grupo % sorteo.length],
          1 + (i + 1) * nivel.cada - 0.25,
        ),
    ];
  }

  final Nivel nivel;
  final double segundosPorCompas;
  final Tildar tildar;
  final bool hablando;
  late final List<Nota> notas;

  var puntos = 0;
  var racha = 0;
  var mejorRacha = 0;

  /// Las palabras ya usadas: por su lugar en lo oído y por cómo se escriben.
  final _lugares = <int>{};
  final _dichas = <String>{};

  /// Lo que demora el micrófono en entregar una palabra, en segundos. Se va
  /// midiendo con las que calzan.
  double _demora;
  final _demoras = <double>[];

  int get compases => notas.last.compas.ceil() + 1;
  int get calzadas => notas.where((n) => n.calzada).length;
  int get aTiempo => notas.where((n) => n.aTiempo).length;
  Nota? get siguiente => notas.where((n) => n.resuelta == null).firstOrNull;

  /// Cuánto se multiplican los puntos según la racha.
  int get multiplicador => min(3, 1 + racha ~/ 5);

  int get estrellas => switch (calzadas / notas.length) {
    >= 0.9 => 3,
    >= 0.6 => 2,
    >= 0.3 => 1,
    _ => 0,
  };

  /// Cuánto puede alejarse una palabra de su nota, en segundos.
  double get _margen => (nivel.cada * segundosPorCompas * 0.6).clamp(0.9, 1.6);

  /// Revisa todo lo oído hasta ahora. [llegadas] dice en qué compás llegó cada
  /// una de las [oidas]. Las que ya calzaron no se vuelven a usar.
  void oir(List<String> oidas, List<double> llegadas) {
    for (final (i, oida) in oidas.indexed) {
      if (_lugares.contains(i)) continue;
      final palabra = palabras(oida).lastOrNull;
      if (palabra == null) continue;
      if (_calzar(tildar(palabra), llegadas[i])) _lugares.add(i);
    }
  }

  bool _calzar(String palabra, double llegada) {
    if (_dichas.contains(palabra)) return false;
    Nota? mejor;
    TipoRima? tipo;
    var cerca = _margen;
    for (final n in notas) {
      if (n.resuelta != null) continue;
      final lejos = ((llegada - n.compas) * segundosPorCompas - _demora).abs();
      if (lejos > cerca) continue;
      final suyo = n.terminacion.calza(palabra);
      if (suyo == null) continue;
      (mejor, tipo, cerca) = (n, suyo, lejos);
    }
    if (mejor == null) return false;
    _dichas.add(palabra);
    mejor
      ..palabra = palabra
      ..tipo = tipo
      ..aTiempo = cerca <= _holgura
      ..resuelta = llegada;
    racha++;
    mejorRacha = max(mejorRacha, racha);
    puntos +=
        (_puntosPorTipo[tipo]! + (mejor.aTiempo ? puntosATiempo : 0)) *
        multiplicador;
    if (hablando) {
      _demoras.add((llegada - mejor.compas) * segundosPorCompas);
      final ultimas = _demoras.skip(max(0, _demoras.length - 5)).toList()
        ..sort();
      _demora = ultimas[ultimas.length ~/ 2].clamp(0.0, 1.2);
    }
    return true;
  }

  /// Da por perdidas las notas que ya no se alcanzan. Devuelve si hubo alguna.
  bool pasar(double compas) {
    var hubo = false;
    for (final n in notas) {
      if (n.resuelta != null) continue;
      final van = (compas - n.compas) * segundosPorCompas;
      if (van <= _margen + _demora) break;
      n.resuelta = compas;
      racha = 0;
      hubo = true;
    }
    return hubo;
  }
}
