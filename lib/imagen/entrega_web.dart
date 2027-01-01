import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui';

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

/// Abre el menú de compartir del teléfono.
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
