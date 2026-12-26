/// Las piezas con que se arma una lección.
library;

import '../cerebro/taller.dart';

enum Grupo {
  sonido('Sonido y ritmo'),
  estructuras('Estructuras poéticas'),
  palabras('Juegos de palabras'),
  ideas('Ideas que golpean');

  const Grupo(this.titulo);

  final String titulo;
}

class Ejemplo {
  const Ejemplo(
    this.texto,
    this.nota, {
    this.origen,
    this.pareado = false,
    this.esquema,
  });

  /// Lo que va entre asteriscos se destaca en pantalla.
  final String texto;

  /// Por qué el ejemplo funciona.
  final String nota;

  /// Lo destacado rima entre sí: cada sílaba se pinta igual que su pareja,
  /// contando desde el final de cada trozo.
  final bool pareado;

  /// Si es una estrofa, la letra de rima de cada verso: «abba». El guion marca
  /// un verso suelto.
  final String? esquema;

  /// De quién es, si no se escribió para la app.
  final String? origen;
}

/// Un espacio para probar el recurso y que la app lo revise.
class Taller {
  const Taller({
    required this.consigna,
    required this.campos,
    required this.revisar,
    this.renglones = 1,
  });

  final String consigna;

  /// Cada campo con un ejemplo de lo que se puede escribir.
  final List<({String etiqueta, String ejemplo})> campos;
  final Revisar revisar;

  /// Cuántos versos se escriben en cada campo.
  final int renglones;
}

class Pregunta {
  const Pregunta(this.texto, this.opciones, this.correcta, this.porque);

  final String texto;
  final List<String> opciones;
  final int correcta;
  final String porque;
}

class Leccion {
  const Leccion({
    required this.id,
    required this.grupo,
    required this.titulo,
    required this.resumen,
    required this.explicacion,
    required this.ejemplos,
    required this.consejo,
    required this.preguntas,
    this.taller,
    this.pasos = const [],
  });

  final String id;
  final Grupo grupo;
  final String titulo;
  final String resumen;
  final String explicacion;
  final List<Ejemplo> ejemplos;

  /// Cómo se arma, parte por parte.
  final List<({String titulo, String texto})> pasos;

  /// Cómo usarlo en una batalla.
  final String consejo;
  final List<Pregunta> preguntas;
  final Taller? taller;
}
