import 'dart:js_interop';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Dónde queda la imagen al descargarla.
const destino = 'Quedó en tus descargas.';

web.ShareData _datos(Uint8List png, String nombre) => web.ShareData(
  files: [
    web.File(
      [png.toJS].toJS,
      '$nombre.png',
      web.FilePropertyBag(type: 'image/png'),
    ),
  ].toJS,
);

/// Hay navegadores de computador que no comparten archivos.
final puedeCompartir = () {
  try {
    return web.window.navigator.canShare(_datos(Uint8List(1), 'prueba'));
  } catch (_) {
    return false;
  }
}();

/// El menú de compartir de un computador no tiene Instagram, y una página no
/// puede entregarle un archivo: se descarga y se abre Instagram al lado.
final instagramDirecto = switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.iOS => false,
  _ => true,
};

/// Devuelve lo que le falta hacer al usuario.
Future<String?> publicarEnInstagram(
  Uint8List png,
  String nombre,
  Rect origen,
) async {
  await descargar(png, nombre);
  web.window.open('https://www.instagram.com/', '_blank', 'noopener');
  return 'La imagen quedó en tus descargas. En Instagram toca Crear, elige '
      'Publicación y arrástrala ahí.';
}

/// Abre el menú de compartir del teléfono. Hay que llamarla en el mismo toque:
/// Safari no lo abre si antes se espera algo.
Future<void> compartir(Uint8List png, String nombre, Rect origen) async {
  try {
    await web.window.navigator.share(_datos(png, nombre)).toDart;
  } catch (e) {
    // Cerrar el menú sin elegir nada no es una falla.
    if (!'$e'.contains('AbortError')) rethrow;
  }
}

Future<void> descargar(Uint8List png, String nombre) async {
  final url = web.URL.createObjectURL(
    web.Blob([png.toJS].toJS, web.BlobPropertyBag(type: 'image/png')),
  );
  final enlace = web.HTMLAnchorElement()
    ..href = url
    ..download = '$nombre.png';
  web.document.body!.append(enlace);
  enlace
    ..click()
    ..remove();
  // Safari lee el archivo después del clic.
  Future.delayed(
    const Duration(minutes: 1),
    () => web.URL.revokeObjectURL(url),
  );
}
