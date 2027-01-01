import 'package:hipbot/comunidad/comunidad.dart';

/// Una comunidad en memoria. [rechazo] hace fallar el pedido que sigue.
class ComunidadFalsa implements Comunidad {
  ComunidadFalsa([this.rimas = const []]);

  List<RimaPublicada> rimas;
  String? nombre;
  String? rechazo;
  final reportes = <int, Motivo>{};
  final _bloqueados = <Mc>[];

  void _revisar() {
    final mensaje = rechazo;
    rechazo = null;
    if (mensaje != null) throw Rechazo(mensaje);
  }

  @override
  bool get tieneCuenta => nombre != null;

  @override
  Future<List<RimaPublicada>> leer({int? antesDe, bool mias = false}) async {
    _revisar();
    return [
      for (final r in rimas)
        if ((antesDe == null || r.id < antesDe) &&
            (!mias || r.mia) &&
            !_bloqueados.contains(r.autor))
          r,
    ].take(Comunidad.porPagina).toList();
  }

  @override
  Future<void> entrar(String nombre) async {
    _revisar();
    this.nombre = nombre;
  }

  @override
  Future<void> publicar(String texto, {required bool delBot}) async {
    _revisar();
    rimas = [
      RimaPublicada(
        id: rimas.isEmpty ? 1 : rimas.first.id + 1,
        autor: (id: 'yo', nombre: nombre!),
        texto: texto,
        delBot: delBot,
        mia: true,
      ),
      ...rimas,
    ];
  }

  @override
  Future<void> borrar(int rima) async =>
      rimas = rimas.where((r) => r.id != rima).toList();

  @override
  Future<void> reportar(int rima, Motivo motivo) async =>
      reportes[rima] = motivo;

  @override
  Future<List<Mc>> bloqueados() async => [..._bloqueados];

  @override
  Future<void> bloquear(String mc) async =>
      _bloqueados.add(rimas.firstWhere((r) => r.autor.id == mc).autor);

  @override
  Future<void> desbloquear(String mc) async =>
      _bloqueados.removeWhere((m) => m.id == mc);

  @override
  Future<void> borrarCuenta() async {
    rimas = rimas.where((r) => !r.mia).toList();
    nombre = null;
  }
}
