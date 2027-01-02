/// Las pistas de rap: las de la app, que genera herramientas/crear_pistas.py, y
/// las que trae el usuario.
library;

import 'package:flutter/foundation.dart';

@immutable
class Pista {
  /// Una pista de la app. Empieza justo en el primer golpe de un compás.
  const Pista._(
    this.id,
    this.nombre,
    this.bpm,
    this.swing, [
    this.velocidad = 1,
  ]) : primerGolpe = 0,
       fin = null,
       nivel = 1,
       youtube = null,
       propia = false;

  /// Una pista del usuario: un archivo suyo o, con [youtube], un video.
  const Pista.propia({
    required this.id,
    required this.nombre,
    required this.bpm,
    this.primerGolpe = 0,
    this.fin,
    this.nivel = 1,
    this.youtube,
    this.velocidad = 1,
  }) : swing = 0,
       propia = true;

  static const boombap = Pista._('boombap', 'Boom bap', 90, 0.17);
  static const trap = Pista._('trap', 'Trap', 70, 0);
  static const lofi = Pista._('lofi', 'Lo-fi', 80, 0.24);
  static const viejaEscuela = Pista._(
    'viejaEscuela',
    'Vieja escuela',
    100,
    0.08,
  );
  static const drill = Pista._('drill', 'Drill', 71, 0);
  static const latina = Pista._('latina', 'Latina', 94, 0.06);

  /// Las que trae la app.
  static const values = [boombap, trap, lofi, viejaEscuela, drill, latina];

  final String id;
  final String nombre;

  /// El tempo de la grabación. El que se oye es [tempo].
  final double bpm;

  /// A cuántas veces su velocidad suena. No se guarda: cada vez parte en 1.
  final double velocidad;

  /// Cuánto se atrasan las semicorcheas débiles, en semicorcheas.
  final double swing;

  /// El segundo de la grabación en que cae el primer golpe de un compás.
  final double primerGolpe;

  /// El segundo en que se acaba la música, o null si dura toda la grabación.
  final double? fin;

  /// Por cuánto se multiplica su volumen para que suene igual de fuerte que las
  /// demás. No cambia durante la batalla.
  final double nivel;

  /// El video de YouTube, o null si es una grabación.
  final String? youtube;
  final bool propia;

  /// Su ruta dentro de assets, si es de la app.
  String get archivo =>
      'pistas/${id == viejaEscuela.id ? 'vieja_escuela' : id}.flac';

  /// Los golpes por minuto que se oyen.
  double get tempo => bpm * velocidad;

  /// Lo que dura una semicorchea al oírla, en segundos.
  double get semicorchea => 15 / tempo;
  double get compas => 16 * semicorchea;

  /// El segundo del compás en que suena una semicorchea.
  double momento(double lugar) =>
      (lugar + (lugar % 2 == 1 ? swing : 0)) * semicorchea;

  /// Dónde se repite una grabación que dura [largo] segundos: compases enteros,
  /// para que la vuelta no pierda el ritmo. En segundos de la grabación.
  (double, double) bucle(double largo) {
    final compas = 240 / bpm;
    final desde = primerGolpe < 0 ? primerGolpe + compas : primerGolpe;
    final hasta = (fin ?? largo).clamp(0.0, largo);
    // El margen perdona las milésimas que faltan por redondeo.
    final caben = ((hasta - desde) / compas + 0.01).floor();
    if (caben < 1) return (0, largo);
    final final_ = desde + caben * compas;
    return (desde, final_ < largo ? final_ : largo);
  }

  Pista aVelocidad(double velocidad) => propia
      ? Pista.propia(
          id: id,
          nombre: nombre,
          bpm: bpm,
          primerGolpe: primerGolpe,
          fin: fin,
          nivel: nivel,
          youtube: youtube,
          velocidad: velocidad,
        )
      : Pista._(id, nombre, bpm, swing, velocidad);

  Pista con({
    String? nombre,
    double? bpm,
    double? primerGolpe,
    double? fin,
    double? nivel,
  }) => Pista.propia(
    id: id,
    nombre: nombre ?? this.nombre,
    bpm: bpm ?? this.bpm,
    primerGolpe: primerGolpe ?? this.primerGolpe,
    fin: fin ?? this.fin,
    nivel: nivel ?? this.nivel,
    youtube: youtube,
    velocidad: velocidad,
  );

  factory Pista.leer(Map<String, dynamic> d) => Pista.propia(
    id: d['id'] as String,
    nombre: d['nombre'] as String,
    bpm: (d['bpm'] as num).toDouble(),
    primerGolpe: (d['primerGolpe'] as num).toDouble(),
    fin: (d['fin'] as num?)?.toDouble(),
    nivel: (d['nivel'] as num).toDouble(),
    youtube: d['youtube'] as String?,
  );

  Map<String, dynamic> anotar() => {
    'id': id,
    'nombre': nombre,
    'bpm': bpm,
    'primerGolpe': primerGolpe,
    'fin': fin,
    'nivel': nivel,
    'youtube': youtube,
  };

  @override
  bool operator ==(Object other) =>
      other is Pista &&
      other.id == id &&
      other.nombre == nombre &&
      other.bpm == bpm &&
      other.swing == swing &&
      other.primerGolpe == primerGolpe &&
      other.fin == fin &&
      other.nivel == nivel &&
      other.velocidad == velocidad &&
      other.youtube == youtube;

  @override
  int get hashCode => Object.hash(id, bpm, primerGolpe, velocidad);

  @override
  String toString() => 'Pista($nombre, $bpm)';
}

/// El video al que lleva un [link] de YouTube, o null si no es uno.
String? videoDe(String link) {
  var texto = link.trim();
  if (!texto.contains('://')) texto = 'https://$texto';
  final uri = Uri.tryParse(texto);
  if (uri == null) return null;
  final sitio = uri.host.toLowerCase().replaceFirst(
    RegExp(r'^(www|m|music)\.'),
    '',
  );
  final partes = uri.pathSegments;
  final id = switch (sitio) {
    'youtu.be' => partes.firstOrNull,
    'youtube.com' || 'youtube-nocookie.com' => switch (partes.firstOrNull) {
      'watch' => uri.queryParameters['v'],
      'shorts' || 'embed' || 'live' || 'v' => partes.elementAtOrNull(1),
      _ => null,
    },
    _ => null,
  };
  return id != null && RegExp(r'^[\w-]{11}$').hasMatch(id) ? id : null;
}
