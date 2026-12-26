/// El modo por etapas: Hipbot tira una línea y el usuario la responde
/// cumpliendo la regla de la etapa, que se pone más difícil.
///
/// El [Etapa.id] queda guardado en el perfil y no se cambia.
library;

import 'dart:math';

import '../cerebro/cerebro.dart';
import '../cerebro/fonetica.dart';
import '../cerebro/pares.dart';
import '../cerebro/taller.dart';

/// Lo que se le pide al verso, además de rimar.
class Regla {
  const Regla(
    this.consigna, {
    this.consonante = false,
    this.mismoAcento = false,
    this.multisilabica = 0,
    this.medida,
    this.juego = false,
  });

  final String consigna;
  final bool consonante;

  /// A una esdrújula se le contesta con otra.
  final bool mismoAcento;

  /// Cuántas sílabas finales deben repetir las vocales.
  final int multisilabica;

  /// Sílabas métricas, mínimo y máximo.
  final (int, int)? medida;

  /// Es un juego de palabras: no se rima, se acierta con [Reto.soluciones].
  final bool juego;
}

class Reto {
  const Reto(this.linea, this.ejemplo) : soluciones = const [];
  const Reto.juego(this.linea, this.soluciones) : ejemplo = '';

  /// Lo que dice Hipbot.
  final String linea;

  /// Un verso que cumple la regla, para mostrar si el usuario pierde.
  final String ejemplo;
  final List<String> soluciones;

  String get muestra => soluciones.isEmpty ? ejemplo : soluciones.first;
}

/// [cuantas] rondas con la misma regla, sorteadas entre [retos].
class Tanda {
  const Tanda(this.cuantas, this.regla, this.retos);

  final int cuantas;
  final Regla regla;
  final List<Reto> retos;
}

typedef Ronda = ({Regla regla, Reto reto});

class Etapa {
  const Etapa({
    required this.id,
    required this.nombre,
    required this.resumen,
    required this.explicacion,
    required this.leccion,
    required this.tandas,
    this.vidas = 3,
    this.segundos,
  });

  final String id;
  final String nombre;
  final String resumen;
  final String explicacion;

  /// La lección que prepara para esta etapa.
  final String leccion;
  final List<Tanda> tandas;
  final int vidas;

  /// Tiempo para cada verso, o null si no hay reloj.
  final int? segundos;

  int get rondas => tandas.fold(0, (n, t) => n + t.cuantas);

  List<Ronda> sortear(Random azar) => [
    for (final t in tandas)
      for (final reto in ([...t.retos]..shuffle(azar)).take(t.cuantas))
        (regla: t.regla, reto: reto),
  ];
}

/// De 1 a 3, según los fallos.
int estrellasPor(int fallos) => max(1, 3 - fallos);

const _rangos = [
  'Debutante',
  'MC de plaza',
  'MC de escenario',
  'Finalista',
  'Maestro',
  'Leyenda',
];

/// Sube cada dos etapas superadas.
String rangoPor(int superadas) =>
    _rangos[min(superadas ~/ 2, _rangos.length - 1)];

enum Fallo {
  /// Cumplió.
  ninguno,

  /// No llega a ser un intento, como una palabra suelta: no cuesta una vida.
  leve,
  grave,

  /// Habla de hacerse daño: el juego se detiene.
  crisis,
}

class Juicio {
  const Juicio(this.fallo, this.mensaje, {this.lineas = const [], this.cierre});

  final Fallo fallo;
  final String mensaje;

  /// La línea de Hipbot y la del usuario, con las sílabas que riman.
  final List<(String, List<Tramo>)> lineas;

  /// La última palabra del usuario, si era un verso.
  final String? cierre;
}

/// Revisa una respuesta. [usadas] son las palabras con que ya cerró versos en
/// esta partida.
Juicio juzgar(
  Cerebro cerebro,
  Ronda ronda,
  String texto, {
  Set<String> usadas = const {},
}) {
  final (:regla, :reto) = ronda;
  final suyo = cerebro.leer(texto);
  if (suyo == null) return const Juicio(Fallo.leve, 'Escribe tu respuesta.');
  if (suyo.crisis) return const Juicio(Fallo.crisis, mensajeCrisis);
  if (regla.juego) return _juzgarJuego(reto, texto);

  final bot = cerebro.leer(reto.linea)!;
  final mia = suyo.palabraFinal, suya = bot.palabraFinal;
  final ps = palabras(suyo.texto), psBot = palabras(bot.texto);
  if (ps.length < 3) {
    return const Juicio(
      Fallo.leve,
      'Muy corto. Tira una línea de al menos 3 palabras.',
    );
  }
  if (mia == suya) {
    return Juicio(Fallo.leve, 'Cerraste con mi palabra, «$suya». Busca otra.');
  }
  if (usadas.contains(mia)) {
    return Juicio(Fallo.leve, 'Ya cerraste un verso con «$mia». Busca otra.');
  }
  // Copiar la línea y cambiarle el final no es responder.
  if (ps.take(ps.length - 1).join(' ') ==
      psBot.take(psBot.length - 1).join(' ')) {
    return const Juicio(
      Fallo.leve,
      'Ese es mi verso con otro final. Tira uno tuyo.',
    );
  }

  final (tramosBot, tramos) = parear(
    reto.linea,
    texto.trim(),
    tildar: cerebro.tildar,
  );
  Juicio fin(Fallo fallo, String mensaje) => Juicio(
    fallo,
    mensaje,
    lineas: [(reto.linea, tramosBot), (texto.trim(), tramos)],
    cierre: mia,
  );

  final rima = tipoDeRima(mia, suya);
  if (rima == null) {
    return fin(Fallo.grave, '«$mia» no rima con «$suya».');
  }
  if (regla.mismoAcento && suyo.sonido.acentuacion != bot.sonido.acentuacion) {
    return fin(
      Fallo.grave,
      '«$mia» es ${suyo.sonido.acentuacion.nombre} y «$suya» es '
      '${bot.sonido.acentuacion.nombre}. El golpe de voz no calza.',
    );
  }
  if (regla.consonante && rima != TipoRima.consonante) {
    return fin(
      Fallo.grave,
      '«$mia» y «$suya» solo comparten las vocales. Aquí tiene que sonar todo '
      'igual desde el golpe de voz.',
    );
  }
  final iguales = vocalesEnComun(suyo.texto, bot.texto);
  if (iguales < regla.multisilabica) {
    return fin(
      Fallo.grave,
      'Rima, pero solo ${iguales == 1 ? 'calza 1 sílaba' : 'calzan $iguales '
                'sílabas'} al final. Necesitas ${regla.multisilabica}.',
    );
  }
  if (regla.medida case (final minimo, final maximo)) {
    if (suyo.silabas < minimo || suyo.silabas > maximo) {
      return fin(
        Fallo.grave,
        'Rima, pero mide ${suyo.silabas} sílabas y tiene que medir entre '
        '$minimo y $maximo.',
      );
    }
  }
  return fin(Fallo.ninguno, switch (regla) {
    Regla(multisilabica: > 0) => 'Calzan las últimas $iguales sílabas.',
    Regla(medida: != null) => 'Rima ${rima.name}, y mide ${suyo.silabas}.',
    _ => 'Rima ${rima.name}: «$suya» con «$mia».',
  });
}

Juicio _juzgarJuego(Reto reto, String texto) {
  String plano(String t) => palabras(t).map(sinMarcas).join(' ');
  if (reto.soluciones.map(plano).contains(plano(texto))) {
    return Juicio(Fallo.ninguno, '«${reto.linea}», «${texto.trim()}». Eso es.');
  }
  if (plano(texto) == plano(reto.linea)) {
    return const Juicio(Fallo.leve, 'Eso es lo mismo que dije yo.');
  }
  // Puede ser una respuesta válida que no está en la lista: no se castiga.
  final textos = [reto.linea, texto];
  if (revisarAnagrama(textos, ponerTilde).logrado ||
      revisarCalambur(textos, ponerTilde).logrado) {
    return const Juicio(
      Fallo.leve,
      'Vas bien, pero no reconozco esas palabras. Prueba otra forma.',
    );
  }
  return const Juicio(Fallo.grave, 'No es eso.');
}

const _rima = Regla('Respóndeme con una línea que rime');
const _consonante = Regla(
  'Rima consonante: que suene igual desde el golpe de voz',
  consonante: true,
);
const _medida = Regla('Que rime y mida entre 7 y 9 sílabas', medida: (7, 9));
const _esdrujula = Regla(
  'Termina tu línea en una esdrújula que rime',
  mismoAcento: true,
);
const _anagrama = Regla('Forma otra palabra con todas sus letras', juego: true);
const _calambur = Regla('Que suene igual, cortado en otro lugar', juego: true);
const _multi3 = Regla('Que rimen las últimas 3 sílabas', multisilabica: 3);
const _multi4 = Regla('Que rimen las últimas 4 sílabas', multisilabica: 4);

const _retosRima = [
  Reto('Soy el que manda en la calle', 'cuido hasta el último detalle'),
  Reto('Traigo rimas en la mano', 'yo las escribo en verano'),
  Reto('Mi flow prende como el fuego', 'yo te gano en este juego'),
  Reto('Llegué con una canción', 'la canto de corazón'),
  Reto('Mi rima cruza la ciudad', 'la digo con toda verdad'),
  Reto('Hoy batallo sin dormir', 'y nadie me hace salir'),
];

const _retosConsonante = [
  Reto('Nadie me quita el camino', 'yo solo escribo el destino'),
  Reto('Te gano sin hacer ruido', 'y te dejo confundido'),
  Reto('Mi verso vale dinero', 'y siempre llego primero'),
  Reto('Te espero en el escenario', 'yo rimo casi a diario'),
  Reto('Se acabó tu buena suerte', 'mi rima pega más fuerte'),
  Reto('Vine a ganar la corona', 'y mi flow no te perdona'),
  Reto('Mi voz retumba en la plaza', 'y no te deja ni en casa'),
];

const _retosMedida = [
  Reto('Traigo una rima que quema', 'y tu verso es un problema'),
  Reto('Vengo de noche y de día', 'cargado de poesía'),
  Reto('Tengo la calle de escuela', 'y mi verso siempre vuela'),
  Reto('Nadie me apaga la llama', 'todo mi barrio me aclama'),
  Reto('Subo con ganas al ruedo', 'porque yo no tengo miedo'),
  Reto('Canto debajo del puente', 'y se me junta la gente'),
];

const _retosReloj = [
  Reto('Se acaba el tiempo, pelea', 'mi rima corre y marea'),
  Reto('Corre que llega la hora', 'yo te gano desde ahora'),
  Reto('Rápido, dame una rima', 'que tengo al público encima'),
  Reto('No te me quedes callado', 'que ya te tengo ganado'),
  Reto('Dime qué tienes ahí', 'traigo un verso para ti'),
  Reto('Responde sin respirar', 'yo nunca paro de rimar'),
  Reto('La pista quiere calor', 'y yo le pongo sabor'),
];

const _retosEsdrujula = [
  Reto('Yo rimo tan rápido', 'mi flow es acuático'),
  Reto('Agarra bien el micrófono', 'mi flow es electrónico'),
  Reto('Pon atención a la música', 'que mi manera es única'),
  Reto('Tu flow necesita un médico', 'el mío es eléctrico'),
  Reto('Esta ronda tiene título', 'y yo le escribo el capítulo'),
  Reto('Suena mi voz en la máquina', 'y se te cae una lágrima'),
];

const _retosAnagrama = [
  Reto.juego('amor', ['Roma', 'mora', 'ramo', 'armo', 'Omar', 'maro']),
  Reto.juego('caso', ['cosa', 'saco', 'asco', 'ocas', 'caos', 'soca']),
  Reto.juego('frase', ['fresa']),
  Reto.juego('calor', ['claro', 'coral', 'Carlo', 'lacro', 'colar', 'clora']),
  Reto.juego('sopa', ['paso', 'posa', 'sapo', 'opas']),
  Reto.juego('lata', ['alta', 'tala']),
  Reto.juego('monja', ['jamón', 'mojan']),
  Reto.juego('trama', ['matar', 'Marta']),
];

const _retosCalambur = [
  Reto.juego('sincero', ['sin cero']),
  Reto.juego('también', ['tan bien']),
  Reto.juego('consuelo', ['con suelo']),
  Reto.juego('enojos', ['en ojos']),
  Reto.juego('diamante', ['di amante']),
  Reto.juego('convino', ['con vino', 'con bino']),
  Reto.juego('demente', ['de mente']),
  Reto.juego('el reino muere', ['el rey no muere']),
];

const _retosMulti3 = [
  Reto('Salgo a la calle mojada', 'con esta base cortada'),
  Reto('Traigo la rima perfecta', 'guardo la vida secreta'),
  Reto('Vengo de un barrio callado', 'llevo el cuaderno gastado'),
  Reto('Nadie me baja del vuelo', 'tu flow se quedó en el suelo'),
  Reto('Mi flow te deja perdido', 'tu verso quedó vencido'),
  Reto('Suena la base pesada', 'y tu respuesta no es nada'),
];

const _retosMulti4 = [
  Reto('Te dejo la boca cerrada', 'me pides la bronca pesada'),
  Reto('Traigo la mente despierta', 'tienes que verme de fiesta'),
  Reto('Rompo la noche callada', 'tomo la torre sagrada'),
  Reto('Vengo de un barrio perdido', 'tengo un zapato vencido'),
  Reto('Nadie me roba la escena', 'y ahora nada me quema'),
  Reto('Este combate termina', 'yo traigo gente de Lima'),
];

/// De la más fácil a la más difícil. Superar una abre la siguiente.
const etapas = <Etapa>[
  Etapa(
    id: 'primera-rima',
    nombre: 'Primera rima',
    resumen: 'Cualquier rima vale',
    explicacion:
        'Yo tiro una línea y tú me respondes con otra que rime. Vale la '
        'consonante (calle y detalle) y también la asonante (mano y canto).',
    leccion: 'rima',
    tandas: [Tanda(3, _rima, _retosRima)],
  ),
  Etapa(
    id: 'consonante',
    nombre: 'Golpe seco',
    resumen: 'Solo rima consonante',
    explicacion:
        'Ahora no basta con las vocales. Desde el golpe de voz tiene que sonar '
        'todo igual: camino y destino.',
    leccion: 'rima',
    tandas: [Tanda(4, _consonante, _retosConsonante)],
  ),
  Etapa(
    id: 'medida',
    nombre: 'A la medida',
    resumen: 'Rima en 7 a 9 sílabas',
    explicacion:
        'Tu línea tiene que rimar y además caber en la base: entre 7 y 9 '
        'sílabas. Las vocales que se juntan entre palabras cuentan como una.',
    leccion: 'metrica',
    tandas: [Tanda(4, _medida, _retosMedida)],
  ),
  Etapa(
    id: 'reloj',
    nombre: 'Contra el reloj',
    resumen: '30 segundos por verso',
    explicacion:
        'Vale cualquier rima, pero tienes 30 segundos para cada verso. Si se '
        'acaba el tiempo, pierdes una vida.',
    leccion: 'rima',
    segundos: 30,
    tandas: [Tanda(5, _rima, _retosReloj)],
  ),
  Etapa(
    id: 'esdrujulas',
    nombre: 'Golpe esdrújulo',
    resumen: 'Esdrújula contra esdrújula',
    explicacion:
        'Mis líneas terminan en esdrújula y las tuyas también tienen que '
        'hacerlo: rápido y acuático.',
    leccion: 'acentos',
    tandas: [Tanda(4, _esdrujula, _retosEsdrujula)],
  ),
  Etapa(
    id: 'anagramas',
    nombre: 'Letras revueltas',
    resumen: 'Encuentra el anagrama',
    explicacion:
        'Te doy una palabra y tú formas otra usando todas sus letras. De mira '
        'sale rima.',
    leccion: 'anagrama',
    tandas: [Tanda(4, _anagrama, _retosAnagrama)],
  ),
  Etapa(
    id: 'calambur',
    nombre: 'Corte fino',
    resumen: 'Suena igual, dice otra cosa',
    explicacion:
        'Te digo algo y tú lo escribes cortado en otro lugar, para que suene '
        'igual y signifique otra cosa. Condados es con dados.',
    leccion: 'calambur',
    tandas: [Tanda(5, _calambur, _retosCalambur)],
  ),
  Etapa(
    id: 'multisilabica',
    nombre: 'Rima larga',
    resumen: 'Tres sílabas que calzan',
    explicacion:
        'Tienen que coincidir las vocales de las últimas 3 sílabas. Mojada '
        '(o-a-a) calza con cortada (o-a-a), pero no con pesada (e-a-a).',
    leccion: 'multisilabica',
    tandas: [Tanda(4, _multi3, _retosMulti3)],
  ),
  Etapa(
    id: 'multisilabica-reloj',
    nombre: 'Rima larga y reloj',
    resumen: 'Cuatro sílabas en 90 segundos',
    explicacion:
        'Ahora son 4 sílabas y el reloj corre: 90 segundos por verso. Puedes '
        'armar la rima entre varias palabras.',
    leccion: 'multisilabica',
    segundos: 90,
    tandas: [Tanda(4, _multi4, _retosMulti4)],
  ),
  Etapa(
    id: 'final',
    nombre: 'La final',
    resumen: 'Todo junto y solo 2 vidas',
    explicacion:
        'En cada ronda cambia la regla, así que léela bien. Tienes 75 segundos '
        'por ronda y solo 2 vidas.',
    leccion: 'multisilabica',
    segundos: 75,
    vidas: 2,
    tandas: [
      Tanda(1, _consonante, _retosConsonante),
      Tanda(1, _medida, _retosMedida),
      Tanda(1, _anagrama, _retosAnagrama),
      Tanda(1, _esdrujula, _retosEsdrujula),
      Tanda(1, _calambur, _retosCalambur),
      Tanda(1, _multi3, _retosMulti3),
      Tanda(1, _multi4, _retosMulti4),
    ],
  ),
];
