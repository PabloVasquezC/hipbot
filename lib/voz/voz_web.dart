/// La voz en el navegador, sin plugins: Web Audio repite la base sin cortes y
/// deja bajarle el volumen también en iPhone, donde <audio> no obedece.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import 'voz.dart';

Voz crearVoz() => VozWeb();

class VozWeb implements Voz {
  web.AudioContext? _audio;
  web.GainNode? _ganancia;
  web.AudioBuffer? _grabacion;
  web.AudioBufferSourceNode? _base;
  var _inicioBase = 0.0;
  var _quiereBase = false;
  var _volumen = Volumen.libre;

  /// Se guarda porque Chrome pierde el aviso final de una frase sin dueño.
  web.SpeechSynthesisUtterance? _frase;
  Completer<void>? _dicho;

  web.SpeechRecognition? _oido;
  Completer<String?>? _verso;
  var _oidoHasta = '';
  Timer? _silencio;

  static JSFunction? get _reconocedor {
    for (final nombre in ['SpeechRecognition', 'webkitSpeechRecognition']) {
      final clase = globalContext[nombre];
      if (clase.isA<JSFunction>()) return clase as JSFunction;
    }
    return null;
  }

  @override
  bool get puedeEscuchar => _reconocedor != null;

  // La base

  @override
  Future<void> sonarBase() async {
    _quiereBase = true;
    try {
      final audio = _audio ??= web.AudioContext();
      // Va antes de cualquier espera: solo vale mientras dura el toque.
      unawaited(audio.resume().toDart);
      if (_grabacion == null) {
        final datos = await rootBundle.load('assets/sonido/base.wav');
        // Se copia porque decodificar deja inservible el original.
        final copia = Uint8List.fromList(
          datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes),
        );
        _grabacion = await audio.decodeAudioData(copia.buffer.toJS).toDart;
      }
      if (!_quiereBase || _base != null) return;
      final ganancia = _ganancia ??= audio.createGain()
        ..connect(audio.destination);
      ganancia.gain.value = _volumen.nivel;
      _base = audio.createBufferSource()
        ..buffer = _grabacion
        ..loop = true
        ..connect(ganancia)
        ..start();
      _inicioBase = audio.currentTime;
    } catch (e) {
      debugPrint('La base no pudo sonar: $e');
    }
  }

  @override
  void pararBase() {
    _quiereBase = false;
    _base
      ?..stop()
      ..disconnect();
    _base = null;
  }

  @override
  void volumenBase(Volumen volumen) {
    _volumen = volumen;
    final audio = _audio;
    if (audio == null) return;
    // En iPhone el micrófono puede dejar la base en pausa.
    if (_base != null && audio.state != 'running') {
      unawaited(audio.resume().toDart.then((_) {}, onError: (_) {}));
    }
    _ganancia?.gain.setTargetAtTime(volumen.nivel, audio.currentTime, 0.08);
  }

  @override
  Duration? get avanceBase {
    final audio = _audio;
    if (_base == null || audio == null || audio.state != 'running') return null;
    return Duration(
      microseconds: ((audio.currentTime - _inicioBase) * 1e6).round(),
    );
  }

  // La voz del bot

  @override
  Future<void> decir(String texto, {bool rapeando = true}) async {
    if (!globalContext.has('speechSynthesis')) return;
    final dicho = _dicho = Completer<void>();
    void terminar(web.Event _) {
      if (!dicho.isCompleted) dicho.complete();
    }

    final sintesis = web.window.speechSynthesis;
    final voz = elegirVoz(sintesis.getVoices().toDart, (v) => v.lang);
    final frase = _frase = web.SpeechSynthesisUtterance(texto)
      ..lang = voz?.lang ?? 'es-MX'
      ..pitch = rapeando ? 0.8 : 1
      ..rate = rapeando ? 1.12 : 0.95
      ..onend = terminar.toJS
      ..onerror = terminar.toJS;
    if (voz != null) frase.voice = voz;
    sintesis.speak(frase);
    await dicho.future.timeout(
      topeAlDecir(texto),
      onTimeout: () => sintesis.cancel(),
    );
    if (_frase == frase) _frase = null;
  }

  // El oído

  @override
  Future<String?> escuchar(
    void Function(String parcial) alOir, {
    int lineas = 1,
  }) {
    final verso = _verso = Completer<String?>();
    _oidoHasta = '';
    _abrirOido(verso, alOir, lineas);
    return verso.future;
  }

  /// Enciende el micrófono. Algunos navegadores lo apagan en cada pausa: se
  /// vuelve a encender hasta que el silencio cierre el turno.
  void _abrirOido(
    Completer<String?> verso,
    void Function(String parcial) alOir,
    int lineas,
  ) {
    final antes = _oidoHasta;

    void alResultado(web.SpeechRecognitionEvent e) {
      if (_verso != verso) return;
      // Lo que aún puede cambiar llega en pedazos de una misma frase.
      final firmes = <String>[];
      var parcial = '';
      for (var i = 0; i < e.results.length; i++) {
        final r = e.results.item(i);
        final texto = r.item(0).transcript.trim();
        if (r.isFinal) {
          firmes.add(texto);
        } else {
          parcial = '$parcial $texto';
        }
      }
      final nuevo = unirPartes([...firmes, parcial]);
      if (nuevo.isEmpty) return;
      _oidoHasta = antes.isEmpty ? nuevo : '$antes\n$nuevo';
      alOir(_oidoHasta);
      // Safari no siempre avisa que el verso terminó.
      _silencio?.cancel();
      _silencio = Timer(pausaTras(_oidoHasta, lineas), cerrarVerso);
    }

    void alFallar(web.SpeechRecognitionErrorEvent e) {
      if (_verso != verso) return;
      // Un silencio a mitad del turno no lo termina: decide el reloj.
      if (e.error == 'no-speech' && _oidoHasta.isNotEmpty) return;
      _terminar(switch (e.error) {
        'no-speech' || 'aborted' => null,
        'not-allowed' => Falla.permiso,
        'audio-capture' => Falla.microfono,
        _ => Falla.servicio,
      });
    }

    void alEmpezar(web.Event _) {
      if (_verso != verso || _oidoHasta.isNotEmpty) return;
      // Safari a veces queda sordo sin avisar: no se le espera para siempre.
      _silencio?.cancel();
      _silencio = Timer(esperaSinVoz, cerrarVerso);
    }

    void alTerminar(web.Event _) {
      if (_verso != verso) return;
      if (_oidoHasta.isNotEmpty && (_silencio?.isActive ?? false)) {
        _abrirOido(verso, alOir, lineas);
      } else {
        _terminar();
      }
    }

    final idioma = web.window.navigator.language;
    try {
      _oido = _reconocedor!.callAsConstructor<web.SpeechRecognition>()
        ..lang = idioma.startsWith('es') ? idioma : 'es-MX'
        ..continuous = true
        ..interimResults = true
        ..onstart = alEmpezar.toJS
        ..onresult = alResultado.toJS
        ..onerror = alFallar.toJS
        ..onend = alTerminar.toJS
        ..start();
    } catch (e) {
      debugPrint('No se pudo escuchar: $e');
      _terminar(Falla.servicio);
    }
  }

  void _terminar([Falla? falla]) {
    _silencio?.cancel();
    final verso = _verso;
    if (verso == null) return;
    _verso = null;
    if (_oidoHasta.isNotEmpty) {
      verso.complete(_oidoHasta);
    } else if (falla != null) {
      verso.completeError(FallaDeVoz(falla));
    } else {
      verso.complete(null);
    }
  }

  @override
  void cerrarVerso() {
    if (_verso == null) return;
    _oido?.stop();
    _terminar();
  }

  @override
  void callar() {
    if (globalContext.has('speechSynthesis')) {
      web.window.speechSynthesis.cancel();
    }
    final dicho = _dicho;
    if (dicho != null && !dicho.isCompleted) dicho.complete();
    if (_verso == null) return;
    _oidoHasta = '';
    _oido?.abort();
    _terminar();
  }
}
