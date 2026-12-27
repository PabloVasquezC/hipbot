/// La voz en Android y iPhone.
library;

import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'pistas.dart';
import 'rapeo.dart';
import 'rivales.dart';
import 'voz.dart';

Voz crearVoz() => VozNativa();

/// La pista va por debajo de la voz, y no cambia de volumen en la batalla.
const _nivelPista = 0.45;

class VozNativa implements Voz {
  final _oido = SpeechToText();
  final _boca = FlutterTts();
  final _tocadiscos = AudioPlayer();
  final _cantante = AudioPlayer();
  final _estudio = Estudio();
  Future<void>? _bocaLista;
  Future<void>? _sonidoListo;
  Pista? _suena;
  Pista? _pedida;

  /// Se completa al callar al rival a mitad de un verso.
  Completer<void>? _corte;

  /// El verso que se está escuchando.
  Completer<String?>? _verso;
  var _oidoHasta = '';
  Falla? _falla;

  /// Cierra el turno cuando el usuario se calla.
  Timer? _silencio;

  /// El fin del turno cuando lo marca el reloj.
  Timer? _reloj;
  var _cerrando = false;

  /// Vuelve a escuchar si el teléfono cortó a mitad del turno.
  Future<void> Function()? _seguir;
  var _reanudando = false;

  bool get _esIphone => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get puedeEscuchar => true;

  // La pista

  Future<void> _prepararSonido() async {
    // La pista comparte el audio con el micrófono y con la voz del rival.
    final contexto = AudioContext(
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
    );
    await _tocadiscos.setAudioContext(contexto);
    await _cantante.setAudioContext(contexto);
    await _tocadiscos.setReleaseMode(ReleaseMode.loop);
    await _cantante.setReleaseMode(ReleaseMode.stop);
    await _tocadiscos.setVolume(_nivelPista);
  }

  @override
  Future<void> sonarPista(Pista pista) async {
    _pedida = pista;
    try {
      await (_sonidoListo ??= _prepararSonido());
      if (_pedida != pista || _suena == pista) return;
      _suena = pista;
      await _tocadiscos.play(AssetSource(pista.archivo));
      if (_pedida == null) await _tocadiscos.stop();
    } catch (e) {
      debugPrint('La pista no pudo sonar: $e');
      _sonidoListo = _suena = null;
    }
  }

  @override
  void pararPista() {
    _pedida = _suena = null;
    unawaited(_tocadiscos.stop());
  }

  /// Cuánto falta para el compás siguiente, o cero si la pista está callada.
  Future<double> _faltan() async {
    final pista = _suena;
    final avance = await _tocadiscos.getCurrentPosition();
    if (pista == null || avance == null) return 0;
    return pista.compas - avance.inMicroseconds / 1e6 % pista.compas;
  }

  @override
  Future<void> contar(Rival rival, Pista pista) async {
    final corte = _corte ??= Completer<void>();
    var suena = false;
    try {
      await (_sonidoListo ??= _prepararSonido());
      final onda = await _estudio.cuenta(rival, pista).timeout(esperaCuenta);
      if (corte.isCompleted) return;
      await _cantante.setSource(
        BytesSource(enWav(onda), mimeType: 'audio/wav'),
      );
      suena = true;
    } catch (e) {
      debugPrint('La cuenta va sin voz: $e');
    }
    if (corte.isCompleted) return;
    final faltan = _suena == pista ? await _faltan() : adelanto;
    if (corte.isCompleted) return;
    if (suena) {
      // Si el compás está encima, se pierde solo el aire antes del «tres».
      final tarde = adelanto - faltan;
      if (tarde > 0) {
        await _cantante.seek(Duration(milliseconds: (tarde * 1000).round()));
      } else {
        await _esperar(-tarde);
      }
      if (corte.isCompleted) return;
      unawaited(_cantante.resume());
    }
    await _esperar(suena ? min(faltan, adelanto) : faltan);
  }

  /// Espera [segundos], o hasta que alguien mande callar.
  Future<void> _esperar(double segundos) {
    final corte = _corte ??= Completer<void>();
    return Future.any([
      corte.future,
      Future<void>.delayed(Duration(microseconds: (segundos * 1e6).round())),
    ]);
  }

  // La voz del rival

  @override
  Future<void> rapear(
    List<String> versos,
    Rival rival,
    Pista pista, {
    void Function()? alEmpezar,
  }) async {
    final corte = _corte ??= Completer<void>();
    try {
      await (_sonidoListo ??= _prepararSonido());
      for (final verso in versos) {
        unawaited(_estudio.adelantar(verso, rival));
      }
      final todo = Float32List(
        ((versos.length * pista.compas + adelanto + 0.7) * hzVoz).ceil(),
      );
      for (final (i, verso) in versos.indexed) {
        final onda = await _estudio.grabar(verso, rival, pista);
        if (corte.isCompleted) return;
        final desde = (i * pista.compas * hzVoz).round();
        for (var j = 0; j < onda.length && desde + j < todo.length; j++) {
          todo[desde + j] += onda[j];
        }
      }
      await _cantante.setSource(
        BytesSource(enWav(todo), mimeType: 'audio/wav'),
      );
      if (corte.isCompleted) return;
      var espera = _suena == pista ? await _faltan() - adelanto : 0.0;
      if (espera < 0) espera += pista.compas;
      await _esperar(espera);
      if (corte.isCompleted) return;
      await _cantante.resume();
      alEmpezar?.call();
      await _esperar(adelanto + versos.length * pista.compas - 0.1);
    } catch (e) {
      debugPrint('El rival no pudo rapear: $e');
      if (corte.isCompleted) return;
      alEmpezar?.call();
      await decir(versos.join('. '));
    }
  }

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
  Future<void> decir(String texto) async {
    try {
      await (_bocaLista ??= _prepararBoca());
      // En los teléfonos 0.5 es la velocidad normal.
      await _boca.setSpeechRate(0.48);
      await _boca.speak(texto).timeout(topeAlDecir(texto));
    } catch (e) {
      debugPrint('El bot no pudo hablar: $e');
    }
  }

  // El oído

  @override
  Future<void> prepararOido() async {
    _estudio.despertar();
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
  }

  @override
  Future<String?> escuchar(
    void Function(String parcial) alOir, {
    Duration? durante,
  }) async {
    final verso = _verso = Completer<String?>();
    _oidoHasta = '';
    _falla = null;
    _cerrando = false;
    _reloj?.cancel();
    if (durante != null) _reloj = Timer(durante, cerrarVerso);
    try {
      await prepararOido();
      if (verso.isCompleted) return await verso.future;
      final idiomas = await _oido.locales();
      final idioma = elegirVoz(idiomas, (i) => i.localeId)?.localeId;
      Future<void> oir() async {
        final antes = _oidoHasta;
        await _oido.listen(
          onResult: (r) {
            if (_verso != verso) return;
            var nuevo = r.recognizedWords.trim();
            if (antes.isEmpty) nuevo = sinCuenta(nuevo);
            if (nuevo.isEmpty) return;
            _oidoHasta = antes.isEmpty ? nuevo : '$antes\n$nuevo';
            alOir(_oidoHasta);
            if (durante != null || _cerrando) return;
            _silencio?.cancel();
            _silencio = Timer(pausaDeCierre, cerrarVerso);
          },
          listenOptions: SpeechListenOptions(
            localeId: idioma,
            listenMode: ListenMode.dictation,
            cancelOnError: true,
            listenFor: const Duration(seconds: 60),
            pauseFor: const Duration(seconds: 7),
          ),
        );
      }

      _seguir = oir;
      await oir();
    } on FallaDeVoz {
      _verso = null;
      _reloj?.cancel();
      rethrow;
    } catch (e) {
      debugPrint('No se pudo escuchar: $e');
      _verso = null;
      _reloj?.cancel();
      throw const FallaDeVoz(Falla.servicio);
    }
    return verso.future;
  }

  /// El teléfono dejó de escuchar. Si el turno sigue abierto, se reanuda.
  void _alCortar() {
    // El aviso de error y el de cierre llegan juntos: basta con uno.
    if (_verso == null || _reanudando) return;
    final seguir = _seguir;
    final sigue =
        (_reloj?.isActive ?? false) ||
        _oidoHasta.isNotEmpty && (_silencio?.isActive ?? false);
    if (_cerrando || seguir == null || !sigue) return _terminar();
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
    _reloj?.cancel();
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
    if (_verso == null || _cerrando) return;
    _cerrando = true;
    _reloj?.cancel();
    _silencio?.cancel();
    // Al apagarse entrega las últimas palabras y avisa.
    _silencio = Timer(esperaFinal, _terminar);
    unawaited(_oido.stop());
  }

  @override
  void callar() {
    _corte?.complete();
    _corte = null;
    unawaited(_cantante.stop());
    unawaited(_boca.stop());
    if (_verso == null) return;
    _oidoHasta = '';
    _falla = null;
    unawaited(_oido.cancel());
    _terminar();
  }
}
