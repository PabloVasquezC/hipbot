import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:hipbot/duelo/cabina.dart';
import 'package:hipbot/duelo/enlace.dart';
import 'package:hipbot/voz/pistas.dart';

/// Une a todos los que abren el mismo código, con demora y en orden.
class RedFalsa {
  RedFalsa(this.ahora, {this.base = 150, this.varia = 100});

  final DateTime Function() ahora;
  final int base, varia;
  final _salas = <String, List<_EnlaceFalso>>{};
  final _azar = Random(5);
  var mensajes = 0;

  /// Nada llega más.
  var muerta = false;

  Future<Enlace> abrir(String codigo) async {
    final sala = _salas[codigo] ??= [];
    final enlace = _EnlaceFalso(this, sala);
    sala.add(enlace);
    return enlace;
  }
}

class _EnlaceFalso implements Enlace {
  _EnlaceFalso(this.red, this.sala);

  final RedFalsa red;
  final List<_EnlaceFalso> sala;
  final _llegan = StreamController<Map<String, Object?>>.broadcast();
  late var _ultima = red.ahora();

  @override
  Stream<Map<String, Object?>> get mensajes => _llegan.stream;

  @override
  void enviar(Map<String, Object?> mensaje) {
    if (red.muerta) return;
    red.mensajes++;
    for (final otro in sala.where((e) => e != this)) {
      final llega = red.ahora().add(
        Duration(milliseconds: red.base + red._azar.nextInt(red.varia + 1)),
      );
      if (llega.isAfter(otro._ultima)) otro._ultima = llega;
      Timer(otro._ultima.difference(red.ahora()), () {
        if (!otro._llegan.isClosed) otro._llegan.add({...mensaje});
      });
    }
  }

  @override
  Future<void> cerrar() async {
    sala.remove(this);
    await _llegan.close();
  }
}

/// Un teléfono con su propio reloj y alguien que da un golpe seco en cada tiempo de
/// la pista que oye. Mezcla lo que suena, para poder medirlo.
class CabinaFalsa implements Cabina {
  CabinaFalsa(this._reloj, {required this.corrido, this.hz = 48000});

  final DateTime Function() _reloj;

  /// Lo que marca el reloj de este teléfono al empezar.
  final double corrido;
  late final DateTime _desde = _reloj();
  Timer? _microfono;
  @override
  final double hz;

  @override
  double get ahora =>
      _reloj().difference(_desde).inMicroseconds / 1e6 + corrido;
  @override
  final salida = 0.04;
  @override
  final vuelta = 0.07;
  @override
  AlOir? alOir;

  /// Las pistas que sonaron, con el segundo de su primer golpe.
  final puestas = <(Pista, double)>[];
  final sonidos = <(double, Float32List)>[];
  var cerrada = false;

  @override
  Future<void> abrir() async {
    var cuadro = (ahora * hz).round();
    _microfono ??= Timer.periodic(const Duration(milliseconds: 43), (_) {
      while (cuadro / hz + 2048 / hz < ahora) {
        alOir?.call(cuadro / hz, _oirse(cuadro), hz);
        cuadro += 2048;
      }
    });
  }

  Float32List _oirse(int cuadro) {
    final x = Float32List(2048);
    final puesta = puestas.lastOrNull;
    if (puesta == null) return x;
    final (pista, inicio) = puesta;
    final golpe = pista.compas / 4;
    for (var i = 0; i < x.length; i++) {
      final t = (cuadro + i) / hz - vuelta - inicio;
      if (t < 0) continue;
      final van = t % golpe;
      x[i] = 0.8 * exp(-van * 120) * sin(2 * pi * 500 * van + pi / 2);
    }
    return x;
  }

  @override
  Future<void> cargar(Pista pista) async {}
  @override
  void poner(Pista pista, double cuando) => puestas.add((pista, cuando));
  @override
  void sonar(Float32List x, double cuando, {double fuerza = 1}) =>
      sonidos.add((cuando, x));
  @override
  void parar() {}
  @override
  Future<void> cerrar() async {
    cerrada = true;
    _microfono?.cancel();
  }
}
