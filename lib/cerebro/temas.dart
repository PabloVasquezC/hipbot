/// Los modos de batalla: rapear sobre un concepto o metiendo objetos en los
/// versos, y lo que el bot sabe decir de cada uno.
library;

import 'dart:math';

import 'fonetica.dart';

enum Modo {
  ninguno('Sin concepto', 'Rapeas de lo que quieras'),
  concepto('Con concepto', 'Los dos sobre un mismo tema'),
  objetos('Con objetos', 'Los metes en tus versos');

  const Modo(this.nombre, this.resumen);

  final String nombre;
  final String resumen;
}

/// Algo de lo que se puede rapear.
class Motivo {
  const Motivo(
    this.nombre, {
    required this.aperturas,
    required this.palabras,
    required this.remates,
  });

  /// Un objeto: sus aperturas se arman solas. [articulo] es «un» o «una».
  Motivo.objeto(String articulo, this.nombre, this.remates)
    : aperturas = [
        'con mi $nombre',
        'con ${articulo == 'un' ? 'este' : 'esta'} $nombre',
        'traigo $articulo $nombre y',
        'saco mi $nombre y',
        'sin soltar ${articulo == 'un' ? 'el' : 'la'} $nombre',
        'agarro mi $nombre y',
      ],
      palabras = {articulo == 'un' ? 'nm' : 'nf': nombre};

  final String nombre;

  /// Comienzos de verso que nombran el motivo. Tienen que sonar bien delante de
  /// cualquiera de las [colas].
  final List<String> aperturas;

  /// Palabras del motivo para cerrar versos, por clase y separadas por espacios.
  final Map<String, String> palabras;

  /// Versos enteros. La última palabra es la que rima.
  final List<String> remates;
}

/// De qué hay que rapear en un turno.
class Consigna {
  const Consigna(this.modo, this.motivos);

  static const ninguna = Consigna(Modo.ninguno, []);

  /// Sortea una consigna. Evita los motivos de [anterior].
  factory Consigna.al(
    Random azar,
    Modo modo, {
    int? lineas,
    Consigna anterior = ninguna,
  }) {
    final (todos, cuantos) = switch (modo) {
      Modo.ninguno => (const <Motivo>[], 0),
      Modo.concepto => (conceptos, 1),
      // Uno cada dos líneas. En el formato libre basta con uno.
      Modo.objetos => (objetos, (lineas ?? 2) ~/ 2),
    };
    final nuevos = [
      for (final m in todos)
        if (!anterior.motivos.contains(m)) m,
    ]..shuffle(azar);
    return Consigna(modo, nuevos.take(cuantos).toList());
  }

  final Modo modo;
  final List<Motivo> motivos;
}

/// Si [texto] nombra el [objeto], en singular o en plural.
bool nombra(String texto, Motivo objeto) {
  final n = sinMarcas(objeto.nombre);
  final formas = {
    n,
    '${n}s',
    '${n}es',
    if (n.endsWith('z')) '${n.substring(0, n.length - 1)}ces',
  };
  return palabras(texto).any((p) => formas.contains(sinMarcas(p)));
}

const conceptos = [
  Motivo(
    'El mar',
    aperturas: [
      'en alta mar', 'desde mi barco', 'sobre las olas', 'con la marea',
      'en plena tormenta', 'bajo el agua', //
    ],
    palabras: {
      'nm':
          'mar barco tiburón marinero capitán océano puerto pulpo coral '
          'velero timón pescador pez náufrago',
      'nf':
          'marea arena playa sal ola orilla ballena sirena red isla brisa '
          'tormenta espuma',
      'nmp': 'peces barcos tiburones mares piratas corales puertos',
      'nfp': 'olas redes ballenas sirenas islas playas mareas',
    },
    remates: [
      'tu barco se hunde y yo soy capitán',
      'yo nado con calma, tú pides salvavidas',
      'tu flow es un charco, mi flow es el mar',
      'tu rima naufraga y la mía va a flote',
      'te mareas en la orilla y no sabes nadar',
      'yo cruzo el océano y tú sigues en la arena',
      'tu flow muerde poco y el mío es tiburón',
    ],
  ),
  Motivo(
    'La calle',
    aperturas: [
      'en la calle', 'en cada esquina', 'sobre el asfalto', 'desde la vereda',
      'en este barrio', 'por la avenida', //
    ],
    palabras: {
      'nm':
          'barrio asfalto semáforo callejón cemento grafiti parque camión '
          'vecino tráfico poste',
      'nf':
          'calle esquina plaza vereda avenida cuadra ciudad acera patrulla '
          'cancha pared',
      'nmp': 'barrios vecinos autos callejones muros parques',
      'nfp': 'calles esquinas plazas avenidas veredas paredes cuadras',
    },
    remates: [
      'la calle me conoce, me saluda el vecino',
      'tú viste la calle por televisión',
      'yo firmo los muros de la ciudad',
      'la esquina me aplaude cuando paso',
      'te pierdes en el barrio sin tu mamá',
      'mi escuela es la calle, mi cuaderno la pared',
    ],
  ),
  Motivo(
    'El dinero',
    aperturas: [
      'con dos monedas', 'sin un peso', 'con la billetera', 'por un billete',
      'a fin de mes', 'aunque me paguen', //
    ],
    palabras: {
      'nm':
          'dinero banco billete bolsillo cheque sueldo oro negocio precio '
          'tesoro millón ahorro crédito préstamo',
      'nf':
          'plata moneda fortuna deuda cuenta billetera riqueza propina '
          'cartera factura tarjeta',
      'nmp':
          'billetes pesos millones bancos ahorros precios bolsillos '
          'negocios dólares',
      'nfp': 'monedas deudas cuentas tarjetas facturas propinas',
    },
    remates: [
      'mi rima es un banco y tu rima una deuda',
      'te cobro la clase y me debes dinero',
      'tu flow está en rojo y el mío es millonario',
      'mi rima no se compra ni en efectivo',
      'pagas con monedas y yo soy el tesoro',
      'tu flow pide fiado y el mío da el vuelto',
    ],
  ),
  Motivo(
    'El tiempo',
    aperturas: [
      'en un segundo', 'contra el reloj', 'a última hora', 'tarde o temprano',
      'en dos minutos', 'año tras año', //
    ],
    palabras: {
      'nm':
          'tiempo reloj minuto segundo siglo pasado futuro calendario '
          'presente retraso cronómetro',
      'nf': 'hora espera prisa década época demora eternidad semana alarma',
      'nmp': 'años minutos segundos siglos relojes días meses',
      'nfp': 'horas semanas agujas décadas épocas',
    },
    remates: [
      'tu flow llegó tarde, se le paró el reloj',
      'yo vengo del futuro y tú del pasado',
      'te gano en un minuto y me sobra la hora',
      'el tiempo te gana y yo soy el tiempo',
      'mi rima dura siglos, la tuya un segundo',
      'tu hora ya pasó y la mía empieza',
    ],
  ),
  Motivo(
    'La noche',
    aperturas: [
      'de madrugada', 'bajo la luna', 'a medianoche', 'en plena noche',
      'con las estrellas', 'en la oscuridad', //
    ],
    palabras: {
      'nm':
          'sueño búho insomnio murciélago farol lucero desvelo silencio '
          'eclipse',
      'nf':
          'noche luna estrella oscuridad sombra madrugada almohada fiesta '
          'pesadilla luz luciérnaga penumbra',
      'nmp': 'sueños faroles búhos luceros murciélagos',
      'nfp': 'noches estrellas sombras luces pesadillas fiestas',
    },
    remates: [
      'la noche me sigue porque soy su luna',
      'tú cuentas ovejas y yo cuento estrellas',
      'la luna me aplaude desde el balcón',
      'tu flow tiene sueño y el mío no duerme',
      'de noche tu rima no se ve ni con farol',
      'yo prendo la noche y tú apagas la luz',
    ],
  ),
  Motivo(
    'El amor',
    aperturas: [
      'de corazón', 'por un beso', 'sin tus abrazos', 'con flores y besos',
      'aunque te quiera', 'en cada cita', //
    ],
    palabras: {
      'nm':
          'amor beso corazón abrazo cariño romance novio celos despecho '
          'matrimonio',
      'nf':
          'novia cita pasión carta boda pareja caricia ruptura flor '
          'soledad',
      'nmp': 'besos abrazos corazones amores celos novios',
      'nfp': 'citas cartas flores caricias rosas novias promesas',
    },
    remates: [
      'la rima me ama y a ti te dejó',
      'tu flow manda cartas y nadie contesta',
      'yo rimo de amor y te rompo el corazón',
      'me caso con la rima, te invito a la boda',
      'tu verso me coquetea y le digo que no',
      'mi amor es la pista y no tengo celos',
    ],
  ),
  Motivo(
    'La familia',
    aperturas: [
      'con mi abuela', 'con mi familia', 'con mis hermanos',
      'en la mesa de casa', 'frente a tus primos', 'desde la cuna', //
    ],
    palabras: {
      'nm':
          'hermano primo abuelo padre tío hogar sobrino apellido bebé '
          'padrino',
      'nf':
          'familia abuela madre hermana prima tía casa herencia sangre cuna '
          'sobrina',
      'nmp': 'hermanos primos abuelos padres tíos hijos sobrinos',
      'nfp': 'hermanas primas abuelas tías hijas madres',
    },
    remates: [
      'hasta mi abuela te gana la batalla',
      'tu primo me dijo que rimas muy mal',
      'mi madre me aplaude y la tuya también',
      'el flow es la herencia que dejó mi abuelo',
      'en casa la rima se sirve en la mesa',
      'tu familia vino y me aplaude a mí',
    ],
  ),
  Motivo(
    'El fútbol',
    aperturas: [
      'en la cancha', 'con la pelota', 'de media cancha', 'en tiempo extra',
      'de un solo pase', 'desde el banquillo', //
    ],
    palabras: {
      'nm':
          'gol balón arquero partido penal estadio equipo delantero '
          'campeonato árbitro empate mundial córner',
      'nf':
          'cancha pelota copa camiseta barra falta tarjeta jugada defensa '
          'portería final goleada',
      'nmp': 'goles penales partidos botines defensas estadios árbitros',
      'nfp': 'canchas copas faltas tarjetas jugadas barras',
    },
    remates: [
      'tu flow va a la banca, yo soy el goleador',
      'te saco tarjeta por rima mal dada',
      'tu rima es penal y la mandas afuera',
      'la mía va al ángulo y grita gol',
      'te gano en tu cancha y con tu propia barra',
      'tu verso se queda en fuera de juego',
      'yo levanto la copa y tú el banderín',
    ],
  ),
  Motivo(
    'La escuela',
    aperturas: [
      'en el recreo', 'en plena clase', 'con mi cuaderno', 'en el examen',
      'frente a la pizarra', 'desde primer grado', //
    ],
    palabras: {
      'nm':
          'recreo cuaderno examen lápiz profesor maestro alumno libro '
          'castigo colegio pupitre director',
      'nf':
          'escuela tarea clase nota lección pizarra mochila materia '
          'biblioteca matemática profesora',
      'nmp': 'libros cuadernos exámenes maestros alumnos lápices',
      'nfp': 'tareas clases notas lecciones materias aulas',
    },
    remates: [
      'tu flow va a examen y saca un cero',
      'copiaste la tarea y copiaste mal',
      'yo dicto la clase, saca tu cuaderno',
      'repites el año por falta de rimas',
      'te pongo la nota en rojo y sin lápiz',
      'te quedas sin recreo por esa rima',
    ],
  ),
  Motivo(
    'El espacio',
    aperturas: [
      'desde la Luna', 'en mi cohete', 'en otro planeta', 'sin gravedad',
      'entre los astros', 'desde mi nave', //
    ],
    palabras: {
      'nm':
          'cohete planeta astronauta satélite universo cometa sol espacio '
          'marciano meteorito cosmos telescopio',
      'nf':
          'luna estrella nave galaxia órbita gravedad constelación Tierra '
          'cápsula',
      'nmp': 'planetas cohetes marcianos cometas satélites astros',
      'nfp': 'estrellas galaxias naves lunas órbitas',
    },
    remates: [
      'mi rima es cohete y tu rima un avión',
      'te veo tan chiquito desde mi planeta',
      'los marcianos bailan cuando rimo yo',
      'tu flow no despega, le falta motor',
      'yo doy vuelta al sol y tú a la manzana',
      'saludo a la Tierra desde la Luna',
    ],
  ),
  Motivo(
    'El miedo',
    aperturas: [
      'sin ningún miedo', 'entre fantasmas', 'aunque tiembles',
      'en tu pesadilla', 'cuando grites', 'a oscuras', //
    ],
    palabras: {
      'nm':
          'miedo susto fantasma terror monstruo pánico grito peligro '
          'cementerio vampiro escalofrío espanto',
      'nf':
          'pesadilla sombra oscuridad bruja máscara araña fobia tumba '
          'momia calavera',
      'nmp': 'miedos fantasmas monstruos gritos vampiros sustos',
      'nfp': 'pesadillas sombras brujas arañas máscaras tumbas',
    },
    remates: [
      'los monstruos me miran debajo de su cama',
      'tu flow se asustó y pidió a su mamá',
      'el miedo me ve y se cambia de acera',
      'yo soy el fantasma que ronda tu casa',
      'te tiemblan las piernas, te falla la voz',
      'prende la luz, que llegó tu pesadilla',
    ],
  ),
  Motivo(
    'La comida',
    aperturas: [
      'en la cocina', 'con esta salsa', 'en el almuerzo', 'con pan y queso',
      'en la sobremesa', 'desde mi plato', //
    ],
    palabras: {
      'nm':
          'pan queso plato arroz pollo limón postre chocolate cocinero '
          'almuerzo helado tomate ají plátano',
      'nf':
          'salsa sopa pizza receta cocina sal pimienta ensalada cuchara '
          'torta cebolla hamburguesa',
      'nmp': 'platos panes tacos frijoles limones tomates postres',
      'nfp': 'papas salsas recetas empanadas sopas cebollas',
    },
    remates: [
      'tu rima está cruda y la mía en su punto',
      'yo soy el cocinero y tú eres el plato',
      'tu flow es la sopa y yo pongo el ají',
      'mi rima es el postre y la tuya es la sobra',
      'tu verso está frío, llévalo al horno',
      'yo parto la torta y te doy la migaja',
    ],
  ),
];

final objetos = [
  Motivo.objeto('un', 'paraguas', [
    'te llueven mis rimas, te doy mi paraguas',
    'abre tu paraguas, que llegó la tormenta',
  ]),
  Motivo.objeto('una', 'llave', [
    'yo tengo la llave, tú buscas la puerta',
    'tu flow se quedó sin llave y afuera',
  ]),
  Motivo.objeto('un', 'reloj', [
    'mira tu reloj, que tu tiempo acabó',
    'te vendo un reloj para que llegues temprano',
  ]),
  Motivo.objeto('una', 'silla', [
    'te traigo una silla para que descanses',
    'toma una silla y aprende sentado',
  ]),
  Motivo.objeto('un', 'teléfono', [
    'suena tu teléfono, es tu mamá',
    'tu flow es un teléfono sin batería',
  ]),
  Motivo.objeto('una', 'cámara', [
    'saca la cámara, sonríe y pierde',
    'la cámara me ama y a ti te corta',
  ]),
  Motivo.objeto('un', 'libro', [
    'tu flow es un libro que nadie leyó',
    'yo escribo el libro y tú pasas la hoja',
  ]),
  Motivo.objeto('una', 'tijera', [
    'con una tijera te corto el verso',
    'tu flow es tijera y el mío es la piedra',
  ]),
  Motivo.objeto('un', 'martillo', [
    'mi rima es martillo y la tuya es el clavo',
    'yo soy el martillo que rompe la pista',
  ]),
  Motivo.objeto('una', 'linterna', [
    'prende la linterna y busca tu talento',
    'ni con linterna encuentras la salida',
  ]),
  Motivo.objeto('una', 'mochila', [
    'tengo mil rimas en esta mochila',
    'haz tu mochila y vuelve a la escuela',
  ]),
  Motivo.objeto('una', 'maleta', [
    'agarra tu maleta, que ya te vas',
    'traje una maleta llena de rimas',
  ]),
  Motivo.objeto('una', 'bicicleta', [
    'tú en bicicleta y yo en un avión',
    'tu flow es bicicleta con rueda pinchada',
  ]),
  Motivo.objeto('una', 'pelota', [
    'dame la pelota y te meto un gol',
    'tu flow es pelota y yo la pateo',
  ]),
  Motivo.objeto('un', 'lápiz', [
    'saca tu lápiz y copia la clase',
    'con este lápiz te dibujo perdiendo',
  ]),
  Motivo.objeto('una', 'pizza', [
    'te como de a poco igual que una pizza',
    'mi flow es la pizza y el tuyo es el borde',
  ]),
  Motivo.objeto('una', 'lámpara', [
    'froto la lámpara y sale mi rima',
    'tu flow es lámpara y está fundida',
  ]),
  Motivo.objeto('un', 'dado', [
    'yo tiro el dado y me sale un seis',
    'tu rima es un dado que siempre da uno',
  ]),
  Motivo.objeto('un', 'regalo', [
    'te traje un regalo y es la derrota',
    'abre tu regalo, te traje una rima',
  ]),
  Motivo.objeto('un', 'helado', [
    'tu flow es helado y se está derritiendo',
    'te compro un helado para que no llores',
  ]),
  Motivo.objeto('un', 'diamante', [
    'mi rima es diamante y la tuya es de vidrio',
    'yo soy el diamante y tú la imitación',
  ]),
  Motivo.objeto('un', 'candado', [
    'le pongo un candado a tu boca',
    'tu flow es candado que se quedó sin llave',
  ]),
  Motivo.objeto('una', 'brújula', [
    'compra una brújula, que andas perdido',
    'te regalo una brújula y sigues perdido',
  ]),
  Motivo.objeto('una', 'billetera', [
    'abre tu billetera y paga la clase',
    'tu flow y tu billetera están vacíos',
  ]),
];

/// Finales de verso que van después de una apertura: «en alta mar» + «te quito
/// el {nm}». Lo que va antes del hueco cambia de vocal, igual que en los moldes.
const colas = [
  'no me asusta tu {nm}',
  'me río de tu {nm}',
  'te gano sin mi {nm}',
  'le gano a cualquier {nm}',
  'no quiero otro {nm}',
  'te quito el {nm}',
  'no pido ningún {nm}',
  'no me asusta tu {nf}',
  'me río de tu {nf}',
  'te gano sin mi {nf}',
  'le gano a cualquier {nf}',
  'no quiero otra {nf}',
  'te quito la {nf}',
  'no pido ninguna {nf}',
  'no me asustan tus {nmp}',
  'te gano sin mis {nmp}',
  'me sobran los {nmp}',
  'te quito los {nmp}',
  'no me asustan tus {nfp}',
  'te gano sin mis {nfp}',
  'me sobran las {nfp}',
  'te quito las {nfp}',
  'te voy a {inf}',
  'no paro de {inf}',
  'no puedes {inf}',
  'me gusta {inf}',
  'tu flow queda {am}',
  'yo me siento {am}',
  'tu verso es {am}',
  'tu rima queda {af}',
  'mi rima es {af}',
  'tus versos salen {amp}',
  'tus rimas salen {afp}',
  'mi flow {v3}',
  'mi rima {v3}',
  'tu flow {vi}',
  'tu rima {vi}',
  'tu flow {vp}',
  'tu rima {vp}',
  'te gano {ger}',
  'me ves {ger}',
  'te dejo {ger}',
  'nosotros {nosotros}',
  'sigo tu verso {g_lo}',
  'sigo tu rima {g_la}',
  'yo sigo {g_te}',
  'tú sigues {g_me}',
  'si hay un verso, {i_lo}',
  'si hay una rima, {i_la}',
  'si quieres duelo, {i_me}',
  'si pierdes, {i_te}',
];
