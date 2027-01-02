/// El reproductor oficial de YouTube como pista.
///
/// Las condiciones de YouTube piden que el video se vea mientras suena, sin nada
/// encima, y no dejan sacar el audio. Por eso el ritmo lo marca el usuario, y
/// aquí solo se sigue el reloj del video.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

@JS('YT.Player')
extension type _Reproductor._(JSObject _) implements JSObject {
  external _Reproductor(web.HTMLElement lugar, JSAny? opciones);
  external void playVideo();
  external void pauseVideo();
  external void seekTo(double segundo, bool cargar);
  external void setVolume(int volumen);
  external void setPlaybackRate(double velocidad);
  external double getPlaybackRate();
  external double getCurrentTime();
  external double getDuration();
  external int getPlayerState();
  external JSObject getVideoData();
  external void destroy();
}

@JS()
extension type _Aviso._(JSObject _) implements JSObject {
  external JSAny? get data;
}

const _sonando = 1, _terminado = 0;

/// YouTube deja la música cerca de 6 dB más fuerte que las pistas de la app.
const _volumen = 50;

class VideoDeYoutube {
  VideoDeYoutube(this.id, web.HTMLElement caja) {
    unawaited(_armar(caja));
  }

  final String id;
  final _listo = Completer<void>();
  _Reproductor? _reproductor;
  var _cerrado = false;

  /// Avisa cada vez que empieza, se corta o se bloquea.
  void Function()? alCambiar;

  /// El navegador exige que el usuario toque el play del video.
  var bloqueado = false;

  /// El video no existe, o su dueño no deja usarlo en otros sitios.
  var prohibido = false;

  Future<void> get listo => _listo.future;

  static Future<void>? _api;

  static Future<void> _cargarApi() => _api ??= () {
    final cargada = Completer<void>();
    globalContext['onYouTubeIframeAPIReady'] = (() => cargada.complete()).toJS;
    web.document.head!.append(
      web.HTMLScriptElement()
        ..src = 'https://www.youtube.com/iframe_api'
        ..onerror = ((JSAny? _) {
          _api = null;
          if (!cargada.isCompleted) {
            cargada.completeError(StateError('YouTube no carga'));
          }
        }).toJS,
    );
    return cargada.future;
  }();

  Future<void> _armar(web.HTMLElement caja) async {
    try {
      await _cargarApi();
      if (_cerrado) return;
      // YouTube reemplaza este elemento por su marco.
      final lugar = web.HTMLDivElement();
      caja.append(lugar);
      final eventos = JSObject()
        ..['onReady'] = ((JSAny? _) {
          _reproductor?.setVolume(_volumen);
          if (!_listo.isCompleted) _listo.complete();
        }).toJS
        ..['onStateChange'] = ((JSAny? _) {
          if (suena) bloqueado = false;
          alCambiar?.call();
        }).toJS
        ..['onAutoplayBlocked'] = ((JSAny? _) {
          bloqueado = true;
          alCambiar?.call();
        }).toJS
        ..['onError'] = ((_Aviso _) {
          prohibido = true;
          if (!_listo.isCompleted) _listo.complete();
          alCambiar?.call();
        }).toJS;
      final opciones = JSObject()
        ..['width'] = '100%'.toJS
        ..['height'] = '100%'.toJS
        ..['videoId'] = id.toJS
        ..['playerVars'] = {'playsinline': 1, 'rel': 0}.jsify()
        ..['events'] = eventos;
      _reproductor = _Reproductor(lugar, opciones);
    } catch (e) {
      if (!_listo.isCompleted) _listo.completeError(e);
    }
  }

  bool get _responde => _listo.isCompleted && !_cerrado && !prohibido;

  bool get suena => _responde && _reproductor!.getPlayerState() == _sonando;
  bool get termino => _responde && _reproductor!.getPlayerState() == _terminado;

  /// El segundo del video que se oye.
  double get avance => _reproductor!.getCurrentTime();

  /// YouTube decide si cambia la velocidad: hay que preguntarle después.
  double get velocidad => _reproductor!.getPlaybackRate();
  set velocidad(double valor) {
    if (_responde) _reproductor!.setPlaybackRate(valor);
  }

  double get dura => _reproductor!.getDuration();

  String? get titulo {
    if (!_responde) return null;
    final titulo = _reproductor!.getVideoData()['title'];
    return titulo.isA<JSString>() ? (titulo as JSString).toDart : null;
  }

  void sonar() {
    if (_responde) _reproductor!.playVideo();
  }

  void parar() {
    if (_responde) _reproductor!.pauseVideo();
  }

  void ir(double segundo) {
    if (_responde) _reproductor!.seekTo(segundo, true);
  }

  void cerrar() {
    _cerrado = true;
    alCambiar = null;
    if (_listo.isCompleted) _reproductor?.destroy();
  }
}
