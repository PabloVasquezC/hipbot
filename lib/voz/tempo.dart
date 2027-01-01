/// Encuentra el tempo de una pista y dónde cae el primer golpe de sus compases,
/// oyendo la grabación o los toques del usuario.
///
/// Supone que el tempo no cambia, como en casi toda base hecha en computador.
library;

import 'dart:math';
import 'dart:typed_data';

/// Los tempos en que se rapea un verso por compás. Una base a 140 se siente a
/// 70, con el mismo pulso.
const bpmMinimo = 58.0, bpmMaximo = 116.0;

/// Trae [bpm] al rango en que se rapea, al doble o a la mitad.
double bpmDeRap(double bpm) {
  while (bpm >= bpmMaximo) {
    bpm /= 2;
  }
  while (bpm < bpmMinimo) {
    bpm *= 2;
  }
  return bpm;
}

class Tempo {
  const Tempo(this.bpm, this.primerGolpe, {this.seguro = true});

  final double bpm;

  /// Un segundo en que empieza un compás.
  final double primerGolpe;

  /// Falso si la grabación no deja claro el ritmo.
  final bool seguro;

  double get golpe => 60 / bpm;
}

/// Cuánto suena una grabación en cada milésima, en graves y en agudos.
class Huella {
  Huella._(this.graves, this.agudos, this.nivel, this.empieza, this.termina);

  final Float32List graves, agudos;

  /// El volumen parejo (RMS) de lo que suena.
  final double nivel;

  /// Los segundos en que empieza y termina el sonido.
  final double empieza, termina;

  /// Lee [x], de un solo canal. Deja respirar a la pantalla cada tanto.
  static Future<Huella> de(Float32List x, int hz) async {
    final largo = x.length * 1000 ~/ hz;
    final graves = Float32List(largo), agudos = Float32List(largo);
    double paso(double corte) => 1 - exp(-2 * pi * corte / hz);
    final g = paso(140), a = paso(1800);
    var g1 = 0.0, g2 = 0.0, a1 = 0.0;
    var i = 0;
    for (var ms = 0; ms < largo; ms++) {
      final hasta = (ms + 1) * hz ~/ 1000;
      final cuantas = hasta - i;
      var sumaG = 0.0, sumaA = 0.0;
      for (; i < hasta; i++) {
        final v = x[i];
        g1 += g * (v - g1);
        g2 += g * (g1 - g2);
        a1 += a * (v - a1);
        final alto = v - a1;
        sumaG += g2 * g2;
        sumaA += alto * alto;
      }
      graves[ms] = sumaG / cuantas;
      agudos[ms] = sumaA / cuantas;
      if (ms % 20000 == 19999) await Future<void>.delayed(Duration.zero);
    }

    var total = 0.0;
    for (final v in x) {
      total += v * v;
    }
    final media = total / max(1, x.length);
    // Suena desde que una centésima llega a una milésima parte de lo normal.
    final tramo = max(1, hz ~/ 100), tramos = x.length ~/ tramo;
    bool suena(int t) {
      var suma = 0.0;
      for (var j = t * tramo; j < (t + 1) * tramo; j++) {
        suma += x[j] * x[j];
      }
      return suma / tramo > media * 1e-3;
    }

    var primero = 0, ultimo = tramos - 1;
    while (primero < ultimo && !suena(primero)) {
      primero++;
    }
    while (ultimo > primero && !suena(ultimo)) {
      ultimo--;
    }
    final suenan = max(1, ultimo + 1 - primero) * tramo;
    return Huella._(
      graves,
      agudos,
      sqrt(total / suenan),
      primero / 100,
      (ultimo + 1) / 100,
    );
  }

  double get dura => graves.length / 1000;
}

/// Milésimas por cuadro al buscar el tempo.
const _cuadro = 5;

/// Cuánto entra de nuevo en cada cuadro: los golpes.
Float64List _entradas(List<Float32List> bandas) {
  final n = bandas.first.length ~/ _cuadro;
  final salida = Float64List(n);
  for (final banda in bandas) {
    var media = 1e-12;
    for (final e in banda) {
      media += e / banda.length;
    }
    var previo = 0.0, antes = 0.0;
    for (var i = 0; i < n; i++) {
      var suma = 0.0;
      for (var j = i * _cuadro; j < (i + 1) * _cuadro; j++) {
        suma += banda[j];
      }
      final ahora = log(1 + 30 * suma / _cuadro / media);
      // Contra los dos cuadros de antes, para no contar el temblor del bajo.
      salida[i] += max(0, ahora - max(previo, antes));
      antes = previo;
      previo = ahora;
    }
  }
  var media = 0.0;
  for (final v in salida) {
    media += v / n;
  }
  for (var i = 0; i < n; i++) {
    salida[i] -= media;
  }
  return salida;
}

/// Las partes de un golpe en que se arma el ritmo: de a dos golpes, el golpe, la
/// corchea y la semicorchea.
const _partes = [0.5, 1.0, 2.0, 4.0];

/// Cuánto se repite [x] cada [f] veces por segundo, sumando esas [partes].
double _repite(Float64List x, double f, [List<double> partes = _partes]) {
  var suma = 0.0;
  for (final veces in partes) {
    final giro = 2 * pi * f * veces * _cuadro / 1000;
    final c = cos(giro), s = sin(giro);
    var re = 0.0, im = 0.0, u = 1.0, v = 0.0;
    for (var i = 0; i < x.length; i++) {
      re += x[i] * u;
      im += x[i] * v;
      final w = u * c - v * s;
      v = u * s + v * c;
      u = w;
    }
    suma += re * re + im * im;
  }
  return suma;
}

/// El tempo de una grabación. Con [cerca], lo que marcó el usuario, solo afina
/// ese tempo y ese primer golpe. Null si es muy corta.
Future<Tempo?> detectarTempo(Huella huella, {Tempo? cerca}) async {
  final x = _entradas([huella.graves, huella.agudos]);
  // Con menos no alcanza a repetirse un compás.
  if (x.length * _cuadro < 7500) return null;

  double parecido(int salto) {
    var suma = 0.0;
    for (var i = salto; i < x.length; i++) {
      suma += x[i] * x[i - salto];
    }
    return suma / (x.length - salto);
  }

  final fuerza = parecido(0);
  if (fuerza <= 0) return null;
  final sabidos = <int, double>{};
  // Lo que se parece el sonido a sí mismo [golpes] golpes después.
  double vuelve(double bpm, double golpes) {
    final salto = golpes * 60000 / bpm / _cuadro;
    var mejor = double.negativeInfinity;
    for (var s = salto.round() - 1; s <= salto.round() + 1; s++) {
      mejor = max(mejor, sabidos[s] ??= parecido(s) / fuerza);
    }
    return mejor;
  }

  // En un bucle corto no caben los saltos largos.
  final cabe = 0.7 * x.length * _cuadro / 60000;
  double puntaje(double bpm) =>
      [
        for (final (golpes, peso) in const [
          (0.5, 0.5),
          (1.0, 1.0),
          (2.0, 1.0),
          (4.0, 1.5),
          (8.0, 1.5),
          (16.0, 1.0),
        ])
          if (golpes / bpm < cabe) peso * vuelve(bpm, golpes),
      ].reduce((a, b) => a + b) *
      // Entre dos lecturas parecidas, la más común en el rap.
      exp(-pow(log(bpm / 85) / 0.9, 2));

  final desde = cerca == null ? bpmMinimo : cerca.bpm * 0.97;
  final hasta = cerca == null ? bpmMaximo : cerca.bpm * 1.03;
  final candidatos = <(double, double)>[];
  var vuelta = 0;
  for (var bpm = desde; bpm < hasta; bpm *= 1.002) {
    candidatos.add((puntaje(bpm), bpm));
    if (++vuelta % 25 == 0) await Future<void>.delayed(Duration.zero);
  }
  candidatos.sort((a, b) => b.$1.compareTo(a.$1));
  // Un patrón de a tres se confunde con otro tempo, cuatro tercios más rápido o
  // más lento. Lo delata el platillo: divide el golpe en dos y cuatro, no en tres.
  final distintos = <(double, double)>[];
  for (final (puntos, bpm) in candidatos) {
    if (distintos.length == 4) break;
    if (distintos.any((d) => (d.$2 / bpm - 1).abs() < 0.04)) continue;
    final pares = _repite(x, bpm / 60, const [1, 2, 4]);
    final tercios = _repite(x, bpm / 60, const [1.5, 3, 6]);
    distintos.add((puntos * pares / (pares + tercios + 1e-9), bpm));
  }
  distintos.sort((a, b) => b.$1.compareTo(a.$1));
  final aproximado = distintos.first.$2;

  // Con toda la grabación a la vista, el tempo sale con centésimas.
  final segundos = x.length * _cuadro / 1000;
  double mejorBpm = aproximado, record = -1;
  final paso = 60 / (16 * segundos);
  for (var bpm = aproximado * 0.994; bpm < aproximado * 1.006; bpm += paso) {
    final r = _repite(x, bpm / 60);
    if (r > record) (mejorBpm, record) = (bpm, r);
  }
  // La cima queda entre dos pasos: la da la parábola que pasa por los vecinos.
  final antes = _repite(x, (mejorBpm - paso) / 60);
  final despues = _repite(x, (mejorBpm + paso) / 60);
  final curva = antes - 2 * record + despues;
  if (curva < 0) mejorBpm += paso * (antes - despues) / (2 * curva);
  await Future<void>.delayed(Duration.zero);
  // Casi todas las bases tienen un tempo redondo.
  for (final paso in const [1.0, 0.5]) {
    final redondo = (mejorBpm / paso).round() * paso;
    if ((redondo - mejorBpm).abs() < 0.3 &&
        _repite(x, redondo / 60) > 0.96 * record) {
      mejorBpm = redondo;
      break;
    }
  }

  final (primero, claro) = _primerGolpe(huella, mejorBpm, cerca?.primerGolpe);
  return Tempo(
    mejorBpm,
    primero,
    seguro: cerca != null || claro && vuelve(mejorBpm, 4) > 0.25,
  );
}

/// Dónde empieza el compás, y si quedó claro.
(double, bool) _primerGolpe(Huella huella, double bpm, double? cerca) {
  final golpe = 60000 / bpm;
  final compas = 4 * golpe;
  final n = compas.round();

  // Todos los compases, uno encima de otro: lo que se repite queda nítido.
  Float64List doblar(Float32List banda) {
    var media = 1e-12;
    for (final e in banda) {
      media += e / banda.length;
    }
    final pila = Float64List(n);
    final desde = (huella.empieza * 1000).round();
    final hasta = min(banda.length, (huella.termina * 1000).round());
    final vueltas = max(1, (hasta - desde) / compas);
    for (var i = desde; i < hasta; i++) {
      final lugar = (i % compas * n / compas).floor() % n;
      pila[lugar] += log(1 + 30 * banda[i] / media) / vueltas;
    }
    return pila;
  }

  // Cuánto sube el sonido en cada milésima, mirando [ancho] a cada lado.
  Float64List subidas(Float64List pila, int ancho) {
    final salida = Float64List(n);
    for (var i = 0; i < n; i++) {
      var suma = 0.0;
      for (var j = 0; j < ancho; j++) {
        suma += pila[(i + j) % n] - pila[(i - 1 - j) % n];
      }
      salida[i] = suma / ancho;
    }
    return salida;
  }

  final pilaG = doblar(huella.graves), pilaA = doblar(huella.agudos);
  final graves = subidas(pilaG, 25), agudos = subidas(pilaA, 12);
  double en(Float64List x, double ms) => x[ms.round() % n];

  // El pulso: donde más cosas entran juntas, en los golpes y a la mitad.
  var fase = 0.0, record = double.negativeInfinity;
  final mira = cerca == null ? 0.0 : cerca * 1000 - 70;
  final largo = cerca == null ? golpe / 2 : 140.0;
  for (var f = mira; f < mira + largo; f++) {
    var suma = 0.0;
    for (var k = 0; k < 8; k++) {
      // Con un pulso marcado, solo cuentan sus golpes.
      if (cerca != null && k.isOdd) continue;
      suma += max(0, en(graves, f + k * golpe / 2));
      suma += max(0, en(agudos, f + k * golpe / 2));
    }
    if (suma > record) (fase, record) = (f, suma);
  }
  if (cerca != null) return (fase % compas / 1000, true);

  // El uno se busca entre los ocho medios golpes: bombo en el uno, caja en el
  // dos y en el cuatro. La caja se distingue del platillo porque dura más. Se
  // mira alrededor, porque cada instrumento entra a su manera.
  List<double> cimas(Float64List x) {
    final salida = [
      for (var k = 0; k < 8; k++)
        [for (var d = -15; d <= 15; d++) en(x, fase + k * golpe / 2 + d)]
            .fold(0.0, max),
    ];
    final suma = salida.reduce((p, q) => p + q) + 1e-9;
    return [for (final v in salida) v / suma];
  }

  final g = cimas(subidas(pilaG, 60)), a = cimas(subidas(pilaA, 70));
  double puntos(int k) {
    double bombo(int golpes) => g[(k + 2 * golpes) % 8];
    double caja(int golpes) => a[(k + 2 * golpes) % 8];
    final alComienzo =
        _cerca(huella.empieza * 1000 - fase - k * golpe / 2, compas) < 60;
    return bombo(0) +
        0.4 * bombo(2) -
        0.5 * (bombo(1) + bombo(3)) +
        caja(1) +
        caja(3) -
        0.7 * (caja(0) + caja(2)) +
        // Las bases se exportan casi siempre desde el primer golpe.
        (alComienzo ? 0.35 : 0);
  }

  final orden = [for (var k = 0; k < 8; k++) (puntos(k), k)]
    ..sort((p, q) => q.$1.compareTo(p.$1));
  var primero = (fase + orden.first.$2 * golpe / 2) % compas;
  // Un pelo antes del comienzo también es el comienzo.
  if (primero > compas - 60) primero -= compas;
  return (primero / 1000, orden[0].$1 - orden[1].$1 > 0.08);
}

/// Lo que falta de [x] a un múltiplo de [vuelta].
double _cerca(double x, double vuelta) {
  final resto = x % vuelta;
  return min(resto, vuelta - resto);
}

/// Los toques que hacen falta para marcar un pulso, si algo más dice el tempo.
const toquesMinimos = 8;

/// Los que hacen falta cuando el tempo sale solo de los toques. Con menos, no se
/// sabría cuántos golpes hay hasta la tanda siguiente.
const toquesSinTempo = 16;

/// Lo que se aleja del golpe alguien que marca el pulso, en segundos.
const _temblor = 0.03;

/// El pulso que marcó el usuario tocando en cada golpe, con el uno en el primer
/// toque. [toques] son segundos de la pista. Null si faltan o no son parejos.
///
/// [otras] son tandas marcadas en otras partes de la pista, desde cualquier
/// golpe. Un tempo sacado de pocos segundos se corre a la larga; dos tandas
/// lejanas lo dejan firme.
Tempo? tempoDeToques(
  List<double> toques, [
  List<List<double>> otras = const [],
]) {
  final primera = _contar(toques);
  if (toques.length < toquesMinimos || primera == null) return null;
  final puntos = [
    for (final (i, g) in primera.golpes.indexed) (g.toDouble(), toques[i]),
  ];
  var (salto, cero) = _recta(puntos);
  for (final tanda in otras) {
    final cuenta = _contar(tanda);
    if (cuenta == null) return null;
    // Puede haber tocado al doble o a la mitad que antes.
    final veces = [0.5, 1.0, 2.0].reduce((a, b) {
      double lejos(double v) => (log(cuenta.salto / salto / v)).abs();
      return lejos(a) < lejos(b) ? a : b;
    });
    if ((cuenta.salto / salto / veces - 1).abs() > 0.06) return null;
    final sueltos = [
      for (final (i, g) in cuenta.golpes.indexed)
        (tanda[i] - cero) / salto - g * veces,
    ];
    final corrido = sueltos.reduce((a, b) => a + b) / sueltos.length;
    final unidad = min(1.0, veces);
    final desde = (corrido / unidad).round() * unidad;
    if ((corrido - desde).abs() > 0.4 * unidad) return null;
    for (final (i, g) in cuenta.golpes.indexed) {
      puntos.add((desde + g * veces, tanda[i]));
    }
    (salto, cero) = _recta(puntos);
  }

  final tocado = 60 / salto;
  var bpm = bpmDeRap(tocado);
  final mediaG = puntos.fold(0.0, (a, p) => a + p.$1) / puntos.length;
  final ancho = sqrt(
    puntos.fold(0.0, (a, p) => a + (p.$1 - mediaG) * (p.$1 - mediaG)),
  );
  // El centro de los toques es su punto más firme: se da el uno más cercano.
  final centro = cero + mediaG * salto;
  // El uno cae en el primer toque, y cada cuatro golpes de rap desde ahí.
  final compas = 4 * tocado / bpm;
  final uno = (mediaG / compas).round() * compas;
  // Casi todas las bases tienen un tempo redondo: se acerca a él si los toques
  // no alcanzan a distinguirlos.
  final duda = _temblor / ancho / salto;
  for (final (paso, dudas) in const [(1.0, 3.0), (0.5, 2.0)]) {
    final redondo = (bpm / paso).round() * paso;
    if ((redondo / bpm - 1).abs() < min(0.004, max(0.0002, dudas * duda))) {
      bpm = redondo;
      break;
    }
  }
  return Tempo(bpm, centro + (uno - mediaG) / (compas / 4) * 60 / bpm);
}

/// El número de golpe de cada toque y lo que hay entre golpes. Null si no son
/// parejos.
({List<int> golpes, double salto})? _contar(List<double> toques) {
  if (toques.length < toquesMinimos) return null;
  final saltos = [
    for (var i = 1; i < toques.length; i++) toques[i] - toques[i - 1],
  ]..sort();
  final tipico = saltos[saltos.length ~/ 2];
  if (tipico <= 0.15) return null;
  final golpes = <int>[0];
  for (var i = 1; i < toques.length; i++) {
    // Si se saltó uno, se cuenta igual.
    final van = ((toques[i] - toques[i - 1]) / tipico).round();
    if (van < 1 || van > 4) return null;
    golpes.add(golpes.last + van);
  }
  final (salto, _) = _recta([
    for (final (i, g) in golpes.indexed) (g.toDouble(), toques[i]),
  ]);
  return (golpes: golpes, salto: salto);
}

/// La recta que mejor pasa por los [puntos]: cuánto sube y dónde parte.
(double, double) _recta(List<(double, double)> puntos) {
  var x = 0.0, y = 0.0;
  for (final p in puntos) {
    x += p.$1 / puntos.length;
    y += p.$2 / puntos.length;
  }
  var arriba = 0.0, abajo = 0.0;
  for (final p in puntos) {
    arriba += (p.$1 - x) * (p.$2 - y);
    abajo += (p.$1 - x) * (p.$1 - x);
  }
  final sube = arriba / abajo;
  return (sube, y - x * sube);
}
