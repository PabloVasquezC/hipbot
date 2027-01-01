import 'dart:typed_data';
import 'dart:ui';

import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

const puedeCompartir = true;

/// Dónde queda la imagen al descargarla.
const destino = 'Quedó en tu galería.';

/// Abre el menú de compartir del teléfono. En iPad sale desde [origen].
Future<void> compartir(Uint8List png, String nombre, Rect origen) =>
    SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: ['$nombre.png'],
        sharePositionOrigin: origen,
      ),
    );

Future<void> descargar(Uint8List png, String nombre) async {
  // Pregunta solo si el sistema lo exige y todavía no se ha dado.
  await Gal.requestPermission();
  await Gal.putImageBytes(png, name: nombre);
}
