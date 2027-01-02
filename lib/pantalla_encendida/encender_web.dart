import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

Future<web.WakeLockSentinel>? _permiso;

/// Impide que el teléfono apague la pantalla, o lo vuelve a permitir. Safari
/// solo lo concede junto a un toque: por eso se pide de inmediato y sin el
/// paquete, que antes tiene que bajar un script.
Future<void> encender(bool si) async {
  if (si) {
    // Los navegadores viejos no lo traen.
    if (!web.window.navigator.has('wakeLock')) return;
    await (_permiso = web.window.navigator.wakeLock.request('screen').toDart);
  } else {
    final anterior = _permiso;
    _permiso = null;
    // Si lo había negado, ya se supo al pedirlo.
    final concedido = await anterior?.then<web.WakeLockSentinel?>(
      (permiso) => permiso,
      onError: (_) => null,
    );
    await concedido?.release().toDart;
  }
}
