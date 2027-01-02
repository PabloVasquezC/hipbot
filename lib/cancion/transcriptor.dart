/// Lo que oye una canción y escribe su letra, y también la hace sonar.
library;

import 'dart:typed_data';

import 'letra.dart';
import 'transcriptor_nativo.dart'
    if (dart.library.js_interop) 'transcriptor_web.dart';

/// Lo que pasó mientras se transcribe.
sealed class Aviso {
  const Aviso();
}

/// Se está bajando lo necesario para oír; [avance] va de 0 a 1.
class Bajando extends Aviso {
  const Bajando(this.avance);

  final double avance;
}

/// Ya puede oír.
class Oyendo extends Aviso {
  const Oyendo();
}

/// Lo que se cantó hasta el segundo [hasta].
class MasLetra extends Aviso {
  const MasLetra(this.palabras, this.hasta);

  final List<Dicha> palabras;
  final double hasta;
}

abstract class Transcriptor {
  factory Transcriptor() => crearTranscriptor();

  /// Falso en los teléfonos: por ahora solo transcribe la versión web.
  static bool get hay => hayTranscriptor;

  /// Abre la canción y dice cuántos segundos dura, o null si no es un audio que
  /// pueda leer.
  Future<double?> abrir(Uint8List bytes);

  /// Escribe la letra de la canción abierta. Termina al llegar al final, o con
  /// un error si no pudo. Si se deja de oír el aviso, deja de transcribir.
  Stream<Aviso> transcribir();

  /// Sigue la canción desde donde iba. Falso si el navegador no la deja sonar.
  Future<bool> sonar();
  void pausar();
  void volverAlInicio();

  /// Ya sonó entera.
  bool get termino;

  /// El segundo por el que va.
  double get segundo;

  /// Libera la memoria. Después de esto no se usa más.
  void soltar();
}
