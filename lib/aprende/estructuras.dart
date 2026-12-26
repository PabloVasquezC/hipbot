/// Lecciones de estructuras poéticas: cómo se ordenan los versos y las rimas.
library;

import '../cerebro/taller.dart';
import 'modelo.dart';

const _decimaPropia =
    'Vengo a rimar en la plaza\n'
    'con un micrófono viejo,\n'
    'y mi voz es el espejo\n'
    'del que a la vida se abraza.\n'
    '\n'
    'Si la duda me amenaza,\n'
    'yo la respondo cantando;\n'
    '\n'
    'voy tropezando y probando\n'
    'hasta encontrar la salida:\n'
    'la décima es mi medida\n'
    'y así la sigo llenando.';

const _cuarteta =
    'Traigo calle en la garganta\n'
    'y un compás en el bolsillo;\n'
    'cuando mi barrio me canta\n'
    'yo le respondo sencillo.';

const _quintilla =
    'No me asusta tu mirada\n'
    'ni me frena tu tamaño;\n'
    'traigo la lengua afilada\n'
    'y llevo ya más de un año\n'
    'guardándome esta jugada.';

const _sextilla =
    'No nací en ningún castillo,\n'
    'traigo poco en el bolsillo\n'
    'y un cuaderno bajo el brazo;\n'
    'si me cierran una puerta\n'
    'busco una ventana abierta\n'
    'y entro a cobrar cada trazo.';

const _seguidilla =
    'Si me buscas pelea\n'
    'yo no me escondo:\n'
    'traigo la rima corta\n'
    'y el golpe es hondo.';

const _romance =
    'Salí de noche a la plaza\n'
    'con la libreta en la mano;\n'
    'la luna estaba en silencio,\n'
    'los perros iban ladrando.\n'
    'Un viejo me dijo «canta»,\n'
    'y yo le canté despacio.';

const _haiku =
    'Suena la pista.\n'
    'El barrio se detiene.\n'
    'Cae la lluvia.';

const _cuarteto =
    'Me dices que mi verso no te alcanza,\n'
    'que soy apenas ruido en la vereda;\n'
    'yo guardo cada golpe que me queda\n'
    'y espero con paciencia la venganza.';

const estructuras = <Leccion>[
  Leccion(
    id: 'estrofa',
    grupo: Grupo.estructuras,
    titulo: 'Verso, estrofa y esquema',
    resumen: 'Cómo se leen las letras ABBA',
    explicacion:
        'Un verso es una línea. Una estrofa es un grupo de versos con un orden '
        'fijo. Ese orden se anota con letras: los versos que comparten letra '
        'riman entre sí, y un guion marca el que queda suelto.',
    ejemplos: [
      Ejemplo(
        _cuarteta,
        'Esquema ABAB: el 1 rima con el 3 y el 2 con el 4. Las letras '
        'marcan las rimas y los colores, sus vocales.',
        esquema: 'abab',
      ),
      Ejemplo(
        'Dos versos, si son muy buenos,\nhacen que el otro hable menos.',
        'Esquema AA: los dos versos riman entre sí.',
        esquema: 'aa',
      ),
    ],
    consejo:
        'Decide el esquema antes de empezar. Si sabes que el cuarto verso '
        'cierra con el primero, ya puedes ir pensando ese remate mientras '
        'dices los del medio.',
    taller: Taller(
      consigna:
          'Escribe unos versos, cada uno en su renglón, y te digo qué esquema '
          'tienen y cuánto mide cada uno.',
      campos: [(etiqueta: 'Tus versos', ejemplo: _cuarteta)],
      revisar: revisarEsquema,
      renglones: 4,
    ),
    preguntas: [
      Pregunta(
        'En el esquema ABBA, ¿con cuál rima el primer verso?',
        ['Con el segundo', 'Con el tercero', 'Con el cuarto'],
        2,
        'El primero y el cuarto llevan la letra A. Los del medio llevan la B.',
      ),
      Pregunta(
        '¿Qué significa el guion en «-A-A»?',
        [
          'Que ese verso queda suelto',
          'Que ahí va una pausa',
          'Que ese verso es más corto',
        ],
        0,
        'El guion marca un verso sin rima. En -A-A solo riman el 2 y el 4.',
      ),
    ],
  ),
  Leccion(
    id: 'decima',
    grupo: Grupo.estructuras,
    titulo: 'Décima',
    resumen: 'Diez versos de ocho sílabas: la reina de la improvisación',
    explicacion:
        'La décima espinela son diez versos octosílabos con rima consonante '
        'ABBAACCDDC. Lleva el nombre de Vicente Espinel, el poeta y músico '
        'español que la fijó en el siglo XVI. En América la hicieron suya los '
        'payadores y los repentistas, que la improvisan cantando.',
    pasos: [
      (
        titulo: 'Versos 1 a 4 (ABBA): plantea',
        texto:
            'Es una redondilla. Presenta el tema y cierra la idea: después del '
            'cuarto verso va una pausa, casi siempre un punto.',
      ),
      (
        titulo: 'Versos 5 y 6 (AC): el puente',
        texto:
            'El 5 repite la rima del comienzo y el 6 abre una nueva. Aquí la '
            'historia gira hacia el final.',
      ),
      (
        titulo: 'Versos 7 a 10 (CDDC): remata',
        texto:
            'Es otra redondilla. Desarrolla el giro y guarda lo más fuerte para '
            'el verso 10, que es el que todos recuerdan.',
      ),
      (
        titulo: 'Las cuatro rimas',
        texto:
            'La A y la C aparecen tres veces; la B y la D, dos. Elige para A y C '
            'terminaciones con muchas palabras, como -ando, -ado o -ida.',
      ),
      (
        titulo: 'El pie forzado',
        texto:
            'Es el gran reto de los improvisadores: el público te da el verso '
            '10 y tú inventas los nueve anteriores para llegar a él. Los '
            'versos 6 y 7 tienen que rimar con ese final.',
      ),
    ],
    ejemplos: [
      Ejemplo(
        _decimaPropia,
        'Los espacios separan sus tres partes: planteo, puente y remate.',
        esquema: 'abbaaccddc',
      ),
      Ejemplo(
        'Cuentan de un sabio que un día\n'
            'tan pobre y mísero estaba,\n'
            'que sólo se sustentaba\n'
            'de unas hierbas que cogía.\n'
            '\n'
            '¿Habrá otro, entre sí decía,\n'
            'más pobre y triste que yo?;\n'
            '\n'
            'y cuando el rostro volvió\n'
            'halló la respuesta, viendo\n'
            'que otro sabio iba cogiendo\n'
            'las hierbas que él arrojó.',
        'Es una historia entera en diez versos. La pregunta del puente se '
            'responde recién en la última línea.',
        esquema: 'abbaaccddc',
        origen: 'Pedro Calderón de la Barca, La vida es sueño',
      ),
    ],
    consejo:
        'Arma primero el verso 10 y guárdalo. Con el final decidido, ya sabes '
        'adónde llegar y qué rima necesitan el 6 y el 7. Practica por partes: '
        'primero solo redondillas, después suma el puente.',
    taller: Taller(
      consigna:
          'Escribe tu décima, un verso por renglón. Reviso la rima y la medida '
          'de los diez.',
      campos: [(etiqueta: 'Tu décima', ejemplo: _decimaPropia)],
      revisar: revisarDecima,
      renglones: 10,
    ),
    preguntas: [
      Pregunta(
        '¿Cuál es el esquema de la décima espinela?',
        ['ABABABABCC', 'ABBAACCDDC', 'AABBCCDDEE'],
        1,
        'Dos redondillas, ABBA y CDDC, unidas por el puente AC.',
      ),
      Pregunta(
        '¿Dónde va la pausa principal?',
        [
          'Después del cuarto verso',
          'Después del séptimo verso',
          'No lleva pausas',
        ],
        0,
        'El cuarto verso cierra el planteo. Recién ahí empieza el puente.',
      ),
      Pregunta(
        'Te dan el pie forzado «y así la sigo llenando». ¿Qué más tiene que '
            'terminar en -ando?',
        ['Los versos 1 y 4', 'Los versos 8 y 9', 'Los versos 6 y 7'],
        2,
        'El verso 10 lleva la rima C, igual que el 6 y el 7.',
      ),
    ],
  ),
  Leccion(
    id: 'pareado',
    grupo: Grupo.estructuras,
    titulo: 'Pareado',
    resumen: 'Dos versos seguidos que riman: el golpe más corto',
    explicacion:
        'Son dos versos que riman entre sí, AA. Pueden medir lo que quieras, '
        'aunque suenan mejor si miden parecido. Es la base de los refranes y de '
        'casi todo el rap.',
    ejemplos: [
      Ejemplo(
        'Dos versos, si son muy buenos,\nhacen que el otro hable menos.',
        'Una idea completa en dos golpes de ocho sílabas.',
        esquema: 'aa',
      ),
      Ejemplo(
        'Quien a buen árbol se arrima,\nbuena sombra le cobija.',
        'Este refrán usa rima asonante: «arrima» y «cobija» comparten i-a.',
        esquema: 'aa',
        origen: 'Refrán popular',
      ),
    ],
    consejo:
        'Usa el primer verso para preparar y el segundo para pegar. Cuatro '
        'pareados seguidos ya son una vuelta completa de ocho líneas.',
    taller: Taller(
      consigna: 'Escribe dos versos que rimen, uno en cada renglón.',
      campos: [
        (
          etiqueta: 'Tu pareado',
          ejemplo:
              'Dos versos, si son muy buenos,\nhacen que el otro hable menos.',
        ),
      ],
      revisar: revisarPareado,
      renglones: 2,
    ),
    preguntas: [
      Pregunta(
        '¿Cuál es el esquema de dos pareados seguidos?',
        ['ABAB', 'AABB', 'ABBA'],
        1,
        'Cada pareja rima consigo misma: AA y después BB.',
      ),
      Pregunta(
        '¿Qué verso conviene pensar primero?',
        ['El segundo, que remata', 'El primero, que prepara', 'Da lo mismo'],
        0,
        'Si ya tienes el golpe, solo te falta una línea que lleve hasta él.',
      ),
    ],
  ),
  Leccion(
    id: 'redondilla',
    grupo: Grupo.estructuras,
    titulo: 'Redondilla y cuarteta',
    resumen: 'Cuatro versos cortos: ABBA o ABAB',
    explicacion:
        'Las dos tienen cuatro octosílabos con rima consonante. La redondilla '
        'abraza, ABBA: el último responde al primero. La cuarteta cruza, ABAB: '
        'las rimas se van turnando.',
    ejemplos: [
      Ejemplo(
        'Hombres necios que acusáis\n'
            'a la mujer sin razón,\n'
            'sin ver que sois la ocasión\n'
            'de lo mismo que culpáis.',
        'Redondilla, ABBA. Un ataque del siglo XVII que todavía funciona.',
        esquema: 'abba',
        origen: 'Sor Juana Inés de la Cruz',
      ),
      Ejemplo(
        _cuarteta,
        'Cuarteta, ABAB. La rima vuelve un verso por medio y suena más '
        'liviana.',
        esquema: 'abab',
      ),
    ],
    consejo:
        'Son cuatro líneas justas. La ABBA deja al rival esperando el cierre; '
        'la ABAB es más fácil de improvisar porque la rima vuelve enseguida.',
    taller: Taller(
      consigna:
          'Escribe cuatro octosílabos. Acepto las dos formas, ABBA y ABAB.',
      campos: [(etiqueta: 'Tus cuatro versos', ejemplo: _cuarteta)],
      revisar: revisarCuarteta,
      renglones: 4,
    ),
    preguntas: [
      Pregunta(
        '¿Cuál es la redondilla?',
        ['ABAB', 'AABB', 'ABBA'],
        2,
        'La redondilla encierra la rima B entre las dos A.',
      ),
      Pregunta(
        '¿Cuántas sílabas mide cada verso?',
        ['Ocho', 'Once', 'Cinco'],
        0,
        'Son octosílabos, la medida más natural para hablar y cantar en '
            'español.',
      ),
    ],
  ),
  Leccion(
    id: 'quintilla',
    grupo: Grupo.estructuras,
    titulo: 'Quintilla',
    resumen: 'Cinco versos con solo dos rimas',
    explicacion:
        'Son cinco octosílabos con dos rimas consonantes. Puedes ordenarlas como '
        'quieras si respetas tres reglas clásicas: ninguno queda suelto, no van '
        'tres iguales seguidos y no termina en pareado.',
    ejemplos: [
      Ejemplo(
        _quintilla,
        'ABABA: la rima A abre, vuelve al medio y cierra.',
        esquema: 'ababa',
      ),
      Ejemplo(
        'Tu discurso no me engaña,\n'
            'tu corona es de cartón;\n'
            'te enredaste en una araña\n'
            'que tejiste con tu maña\n'
            'y te atrapó en el balcón.',
        'ABAAB: el pareado va en medio y el último verso responde al segundo.',
        esquema: 'abaab',
      ),
    ],
    consejo:
        'El quinto verso es el sorpresivo, porque el oído espera cuatro. '
        'Guarda ahí la mejor imagen.',
    taller: Taller(
      consigna: 'Escribe cinco octosílabos con solo dos rimas.',
      campos: [(etiqueta: 'Tu quintilla', ejemplo: _quintilla)],
      revisar: revisarQuintilla,
      renglones: 5,
    ),
    preguntas: [
      Pregunta(
        '¿Cuál de estos esquemas rompe las reglas?',
        ['ABABA', 'AAABB', 'ABAAB'],
        1,
        'Tiene tres A seguidas y además termina en pareado.',
      ),
      Pregunta(
        '¿Cuántas rimas distintas lleva?',
        ['Dos', 'Tres', 'Cinco'],
        0,
        'Solo A y B, repartidas en cinco versos.',
      ),
    ],
  ),
  Leccion(
    id: 'sextilla',
    grupo: Grupo.estructuras,
    titulo: 'Sextilla',
    resumen: 'Seis versos, la estrofa del Martín Fierro',
    explicacion:
        'Son seis versos cortos, casi siempre octosílabos. Hay varios órdenes de '
        'rima. El más famoso es el de los gauchos de José Hernández: -AABBA, '
        'con el primer verso suelto para entrar cómodo.',
    ejemplos: [
      Ejemplo(
        'Aquí me pongo a cantar\n'
            'al compás de la vigüela,\n'
            'que el hombre que lo desvela\n'
            'una pena estraordinaria,\n'
            'como la ave solitaria\n'
            'con el cantar se consuela.',
        '«Cantar» queda suelto. «Estraordinaria» está escrita como la decía el '
            'gaucho, y se canta juntando «trao» en un golpe.',
        esquema: '-aabba',
        origen: 'José Hernández, Martín Fierro',
      ),
      Ejemplo(
        _sextilla,
        'Otro orden, AABCCB: dos pareados y una rima que los une a la distancia.',
        esquema: 'aabccb',
      ),
    ],
    consejo:
        'El primer verso suelto es un regalo: di lo que veas, sin preocuparte '
        'de rimarlo, y gana tiempo para armar los otros cinco.',
    taller: Taller(
      consigna:
          'Escribe seis octosílabos. Acepto -AABBA, AABCCB, ABABAB, ABBCCB y '
          'ABCABC.',
      campos: [(etiqueta: 'Tu sextilla', ejemplo: _sextilla)],
      revisar: revisarSextilla,
      renglones: 6,
    ),
    preguntas: [
      Pregunta(
        'En la sextilla del Martín Fierro, ¿qué verso queda suelto?',
        ['El primero', 'El tercero', 'El último'],
        0,
        '-AABBA: el primero no rima con ninguno.',
      ),
      Pregunta(
        '¿Para qué sirve ese verso suelto al improvisar?',
        [
          'Para descansar la voz',
          'Para entrar sin atarte a una rima',
          'Para repetir el nombre del rival',
        ],
        1,
        'Puedes partir con cualquier palabra y elegir la rima en el segundo '
            'verso.',
      ),
    ],
  ),
  Leccion(
    id: 'copla',
    grupo: Grupo.estructuras,
    titulo: 'Copla',
    resumen: 'Cuatro versos y una sola rima, en los pares',
    explicacion:
        'Son cuatro octosílabos en los que solo riman el 2 y el 4, casi '
        'siempre en asonante: -A-A. Es la forma de las canciones populares: '
        'corta, fácil de recordar y con el golpe al final.',
    ejemplos: [
      Ejemplo(
        'Ni contigo ni sin ti\n'
            'tienen mis males remedio;\n'
            'contigo, porque me matas,\n'
            'y sin ti, porque me muero.',
        '«Remedio» y «muero» comparten e-o. Además es una antítesis perfecta.',
        esquema: '-a-a',
        origen: 'Copla popular',
      ),
      Ejemplo(
        'Dicen que traes corona,\n'
            'que nadie te hace la guerra;\n'
            'a mí me sobra una rima\n'
            'para dejarte en la tierra.',
        'Aquí la rima es consonante, -erra. También vale.',
        esquema: '-a-a',
      ),
    ],
    consejo:
        'Es la mejor forma para empezar a improvisar: de cuatro versos solo '
        'tienes que rimar uno. Piensa el cuarto, busca su pareja para el '
        'segundo y habla libre en los otros dos.',
    taller: Taller(
      consigna: 'Escribe cuatro octosílabos que rimen en el 2 y el 4.',
      campos: [
        (
          etiqueta: 'Tu copla',
          ejemplo:
              'Dicen que traes corona,\n'
              'que nadie te hace la guerra;\n'
              'a mí me sobra una rima\n'
              'para dejarte en la tierra.',
        ),
      ],
      revisar: revisarCopla,
      renglones: 4,
    ),
    preguntas: [
      Pregunta(
        '¿Qué versos riman en una copla?',
        ['El 1 y el 2', 'El 1 y el 3', 'El 2 y el 4'],
        2,
        'Los pares riman y los impares quedan sueltos.',
      ),
      Pregunta(
        '¿Basta con rima asonante?',
        [
          'Sí, es lo más común',
          'No, tiene que ser consonante',
          'Solo al final',
        ],
        0,
        'La copla popular suele rimar en asonante.',
      ),
    ],
  ),
  Leccion(
    id: 'seguidilla',
    grupo: Grupo.estructuras,
    titulo: 'Seguidilla',
    resumen: 'Largo, corto, largo, corto: 7-5-7-5',
    explicacion:
        'Alterna versos de 7 y de 5 sílabas, y riman los cortos: -A-A. Ese '
        'vaivén le da mucho ritmo, y por eso aparece en tantos bailes. La cueca '
        'también la usa.',
    ejemplos: [
      Ejemplo(
        _seguidilla,
        'Los versos cortos caen como golpes: «escondo», «hondo».',
        esquema: '-a-a',
      ),
      Ejemplo(
        'Tu corona es prestada,\n'
            'tu flow, de plástico;\n'
            'yo vengo desde el barrio\n'
            'y soy fantástico.',
        'Con esdrújulas también se puede: suenan 6 sílabas y se resta 1.',
        esquema: '-a-a',
      ),
    ],
    consejo:
        'Sirve para cambiar el paso. Después de varios versos parejos, el corte '
        'a cinco sílabas deja un silencio que llama la atención.',
    taller: Taller(
      consigna: 'Escribe cuatro versos de 7, 5, 7 y 5 sílabas.',
      campos: [(etiqueta: 'Tu seguidilla', ejemplo: _seguidilla)],
      revisar: revisarSeguidilla,
      renglones: 4,
    ),
    preguntas: [
      Pregunta(
        '¿Cuánto miden los versos?',
        ['8-8-8-8', '7-5-7-5', '5-7-5-7'],
        1,
        'Parte con el largo, de 7, y responde con el corto, de 5.',
      ),
      Pregunta(
        '¿Qué versos riman?',
        ['Los cortos', 'Los largos', 'Todos'],
        0,
        'Riman el 2 y el 4, que son los de cinco sílabas.',
      ),
    ],
  ),
  Leccion(
    id: 'romance',
    grupo: Grupo.estructuras,
    titulo: 'Romance',
    resumen: 'Para contar una historia con una sola rima',
    explicacion:
        'Es una serie de octosílabos tan larga como quieras. Los pares llevan '
        'siempre la misma rima asonante y los impares van sueltos: -A-A-A. '
        'Nació para contar historias en voz alta.',
    ejemplos: [
      Ejemplo(
        'Que por mayo era, por mayo,\n'
            'cuando hace la calor,\n'
            'cuando los trigos encañan\n'
            'y están los campos en flor,\n'
            'cuando canta la calandria\n'
            'y responde el ruiseñor.',
        'La o acentuada se mantiene en todos los pares.',
        esquema: '-a-a-a',
        origen: 'Romance del prisionero, anónimo',
      ),
      Ejemplo(
        _romance,
        '«Mano», «ladrando», «despacio»: siempre a-o, sin que se note.',
        esquema: '-a-a-a',
      ),
    ],
    consejo:
        'Úsalo cuando tengas algo que contar: de dónde vienes, qué pasó. Elige '
        'una asonancia con muchas palabras, como a-o o e-a, y no la sueltes.',
    taller: Taller(
      consigna:
          'Escribe cuatro versos o más, en cantidad par. Reviso que los pares '
          'mantengan la misma asonancia.',
      campos: [(etiqueta: 'Tu romance', ejemplo: _romance)],
      revisar: revisarRomance,
      renglones: 6,
    ),
    preguntas: [
      Pregunta(
        '¿Cuántos versos tiene un romance?',
        ['Catorce', 'Los que necesite la historia', 'Diez'],
        1,
        'No tiene un largo fijo. Lo fijo es la medida y la rima de los pares.',
      ),
      Pregunta(
        '¿Qué cambia entre una copla y un romance?',
        [
          'El romance sigue con la misma rima por muchos versos',
          'El romance rima en los impares',
          'El romance no tiene rima',
        ],
        0,
        'Las dos usan -A-A. El romance lo alarga sin cambiar la asonancia.',
      ),
    ],
  ),
  Leccion(
    id: 'soneto',
    grupo: Grupo.estructuras,
    titulo: 'Soneto',
    resumen: 'Catorce versos de once sílabas',
    explicacion:
        'El soneto tiene catorce endecasílabos, versos de 11 sílabas, con rima '
        'consonante. Son dos cuartetos y dos tercetos. Se escribe con más calma '
        'que una décima y también sirve para destruir a alguien.',
    pasos: [
      (
        titulo: 'Los dos cuartetos (ABBA ABBA)',
        texto: 'Presentan el tema y lo complican, con las mismas dos rimas.',
      ),
      (
        titulo: 'Los dos tercetos (CDC DCD o CDE CDE)',
        texto:
            'Traen rimas nuevas y llevan a la conclusión. Aquí hay más libertad '
            'para ordenar.',
      ),
      (
        titulo: 'El último verso',
        texto:
            'Es el remate de todo lo anterior. Muchos se escriben al revés, '
            'desde ahí.',
      ),
    ],
    ejemplos: [
      Ejemplo(
        'Un soneto me manda hacer Violante,\n'
            'que en mi vida me he visto en tanto aprieto;\n'
            'catorce versos dicen que es soneto:\n'
            'burla burlando van los tres delante.\n'
            '\n'
            'Yo pensé que no hallara consonante\n'
            'y estoy a la mitad de otro cuarteto;\n'
            'mas si me veo en el primer terceto,\n'
            'no hay cosa en los cuartetos que me espante.\n'
            '\n'
            'Por el primer terceto voy entrando,\n'
            'y parece que entré con pie derecho,\n'
            'pues fin con este verso le voy dando.\n'
            '\n'
            'Ya estoy en el segundo, y aun sospecho\n'
            'que voy los trece versos acabando;\n'
            'contad si son catorce, y está hecho.',
        'Un soneto que explica cómo se hace un soneto, mientras se hace.',
        esquema: 'abbaabbacdcdcd',
        origen: 'Lope de Vega',
      ),
      Ejemplo(
        'Érase un hombre a una nariz pegado,\n'
            'érase una nariz superlativa,\n'
            'érase una nariz sayón y escriba,\n'
            'érase un peje espada muy barbado.',
        'El primer cuarteto de un ataque famoso: pura hipérbole y anáfora.',
        esquema: 'abba',
        origen: 'Francisco de Quevedo, A una nariz',
      ),
    ],
    consejo:
        'Improvisar uno entero es muy difícil. Roba lo que sirve: un cuarteto '
        'de versos largos suena solemne y contrasta con el estilo rápido.',
    taller: Taller(
      consigna:
          'Empieza por un cuarteto: cuatro versos de 11 sílabas con rima ABBA.',
      campos: [(etiqueta: 'Tu cuarteto', ejemplo: _cuarteto)],
      revisar: revisarCuarteto,
      renglones: 4,
    ),
    preguntas: [
      Pregunta(
        '¿Cómo se reparten los catorce versos?',
        [
          'Siete pareados',
          'Dos cuartetos y dos tercetos',
          'Una décima y una copla',
        ],
        1,
        'Cuatro, cuatro, tres y tres.',
      ),
      Pregunta(
        '¿Cuánto mide un endecasílabo?',
        ['Ocho sílabas', 'Catorce sílabas', 'Once sílabas'],
        2,
        'Es más largo que el octosílabo de la décima y la copla.',
      ),
    ],
  ),
  Leccion(
    id: 'haiku',
    grupo: Grupo.estructuras,
    titulo: 'Haiku',
    resumen: 'Tres versos sin rima: 5-7-5',
    explicacion:
        'Viene de Japón. Son tres versos de 5, 7 y 5 sílabas, sin rima. No '
        'explica ni opina: muestra un instante, muchas veces de la naturaleza, y '
        'deja que el resto lo ponga quien escucha.',
    ejemplos: [
      Ejemplo(
        'Un viejo estanque;\nse zambulle una rana,\nruido de agua.',
        'Tres imágenes y nada más. El último verso se dice separando «de» y '
            '«agua».',
        esquema: '---',
        origen: 'Matsuo Bashō, versión libre',
      ),
      Ejemplo(
        _haiku,
        'La misma idea llevada a la calle: no dice qué se siente, lo muestra.',
        esquema: '---',
      ),
    ],
    consejo:
        'No es para atacar, es para practicar la imagen. Si logras que se vea '
        'algo en 17 sílabas, tus metáforas van a pegar más.',
    taller: Taller(
      consigna: 'Escribe tres versos de 5, 7 y 5 sílabas. No tienen que rimar.',
      campos: [(etiqueta: 'Tu haiku', ejemplo: _haiku)],
      revisar: revisarHaiku,
      renglones: 3,
    ),
    preguntas: [
      Pregunta(
        '¿Qué busca un haiku?',
        ['Ganar una discusión', 'Rimar los tres versos', 'Mostrar un instante'],
        2,
        'Presenta una imagen y no la explica.',
      ),
      Pregunta(
        '¿Cuánto mide el verso del medio?',
        ['Siete sílabas', 'Cinco sílabas', 'Ocho sílabas'],
        0,
        'Es el más largo: 5-7-5.',
      ),
    ],
  ),
];
