import 'dart:async';
import 'dart:typed_data';

import 'package:hipbot/voz/pistas.dart';
import 'package:hipbot/voz/rivales.dart';
import 'package:hipbot/voz/tempo.dart';
import 'package:hipbot/voz/voz.dart';
import 'package:material_ui/material_ui.dart';

/// Anota lo que suena y deja que la prueba haga de usuario.
class VozFalsa implements Voz {
  final dichos = <String>[];
  var adelantados = <String>[];
  double? faltan;
  Completer<String?>? _corte;
  Pista? pista;
  Rival? rival;
  Completer<String?>? verso;
  void Function(String)? alOir;
  var cuentas = 0;

  /// Los turnos del usuario que empezaron y los que cortó el reloj.
  var turnos = 0, cortes = 0;

  /// El reloj de la prueba.
  DateTime Function() ahora = DateTime.now;
  Falla? sinPermiso;

  @override
  var puedeEscuchar = true;
  @override
  Future<bool> sonarPista(Pista p) async {
    if (sinPista) return false;
    pista = p;
    desdePista ??= ahora();
    return true;
  }

  /// El navegador no dejó sonar la pista.
  var sinPista = false;
  DateTime? desdePista;
  final guardadas = <String>{};
  @override
  double? get avance => pista == null
      ? null
      : ahora().difference(desdePista!).inMicroseconds / 1e6;
  final saltos = <double>[];
  @override
  bool saltar(double segundos) {
    saltos.add(segundos);
    desdePista = desdePista!.subtract(
      Duration(microseconds: (segundos * 1e6).round()),
    );
    return true;
  }

  @override
  bool get puedeScratchear => true;

  /// Por dónde fue la mano sobre el vinilo, o null si no lo tiene.
  List<double>? mano;
  var sueltas = 0;
  @override
  bool agarrar() {
    if (pista == null) return false;
    mano = [];
    return true;
  }

  @override
  void girar(double segundos) => mano!.add(segundos);
  @override
  void soltar() => sueltas++;

  @override
  bool marcarGolpes = false;
  @override
  bool get puedeMarcarGolpes => true;
  Huella? huella;
  @override
  Future<Huella?> leerPista(Uint8List bytes) async => huella;
  @override
  Future<void> guardarPista(String id, Uint8List bytes) async =>
      guardadas.add(id);
  @override
  Future<void> conservarPistas(Set<String> ids) async =>
      guardadas.retainAll(ids);
  @override
  bool get puedeYoutube => true;
  @override
  Widget? video(Pista pista) =>
      pista.youtube == null ? null : Placeholder(key: ValueKey(pista.youtube!));
  @override
  String? tituloDelVideo;
  @override
  void pararPista() => pista = desdePista = null;
  @override
  void preparar(Rival rival, Pista pista) {}
  @override
  Future<Pulso> contar(Rival rival, Pista pista) async {
    cuentas++;
    return _desdeAhora();
  }

  Pulso _desdeAhora() {
    final desde = ahora();
    return () => ahora().difference(desde).inMicroseconds / 1e6;
  }

  @override
  Future<Pulso> rapear(
    Future<String?> Function(int i) verso,
    Rival rival,
    Pista pista, {
    double faltan = 0,
    void Function(Pulso pulso)? alEmpezar,
  }) async {
    this.rival = rival;
    this.faltan = faltan;
    final corte = _corte = Completer();
    for (var i = 0; ; i++) {
      final v = await Future.any([verso(i), corte.future]);
      if (corte.isCompleted || v == null) break;
      dichos.add(v);
      if (i == 0) alEmpezar?.call(_desdeAhora());
    }
    return _desdeAhora();
  }

  @override
  void adelantar(List<String> versos, Rival rival) => adelantados = versos;
  @override
  Future<void> decir(String texto) async => dichos.add(texto);
  @override
  Future<String?> escuchar(
    void Function(String) alOir, {
    required bool conReloj,
    String recien = '',
    void Function()? alAbrir,
  }) async {
    if (sinPermiso case final falla?) throw FallaDeVoz(falla);
    this.alOir = alOir;
    final oido = verso = Completer();
    alAbrir?.call();
    return oido.future;
  }

  @override
  void tuTurno() => turnos++;
  @override
  void cerrarVerso() => cortes++;
  @override
  void callar() {
    if (_corte case final c? when !c.isCompleted) c.complete(null);
    final v = verso;
    verso = null;
    if (v != null && !v.isCompleted) v.complete(null);
  }
}
