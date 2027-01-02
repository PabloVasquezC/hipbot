/// Las pistas de rap: las de productores, que recorta
/// herramientas/recortar_pistas.py; las de la app, que genera
/// herramientas/crear_pistas.py, y las que trae el usuario.
library;

import 'package:flutter/foundation.dart';

/// De quién es una pista y con qué licencia se usa. La licencia pide mostrarlo.
@immutable
class Credito {
  const Credito(this.autor, this.disco, this.licencia, this.fuente);

  final String autor;
  final String disco;

  /// El link de la licencia, siempre una CC BY.
  final String licencia;

  /// La página de la canción original.
  final String fuente;

  /// «CC BY 4.0», sacado del link.
  String get nombreDeLicencia =>
      'CC BY ${RegExp(r'by/([\d.]+)').firstMatch(licencia)![1]}';
}

@immutable
class Pista {
  /// Una pista de la app. Empieza justo en el primer golpe de un compás y dura
  /// compases enteros. Con [credito], es de un productor.
  const Pista._(
    this.id,
    this.nombre,
    this.bpm,
    this.swing, {
    this.velocidad = 1,
    this.credito,
    this.formato = 'flac',
  }) : primerGolpe = 0,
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
       credito = null,
       formato = '',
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

  static const _sk = "SK's Beats (Instrumentals)";
  static const didItAll = Pista._(
    'did_it_all',
    'Did It All for the Money',
    88,
    0,

    credito: Credito(
      'SK',
      _sk,
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/SK/20160923191558199/SK_-_Beats_-_Did_it_all_for_the_money',
    ),
  );
  static const letsGetIt = Pista._(
    'lets_get_it',
    "Let's Get It",
    95,
    0,
    formato: 'ogg',
    credito: Credito(
      'SK',
      _sk,
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/SK/20160923191558199/SK_-_Beats_-__Lets_get_it',
    ),
  );
  static const positiveAnthem = Pista._(
    'positive_anthem',
    'Positive Anthem',
    93,
    0,
    formato: 'ogg',
    credito: Credito(
      'SK',
      _sk,
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/SK/20160923191558199/SK_-_Beats_-__Positive_Anthem',
    ),
  );
  static const readyForAction = Pista._(
    'ready_for_action',
    'Ready for Action',
    92,
    0,
    formato: 'ogg',
    credito: Credito(
      'SK',
      _sk,
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/SK/20160923191558199/SK_-_Beats_-__Ready_for_action',
    ),
  );
  static const bottles = Pista._(
    'bottles',
    'Bottles After Bottles',
    70,
    0,
    formato: 'ogg',
    credito: Credito(
      'SK',
      _sk,
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/SK/20160923191558199/SK_-_Beats_-_Bottles_after_bottles',
    ),
  );
  static const overtime = Pista._(
    'overtime',
    'Going into Overtime',
    93,
    0,
    formato: 'ogg',
    credito: Credito(
      'SK',
      _sk,
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/SK/20160923191558199/SK_-_Beats_-_Going_into_overtime',
    ),
  );
  static const hereICome = Pista._(
    'here_i_come',
    'Here I Come',
    93,
    0,
    formato: 'ogg',
    credito: Credito(
      'SK',
      _sk,
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/SK/20160923191558199/SK_-_Beats_-_Here_I_come',
    ),
  );
  static const nightmares = Pista._(
    'nightmares',
    'Nightmares',
    75,
    0,
    formato: 'ogg',
    credito: Credito(
      'SK',
      _sk,
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/SK/20160923191558199/SK_-_Beats_-_Nightmares',
    ),
  );
  static const heat = Pista._(
    'heat',
    'Heat',
    76,
    0,
    formato: 'ogg',
    credito: Credito(
      'Tricky Diesel',
      'Give Me a Beat',
      'https://creativecommons.org/licenses/by/3.0/',
      'https://freemusicarchive.org/music/Tricky_Diesel/Give_Me_a_Beat/Heat_1683',
    ),
  );
  static const worldOfConcrete = Pista._(
    'world_of_concrete',
    'World of Concrete',
    97,
    0,
    formato: 'ogg',
    credito: Credito(
      'Tricky Diesel',
      'Give Me a Beat',
      'https://creativecommons.org/licenses/by/3.0/',
      'https://freemusicarchive.org/music/Tricky_Diesel/Give_Me_a_Beat/World_of_Concrete',
    ),
  );
  static const myLove = Pista._(
    'my_love',
    'My Love',
    90,
    0,
    formato: 'ogg',
    credito: Credito(
      'Tricky Diesel',
      'Give Me a Beat',
      'https://creativecommons.org/licenses/by/3.0/',
      'https://freemusicarchive.org/music/Tricky_Diesel/Give_Me_a_Beat/My_Love',
    ),
  );
  static const journey = Pista._(
    'journey',
    'Journey',
    67.5,
    0,
    formato: 'ogg',
    credito: Credito(
      'Fleslit',
      'Journey',
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/Fleslit/Journey_1002/01_Journey',
    ),
  );
  static const theVibe = Pista._(
    'the_vibe',
    'The Vibe',
    70,
    0,
    formato: 'ogg',
    credito: Credito(
      'Fleslit',
      'Journey',
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/Fleslit/Journey_1002/07_The_Vibe',
    ),
  );
  static const coldStart = Pista._(
    'cold_start',
    'Cold Start',
    80,
    0,
    formato: 'ogg',
    credito: Credito(
      'Fleslit',
      'Journey',
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/Fleslit/Journey_1002/09_Cold_Start',
    ),
  );
  static const immortal = Pista._(
    'immortal',
    'Immortal',
    72.5,
    0,
    formato: 'ogg',
    credito: Credito(
      'Fleslit',
      'Journey',
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/Fleslit/Journey_1002/11_Immortal',
    ),
  );
  static const somethingElated = Pista._(
    'something_elated',
    'Something Elated',
    88,
    0,
    formato: 'ogg',
    credito: Credito(
      'Broke For Free',
      'Something EP',
      'https://creativecommons.org/licenses/by/3.0/us/',
      'https://freemusicarchive.org/music/Broke_For_Free/Something_EP/Broke_For_Free_-_Something_EP_-_05_Something_Elated',
    ),
  );
  static const selah = Pista._(
    'selah',
    'Selah',
    90,
    0,
    formato: 'ogg',
    credito: Credito(
      'Cyrus',
      'Beginning EP',
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/Cyrus/Beginning_EP/Selah',
    ),
  );
  static const beatCookUp = Pista._(
    'beat_cook_up',
    'Beat Cook Up 5',
    80,
    0,
    formato: 'ogg',
    credito: Credito(
      'JBlanked',
      'Friendly Takeover',
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/JBlanked/Friendly_Takeover/Beat_Cook_Up_5',
    ),
  );
  static const sendMe = Pista._(
    'send_me',
    'Send Me',
    69,
    0,
    formato: 'ogg',
    credito: Credito(
      'JBlanked',
      'Horizon',
      'https://creativecommons.org/licenses/by/4.0/',
      'https://freemusicarchive.org/music/J_Blanked_On_This_Beat/Horizon_1091/JBlanked_-_02_-_Send_Me',
    ),
  );
  static const honeysPie = Pista._(
    'honeys_pie',
    'Honeys Pie',
    100,
    0,
    formato: 'ogg',
    credito: Credito(
      'Wake',
      'Bonus Beat Blast 2011',
      'https://creativecommons.org/licenses/by/3.0/',
      'https://freemusicarchive.org/music/Wake/Bonus_Beat_Blast_2011/69_wake-honeys_pie',
    ),
  );
  static const steppin = Pista._(
    'steppin',
    'Steppin',
    100,
    0,
    formato: 'ogg',
    credito: Credito(
      'Wake',
      'Bonus Beat Blast 2011',
      'https://creativecommons.org/licenses/by/3.0/',
      'https://freemusicarchive.org/music/Wake/Bonus_Beat_Blast_2011/72_wake-steppin',
    ),
  );

  /// Las de productores, de la más lenta a la más rápida.
  static const reales = [
    journey,
    sendMe,
    bottles,
    theVibe,
    immortal,
    nightmares,
    heat,
    coldStart,
    beatCookUp,
    didItAll,
    somethingElated,
    myLove,
    selah,
    readyForAction,
    positiveAnthem,
    overtime,
    hereICome,
    letsGetIt,
    worldOfConcrete,
    honeysPie,
    steppin,
  ];

  /// Las que se hicieron para la app.
  static const nuestras = [boombap, trap, lofi, viejaEscuela, drill, latina];

  /// La que viene puesta.
  static const inicial = didItAll;

  /// Las que trae la app.
  static const values = [...reales, ...nuestras];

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

  /// De quién es, si es de un productor.
  final Credito? credito;

  /// La extensión de su archivo, si es de la app.
  final String formato;

  /// Su ruta dentro de assets, si es de la app.
  String get archivo =>
      'pistas/${id == viejaEscuela.id ? 'vieja_escuela' : id}.$formato';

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
      : Pista._(
          id,
          nombre,
          bpm,
          swing,
          velocidad: velocidad,
          credito: credito,
          formato: formato,
        );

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
