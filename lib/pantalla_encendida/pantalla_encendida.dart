/// Mantiene encendida la pantalla del teléfono. Quien rapea no la toca, y el
/// teléfono la bloquearía a mitad de la pista.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'encender_nativa.dart'
    if (dart.library.js_interop) 'encender_web.dart'
    as equipo;

class PantallaEncendida extends StatefulWidget {
  const PantallaEncendida({
    super.key,
    required this.activa,
    required this.child,
  });

  /// Verdadero mientras no haya que dejar que se apague.
  final bool activa;
  final Widget child;

  /// Las pruebas ponen aquí un equipo falso.
  @visibleForTesting
  static Future<void> Function(bool si) encender = equipo.encender;

  @override
  State<PantallaEncendida> createState() => _PantallaEncendidaState();
}

class _PantallaEncendidaState extends State<PantallaEncendida> {
  /// Cuántas la necesitan: al cambiar de pantalla conviven dos.
  static var _activas = 0;

  @override
  void initState() {
    super.initState();
    if (widget.activa) _contar(1);
  }

  @override
  void didUpdateWidget(PantallaEncendida anterior) {
    super.didUpdateWidget(anterior);
    if (widget.activa != anterior.activa) _contar(widget.activa ? 1 : -1);
  }

  @override
  void dispose() {
    if (widget.activa) _contar(-1);
    super.dispose();
  }

  static void _contar(int cuantas) {
    final antes = _activas > 0;
    _activas += cuantas;
    if (antes != _activas > 0) unawaited(_pedir(_activas > 0));
  }

  static Future<void> _pedir(bool si) async {
    try {
      await PantallaEncendida.encender(si);
    } catch (e) {
      // Con poca batería el equipo puede negarse: se rapea igual.
      debugPrint('La pantalla puede apagarse: $e');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
