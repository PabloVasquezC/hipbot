import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import '../voz/pistas.dart';
import '../voz/voz.dart';
import 'cabina.dart';

Cabina? crearCabina() =>
    globalContext.has('AudioWorkletNode') &&
        web.window.navigator.has('mediaDevices')
    ? CabinaWeb()
    : null;

/// El mismo de la batalla.
const _nivelPista = 0.45;

/// Junta 2048 muestras y las manda con el número de la primera.
const _oreja = '''
registerProcessor('oreja', class extends AudioWorkletProcessor {
  constructor() { super(); this.x = new Float32Array(2048); this.n = 0; }
  process([entrada]) {
    const canal = entrada[0];
    const largo = canal ? canal.length : 128;
    if (canal) this.x.set(canal, this.n);
    this.n += largo;
    if (this.n >= 2048) {
      const x = this.x;
      this.port.postMessage({ cuadro: currentFrame + largo - 2048, x }, [x.buffer]);
      this.x = new Float32Array(2048);
      this.n = 0;
    }
    return true;
  }
});
''';

extension type _Oido(JSObject _) implements JSObject {
  external double get cuadro;
  external JSFloat32Array get x;
}

class CabinaWeb implements Cabina {
  web.AudioContext? _audio;
  web.MediaStream? _microfono;
  var _entrada = 0.0;
  final _pistas = <Pista, web.AudioBuffer>{};
  final _suenan = <web.AudioBufferSourceNode>{};
  var _cerrada = false;

  @override
  AlOir? alOir;

  @override
  double get ahora => _audio?.currentTime ?? 0;

  @override
  double get hz => _audio?.sampleRate ?? 48000;

  double _dato(JSObject de, String nombre) {
    final valor = de.getProperty<JSAny?>(nombre.toJS);
    if (!valor.isA<JSNumber>()) return 0;
    final segundos = (valor! as JSNumber).toDartDouble;
    return segundos > 0 && segundos < 1 ? segundos : 0;
  }

  @override
  double get salida {
    final audio = _audio;
    if (audio == null) return 0;
    final dicha = _dato(audio, 'outputLatency');
    return dicha > 0 ? dicha : _dato(audio, 'baseLatency');
  }

  // Safari no dice cuánto demora el micrófono: unas dos centésimas.
  @override
  double get vuelta => salida + (_entrada > 0 ? _entrada : 0.02);

  @override
  Future<void> abrir() async {
    final audio = _audio ??= web.AudioContext();
    // Sin esperarlo: dentro del toque hay que pedir también el micrófono.
    final despierta = audio.resume().toDart;
    if (_microfono == null) {
      final web.MediaStream microfono;
      try {
        // Sin los arreglos para llamadas: cortan la voz y bajan la pista. Si el
        // micrófono alcanza a oír la pista, al otro le llega sobre el mismo golpe.
        microfono = await web.window.navigator.mediaDevices
            .getUserMedia(
              web.MediaStreamConstraints(
                audio: web.MediaTrackConstraints(
                  echoCancellation: false.toJS,
                  noiseSuppression: false.toJS,
                  autoGainControl: false.toJS,
                ),
              ),
            )
            .toDart;
      } catch (e) {
        final nombre = e.toString();
        throw FallaDeVoz(
          nombre.contains('NotFound') ? Falla.microfono : Falla.permiso,
        );
      }
      if (_cerrada) {
        _soltar(microfono);
        return;
      }
      _microfono = microfono;
      final canal = microfono.getAudioTracks().toDart.first;
      _entrada = _dato(canal.getSettings(), 'latency');
      final modulo = web.URL.createObjectURL(
        web.Blob(
          [_oreja.toJS].toJS,
          web.BlobPropertyBag(type: 'text/javascript'),
        ),
      );
      await audio.audioWorklet.addModule(modulo).toDart;
      web.URL.revokeObjectURL(modulo);
      final oreja = web.AudioWorkletNode(audio, 'oreja');
      oreja.port.onmessage = ((web.MessageEvent e) {
        final oido = e.data! as _Oido;
        alOir?.call(oido.cuadro / hz, oido.x.toDart, hz);
      }).toJS;
      audio.createMediaStreamSource(microfono).connect(oreja);
      // Safari solo lo hace andar si llega al parlante; no suena, porque no
      // entrega nada.
      oreja.connect(audio.destination);
    }
    await despierta.timeout(const Duration(seconds: 3), onTimeout: () => null);
  }

  @override
  Future<void> cargar(Pista pista) async {
    if (_pistas.containsKey(pista)) return;
    final datos = await rootBundle.load('assets/${pista.archivo}');
    final bytes = datos.buffer.asUint8List(
      datos.offsetInBytes,
      datos.lengthInBytes,
    );
    final audio = _audio ??= web.AudioContext();
    _pistas[pista] = await audio
        .decodeAudioData(Uint8List.fromList(bytes).buffer.toJS)
        .toDart;
  }

  @override
  void poner(Pista pista, double cuando) {
    final sonido = _pistas[pista]!;
    final (desde, hasta) = pista.bucle(sonido.duration);
    final tarde = max(0.0, ahora + 0.02 - cuando);
    _conectar(sonido, _nivelPista * pista.nivel)
      ..loop = true
      ..loopStart = desde
      ..loopEnd = hasta
      ..start(cuando + tarde, pista.primerGolpe + tarde);
  }

  web.AudioBufferSourceNode _conectar(web.AudioBuffer sonido, double nivel) {
    final audio = _audio!;
    final ganancia = audio.createGain()..connect(audio.destination);
    ganancia.gain.value = nivel;
    final fuente = audio.createBufferSource()
      ..buffer = sonido
      ..connect(ganancia);
    fuente.onended = ((web.Event _) {
      _suenan.remove(fuente);
      ganancia.disconnect();
    }).toJS;
    _suenan.add(fuente);
    return fuente;
  }

  @override
  void sonar(Float32List x, double cuando, {double fuerza = 1}) {
    final audio = _audio;
    if (audio == null || x.isEmpty) return;
    final tarde = max(0.0, audio.currentTime + 0.01 - cuando);
    if (tarde * hz >= x.length) return;
    final sonido = audio.createBuffer(1, x.length, hz)
      ..copyToChannel(x.toJS, 0);
    _conectar(sonido, fuerza).start(cuando + tarde, tarde);
  }

  @override
  void parar() {
    for (final fuente in _suenan.toList()) {
      try {
        fuente.stop();
      } catch (e) {
        debugPrint('Ya no sonaba: $e');
      }
    }
    _suenan.clear();
  }

  static void _soltar(web.MediaStream microfono) {
    for (final canal in microfono.getTracks().toDart) {
      canal.stop();
    }
  }

  @override
  Future<void> cerrar() async {
    _cerrada = true;
    alOir = null;
    parar();
    if (_microfono case final m?) _soltar(m);
    _microfono = null;
    final audio = _audio;
    _audio = null;
    if (audio != null) await audio.close().toDart;
  }
}
