/// Un rato rapeando solo sobre la pista, sin turnos: la cuenta, el micrófono
/// abierto de principio a fin y en qué compás llegó cada palabra.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../voz/pistas.dart';
import '../voz/rivales.dart';
import '../voz/voz.dart';

class Sesion {
  Sesion({
    required this.voz,
    required this.pista,
    required this.compases,
    required this.hablando,
    required TickerProvider vsync,
    required this.alMarcar,
    required this.alOir,
    required this.alTerminar,
    required this.alFallar,
  }) {
    _marcha = vsync.createTicker((_) => _marcar());
  }

  final Voz voz;
  final Pista pista;

  /// Cuántos compases dura.
  final int compases;

  /// Falso si se escribe: no se abre el micrófono.
  final bool hablando;

  /// En cada cuadro, con los compases que van.
  final ValueChanged<double> alMarcar;
  final VoidCallback alOir;
  final VoidCallback alTerminar;
  final ValueChanged<String> alFallar;

  /// Los compases que se han oído, negativos en la cuenta, o null si la pista
  /// todavía no parte.
  final van = ValueNotifier<double?>(null);

  /// Lo que se ha oído, y en qué compás llegó cada palabra.
  var texto = '';
  final llegadas = <double>[];
  List<String> get oidas =>
      texto.trim().isEmpty ? const [] : texto.trim().split(RegExp(r'\s+'));

  late final Ticker _marcha;
  Pulso? _pulso;
  Timer? _tope;
  var _empezo = false;
  var _cerrando = false;
  var _fin = false;

  Future<void> empezar(Rival rival) async {
    // La pista y el micrófono se piden juntos: el navegador solo los acepta
    // dentro del toque.
    final suena = voz.sonarPista(pista);
    final abierto = Completer<void>();
    if (hablando) {
      unawaited(_escuchar(abierto));
    } else {
      abierto.complete();
    }
    // Puede tener que esperar a que el usuario dé permiso.
    await abierto.future;
    if (!await suena) {
      return _fallar(
        pista.youtube == null
            ? 'No pude poner ${pista.nombre}. Elige otra pista.'
            : 'El video no partió. Toca su play y prueba de nuevo.',
      );
    }
    if (_fin) return;
    final cuenta = await voz.contar(rival, pista);
    if (_fin) return;
    final compas = pista.compas;
    _pulso = () => cuenta() - compas;
    unawaited(_marcha.start());
    // Por si el audio se queda pegado.
    _tope = Timer(
      Duration(milliseconds: ((compases + 1) * compas * 1000).round() + 5000),
      cerrar,
    );
  }

  Future<void> _escuchar(Completer<void> abierto) async {
    try {
      final todo = await voz.escuchar(
        _oir,
        conReloj: true,
        alAbrir: () {
          if (!abierto.isCompleted) abierto.complete();
        },
      );
      if (_fin) return;
      if (todo != null) _oir(todo);
      _terminar();
    } on FallaDeVoz catch (e) {
      _fallar(e.falla.mensaje);
    } finally {
      if (!abierto.isCompleted) abierto.complete();
    }
  }

  void _oir(String parcial) {
    if (_fin) return;
    texto = parcial;
    final cuantas = oidas.length;
    final ahora = _ahora;
    while (llegadas.length < cuantas) {
      llegadas.add(ahora);
    }
    llegadas.length = cuantas;
    alOir();
  }

  /// Suma [palabras] escritas en este momento.
  void escribir(String palabras) => _oir('$texto $palabras'.trim());

  double get _ahora => (_pulso?.call() ?? 0) / pista.compas;

  void _marcar() {
    final ahora = _ahora;
    van.value = ahora;
    if (ahora >= 0 && !_empezo) {
      _empezo = true;
      if (hablando) voz.tuTurno();
    }
    alMarcar(ahora);
    if (ahora >= compases) cerrar();
  }

  /// Termina, esperando las últimas palabras.
  void cerrar() {
    if (_cerrando || _fin) return;
    _cerrando = true;
    _marcha.stop();
    _tope?.cancel();
    if (!hablando || !_empezo) return _terminar();
    voz.cerrarVerso();
    _tope = Timer(esperaFinal + const Duration(milliseconds: 800), _terminar);
  }

  void _terminar() {
    if (_fin) return;
    _apagar();
    alTerminar();
  }

  void _fallar(String mensaje) {
    if (_fin) return;
    _apagar();
    alFallar(mensaje);
  }

  void _apagar() {
    _fin = true;
    _marcha.stop();
    _tope?.cancel();
    voz
      ..callar()
      ..pararPista();
  }

  /// La corta sin avisar.
  void soltar() {
    if (!_fin) _apagar();
    _marcha.dispose();
  }
}
