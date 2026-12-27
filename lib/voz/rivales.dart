/// Contra quién se puede batallar.
library;

/// Un rival y su voz. Hay tres voces en api/voz.py; [tono] las hace más graves
/// o más agudas, así dos rivales comparten una.
enum Rival {
  hipbot(
    'Hipbot',
    'Robot de voz metálica',
    aspecto: 'robot con gorra al revés y cadena de oro',
    voz: 'alex',
    tono: 0.94,
    metal: true,
    saludo: 'mi flow es robótico',
    escenario: 0xFFFFCB14,
  ),
  dora(
    'Reina Dora',
    'Clara y filosa',
    aspecto: 'rapera de afro, corona y aros de oro',
    voz: 'dora',
    tono: 1,
    saludo: 'mi flow es un río, tu flow un depósito',
    escenario: 0xFFB0227A,
  ),
  bruno(
    'Don Bruno',
    'Grave, de la vieja guardia',
    aspecto: 'rapero de boina, lentes y barba canosa',
    voz: 'santa',
    tono: 0.88,
    saludo: 'yo mando en la pista, yo soy el jefe',
    escenario: 0xFF1E7A46,
  ),
  alex(
    'Alex Filo',
    'Directo y sin adornos',
    aspecto: 'rapero flaco, de jopo en punta y capucha negra',
    voz: 'alex',
    tono: 1.06,
    saludo: 'tu verso es de goma, le falta cemento',
    escenario: 0xFFC2410C,
  ),
  chispa(
    'Chispa',
    'Aguda y acelerada',
    aspecto: 'rapera de pelo en llamas y antiparras',
    voz: 'dora',
    tono: 1.16,
    saludo: 'yo prendo la pista y la pista se quema',
    escenario: 0xFF6D34C9,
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

  /// Cómo se ve, para quien usa lector de pantalla. El dibujo está en
  /// lib/widgets/dibujo_rapero.dart.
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
