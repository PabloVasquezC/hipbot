/// Transcribe en el navegador con el trabajador de web/oido.js. La canción no
/// sale del dispositivo.
library;

import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'letra.dart';
import 'transcriptor.dart';

const hayTranscriptor = true;

Transcriptor crearTranscriptor() => TranscriptorWeb();

/// Lo que oye el modelo, en muestras por segundo.
const _tasa = 16000;

extension type _Mensaje._(JSObject _) implements JSObject {
  external String get tipo;
  external double? get avance;
  external double? get hasta;
  external JSArray<_Palabra>? get palabras;
}

extension type _Palabra._(JSObject _) implements JSObject {
  external String get texto;
  external double get desde;
  external double get hasta;
}

class TranscriptorWeb implements Transcriptor {
  web.Worker? _trabajador;
  StreamController<Aviso>? _avisos;
  Float32List? _sonido;
  final _parlante = web.HTMLAudioElement();
  String? _enlace;

  @override
  Future<double?> abrir(Uint8List bytes) async {
    _cortar();
    _cerrarEnlace();
    try {
      // Abrirla en un contexto de esta tasa ya la deja como la pide el modelo.
      final sonido = await web.OfflineAudioContext(1.toJS, 1, _tasa)
          // Se copia porque decodificar deja inservible el original.
          .decodeAudioData(Uint8List.fromList(bytes).buffer.toJS)
          .toDart;
      final canales = [
        for (var i = 0; i < sonido.numberOfChannels; i++)
          sonido.getChannelData(i).toDart,
      ];
      final mezcla = Float32List(sonido.length);
      for (final canal in canales) {
        for (var i = 0; i < mezcla.length; i++) {
          mezcla[i] += canal[i] / canales.length;
        }
      }
      _sonido = mezcla;
      _parlante.src = _enlace = web.URL.createObjectURL(
        web.Blob([bytes.toJS].toJS),
      );
      return sonido.duration;
    } catch (e) {
      debugPrint('No se pudo abrir la canción: $e');
      return null;
    }
  }

  @override
  Stream<Aviso> transcribir() {
    final sonido = _sonido!;
    _sonido = null;
    final avisos = _avisos = StreamController<Aviso>(onCancel: _cortar);
    final trabajador = _trabajador ??= web.Worker(
      Uri.base.resolve('oido.js').toString().toJS,
      web.WorkerOptions(type: 'module'),
    );
    void fallar(String porQue) {
      if (avisos.isClosed) return;
      avisos.addError(StateError(porQue));
      _cortar();
    }

    trabajador
      ..onerror = ((web.Event _) => fallar('El trabajador no partió')).toJS
      ..onmessage = ((web.MessageEvent e) {
        if (avisos.isClosed) return;
        final m = e.data as _Mensaje;
        switch (m.tipo) {
          case 'baja':
            avisos.add(Bajando(m.avance!));
          case 'listo':
            avisos.add(const Oyendo());
          case 'letra':
            avisos.add(
              MasLetra([
                for (final p in m.palabras!.toDart)
                  Dicha(p.texto, p.desde, p.hasta),
              ], m.hasta!),
            );
          case 'fin':
            unawaited(avisos.close());
          default:
            fallar('No se pudo transcribir');
        }
      }).toJS;
    trabajador.postMessage(sonido.toJS);
    return avisos.stream;
  }

  /// Deja de transcribir. Si iba a la mitad, el trabajador se cierra: no hay
  /// otra forma de interrumpirlo.
  void _cortar() {
    final avisos = _avisos;
    _avisos = null;
    if (avisos == null || avisos.isClosed) return;
    _trabajador?.terminate();
    _trabajador = null;
    unawaited(avisos.close());
  }

  @override
  Future<bool> sonar() async {
    try {
      await _parlante.play().toDart;
      return true;
    } catch (e) {
      debugPrint('La canción no pudo sonar: $e');
      return false;
    }
  }

  @override
  void pausar() => _parlante.pause();

  @override
  void volverAlInicio() => _parlante.currentTime = 0;

  @override
  bool get termino => _parlante.ended;

  @override
  double get segundo => _parlante.currentTime;

  void _cerrarEnlace() {
    _parlante.pause();
    if (_enlace case final enlace?) web.URL.revokeObjectURL(enlace);
    _enlace = null;
  }

  @override
  void soltar() {
    _cortar();
    _trabajador?.terminate();
    _trabajador = null;
    _cerrarEnlace();
    _sonido = null;
  }
}
