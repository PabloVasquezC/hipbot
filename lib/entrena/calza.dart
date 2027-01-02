/// El juego de calzar: los retos llegan por la pista como en Guitar Hero y hay
/// que cumplirlos hablando, justo cuando tocan la línea.
library;

import 'dart:math';

import '../cerebro/fonetica.dart';
import 'retos.dart';

enum Nivel {
  facil('Fácil', cada: 2, grupo: 2, grupos: 4, recursos: 1, pausa: 2, vista: 3),
  medio(
    'Medio',
    cada: 1,
    grupo: 2,
    grupos: 8,
    recursos: 2,
    pausa: 2,
    vista: 2.5,
  ),
  dificil(
    'Difícil',
    cada: 0.5,
    grupo: 4,
    grupos: 6,
    recursos: 1,
    pausa: 1,
    vista: 2,
  );

  const Nivel(
    this.nombre, {
    required this.cada,
    required this.grupo,
    required this.grupos,
    required this.recursos,
    required this.pausa,
    required this.vista,
  });

  final String nombre;

  /// Cada cuántos compases llega una terminación.
  final double cada;

  /// Cuántas veces seguidas se pide la misma, para que de verdad rimen entre sí.
  final int grupo;

  /// Cuántas terminaciones distintas hay.
  final int grupos;

  /// Cada cuántos grupos llega un recurso.
  final int recursos;

  /// Los compases que hay para pensar un recurso.
  final double pausa;

  /// Con cuántos compases de anticipo se ve venir.
  final double vista;
}

/// Qué retos llegan.
enum Practica {
  todo('De todo'),
  terminaciones('Rimas'),
  recursos('Recursos');

  const Practica(this.nombre);

  final String nombre;
}

/// Con qué nombre guarda el perfil el récord de cada combinación.
String marcaDeCalza(Nivel nivel, Practica practica) =>
    'calza-${nivel.name}${practica == Practica.todo ? '' : '-${practica.name}'}';

/// Un reto que llega a la línea.
class Nota {
  Nota(this.reto, this.compas);

  final Reto reto;

  /// El momento en que toca la línea, en compases desde que empieza.
  final double compas;

  /// Con qué se cumplió, o null.
  Calce? calce;
  var aTiempo = false;
  var puntos = 0;

  /// Cuándo se resolvió, en compases.
  double? resuelta;
  bool get calzada => calce != null;
  bool get perdida => resuelta != null && !calzada;
}

/// Hasta cuántos segundos de su golpe una palabra está a tiempo. El
/// reconocimiento entrega las palabras a saltos: no se puede pedir más.
const _holgura = 0.35;

const puntosATiempo = 1;
const puntosPorRecurso = 5;
const puntosPorRima = 3;
const puntosPorCasi = 2;

class JuegoDeCalzar {
  JuegoDeCalzar(
    this.nivel, {
    this.practica = Practica.todo,
    required this.segundosPorCompas,
    required this.tildar,
    required this.hablando,
    double? demora,
    Random? azar,
  }) : demora = hablando ? demora ?? 0.5 : 0 {
    final sorteo = azar ?? Random();
    notas = _armar(sorteo);
  }

  List<Nota> _armar(Random azar) {
    final rimas = [...terminaciones[nivel]!]..shuffle(azar);
    final familias = [
      for (final f in recursosDelJuego[nivel]!) [...f]..shuffle(azar),
    ]..shuffle(azar);
    final salida = <Nota>[];
    // La rima cae en el cuarto golpe, como en la batalla. Con dos por compás,
    // también en el segundo.
    var compas = 0.75;
    void sumar(Reto reto, double pausa) =>
        salida.add(Nota(reto, compas += pausa));
    var familia = 0;
    void recurso() {
      final n = familia++;
      final suya = familias[n % familias.length];
      sumar(suya[n ~/ familias.length % suya.length], nivel.pausa);
    }

    if (practica == Practica.recursos) {
      for (var i = 0; i < nivel.grupos + 4; i++) {
        recurso();
      }
      return salida;
    }
    for (var g = 0; g < nivel.grupos; g++) {
      for (var i = 0; i < nivel.grupo; i++) {
        // Al cambiar de rima rápido hace falta un respiro.
        sumar(
          rimas[g % rimas.length],
          i == 0 ? max(1, nivel.cada) : nivel.cada,
        );
      }
      if (practica == Practica.todo && (g + 1) % nivel.recursos == 0) {
        recurso();
      }
    }
    return salida;
  }

  final Nivel nivel;
  final Practica practica;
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
  /// midiendo con las que calzan, y sirve para empezar la partida siguiente.
  double demora;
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
  double _margen(Nota n) => n.reto is Recurso
      ? min(2, nivel.pausa * segundosPorCompas * 0.6)
      : (nivel.cada * segundosPorCompas * 0.6).clamp(0.9, 1.6);

  /// Cuántos segundos después de la línea una nota todavía se puede calzar.
  double espera(Nota n) => _margen(n) + demora;

  /// Revisa todo lo oído hasta ahora. [llegadas] dice en qué compás llegó cada
  /// una de las [oidas]. Las que ya calzaron no se vuelven a usar.
  void oir(List<String> oidas, List<double> llegadas) {
    final ps = <String>[], lugares = <int>[];
    for (final (i, oida) in oidas.indexed) {
      for (final p in palabras(oida)) {
        ps.add(tildar(p));
        lugares.add(i);
      }
    }
    for (var j = 0; j < ps.length; j++) {
      if (_lugares.contains(lugares[j])) continue;
      if (_calzar(ps, j, llegadas[lugares[j]])) _lugares.add(lugares[j]);
    }
  }

  bool _calzar(List<String> ps, int i, double llegada) {
    if (_dichas.contains(ps[i])) return false;
    Nota? mejor;
    Calce? calce;
    var cerca = double.infinity;
    for (final n in notas) {
      if (n.resuelta != null) continue;
      final lejos = ((llegada - n.compas) * segundosPorCompas - demora).abs();
      if (lejos > _margen(n) || lejos >= cerca) continue;
      final suyo = n.reto.juzgar(ps, i);
      if (suyo == null) continue;
      (mejor, calce, cerca) = (n, suyo, lejos);
    }
    if (mejor == null) return false;
    _dichas.add(ps[i]);
    racha++;
    mejorRacha = max(mejorRacha, racha);
    final aTiempo = cerca <= _holgura;
    final base = mejor.reto is Recurso
        ? puntosPorRecurso
        : calce!.pleno
        ? puntosPorRima
        : puntosPorCasi;
    mejor
      ..calce = calce
      ..aTiempo = aTiempo
      ..resuelta = llegada
      ..puntos = (base + (aTiempo ? puntosATiempo : 0)) * multiplicador;
    puntos += mejor.puntos;
    if (hablando) {
      _demoras.add((llegada - mejor.compas) * segundosPorCompas);
      final ultimas = _demoras.skip(max(0, _demoras.length - 5)).toList()
        ..sort();
      demora = ultimas[ultimas.length ~/ 2].clamp(0.0, 1.2);
    }
    return true;
  }

  /// Da por perdidas las notas que ya no se alcanzan. Devuelve si hubo alguna.
  bool pasar(double compas) {
    var hubo = false;
    for (final n in notas) {
      if (n.resuelta != null) continue;
      if ((compas - n.compas) * segundosPorCompas <= espera(n)) continue;
      n.resuelta = compas;
      racha = 0;
      hubo = true;
    }
    return hubo;
  }
}
