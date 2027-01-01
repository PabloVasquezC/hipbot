/// Saca la imagen de la app: la comparte con otra o la deja en el dispositivo.
library;

export 'entrega_nativa.dart' if (dart.library.js_interop) 'entrega_web.dart';
