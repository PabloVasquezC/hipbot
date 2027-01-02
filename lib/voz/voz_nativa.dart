/// La voz en Android y iPhone.
library;

import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Widget;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'pistas.dart';
import 'rapeo.dart';
import 'rivales.dart';
import 'scratch_nativo.dart';
import 'tempo.dart';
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
  final _scratch = ScratchNativo();
  var _agarrado = false;
  Future<void>? _bocaLista;
  Future<void>? _sonidoListo;
  Pista? _suena;
  Pista? _pedida;

  /// La última posición que avisó el teléfono, y cuánto hace.
  var _posicion = 0.0;
  final _desdeAviso = Stopwatch();

  /// Se completa al callar al rival a mitad de un verso.
  Completer<void>? _corte;

  /// El verso que se está escuchando.
  Completer<String?>? _verso;
  var _oidoHasta = '';
  Falla? _falla;

  /// Cierra el turno cuando el usuario se calla.
  Timer? _silencio;

  /// Todo lo que oyó el micrófono, y lo que llevaba al empezar el turno.
  var _crudo = '';
  String? _antes;
  var _conReloj = false;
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
    _tocadiscos.onPositionChanged.listen((p) {
      _posicion = p.inMicroseconds / 1e6;
      _desdeAviso
        ..reset()
        ..start();
    });
  }

  @override
  Future<bool> sonarPista(Pista pista) async {
    _pedida = pista;
    try {
      await (_sonidoListo ??= _prepararSonido());
      if (_pedida != pista) return true;
      final antes = _suena;
      _suena = pista;
      if (antes?.id == pista.id) {
        if (antes!.velocidad != pista.velocidad) {
          await _tocadiscos.setPlaybackRate(pista.velocidad);
        }
        return true;
      }
      soltar();
      _desdeAviso
        ..stop()
        ..reset();
      await _tocadiscos.setVolume(_nivelPista * pista.nivel);
      await _tocadiscos.play(
        pista.propia
            ? DeviceFileSource((await _archivo(pista.id)).path)
            : AssetSource(pista.archivo),
      );
      await _tocadiscos.setPlaybackRate(pista.velocidad);
      if (_pedida == null) await _tocadiscos.stop();
      if (_pedida == pista && puedeScratchear) {
        unawaited(
          _scratch.cargar(
            pista.propia
                ? (await _archivo(pista.id)).path
                : await _tocadiscos.audioCache.loadPath(pista.archivo),
          ),
        );
      }
      return true;
    } catch (e) {
      debugPrint('La pista no pudo sonar: $e');
      _sonidoListo = _suena = null;
      return false;
    }
  }

  @override
  double? get avance => _suena == null || !_desdeAviso.isRunning
      ? null
      : _posicion + _desdeAviso.elapsedMicroseconds / 1e6 * _suena!.velocidad;

  @override
  bool saltar(double segundos) => false;

  // El scratch. En iPhone falta hacerlo.

  @override
  bool get puedeScratchear => defaultTargetPlatform == TargetPlatform.android;

  @override
  bool agarrar() {
    final pista = _suena, van = avance;
    if (pista == null || van == null || !_scratch.listo) return false;
    _agarrado = true;
    _scratch.agarrar(
      van: van,
      velocidad: pista.velocidad,
      nivel: _nivelPista * pista.nivel,
    );
    unawaited(_tocadiscos.setVolume(0));
    return true;
  }

  @override
  void girar(double segundos) {
    if (_agarrado) _scratch.girar(segundos);
  }

  @override
  void soltar() {
    if (!_agarrado) return;
    _agarrado = false;
    _scratch.soltar();
    final pista = _suena;
    if (pista == null) return;
    unawaited(_tocadiscos.setVolume(_nivelPista * pista.nivel));
  }

  // Sin el reloj del audio no hay cómo poner baquetas justo en el golpe.
  @override
  bool get puedeMarcarGolpes => false;
  @override
  set marcarGolpes(bool valor) {}

  @override
  Future<Huella?> leerPista(Uint8List bytes) async => null;

  static Future<Directory> _carpeta() async =>
      Directory('${(await getApplicationSupportDirectory()).path}/pistas')
          .create(recursive: true);

  static Future<File> _archivo(String id) async =>
      File('${(await _carpeta()).path}/$id');

  @override
  Future<void> guardarPista(String id, Uint8List bytes) async =>
      (await _archivo(id)).writeAsBytes(bytes);

  @override
  Future<void> conservarPistas(Set<String> ids) async {
    try {
      await for (final archivo in (await _carpeta()).list()) {
        if (!ids.contains(archivo.uri.pathSegments.last)) {
          await archivo.delete();
        }
      }
    } catch (e) {
      debugPrint('No se pudieron borrar pistas: $e');
    }
  }

  // Los videos de YouTube van solo en la web.
  @override
  bool get puedeYoutube => false;
  @override
  Widget? video(Pista pista) => null;
  @override
  String? get tituloDelVideo => null;

  @override
  void pararPista() {
    soltar();
    _pedida = _suena = null;
    unawaited(_tocadiscos.stop());
  }

  /// Cuánto falta para el compás siguiente, o cero si la pista está callada.
  Future<double> _faltan() async {
    final pista = _suena;
    final avance = await _tocadiscos.getCurrentPosition();
    if (pista == null || avance == null) return 0;
    final van =
        (avance.inMicroseconds / 1e6 - pista.primerGolpe) / pista.velocidad;
    return pista.compas - van % pista.compas;
  }

  @override
  void preparar(Rival rival, Pista pista) =>
      unawaited(_estudio.cuenta(rival, pista));

  @override
  Future<Pulso> contar(Rival rival, Pista pista) async {
    final corte = _corte ??= Completer<void>();
    // El teléfono no da el reloj de su audio: se cuenta desde que arranca.
    final reloj = Stopwatch();
    var espera = 0.0;
    double pulso() => reloj.elapsedMicroseconds / 1e6 - espera;
    try {
      await (_sonidoListo ??= _prepararSonido());
      final onda = await _estudio.cuenta(rival, pista);
      if (corte.isCompleted) return pulso;
      await _cantante.setSource(
        BytesSource(enWav(onda), mimeType: 'audio/wav'),
      );
      if (corte.isCompleted) return pulso;
      espera = _suena == pista ? await _faltan() : adelanto;
      reloj.start();
      // Si el compás está encima, se pierde solo el aire antes del «tres».
      final tarde = adelanto - espera;
      if (tarde > 0) {
        await _cantante.seek(Duration(milliseconds: (tarde * 1000).round()));
      } else {
        await _esperar(-tarde);
      }
      if (!corte.isCompleted) unawaited(_cantante.resume());
    } catch (e) {
      debugPrint('La cuenta no pudo sonar: $e');
      reloj.start();
    }
    return pulso;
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
  void adelantar(List<String> versos, Rival rival) =>
      _estudio.adelantar(versos, rival);

  @override
  Future<Pulso> rapear(
    Future<String?> Function(int i) verso,
    Rival rival,
    Pista pista, {
    double faltan = 0,
    void Function(Pulso pulso)? alEmpezar,
  }) async {
    final corte = _corte ??= Completer<void>();
    final reloj = Stopwatch()..start();
    var comienzo = 0.0;
    double ahora() => reloj.elapsedMicroseconds / 1e6;
    // Los plugins no encadenan sonidos sin cortes: espera a tenerlos todos.
    final versos = <String>[];
    while (true) {
      final texto = await Future.any([
        verso(versos.length),
        corte.future.then((_) => null),
      ]);
      if (corte.isCompleted) return () => -1.0;
      if (texto == null) break;
      versos.add(texto);
      adelantar(versos, rival);
    }
    final fin = versos.length * pista.compas;
    try {
      await (_sonidoListo ??= _prepararSonido());
      final todo = Float32List(((fin + adelanto + 0.7) * hzVoz).ceil());
      for (final (i, texto) in versos.indexed) {
        final onda = await _estudio.grabar(texto, rival, pista);
        if (corte.isCompleted) return () => -1.0;
        final desde = (i * pista.compas * hzVoz).round();
        for (var j = 0; j < onda.length && desde + j < todo.length; j++) {
          todo[desde + j] += onda[j];
        }
      }
      await _cantante.setSource(
        BytesSource(enWav(todo), mimeType: 'audio/wav'),
      );
      if (corte.isCompleted) return () => -1.0;
      var espera = _suena == pista ? await _faltan() - adelanto : 0.0;
      while (espera < 0 || ahora() + espera + adelanto < faltan - 0.3) {
        espera += pista.compas;
      }
      comienzo = ahora() + espera + adelanto;
      await _esperar(espera);
      if (corte.isCompleted) return () => -1.0;
      await _cantante.resume();
      alEmpezar?.call(() => ahora() - comienzo);
      await _esperar(adelanto + fin - relevo);
      return () => ahora() - comienzo - fin;
    } catch (e) {
      debugPrint('El rival no pudo rapear: $e');
      if (corte.isCompleted) return () => -1.0;
      alEmpezar?.call(() => ahora() - comienzo);
      await decir(versos.join('. '));
      comienzo = ahora();
      if (_suena == pista) comienzo += await _faltan();
      return () => ahora() - comienzo;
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

  Future<void> _prepararOido() async {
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
    required bool conReloj,
    String recien = '',
    void Function()? alAbrir,
  }) async {
    final verso = _verso = Completer<String?>();
    _crudo = _oidoHasta = '';
    _antes = null;
    _falla = null;
    _cerrando = false;
    _conReloj = conReloj;
    try {
      await _prepararOido();
      if (verso.isCompleted) return await verso.future;
      final idiomas = await _oido.locales();
      final idioma = elegirVoz(idiomas, (i) => i.localeId)?.localeId;
      Future<void> oir() async {
        final antes = _crudo;
        await _oido.listen(
          onResult: (r) {
            if (_verso != verso) return;
            final nuevo = r.recognizedWords.trim();
            if (nuevo.isEmpty) return;
            _crudo = antes.isEmpty ? nuevo : '$antes\n$nuevo';
            final previo = _antes;
            if (previo == null) return;
            _oidoHasta = sinCuenta(_crudo, previo, recien);
            if (_oidoHasta.isEmpty) return;
            alOir(_oidoHasta);
            if (_conReloj || _cerrando) return;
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
      alAbrir?.call();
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

  @override
  void tuTurno() {
    if (_verso == null || _antes != null) return;
    _antes = _crudo;
    if (!_conReloj) _silencio = Timer(esperaSinVoz, cerrarVerso);
  }

  /// El teléfono dejó de escuchar. Si el turno sigue abierto, se reanuda.
  void _alCortar() {
    // El aviso de error y el de cierre llegan juntos: basta con uno.
    if (_verso == null || _reanudando) return;
    final seguir = _seguir;
    final sigue =
        _conReloj ||
        _antes == null ||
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
