import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

/// Elige un archivo de audio. Null si el usuario se arrepiente.
Future<(String, Uint8List)?> elegirAudio() async {
  final archivo = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Audio',
        mimeTypes: ['audio/*'],
        webWildCards: ['audio/*'],
        uniformTypeIdentifiers: ['public.audio'],
      ),
    ],
  );
  if (archivo == null) return null;
  return (archivo.name, await archivo.readAsBytes());
}
