import 'dart:io';

import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

const puedeCompartir = true;

/// En Android se puede abrir Instagram con la imagen puesta. En iPhone hay que
/// elegirlo en el menú de compartir.
final instagramDirecto = Platform.isAndroid;

const _canal = MethodChannel('hipbot/instagram');

/// Abre Instagram con la imagen lista para publicar. Si no está instalado,
/// abre el menú de compartir.
Future<String?> publicarEnInstagram(
  Uint8List png,
  String nombre,
  Rect origen,
) async {
  final abrio = await _canal.invokeMethod<bool>('publicar', {
    'bytes': png,
    'nombre': '$nombre.png',
  });
  if (abrio ?? false) return null;
  await compartir(png, nombre, origen);
  return 'No encontré Instagram en este teléfono.';
}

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
