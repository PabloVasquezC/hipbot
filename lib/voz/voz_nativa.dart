/// La voz en Android y iPhone.
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'voz.dart';

Voz crearVoz() => VozNativa();

class VozNativa implements Voz {
  final _oido = SpeechToText();
  final _boca = FlutterTts();
  final _reproductor = AudioPlayer();
  final _reloj = Stopwatch();
  Future<void>? _bocaLista;
  Future<void>? _baseLista;
  var _quiereBase = false;

  /// El verso que se está escuchando.
  Completer<String?>? _verso;
  var _oidoHasta = '';
  Falla? _falla;

  /// Cierra el turno cuando el usuario se calla.
  Timer? _silencio;

  /// Vuelve a escuchar si el teléfono cortó a mitad del turno.
  Future<void> Function()? _seguir;
  var _reanudando = false;

  bool get _esIphone => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get puedeEscuchar => true;

  // La base

  Future<void> _prepararBase() async {
    // La base comparte el audio con el micrófono y con la voz del bot.
    await _reproductor.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          audioFocus: AndroidAudioFocus.none,
          usageType: AndroidUsageType.game,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playAndRecord,
          options: const {
            AVAudioSessionOptions.mixWithOthers,
            AVAudioSessionOptions.defaultToSpeaker,
            AVAudioSessionOptions.allowBluetooth,
          },
        ),
      ),
    );
    await _reproductor.setReleaseMode(ReleaseMode.loop);
    await _reproductor.setSource(AssetSource('sonido/base.wav'));
  }

  @override
  Future<void> sonarBase() async {
    _quiereBase = true;
    try {
      await (_baseLista ??= _prepararBase());
      if (!_quiereBase || _reloj.isRunning) return;
      _reloj
        ..reset()
        ..start();
      await _reproductor.resume();
    } catch (e) {
      debugPrint('La base no pudo sonar: $e');
      _baseLista = null;
      _reloj.stop();
    }
  }

  @override
  void pararBase() {
    _quiereBase = false;
    _reloj.stop();
    unawaited(_reproductor.stop());
  }

  @override
  void volumenBase(Volumen volumen) =>
      unawaited(_reproductor.setVolume(volumen.nivel));

  @override
  Duration? get avanceBase => _reloj.isRunning ? _reloj.elapsed : null;

  // La voz del bot

  Future<void> _prepararBoca() async {
    if (_esIphone) {
      await _boca.setSharedInstance(true);
      await _boca.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playAndRecord,
        [
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
          IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
        ],
      );
    }
    await _boca.awaitSpeakCompletion(true);
    final voces = [
      for (final v in await _boca.getVoices as List? ?? const [])
        Map<String, dynamic>.from(v as Map),
    ];
    final voz = elegirVoz(voces, (v) => '${v['locale']}');
    if (voz == null) {
      await _boca.setLanguage('es-MX');
    } else {
      await _boca.setVoice({
        'name': '${voz['name']}',
        'locale': '${voz['locale']}',
      });
    }
  }

  @override
  Future<void> decir(String texto, {bool rapeando = true}) async {
    try {
      await (_bocaLista ??= _prepararBoca());
      await _boca.setPitch(rapeando ? 0.8 : 1);
      // En los teléfonos 0.5 es la velocidad normal.
      await _boca.setSpeechRate(rapeando ? 0.56 : 0.48);
      await _boca.speak(texto).timeout(topeAlDecir(texto));
    } catch (e) {
      debugPrint('El bot no pudo hablar: $e');
    }
  }

  // El oído

  @override
  Future<String?> escuchar(
    void Function(String parcial) alOir, {
    int lineas = 1,
  }) async {
    final verso = _verso = Completer<String?>();
    _oidoHasta = '';
    _falla = null;
    try {
      final listo = await _oido.initialize(
        onStatus: (estado) {
          if (estado == SpeechToText.doneStatus) _alCortar();
        },
        onError: (e) {
          _falla = switch (e.errorMsg) {
            'error_no_match' || 'error_speech_timeout' => null,
            'error_permission' => Falla.permiso,
            _ => Falla.servicio,
          };
          _falla == null ? _alCortar() : _terminar();
        },
      );
      if (!listo) {
        throw FallaDeVoz(
          await _oido.hasPermission ? Falla.servicio : Falla.permiso,
        );
      }
      if (verso.isCompleted) return await verso.future;
      final idiomas = await _oido.locales();
      final idioma = elegirVoz(idiomas, (i) => i.localeId)?.localeId;
      Future<void> oir() async {
        final antes = _oidoHasta;
        await _oido.listen(
          onResult: (r) {
            if (_verso != verso || r.recognizedWords.trim().isEmpty) return;
            _oidoHasta = antes.isEmpty
                ? r.recognizedWords
                : '$antes\n${r.recognizedWords}';
            alOir(_oidoHasta);
            _silencio?.cancel();
            _silencio = Timer(pausaTras(_oidoHasta, lineas), cerrarVerso);
          },
          listenOptions: SpeechListenOptions(
            localeId: idioma,
            listenMode: ListenMode.dictation,
            cancelOnError: true,
            listenFor: const Duration(seconds: 60),
            pauseFor: pausaAMedias * 2,
          ),
        );
      }

      _seguir = oir;
      await oir();
    } on FallaDeVoz {
      _verso = null;
      rethrow;
    } catch (e) {
      debugPrint('No se pudo escuchar: $e');
      _verso = null;
      throw const FallaDeVoz(Falla.servicio);
    }
    return verso.future;
  }

  /// El teléfono dejó de escuchar. Si el turno sigue abierto, se reanuda.
  void _alCortar() {
    // El aviso de error y el de cierre llegan juntos: basta con uno.
    if (_verso == null || _reanudando) return;
    final seguir = _seguir;
    if (seguir == null ||
        _oidoHasta.isEmpty ||
        !(_silencio?.isActive ?? false)) {
      return _terminar();
    }
    _reanudando = true;
    unawaited(
      seguir()
          .then(
            (_) {
              // El turno se cerró mientras el micrófono volvía a encenderse.
              if (_verso == null) unawaited(_oido.stop());
            },
            onError: (Object e) {
              debugPrint('No se pudo seguir escuchando: $e');
              _terminar();
            },
          )
          .whenComplete(() => _reanudando = false),
    );
  }

  void _terminar() {
    _silencio?.cancel();
    _seguir = null;
    final verso = _verso;
    if (verso == null || verso.isCompleted) return;
    _verso = null;
    final falla = _falla;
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
    unawaited(_oido.stop());
    _terminar();
  }

  @override
  void callar() {
    unawaited(_boca.stop());
    if (_verso == null) return;
    _oidoHasta = '';
    _falla = null;
    unawaited(_oido.cancel());
    _terminar();
  }
}
