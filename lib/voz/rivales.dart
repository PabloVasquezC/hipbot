/// Contra quién se puede batallar.
library;

/// Un rival y su voz. Hay tres voces en api/voz.py; [tono] las hace más graves
/// o más agudas, así dos rivales comparten una.
enum Rival {
  hipbot(
    'Hipbot',
    'Robot de voz metálica',
    aspecto: 'robot de cabeza metálica, con audífonos y cadena de oro',
    voz: 'alex',
    tono: 0.94,
    metal: true,
    saludo: 'mi flow es robótico',
    escenario: 0xFFDB2B2B,
  ),
  dora(
    'Reina Dora',
    'Clara y filosa',
    aspecto: 'rapera de afro, con lentes y aros de oro',
    voz: 'dora',
    tono: 1,
    saludo: 'mi flow es un río, tu flow un depósito',
    escenario: 0xFFC4267E,
  ),
  bruno(
    'Don Bruno',
    'Grave, de la vieja guardia',
    aspecto: 'rapero de gorra, lentes oscuros y barba canosa',
    voz: 'santa',
    tono: 0.88,
    saludo: 'yo mando en la pista, yo soy el jefe',
    escenario: 0xFF23804F,
  ),
  alex(
    'Alex Filo',
    'Directo y sin adornos',
    aspecto: 'rapero de capucha y gorra negras, con cadena de oro',
    voz: 'alex',
    tono: 1.06,
    saludo: 'tu verso es de goma, le falta cemento',
    escenario: 0xFFF0531C,
  ),
  chispa(
    'Chispa',
    'Aguda y acelerada',
    aspecto: 'rapera de pelo rojo, con lentes y media cara cubierta',
    voz: 'dora',
    tono: 1.16,
    saludo: 'yo prendo la pista y la pista se quema',
    escenario: 0xFF7A4BD6,
  );

  const Rival(
    this.nombre,
    this.estilo, {
    required this.voz,
    required this.tono,
    required this.saludo,
    required this.aspecto,
    required this.escenario,
    this.metal = false,
  });

  final String nombre;
  final String estilo;

  /// Cómo se ve, para quien usa lector de pantalla. Las imágenes
  /// salen de herramientas/crear_raperos.py.
  final String aspecto;

  /// Cuál de las de api/voz.py usa.
  final String voz;
  final double tono;

  /// Suena a máquina.
  final bool metal;

  /// Lo que rapea al elegirlo.
  final String saludo;

  /// El color que ilumina la batalla contra él.
  final int escenario;
}
