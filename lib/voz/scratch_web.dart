/// El sonido del vinilo cuando el usuario lo mueve con la mano.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Cuánta pista se puede recorrer hacia cada lado, en segundos.
const _alcance = 6;

class Scratch {
  Scratch(this._audio) {
    unawaited(_armar());
  }

  final web.AudioContext _audio;
  web.AudioWorkletNode? _nodo;
  List<Float32List>? _muestra;

  Future<void> _armar() async {
    try {
      await _audio.audioWorklet.addModule('scratch.js').toDart;
      _nodo = web.AudioWorkletNode(
        _audio,
        'scratch',
        web.AudioWorkletNodeOptions(
          numberOfInputs: 0,
          outputChannelCount: [2.toJS].toJS,
        ),
      )..connect(_audio.destination);
    } catch (e) {
      debugPrint('Aquí no se puede scratchear: $e');
    }
  }

  bool get listo => _nodo != null;

  /// La mano cae en el segundo [van] de [sonido], que se repite entre [desde] y
  /// [hasta] y sonaba a [velocidad].
  void agarrar(
    web.AudioBuffer sonido, {
    required double van,
    required double desde,
    required double hasta,
    required double velocidad,
    required double nivel,
  }) {
    final hz = sonido.sampleRate;
    final inicio = (desde * hz).round();
    final largo = min((hasta * hz).round(), sonido.length) - inicio;
    final lado = (_alcance * hz).round();
    final entero = largo <= 2 * lado;
    final lugar = (van * hz).round() - inicio;
    final primero = entero ? 0 : lugar - lado;
    final trozo = entero ? largo : 2 * lado;
    _tomar(
      [
        for (var c = 0; c < min(2, sonido.numberOfChannels); c++)
          _copiar(
            sonido.getChannelData(c).toDart,
            inicio,
            largo,
            primero,
            trozo,
          ),
      ],
      desde: lugar - primero,
      velocidad: velocidad,
      nivel: nivel,
    );
  }

  /// [trozo] muestras desde [primero], dando la vuelta donde la pista se repite.
  static Float32List _copiar(
    Float32List x,
    int inicio,
    int largo,
    int primero,
    int trozo,
  ) {
    final salida = Float32List(trozo);
    var hecho = 0;
    while (hecho < trozo) {
      final de = (primero + hecho) % largo;
      final n = min(largo - de, trozo - hecho);
      salida.setRange(hecho, hecho + n, x, inicio + de);
      hecho += n;
    }
    return salida;
  }

  /// Para los videos, que no dejan tocar su audio: se scratchea una voz propia.
  void agarrarVoz(double nivel) {
    final voz = _muestra ??= [_ah(_audio.sampleRate)];
    _tomar(voz, desde: 0, velocidad: 0, nivel: nivel);
  }

  void _tomar(
    List<Float32List> canales, {
    required int desde,
    required double velocidad,
    required double nivel,
  }) => _nodo?.port.postMessage(
    JSObject()
      ..['canales'] = [for (final c in canales) c.toJS].toJS
      ..['desde'] = desde.toJS
      ..['velocidad'] = velocidad.toJS
      ..['nivel'] = nivel.toJS,
  );

  /// Dónde va la mano: a cuántos segundos de grabación de donde agarró.
  void girar(double segundos) =>
      _nodo?.port.postMessage(JSObject()..['segundos'] = segundos.toJS);

  void soltar() => _nodo?.port.postMessage(JSObject()..['soltar'] = true.toJS);
}

/// Un «¡ah!» con ataque de aire, como los que usan los DJ: los armónicos de una
/// voz con las resonancias de la a. Dura media vuelta del vinilo.
Float32List _ah(double hz) {
  const resonancias = [
    (730.0, 90.0, 1.0),
    (1090.0, 110.0, 0.6),
    (2440.0, 160.0, 0.3),
  ];
  final salida = Float32List((0.9 * hz).round());
  final azar = Random(3);
  for (var n = 1; n * 140 < 4200; n++) {
    var fuerza = 0.0;
    for (final (centro, ancho, peso) in resonancias) {
      final lejos = (n * 140 - centro) / ancho;
      fuerza += peso / (1 + lejos * lejos);
    }
    for (var i = 0; i < salida.length; i++) {
      final t = i / hz;
      // La voz baja un poco, como al terminar de gritar.
      salida[i] += fuerza * sin(2 * pi * n * (140 * t - 18 * t * t));
    }
  }
  var tope = 0.0;
  for (var i = 0; i < salida.length; i++) {
    final t = i / hz;
    final aire = (azar.nextDouble() * 2 - 1) * 1.2 * exp(-t * 30);
    salida[i] =
        (salida[i] * min(1, t / 0.03) + aire) *
        min(1, t / 0.002) *
        min(1, (0.9 - t) / 0.35);
    tope = max(tope, salida[i].abs());
  }
  for (var i = 0; i < salida.length; i++) {
    salida[i] /= tope;
  }
  return salida;
}
