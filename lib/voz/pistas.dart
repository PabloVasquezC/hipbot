/// Las pistas de rap. Las genera herramientas/crear_pistas.py.
library;

enum Pista {
  boombap('Boom bap', 90, 0.17),
  trap('Trap', 72, 0),
  lofi('Lo-fi', 80, 0.24),
  viejaEscuela('Vieja escuela', 100, 0.08, 'vieja_escuela');

  const Pista(this.nombre, this.bpm, this.swing, [this._archivo]);

  final String nombre;
  final int bpm;

  /// Cuánto se atrasan las semicorcheas débiles, en semicorcheas.
  final double swing;
  final String? _archivo;

  /// Su ruta dentro de assets.
  String get archivo => 'pistas/${_archivo ?? name}.wav';

  /// Lo que dura una semicorchea, en segundos.
  double get semicorchea => 15 / bpm;
  double get compas => 16 * semicorchea;

  /// El segundo del compás en que suena una semicorchea.
  double momento(double lugar) =>
      (lugar + (lugar % 2 == 1 ? swing : 0)) * semicorchea;
}
