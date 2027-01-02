/// La voz en el navegador, sin plugins: Web Audio repite la pista sin cortes y
/// lleva a los rivales con el mismo reloj, así cada sílaba cae a tiempo.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'deposito_web.dart';
import 'pistas.dart';
import 'rapeo.dart';
import 'rivales.dart';
import 'scratch_web.dart';
import 'tempo.dart';
import 'voz.dart';
import 'youtube_web.dart';

Voz crearVoz() => VozWeb();

/// La pista va por debajo de la voz, y no cambia de volumen en la batalla.
const _nivelPista = 0.45;

class VozWeb implements Voz {
  web.AudioContext? _audio;
  final _deposito = Deposito();
  final _grabaciones = <String, web.AudioBuffer>{};
  web.AudioBufferSourceNode? _fuente;

  /// El volumen de la pista, que se baja mientras se scratchea.
  web.GainNode? _volumen;
  Scratch? _scratch;
  var _agarrado = false;
  Pista? _suena;
  Pista? _pedida;

  /// El instante, en el reloj del audio, en que cae el primer golpe de un compás.
  /// Los demás compases se cuentan desde ahí, también cuando la pista se repite.
  var _inicio = 0.0;

  VideoDeYoutube? _video;
  Timer? _relojVideo;
  Timer? _marcas;

  final _estudio = Estudio();
  final _versos = <web.AudioBufferSourceNode>[];

  /// Se completa al callar a los rivales a mitad de un verso.
  Completer<void>? _corte;
  var _hablaAbierta = false;

  /// Se guarda porque Chrome pierde el aviso final de una frase sin dueño.
  web.SpeechSynthesisUtterance? _frase;
  Completer<void>? _dicho;

  web.SpeechRecognition? _oido;
  Completer<String?>? _verso;
  var _oidoHasta = '';
  Timer? _silencio;

  /// Todo lo que oyó el micrófono, y lo que llevaba al empezar el turno.
  var _crudo = '';
  String? _antes;
  var _conReloj = false;
  var _recien = '';
  var _cerrando = false;

  static JSFunction? get _reconocedor {
    for (final nombre in ['SpeechRecognition', 'webkitSpeechRecognition']) {
      final clase = globalContext[nombre];
      if (clase.isA<JSFunction>()) return clase as JSFunction;
    }
    return null;
  }

  @override
  bool get puedeEscuchar => _reconocedor != null;

  // La pista

  /// Enciende el sonido. Va antes de cualquier espera: la primera vez solo vale
  /// mientras dura el toque. En iPhone el micrófono puede dejarlo en pausa.
  web.AudioContext _despertar() {
    final audio = _audio ??= web.AudioContext();
    if (audio.state != 'running') {
      unawaited(audio.resume().toDart.then((_) {}, onError: (_) {}));
    }
    if (!_hablaAbierta && globalContext.has('speechSynthesis')) {
      // iPhone solo deja hablar después si algo se dijo al tocar.
      _hablaAbierta = true;
      web.window.speechSynthesis.speak(
        web.SpeechSynthesisUtterance(' ')..volume = 0,
      );
    }
    return audio;
  }

  web.GainNode _ganancia(double nivel) => _audio!.createGain()
    ..gain.value = nivel
    ..connect(_audio!.destination);

  web.AudioBufferSourceNode _conectar(
    web.AudioBuffer sonido,
    web.AudioNode salida,
  ) {
    final audio = _audio!;
    return audio.createBufferSource()
      ..buffer = sonido
      ..connect(salida);
  }

  @override
  Future<bool> sonarPista(Pista pista) async {
    final antes = _suena;
    _pedida = pista;
    try {
      final audio = _despertar();
      _scratch ??= Scratch(audio);
      if (antes != null && antes.id == pista.id) {
        _ajustar(pista);
        return true;
      }
      _soltarFuente();
      if (pista.youtube != null) return await _sonarVideo(pista);
      _soltarVideo();
      final sonido = await _abrir(pista);
      if (_pedida != pista || _suena == pista) return true;
      final empieza = audio.currentTime + 0.05;
      final (desde, hasta) = pista.bucle(sonido.duration);
      _inicio = empieza + pista.primerGolpe / pista.velocidad;
      final volumen = _volumen = _ganancia(_nivelPista * pista.nivel);
      _fuente = _conectar(sonido, volumen)
        ..playbackRate.value = pista.velocidad
        ..loop = true
        ..loopStart = desde
        ..loopEnd = hasta
        ..start(empieza);
      _suena = pista;
      return true;
    } catch (e) {
      debugPrint('La pista no pudo sonar: $e');
      return false;
    }
  }

  Future<web.AudioBuffer> _abrir(Pista pista) async {
    if (_grabaciones[pista.id] case final sabida?) return sabida;
    final Uint8List bytes;
    if (pista.propia) {
      final guardada = await _deposito.leer(pista.id);
      if (guardada == null) throw StateError('Ya no está ${pista.nombre}');
      bytes = guardada;
    } else {
      final datos = await rootBundle.load('assets/${pista.archivo}');
      bytes = datos.buffer.asUint8List(
        datos.offsetInBytes,
        datos.lengthInBytes,
      );
    }
    final sonido = await _decodificar(bytes);
    // Una canción entera ocupa mucha memoria: se guarda solo la última.
    if (pista.propia) {
      final nuestras = {for (final p in Pista.values) p.id};
      _grabaciones.removeWhere((id, _) => !nuestras.contains(id));
    }
    return _grabaciones[pista.id] = sonido;
  }

  /// Se copia porque decodificar deja inservible el original.
  Future<web.AudioBuffer> _decodificar(Uint8List bytes) =>
      (_audio ??= web.AudioContext())
          .decodeAudioData(Uint8List.fromList(bytes).buffer.toJS)
          .toDart;

  /// Cambia el ritmo de la pista que ya suena, sin cortarla.
  void _ajustar(Pista pista) {
    final van = _avance;
    _suena = pista;
    if (van == null) return;
    _inicio = _audio!.currentTime - (van - pista.primerGolpe) / pista.velocidad;
    final fuente = _fuente;
    if (fuente == null) return;
    final (desde, hasta) = pista.bucle(fuente.buffer!.duration);
    fuente
      ..playbackRate.value = pista.velocidad
      ..loopStart = desde
      ..loopEnd = hasta;
  }

  /// El segundo de la pista que está saliendo hacia el parlante.
  double? get _avance {
    final pista = _suena;
    if (pista == null) return null;
    final van =
        (_audio!.currentTime - _inicio) * pista.velocidad + pista.primerGolpe;
    final fuente = _fuente;
    if (fuente == null || van < fuente.loopEnd) return van;
    final largo = fuente.loopEnd - fuente.loopStart;
    return fuente.loopStart + (van - fuente.loopEnd) % largo;
  }

  @override
  double? get avance {
    final van = _avance;
    return van == null ? null : van - _retraso * _suena!.velocidad;
  }

  @override
  bool saltar(double segundos) {
    final van = avance, video = _video;
    if (van == null || video == null || _suena?.youtube != video.id) {
      return false;
    }
    final hasta = van + segundos;
    // Tiene que quedar música para marcar el pulso ahí.
    if (hasta > video.dura - 15) return false;
    _suena = null;
    video.ir(hasta);
    return true;
  }

  // El scratch

  @override
  bool get puedeScratchear => true;

  @override
  bool agarrar() {
    final pista = _suena, van = _avance, scratch = _scratch;
    if (pista == null || van == null || scratch == null || !scratch.listo) {
      return false;
    }
    _agarrado = true;
    final fuente = _fuente;
    if (fuente == null) {
      scratch.agarrarVoz(0.35);
      return true;
    }
    scratch.agarrar(
      fuente.buffer!,
      van: van,
      desde: fuente.loopStart,
      hasta: fuente.loopEnd,
      velocidad: pista.velocidad,
      nivel: _nivelPista * pista.nivel,
    );
    _volumen!.gain.setTargetAtTime(0, _audio!.currentTime, 0.004);
    return true;
  }

  @override
  void girar(double segundos) {
    if (_agarrado) _scratch?.girar(segundos);
  }

  @override
  void soltar() {
    if (!_agarrado) return;
    _agarrado = false;
    _scratch?.soltar();
    final pista = _suena;
    if (pista == null || _fuente == null) return;
    _volumen!.gain.setTargetAtTime(
      _nivelPista * pista.nivel,
      _audio!.currentTime,
      0.004,
    );
  }

  void _soltarFuente() {
    soltar();
    _suena = null;
    _fuente
      ?..stop()
      ..disconnect();
    _fuente = null;
  }

  @override
  void pararPista() {
    _pedida = null;
    _soltarFuente();
    _soltarVideo();
  }

  // Los videos de YouTube

  @override
  bool get puedeYoutube => true;

  @override
  String? get tituloDelVideo => _video?.titulo;

  @override
  Widget? video(Pista pista) {
    final id = pista.youtube;
    if (id == null) return null;
    return _Video(
      key: ValueKey(id),
      id: id,
      alMontar: (video) => _video = video,
      alQuitar: (video) {
        if (_video != video) return;
        if (_suena?.youtube == id) _suena = null;
        _relojVideo?.cancel();
        _video = null;
      },
    );
  }

  Future<bool> _sonarVideo(Pista pista) async {
    // El reproductor aparece en el cuadro siguiente al de elegir la pista. Antes
    // de eso todavía puede estar el de otra pantalla.
    await WidgetsBinding.instance.endOfFrame;
    for (var i = 0; _video?.id != pista.youtube && i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (_pedida != pista) return true;
    }
    final video = _video;
    if (video == null || video.id != pista.youtube) return false;
    await video.listo.timeout(const Duration(seconds: 12));
    if (_pedida != pista) return true;
    final sono = Completer<bool>();
    video.alCambiar = () {
      if (sono.isCompleted) return;
      if (video.bloqueado || video.prohibido) sono.complete(false);
    };
    _seguirVideo(video, () {
      if (!sono.isCompleted) sono.complete(true);
    });
    if (video.prohibido) return false;
    video.sonar();
    return sono.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () => false,
    );
  }

  /// Traduce el reloj del video al del audio, para que la cuenta y los rivales
  /// caigan en sus golpes. Si el video se corta por la conexión o un anuncio, se
  /// queda sin pista hasta que vuelva.
  void _seguirVideo(VideoDeYoutube video, void Function() alCalzar) {
    _relojVideo?.cancel();
    final lecturas = <double>[];
    var pedida = DateTime(0);
    _relojVideo = Timer.periodic(const Duration(milliseconds: 60), (_) {
      final pista = _pedida;
      final audio = _audio!;
      if (pista == null || pista.youtube != video.id) return;
      final (desde, hasta) = pista.bucle(video.dura);
      if (video.termino) {
        video
          ..ir(desde)
          ..sonar();
      }
      if (!video.suena) {
        lecturas.clear();
        _suena = null;
        return;
      }
      // YouTube puede demorar en cambiarla, o volver a la normal por su cuenta.
      if (video.velocidad != pista.velocidad) {
        lecturas.clear();
        _suena = null;
        final ahora = DateTime.now();
        if (ahora.difference(pedida).inMilliseconds > 500) {
          pedida = ahora;
          video.velocidad = pista.velocidad;
        }
        return;
      }
      final van = video.avance;
      // Vuelve al comienzo antes de que YouTube muestre otros videos.
      if (van > hasta - 0.2) {
        lecturas.clear();
        _suena = null;
        video.ir(desde);
        return;
      }
      lecturas.add(audio.currentTime - _retraso - van / pista.velocidad);
      if (lecturas.length > 9) lecturas.removeAt(0);
      final orden = [...lecturas]..sort();
      if (lecturas.length < 5) return;
      if (orden.last - orden.first > 0.06) {
        // Saltó de lugar: solo valen las lecturas nuevas.
        lecturas.removeRange(0, lecturas.length - 1);
        return;
      }
      final inicio =
          orden[orden.length ~/ 2] + pista.primerGolpe / pista.velocidad;
      // Las lecturas tiemblan unas milésimas, y corregir eso se oiría.
      if (_suena != pista || (inicio - _inicio).abs() > 0.004) _inicio = inicio;
      _suena = pista;
      alCalzar();
    });
  }

  void _soltarVideo() {
    _relojVideo?.cancel();
    _relojVideo = null;
    _video
      ?..alCambiar = null
      ..parar();
  }

  // Las pistas del usuario

  @override
  Future<Huella?> leerPista(Uint8List bytes) async {
    try {
      _despertar();
      final sonido = await _decodificar(bytes);
      final canales = sonido.numberOfChannels;
      final x = Float32List(sonido.length);
      for (var c = 0; c < canales; c++) {
        final canal = sonido.getChannelData(c).toDart;
        for (var i = 0; i < x.length; i++) {
          x[i] += canal[i] / canales;
        }
      }
      return await Huella.de(x, sonido.sampleRate.round());
    } catch (e) {
      debugPrint('No se pudo leer la pista: $e');
      return null;
    }
  }

  @override
  Future<void> guardarPista(String id, Uint8List bytes) async {
    try {
      await _deposito.guardar(id, bytes);
    } catch (e) {
      debugPrint('La pista durará hasta cerrar la página: $e');
    }
  }

  @override
  Future<void> conservarPistas(Set<String> ids) async {
    try {
      await _deposito.conservar(ids);
    } catch (e) {
      debugPrint('No se pudieron borrar pistas: $e');
    }
  }

  @override
  bool get puedeMarcarGolpes => true;

  /// Programa las baquetas un poco antes de que toquen, con el reloj del audio.
  @override
  set marcarGolpes(bool valor) {
    _marcas?.cancel();
    _marcas = null;
    if (!valor) return;
    var hasta = 0.0;
    _marcas = Timer.periodic(const Duration(milliseconds: 60), (_) {
      final pista = _suena;
      if (pista == null) return;
      final audio = _audio!, golpe = pista.compas / 4;
      final pronto = max(audio.currentTime + 0.01, hasta);
      var n = ((pronto - _inicio) / golpe).ceil();
      for (; _inicio + n * golpe < audio.currentTime + 0.18; n++) {
        final cuando = _inicio + n * golpe;
        final ganancia = audio.createGain()..connect(audio.destination);
        ganancia.gain
          ..setValueAtTime(n % 4 == 0 ? 0.5 : 0.3, cuando)
          ..exponentialRampToValueAtTime(0.001, cuando + 0.05);
        final tono = audio.createOscillator()..connect(ganancia);
        tono.frequency.value = n % 4 == 0 ? 2600 : 1700;
        tono
          ..start(cuando)
          ..stop(cuando + 0.06);
        hasta = cuando + golpe / 2;
      }
    });
  }

  /// Lo que demora en oírse lo que ya salió. Con audífonos inalámbricos puede
  /// pasar de dos décimas. No todos los navegadores lo dicen.
  double get _retraso {
    final audio = _audio!;
    for (final dato in ['outputLatency', 'baseLatency']) {
      final valor = audio.getProperty<JSAny?>(dato.toJS);
      if (valor.isA<JSNumber>()) {
        final segundos = (valor as JSNumber).toDartDouble;
        if (segundos > 0 && segundos < 1) return segundos;
      }
    }
    return 0;
  }

  @override
  void preparar(Rival rival, Pista pista) =>
      unawaited(_estudio.cuenta(rival, pista));

  @override
  Future<Pulso> contar(Rival rival, Pista pista) async {
    final audio = _despertar();
    final corte = _corte ??= Completer<void>();
    final onda = await _estudio.cuenta(rival, pista);
    if (corte.isCompleted) return () => -1.0;
    final sonido = audio.createBuffer(1, onda.length, hzVoz)
      ..copyToChannel(onda.toJS, 0);
    // Se mide después de preparar el sonido, para no programarlo en el pasado.
    final pronto = audio.currentTime + 0.03;
    var comienzo = pronto + adelanto;
    if (_suena == pista) {
      final van = ((pronto - _inicio) / pista.compas).ceil();
      comienzo = _inicio + van * pista.compas;
    }
    // Si el compás está encima, se pierde solo el aire antes del «tres».
    final desde = comienzo - adelanto, entra = max(desde, pronto);
    _versos.add(_conectar(sonido, _ganancia(1))..start(entra, entra - desde));
    return () => audio.currentTime - _retraso - comienzo;
  }

  /// Espera [segundos], o hasta que alguien mande callar.
  Future<void> _esperar(double segundos) {
    final corte = _corte ??= Completer<void>();
    return Future.any([
      corte.future,
      Future<void>.delayed(
        Duration(microseconds: (max(0, segundos) * 1e6).round()),
      ),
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
    final audio = _despertar();
    final corte = _corte ??= Completer<void>();
    final entrada = audio.currentTime + faltan;
    Pulso desde(double golpe) =>
        () => audio.currentTime - _retraso - golpe;

    // El instante del próximo compás libre. Sin pista, el rival lleva el suyo.
    var libre = entrada;
    if (_suena == pista) {
      // Lo que falta es aproximado: se busca el primer golpe de ese compás.
      final van = ((entrada - _inicio) / pista.compas - 0.35).ceil();
      libre = _inicio + van * pista.compas;
    }
    // Se vuelve a calzar en cada verso, porque un video puede correrse o saltar.
    void calzar() {
      if (_suena != pista) return;
      final van = ((libre - _inicio) / pista.compas).round();
      libre = _inicio + van * pista.compas;
    }

    var suena = false;
    for (var i = 0; ; i++) {
      final texto = await Future.any([
        verso(i),
        corte.future.then((_) => null),
      ]);
      if (corte.isCompleted) return () => -1.0;
      if (texto == null) break;
      Float32List? onda;
      try {
        onda = await _estudio.grabar(texto, rival, pista);
      } catch (e) {
        debugPrint('No se pudo cargar la voz: $e');
      }
      if (corte.isCompleted) return () => -1.0;
      if (onda == null) {
        // Sin grabación, al menos que se oiga lo que dice.
        await _esperar(libre - audio.currentTime);
        if (corte.isCompleted) return () => -1.0;
        alEmpezar?.call(desde(libre));
        alEmpezar = null;
        await decir(texto);
        if (corte.isCompleted) return () => -1.0;
        while (libre < audio.currentTime) {
          libre += pista.compas;
        }
        suena = false;
        continue;
      }
      calzar();
      while (libre < audio.currentTime + 0.05 + adelanto) {
        libre += pista.compas;
      }
      final entra = libre;
      final sonido = audio.createBuffer(1, onda.length, hzVoz)
        ..copyToChannel(onda.toJS, 0);
      _versos.add(_conectar(sonido, _ganancia(1))..start(entra - adelanto));
      libre += pista.compas;
      suena = true;
      if (alEmpezar != null) {
        final avisar = alEmpezar;
        alEmpezar = null;
        unawaited(
          _esperar(entra - adelanto - audio.currentTime).then((_) {
            if (!corte.isCompleted) avisar(desde(entra));
          }),
        );
      }
      // Deja respirar a la pantalla antes de preparar el siguiente.
      await Future<void>.delayed(Duration.zero);
      if (corte.isCompleted) return () => -1.0;
    }
    if (suena) await _esperar(libre - relevo - audio.currentTime);
    if (!corte.isCompleted) _versos.clear();
    return desde(libre);
  }

  @override
  Future<void> decir(String texto) async {
    if (!globalContext.has('speechSynthesis')) return;
    final dicho = _dicho = Completer<void>();
    void terminar(web.Event _) {
      if (!dicho.isCompleted) dicho.complete();
    }

    final sintesis = web.window.speechSynthesis;
    final voz = elegirVoz(sintesis.getVoices().toDart, (v) => v.lang);
    final frase = _frase = web.SpeechSynthesisUtterance(texto)
      ..lang = voz?.lang ?? 'es-MX'
      ..rate = 0.95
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

  web.SpeechRecognition _nuevoOido() {
    final idioma = web.window.navigator.language;
    return _reconocedor!.callAsConstructor<web.SpeechRecognition>()
      ..lang = idioma.startsWith('es') ? idioma : 'es-MX'
      ..continuous = true
      ..interimResults = true;
  }

  static Falla? _falla(String error) => switch (error) {
    'no-speech' || 'aborted' => null,
    'not-allowed' => Falla.permiso,
    'audio-capture' => Falla.microfono,
    _ => Falla.servicio,
  };

  @override
  Future<String?> escuchar(
    void Function(String parcial) alOir, {
    required bool conReloj,
    String recien = '',
    void Function()? alAbrir,
  }) {
    _estudio.despertar();
    final verso = _verso = Completer<String?>();
    _crudo = _oidoHasta = '';
    _antes = null;
    _cerrando = false;
    _conReloj = conReloj;
    _recien = recien;
    _abrirOido(verso, alOir, alAbrir: alAbrir);
    return verso.future;
  }

  @override
  void tuTurno() {
    if (_verso == null || _antes != null) return;
    _antes = _crudo;
    if (_conReloj) return;
    // Safari a veces queda sordo sin avisar: no se le espera para siempre.
    _silencio = Timer(esperaSinVoz, cerrarVerso);
  }

  /// Enciende el micrófono. Algunos navegadores lo apagan en cada pausa: se
  /// vuelve a encender hasta que el silencio cierre el turno.
  void _abrirOido(
    Completer<String?> verso,
    void Function(String parcial) alOir, {
    void Function()? alAbrir,
  }) {
    final antes = _crudo;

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
      _crudo = antes.isEmpty ? nuevo : '$antes\n$nuevo';
      final previo = _antes;
      if (previo == null) return;
      _oidoHasta = sinCuenta(_crudo, previo, _recien);
      if (_oidoHasta.isEmpty) return;
      alOir(_oidoHasta);
      if (_conReloj || _cerrando) return;
      // Safari no siempre avisa que el verso terminó.
      _silencio?.cancel();
      _silencio = Timer(pausaDeCierre, () {
        // Tras tanto silencio ya no viene nada más: no se espera al final.
        _oido?.stop();
        _terminar();
      });
    }

    void alFallar(web.SpeechRecognitionErrorEvent e) {
      if (_verso != verso) return;
      // Un silencio a mitad del turno no lo termina: decide el reloj.
      if (e.error == 'no-speech' &&
          (_conReloj || _antes == null || _oidoHasta.isNotEmpty)) {
        return;
      }
      _terminar(_falla(e.error));
    }

    void alEmpezar(web.Event _) {
      if (_verso != verso) return;
      _despertar();
      alAbrir?.call();
    }

    void alTerminar(web.Event _) {
      if (_verso != verso) return;
      final sigue =
          _conReloj ||
          _antes == null ||
          _oidoHasta.isNotEmpty && (_silencio?.isActive ?? false);
      if (_cerrando || !sigue) return _terminar();
      _abrirOido(verso, alOir);
    }

    try {
      _oido = _nuevoOido()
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
    if (_verso == null || _cerrando) return;
    _cerrando = true;
    _silencio?.cancel();
    // Al apagarse entrega las últimas palabras y avisa.
    _silencio = Timer(esperaFinal, _terminar);
    _oido?.stop();
  }

  @override
  void callar() {
    _corte?.complete();
    _corte = null;
    for (final verso in _versos) {
      verso.stop();
    }
    _versos.clear();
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

/// El lugar de la pantalla donde vive el reproductor de YouTube.
class _Video extends StatefulWidget {
  const _Video({
    super.key,
    required this.id,
    required this.alMontar,
    required this.alQuitar,
  });

  final String id;
  final void Function(VideoDeYoutube) alMontar, alQuitar;

  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  VideoDeYoutube? _video;

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'div',
    onElementCreated: (caja) => widget.alMontar(
      _video = VideoDeYoutube(widget.id, caja as web.HTMLElement),
    ),
  );

  @override
  void dispose() {
    if (_video case final video?) {
      widget.alQuitar(video);
      video.cerrar();
    }
    super.dispose();
  }
}
