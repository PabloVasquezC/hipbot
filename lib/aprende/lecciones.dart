/// El contenido del módulo Aprende. Para sumar una lección basta con agregarla
/// a [lecciones]; su [Leccion.id] queda guardado en el perfil y no se cambia.
library;

import '../cerebro/taller.dart';

enum Grupo {
  sonido('Sonido y ritmo'),
  palabras('Juegos de palabras'),
  ideas('Ideas que golpean');

  const Grupo(this.titulo);

  final String titulo;
}

class Ejemplo {
  const Ejemplo(this.texto, this.nota, {this.origen, this.pareado = false});

  /// Lo que va entre asteriscos se destaca en pantalla.
  final String texto;

  /// Por qué el ejemplo funciona.
  final String nota;

  /// Lo destacado rima entre sí: cada sílaba se pinta igual que su pareja,
  /// contando desde el final de cada trozo.
  final bool pareado;

  /// De quién es, si no se escribió para la app.
  final String? origen;
}

/// Un espacio para probar el recurso y que la app lo revise.
class Taller {
  const Taller({
    required this.consigna,
    required this.campos,
    required this.revisar,
  });

  final String consigna;

  /// Cada campo con un ejemplo de lo que se puede escribir.
  final List<({String etiqueta, String ejemplo})> campos;
  final Revisar revisar;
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
  });

  final String id;
  final Grupo grupo;
  final String titulo;
  final String resumen;
  final String explicacion;
  final List<Ejemplo> ejemplos;

  /// Cómo usarlo en una batalla.
  final String consejo;
  final List<Pregunta> preguntas;
  final Taller? taller;
}

const lecciones = <Leccion>[
  Leccion(
    id: 'rima',
    grupo: Grupo.sonido,
    titulo: 'Rima consonante y asonante',
    resumen: 'Cuándo calza todo y cuándo solo las vocales',
    explicacion:
        'La rima se escucha desde la última vocal acentuada. Si desde ahí '
        'coinciden todos los sonidos, es consonante. Si solo coinciden las '
        'vocales, es asonante.',
    ejemplos: [
      Ejemplo(
        'Soy el que manda en la c*alle*,\ncuido hasta el último det*alle*.',
        'Consonante: después del golpe de voz todo suena igual, «alle».',
        pareado: true,
      ),
      Ejemplo(
        'Traigo la rima en la *mano*,\nsi me provocas te *canto*.',
        'Asonante: se repiten la a y la o, pero cambian las consonantes.',
        pareado: true,
      ),
    ],
    consejo:
        'La consonante golpea más fuerte. La asonante te da más palabras para '
        'elegir, y te salva cuando la consonante no aparece.',
    taller: Taller(
      consigna: 'Escribe dos palabras y mira cómo riman.',
      campos: [
        (etiqueta: 'Primera palabra', ejemplo: 'fuego'),
        (etiqueta: 'Segunda palabra', ejemplo: 'juego'),
      ],
      revisar: revisarRima,
    ),
    preguntas: [
      Pregunta(
        '¿Qué palabra tiene rima consonante con «camino»?',
        ['Amigo', 'Destino', 'Camisa'],
        1,
        'Camino y destino comparten «ino» completo. Amigo solo comparte las '
            'vocales i-o.',
      ),
      Pregunta(
        '¿Cómo riman «fuego» y «cielo»?',
        ['Asonante', 'Consonante', 'No riman'],
        0,
        'Coinciden la e acentuada y la o final. La g y la l son distintas.',
      ),
    ],
  ),
  Leccion(
    id: 'acentos',
    grupo: Grupo.sonido,
    titulo: 'Agudas, llanas y esdrújulas',
    resumen: 'El golpe de voz decide con qué rima cada palabra',
    explicacion:
        'Cada palabra tiene una sílaba más fuerte. En las agudas es la última '
        '(canción), en las llanas la penúltima (calle) y en las esdrújulas la '
        'antepenúltima (rápido). Si va todavía antes, es sobresdrújula '
        '(cántamelo).',
    ejemplos: [
      Ejemplo(
        'Nado en el ritmo, soy acu*ático*,\nllego a tu verso y te gano '
            '*rápido*.',
        'Dos esdrújulas con las mismas vocales, á-i-o. Por eso suenan tan '
            'cerca aunque cambien las consonantes.',
        pareado: true,
      ),
      Ejemplo(
        '*cúrcuma*, *púrpura*, *lúcuma*',
        'Tres esdrújulas en ú-u-a: una familia lista para encadenar.',
        pareado: true,
      ),
    ],
    consejo:
        'Cierra con una esdrújula cuando quieras sorprender. Se usan menos y al '
        'rival le cuesta devolverlas. Hipbot intenta contestarte siempre con el '
        'mismo tipo de palabra.',
    taller: Taller(
      consigna: 'Escribe una palabra y descubre de qué tipo es.',
      campos: [(etiqueta: 'Tu palabra', ejemplo: 'micrófono')],
      revisar: revisarAcento,
    ),
    preguntas: [
      Pregunta(
        '¿Cuál de estas palabras es esdrújula?',
        ['Corazón', 'Batalla', 'Teléfono'],
        2,
        'Te-lé-fo-no lleva el golpe en la antepenúltima. Corazón es aguda y '
            'batalla es llana.',
      ),
      Pregunta(
        '¿Con cuál calza mejor «plátano»?',
        ['Sábado', 'Verano', 'Capitán'],
        0,
        'Plátano y sábado son esdrújulas y repiten á-a-o. Verano termina '
            'parecido, pero el golpe cae en otro lugar.',
      ),
    ],
  ),
  Leccion(
    id: 'multisilabica',
    grupo: Grupo.sonido,
    titulo: 'Rima multisilábica',
    resumen: 'Rimar varias sílabas, no solo la última',
    explicacion:
        'En vez de rimar solo el final, haces coincidir las vocales de tres o '
        'más sílabas seguidas. Puede repartirse entre varias palabras, y las '
        'consonantes pueden cambiar. En los ejemplos, las sílabas del mismo '
        'color son pareja.',
    ejemplos: [
      Ejemplo(
        'Mi rima multisi*lábica*\nte cae encima muy *rápida*.',
        'Tres pares: «lá» con «rá», «bi» con «pi» y «ca» con «da».',
        pareado: true,
      ),
      Ejemplo(
        'Salgo a *la calle mojada*\ncon es*ta base cortada*.',
        'Coinciden seis vocales seguidas: a-a-e-o-a-a.',
        pareado: true,
      ),
      Ejemplo(
        'Traigo *la rima perfecta*,\ntengo *la vida secreta*.',
        'Otra vez seis: a-i-a-e-e-a. «Rima» calza con «vida» y «perfecta» con '
            '«secreta».',
        pareado: true,
      ),
    ],
    consejo:
        'Escribe primero el final de la segunda línea. Anota sus vocales y '
        'busca otra frase con el mismo dibujo.',
    taller: Taller(
      consigna: 'Escribe dos líneas. Contaré cuántas sílabas finales comparten vocal.',
      campos: [
        (etiqueta: 'Primera línea', ejemplo: 'la noche callada'),
        (etiqueta: 'Segunda línea', ejemplo: 'la torre tapada'),
      ],
      revisar: revisarMultisilabica,
    ),
    preguntas: [
      Pregunta(
        '¿Qué frase hace multisilábica con «boca cerrada»?',
        ['Puerta abierta', 'Boca de lobo', 'Bronca pesada'],
        2,
        'Boca cerrada y bronca pesada repiten o-a-e-a-a.',
      ),
      Pregunta(
        '¿Qué es lo que tiene que coincidir?',
        [
          'Las vocales de varias sílabas',
          'La cantidad de palabras',
          'La primera letra de cada palabra',
        ],
        0,
        'Mandan las vocales. Si además coinciden las consonantes, mejor '
            'todavía.',
      ),
    ],
  ),
  Leccion(
    id: 'metrica',
    grupo: Grupo.sonido,
    titulo: 'Métrica y sinalefa',
    resumen: 'Contar sílabas para no perder el compás',
    explicacion:
        'La métrica mide cuántas sílabas suenan en una línea. Si una palabra '
        'termina en vocal y la siguiente empieza en vocal, se dicen juntas: eso '
        'es la sinalefa. Al final sumas 1 si la línea termina en aguda y '
        'restas 1 si termina en esdrújula.',
    ejemplos: [
      Ejemplo(
        'Traig*o u*na rima que quema',
        'Trai-gou-na-ri-ma-que-que-ma: 8 sílabas, porque «go» y «u» se unen.',
      ),
      Ejemplo(
        'Vengo de la capi*tal*',
        'Suenan 7 sílabas y se suma 1 por terminar en aguda. También mide 8.',
      ),
    ],
    consejo:
        'Haz que tus líneas midan parecido. Si una te queda larga, no la '
        'apures: quítale una palabra.',
    taller: Taller(
      consigna: 'Escribe una línea y te digo cuánto mide.',
      campos: [(etiqueta: 'Tu línea', ejemplo: 'Vengo a ganar la batalla')],
      revisar: revisarMetrica,
    ),
    preguntas: [
      Pregunta(
        '¿Dónde hay una sinalefa?',
        ['Mi voz fuerte', 'La otra calle', 'El gran final'],
        1,
        'La a de «la» y la o de «otra» se dicen en un solo golpe: lao-tra.',
      ),
      Pregunta(
        'Una línea suena con 7 sílabas y termina en «canción». ¿Cuánto mide?',
        ['6', '7', '8'],
        2,
        'Canción es aguda, así que se suma 1.',
      ),
    ],
  ),
  Leccion(
    id: 'aliteracion',
    grupo: Grupo.sonido,
    titulo: 'Aliteración',
    resumen: 'Repetir un sonido para que la línea suene a algo',
    explicacion:
        'Repites el mismo sonido en palabras cercanas. No hace falta que esté '
        'al final: puede ir al comienzo o en medio, y le da textura al verso.',
    ejemplos: [
      Ejemplo(
        '*R*ompo el *r*itmo, *r*ujo y *r*emato la *r*onda.',
        'La erre fuerte se repite cinco veces y la línea suena a motor.',
      ),
      Ejemplo(
        'un no sé *qu*é *qu*e *qu*edan balbuciendo',
        'El tartamudeo de «qué que que» imita a quien balbucea.',
        origen: 'San Juan de la Cruz, Cántico espiritual',
      ),
    ],
    consejo:
        'Elige el sonido según lo que quieras transmitir: la erre y la te '
        'golpean, la ese susurra.',
    preguntas: [
      Pregunta(
        '¿Cuál de estas líneas usa aliteración?',
        [
          'Tu tonto truco no trae talento',
          'Camino solo por la ciudad',
          'Eres más lento que ayer',
        ],
        0,
        'El sonido te se repite en casi todas las palabras.',
      ),
      Pregunta(
        '¿Dónde tiene que ir el sonido repetido?',
        [
          'Solo al final del verso',
          'En palabras cercanas, en cualquier parte',
          'Solo en la primera palabra',
        ],
        1,
        'Basta con que las repeticiones estén lo bastante cerca para oírse.',
      ),
    ],
  ),
  Leccion(
    id: 'calambur',
    grupo: Grupo.palabras,
    titulo: 'Calambur',
    resumen: 'Los mismos sonidos, cortados en otro lugar',
    explicacion:
        'Juntas o separas las sílabas de otra forma y aparece un significado '
        'nuevo. Se oye igual, pero dice otra cosa.',
    ejemplos: [
      Ejemplo(
        'Te pongo un diez y te soy *sincero*:\nléelo bien, es un diez *sin '
            'cero*.',
        '«Sincero» y «sin cero» suenan igual. Y un diez sin cero es un uno.',
      ),
      Ejemplo(
        'Oro parece, *plata no es*.',
        'La respuesta está escondida: «plátano es».',
        origen: 'Adivinanza popular',
      ),
      Ejemplo(
        'Entre el clavel blanco y la rosa roja,\nsu majestad *escoja*.',
        'También se oye «es coja».',
        origen: 'Anécdota atribuida a Quevedo',
      ),
    ],
    consejo:
        'Deja el calambur para el final y haz una pausa mínima justo antes. Si '
        'lo dices muy rápido, el público no alcanza a oír el segundo '
        'significado.',
    taller: Taller(
      consigna: 'Escribe las dos formas de cortarlo y reviso si suenan igual.',
      campos: [
        (etiqueta: 'Todo junto', ejemplo: 'también'),
        (etiqueta: 'Con otro corte', ejemplo: 'tan bien'),
      ],
      revisar: revisarCalambur,
    ),
    preguntas: [
      Pregunta(
        '¿Cuál de estos pares es un calambur?',
        ['Casa / caza', 'Amor / Roma', 'Condados / con dados'],
        2,
        'Suena igual y cambia el corte. Casa y caza solo son homófonos en '
            'Latinoamérica, y amor y Roma son un anagrama.',
      ),
      Pregunta(
        '¿Qué se esconde en «el rey no muere»?',
        ['El reino muere', 'El rey nos mira', 'El rey murió'],
        0,
        '«Rey no» y «reino» suenan igual si no haces la pausa, y el sentido se '
            'da vuelta.',
      ),
    ],
  ),
  Leccion(
    id: 'anagrama',
    grupo: Grupo.palabras,
    titulo: 'Anagrama',
    resumen: 'Las mismas letras en otro orden',
    explicacion:
        'Tomas todas las letras de una palabra o frase y las reordenas para '
        'formar otra. No puede sobrar ni faltar ninguna. Las tildes no cuentan.',
    ejemplos: [
      Ejemplo(
        'Donde lees *amor*, yo leo *Roma*:\ndoy vuelta las letras y armo la '
            'broma.',
        'Amor y Roma tienen las mismas cuatro letras. Aquí, además, una es la '
            'otra al revés.',
      ),
      Ejemplo(
        '*Mira* mi *rima*: moví las letras y te cayó encima.',
        'M, i, r, a: las mismas letras para las dos palabras.',
      ),
      Ejemplo(
        '*Salvador Dalí* / *Avida Dollars*',
        'Se burlaba de su amor por el dinero usando solo las letras de su '
            'nombre.',
        origen: 'Apodo que le puso André Breton',
      ),
    ],
    consejo:
        'El anagrama se ve más de lo que se oye. En una batalla di las dos '
        'palabras cerca y avisa el truco, como en «doy vuelta las letras».',
    taller: Taller(
      consigna: 'Escribe dos palabras o frases y comparo sus letras.',
      campos: [
        (etiqueta: 'Original', ejemplo: 'frase'),
        (etiqueta: 'Reordenada', ejemplo: 'fresa'),
      ],
      revisar: revisarAnagrama,
    ),
    preguntas: [
      Pregunta(
        '¿Cuál es un anagrama de «ropa»?',
        ['Proa', 'Copa', 'Roba'],
        0,
        'Ropa y proa usan r, o, p, a. A las otras les cambia una letra.',
      ),
      Pregunta(
        '¿Qué diferencia a un anagrama de un calambur?',
        [
          'El anagrama siempre rima',
          'El anagrama cambia el orden de las letras',
          'El anagrama necesita dos personas',
        ],
        1,
        'El calambur conserva los sonidos en orden y solo mueve el corte. El '
            'anagrama los revuelve.',
      ),
    ],
  ),
  Leccion(
    id: 'paronomasia',
    grupo: Grupo.palabras,
    titulo: 'Paronomasia',
    resumen: 'Palabras casi iguales que significan otra cosa',
    explicacion:
        'Pones cerca palabras que se parecen mucho pero cambian en uno o dos '
        'sonidos. El oído las junta y la idea las separa.',
    ejemplos: [
      Ejemplo(
        'Tu *rima* no *rema*,\nse hunde en el tema.',
        'Rima y rema solo cambian una vocal, y la imagen del bote termina el '
            'ataque.',
      ),
      Ejemplo(
        'Con este *peso* *piso*,\ny *paso* sin permiso.',
        'Peso, piso y paso: tres palabras con el mismo esqueleto p-s-o.',
      ),
    ],
    consejo:
        'Toma la palabra que acaba de usar tu rival y cámbiale una letra. Suena '
        'a respuesta directa y no parece preparada.',
    preguntas: [
      Pregunta(
        '¿Dónde hay paronomasia?',
        [
          'Tu casa es muy grande',
          'Llego tarde y cansado',
          'Tu fama no es flama, se fuma y se apaga',
        ],
        2,
        'Fama, fuma y flama casi no se distinguen al oído.',
      ),
      Pregunta(
        '¿Qué par sirve para una paronomasia?',
        ['Perro y gato', 'Hombre y hambre', 'Alto y bajo'],
        1,
        'Hombre y hambre cambian una sola vocal. Alto y bajo se oponen por '
            'significado, no se parecen por sonido.',
      ),
    ],
  ),
  Leccion(
    id: 'doble-sentido',
    grupo: Grupo.palabras,
    titulo: 'Doble sentido',
    resumen: 'Una sola palabra que significa dos cosas',
    explicacion:
        'Usas una palabra con más de un significado. El público piensa en uno '
        'y tu remate revela el otro. En retórica se llama dilogía.',
    ejemplos: [
      Ejemplo(
        'Tienes buena *base*,\nlástima que sea de maquillaje.',
        'Primero piensas en la base musical, y el remate la cambia por '
            'maquillaje.',
      ),
      Ejemplo(
        'Tú siempre das la *nota*,\npero nunca la que toca.',
        '«Dar la nota» es quedar en ridículo, y también se da una nota al '
            'cantar.',
      ),
    ],
    consejo:
        'Parte por el remate: busca una palabra con dos significados y arma la '
        'primera línea para que todos piensen en el equivocado.',
    preguntas: [
      Pregunta(
        '¿Qué palabra tiene dos significados para jugar?',
        ['Teléfono', 'Banco', 'Miércoles'],
        1,
        'Un banco guarda dinero y también sirve para sentarse.',
      ),
      Pregunta(
        '¿Qué hace que un doble sentido funcione?',
        [
          'Usar palabras muy largas',
          'Explicar el chiste antes',
          'Que el segundo significado llegue por sorpresa',
        ],
        2,
        'Si se ve venir, pierde fuerza. La primera línea tiene que despistar.',
      ),
    ],
  ),
  Leccion(
    id: 'antitesis',
    grupo: Grupo.ideas,
    titulo: 'Antítesis',
    resumen: 'Enfrentar dos ideas opuestas',
    explicacion:
        'Pones frente a frente dos ideas contrarias para que cada una resalte '
        'a la otra. Funciona mejor si las dos partes tienen la misma forma.',
    ejemplos: [
      Ejemplo(
        'Vengo de *abajo* y apunto a lo *alto*,\ntú naciste *arriba* y te caes '
            'de un salto.',
        'Abajo contra arriba, subir contra caer. El contraste cuenta toda la '
            'historia.',
      ),
      Ejemplo(
        'Tú llegas de *día* con mucho ruido,\nyo entro de *noche* y te dejo '
            'dormido.',
        'Las dos líneas repiten la estructura y cambian el lado.',
      ),
      Ejemplo(
        'Es tan *corto* el *amor*, y es tan *largo* el *olvido*.',
        'Corto y largo, amor y olvido: dos oposiciones en un solo verso.',
        origen: 'Pablo Neruda, Poema 20',
      ),
    ],
    consejo:
        'Es ideal para responder. Toma lo que dijo tu rival, busca el contrario '
        'y ponte tú en el mejor lado.',
    preguntas: [
      Pregunta(
        '¿Cuál de estas líneas es una antítesis?',
        [
          'Tú hablas mucho, yo digo poco y pesa',
          'Tu voz es un trueno',
          'Rimo y rimo y vuelvo a rimar',
        ],
        0,
        'Enfrenta hablar mucho con decir poco. «Tu voz es un trueno» es una '
            'metáfora.',
      ),
      Pregunta(
        'Completa la antítesis: «Tú prometes fuego, yo…»',
        ['traigo más fuego', 'canto muy bien', 'te dejo hielo'],
        2,
        'Fuego y hielo son opuestos, y la segunda parte responde a la primera.',
      ),
    ],
  ),
  Leccion(
    id: 'metafora',
    grupo: Grupo.ideas,
    titulo: 'Comparación y metáfora',
    resumen: 'Decir que algo es otra cosa para que se vea',
    explicacion:
        'La comparación une dos cosas con «como» o «parece». La metáfora va '
        'directo y dice que una es la otra.',
    ejemplos: [
      Ejemplo(
        'Tu flow es *como un ascensor sin cable*:\nva directo al suelo y es '
            'inevitable.',
        'Comparación: aparece «como», y la segunda línea explica en qué se '
            'parecen.',
      ),
      Ejemplo(
        'Mi voz *es la lluvia* y tu casa *es de arena*.',
        'Metáfora: no hace falta decir quién gana, la imagen lo muestra.',
      ),
    ],
    consejo:
        'Usa cosas que todos conozcan y sigue la misma imagen en la línea que '
        'viene. Un ascensor cae; no lo hagas volar.',
    preguntas: [
      Pregunta(
        '¿Cuál es una metáfora?',
        [
          'Eres lento como tortuga',
          'Mis palabras son cuchillos',
          'Hoy llegaste tarde',
        ],
        1,
        'Dice que las palabras son cuchillos, sin «como». La de la tortuga es '
            'una comparación.',
      ),
      Pregunta(
        'Convierte en metáfora «tu verso es como un globo».',
        [
          'Tu verso parece un globo',
          'Tu verso y un globo',
          'Tu verso es un globo',
        ],
        2,
        'Se quita el «como» y una cosa pasa a ser la otra.',
      ),
    ],
  ),
  Leccion(
    id: 'hiperbole',
    grupo: Grupo.ideas,
    titulo: 'Hipérbole',
    resumen: 'Exagerar hasta que nadie lo olvide',
    explicacion:
        'Exageras tanto que nadie lo toma en serio, pero todos entienden la '
        'idea. Mientras más concreta es la exageración, más gracia tiene.',
    ejemplos: [
      Ejemplo(
        'Tu verso es tan largo que *empezó en invierno*\ny todavía lo anoto en '
            'el mismo cuaderno.',
        'En vez de decir «eres aburrido», pone una estación completa.',
      ),
      Ejemplo(
        'Rimo tan rápido que *llego antes que el eco*.',
        'Es imposible, y justamente por eso se entiende cuán rápido es.',
      ),
    ],
    consejo:
        'La fórmula «tan… que…» siempre funciona. Cambia los «mucho» y «muy» '
        'por una imagen imposible.',
    preguntas: [
      Pregunta(
        '¿Cuál es una hipérbole?',
        [
          'Te esperé diez minutos',
          'Me gusta tu canción',
          'Te esperé tanto que me salieron raíces',
        ],
        2,
        'Nadie echa raíces, pero se entiende que la espera fue larguísima.',
      ),
      Pregunta(
        '¿Qué versión pega más?',
        [
          'Tu flow hace bostezar hasta a las estatuas',
          'Tu flow es muy aburrido',
          'Tu flow es un poco lento',
        ],
        0,
        'La exageración concreta deja una imagen en la cabeza.',
      ),
    ],
  ),
  Leccion(
    id: 'anafora',
    grupo: Grupo.ideas,
    titulo: 'Anáfora',
    resumen: 'Empezar varias frases con lo mismo',
    explicacion:
        'Repites una o más palabras al comienzo de varias frases. Marca el '
        'ritmo, junta fuerza y prepara el golpe final.',
    ejemplos: [
      Ejemplo(
        '*Vengo* del barrio, *vengo* sin prisa,\n*vengo* a borrarte esa sonrisa.',
        'Las dos primeras preparan, la tercera golpea.',
      ),
      Ejemplo(
        '*Sin* luces, *sin* pista, *sin* red y *sin* miedo.',
        'La última rompe la serie: ya no es algo que falta, es una virtud.',
      ),
    ],
    consejo:
        'Tres repeticiones suelen bastar. Mientras repites, ganas tiempo para '
        'pensar el remate.',
    preguntas: [
      Pregunta(
        '¿Cuál de estas líneas usa anáfora?',
        [
          'Canto en la calle y también en la casa',
          'Nadie me para, nadie me frena, nadie me alcanza',
          'Hoy traigo un verso que no se me olvida',
        ],
        1,
        'Tres frases seguidas empiezan con «nadie me» y cada una empuja a la '
            'siguiente.',
      ),
      Pregunta(
        '¿Dónde se repite la palabra en una anáfora?',
        ['Al comienzo', 'Al final', 'En cualquier lugar'],
        0,
        'Al comienzo de cada frase. Si se repite al final, se llama epífora.',
      ),
    ],
  ),
];
