import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'enlace.dart';

/// Una sala en el servidor de la app. Los mensajes pasan de un teléfono al otro y
/// no se guardan.
class EnlaceEnLinea implements Enlace {
  EnlaceEnLinea._(this._servidor, this._canal);

  static Future<Enlace> abrir(SupabaseClient servidor, String codigo) async {
    final canal = servidor.channel('duelo-$codigo');
    final enlace = EnlaceEnLinea._(servidor, canal);
    final abierta = Completer<void>();
    canal.onBroadcast(event: _evento, callback: enlace._recibir).subscribe((
      estado,
      error,
    ) {
      enlace._abierta = estado == RealtimeSubscribeStatus.subscribed;
      if (abierta.isCompleted) return;
      if (enlace._abierta) {
        abierta.complete();
      } else {
        abierta.completeError(error ?? 'La sala no abrió: $estado');
      }
    });
    try {
      await abierta.future.timeout(const Duration(seconds: 12));
    } catch (e) {
      await enlace.cerrar();
      rethrow;
    }
    return enlace;
  }

  static const _evento = 'duelo';

  final SupabaseClient _servidor;
  final RealtimeChannel _canal;
  final _llegan = StreamController<Map<String, Object?>>.broadcast();

  /// Se vuelve a abrir sola si la conexión se corta un momento.
  var _abierta = false;

  @override
  Stream<Map<String, Object?>> get mensajes => _llegan.stream;

  void _recibir(Map<String, dynamic> sobre) {
    final dentro = sobre['payload'];
    final mensaje = (dentro is Map ? dentro : sobre)['mensaje'];
    if (mensaje is Map && !_llegan.isClosed) _llegan.add(mensaje.cast());
  }

  @override
  void enviar(Map<String, Object?> mensaje) {
    // Lo que se dijo sin conexión ya no alcanza a llegar a su compás.
    if (!_abierta) return;
    unawaited(
      _canal
          .sendBroadcastMessage(event: _evento, payload: {'mensaje': mensaje})
          .then((_) {}, onError: (_) {}),
    );
  }

  @override
  Future<void> cerrar() async {
    _abierta = false;
    await _servidor.removeChannel(_canal);
    await _llegan.close();
  }
}
