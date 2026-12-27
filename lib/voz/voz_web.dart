/// La voz en el navegador, sin plugins: Web Audio repite la pista sin cortes y
/// lleva a los rivales con el mismo reloj, así cada sílaba cae a tiempo.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import 'pistas.dart';
import 'rapeo.dart';
import 'rivales.dart';
import 'voz.dart';

Voz crearVoz() => VozWeb();

/// La pista va por debajo de la voz, y no cambia de volumen en la batalla.
const _nivelPista = 0.45;

class VozWeb implements Voz {
  web.AudioContext? _audio;
  final _grabaciones = <Pista, web.AudioBuffer>{};
  web.AudioBufferSourceNode? _fuente;
  Pista? _suena;
  Pista? _pedida;
  var _inicio = 0.0;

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

  web.AudioBufferSourceNode _conectar(web.AudioBuffer sonido, double nivel) {
    final audio = _audio!;
    final ganancia = audio.createGain()..connect(audio.destination);
    ganancia.gain.value = nivel;
    return audio.createBufferSource()
      ..buffer = sonido
      ..connect(ganancia);
  }

  @override
  Future<void> sonarPista(Pista pista) async {
    _pedida = pista;
    try {
      final audio = _despertar();
      var sonido = _grabaciones[pista];
      if (sonido == null) {
        final datos = await rootBundle.load('assets/${pista.archivo}');
        // Se copia porque decodificar deja inservible el original.
        final copia = Uint8List.fromList(
          datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes),
        );
        sonido = _grabaciones[pista] = await audio
            .decodeAudioData(copia.buffer.toJS)
            .toDart;
      }
      if (_pedida != pista || _suena == pista) return;
      _fuente?.stop();
      _inicio = audio.currentTime + 0.05;
      _fuente = _conectar(sonido, _nivelPista)
        ..loop = true
        ..start(_inicio);
      _suena = pista;
    } catch (e) {
      debugPrint('La pista no pudo sonar: $e');
    }
  }

  @override
  void pararPista() {
    _pedida = _suena = null;
    _fuente
      ?..stop()
      ..disconnect();
    _fuente = null;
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
    _versos.add(_conectar(sonido, 1)..start(entra, entra - desde));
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
  Future<void> rapear(
    List<String> versos,
    Rival rival,
    Pista pista, {
    void Function()? alEmpezar,
  }) async {
    final audio = _despertar();
    final corte = _corte ??= Completer<void>();
    // Sin pista, el rival lleva su propio compás.
    final inicio = _suena == pista ? _inicio : audio.currentTime;
    double comienzo(int compas) => inicio + compas * pista.compas;

    int? compas;
    for (final (i, verso) in versos.indexed) {
      // Mientras suena uno se prepara el que sigue. Para que no haya cortes, el
      // primero espera al segundo.
      final siguiente = i + 1 < versos.length
          ? _estudio.adelantar(versos[i + 1], rival)
          : null;
      Float32List? onda;
      try {
        onda = await _estudio.grabar(verso, rival, pista);
      } catch (e) {
        debugPrint('No se pudo cargar la voz: $e');
      }
      if (i == 0) await siguiente;
      if (corte.isCompleted) return;
      if (onda == null) {
        // Sin grabación, al menos que se oiga lo que dice.
        if (compas != null) {
          await _esperar(comienzo(compas + 1) - audio.currentTime);
        }
        if (corte.isCompleted) return;
        alEmpezar?.call();
        alEmpezar = null;
        await decir(verso);
        if (corte.isCompleted) return;
        continue;
      }
      final pronto = audio.currentTime + 0.05 + adelanto - inicio;
      compas = max((pronto / pista.compas).ceil(), (compas ?? -1) + 1);
      final sonido = audio.createBuffer(1, onda.length, hzVoz)
        ..copyToChannel(onda.toJS, 0);
      _versos.add(_conectar(sonido, 1)..start(comienzo(compas) - adelanto));
      if (alEmpezar != null) {
        final avisar = alEmpezar;
        alEmpezar = null;
        unawaited(
          _esperar(comienzo(compas) - adelanto - audio.currentTime).then((_) {
            if (!corte.isCompleted) avisar();
          }),
        );
      }
      // Deja respirar a la pantalla antes de preparar el siguiente.
      await Future<void>.delayed(Duration.zero);
      if (corte.isCompleted) return;
    }
    if (compas != null) {
      // El turno pasa antes del compás siguiente, con tiempo para la cuenta.
      await _esperar(comienzo(compas + 1) - relevo - audio.currentTime);
    }
    if (!corte.isCompleted) _versos.clear();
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
    void Function()? alAbrir,
  }) {
    _estudio.despertar();
    final verso = _verso = Completer<String?>();
    _crudo = _oidoHasta = '';
    _antes = null;
    _cerrando = false;
    _conReloj = conReloj;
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
      _oidoHasta = sinCuenta(_crudo, previo);
      if (_oidoHasta.isEmpty) return;
      alOir(_oidoHasta);
      if (_conReloj || _cerrando) return;
      // Safari no siempre avisa que el verso terminó.
      _silencio?.cancel();
      _silencio = Timer(pausaDeCierre, cerrarVerso);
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
