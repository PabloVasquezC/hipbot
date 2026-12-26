/// Contra quién se puede batallar.
library;

/// Un rival y su voz. Hay tres voces en api/voz.py; [tono] las hace más graves
/// o más agudas, así dos rivales comparten una.
enum Rival {
  hipbot(
    'Hipbot',
    'Robot de voz metálica',
    voz: 'alex',
    tono: 0.94,
    metal: true,
    saludo: 'mi flow es robótico',
    color: 0xFF2560D8,
    escenario: 0xFFFFCB14,
  ),
  dora(
    'Reina Dora',
    'Clara y filosa',
    voz: 'dora',
    tono: 1,
    saludo: 'mi flow es un río, tu flow un depósito',
    color: 0xFFB0227A,
  ),
  bruno(
    'Don Bruno',
    'Grave, de la vieja guardia',
    voz: 'santa',
    tono: 0.88,
    saludo: 'yo mando en la pista, yo soy el jefe',
    color: 0xFF1E7A46,
  ),
  alex(
    'Alex Filo',
    'Directo y sin adornos',
    voz: 'alex',
    tono: 1.06,
    saludo: 'tu verso es de goma, le falta cemento',
    color: 0xFFC2410C,
  ),
  chispa(
    'Chispa',
    'Aguda y acelerada',
    voz: 'dora',
    tono: 1.16,
    saludo: 'yo prendo la pista y la pista se quema',
    color: 0xFF6D34C9,
  );

  const Rival(
    this.nombre,
    this.estilo, {
    required this.voz,
    required this.tono,
    required this.saludo,
    required this.color,
    this.metal = false,
    int? escenario,
  }) : escenario = escenario ?? color;

  final String nombre;
  final String estilo;

  /// Cuál de las de api/voz.py usa.
  final String voz;
  final double tono;

  /// Suena a máquina.
  final bool metal;

  /// Lo que rapea al elegirlo.
  final String saludo;

  /// El color de sus ojos.
  final int color;

  /// El que ilumina la batalla contra él. Si no se dice, el de sus ojos.
  final int escenario;
}
