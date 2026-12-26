/// Más lecciones de recursos literarios.
library;

import '../cerebro/taller.dart';
import 'modelo.dart';

const masRecursos = <Leccion>[
  Leccion(
    id: 'rima-interna',
    grupo: Grupo.sonido,
    titulo: 'Rima interna',
    resumen: 'Rimar en medio del verso, no solo al final',
    explicacion:
        'Pones palabras que riman dentro de la misma línea, o a mitad '
        'de dos líneas seguidas. El verso suena más lleno y parece más '
        'rápido, aunque digas lo mismo.',
    ejemplos: [
      Ejemplo(
        'Llego con *calma*, me sale del *alma*,\n'
            'y el que se *empalma* se queda sin *palma*.',
        'Cuatro rimas en -alma en dos líneas: dos en medio y dos al '
            'final.',
      ),
      Ejemplo(
        'Subo la *apuesta*, tu cara *molesta*\n'
            'es la *respuesta*.',
        'La rima cae en -esta tres veces y corta la línea en golpes.',
      ),
    ],
    consejo:
        'Toma tu palabra final y busca otra que rime para ponerla en '
        'la mitad. Ese segundo golpe marca el compás.',
    preguntas: [
      Pregunta(
        '¿Dónde aparece la rima interna?',
        [
          'Solo en el título',
          'Dentro del verso',
          'En la última palabra de la estrofa',
        ],
        1,
        'Suena antes de llegar al final de la línea.',
      ),
      Pregunta(
        '¿Qué línea tiene rima interna?',
        [
          'Tu cuento es lento y se lo lleva el viento',
          'Hoy camino por la ciudad',
          'Mañana vuelvo a cantar',
        ],
        0,
        'Cuento, lento y viento riman dentro de la misma línea.',
      ),
    ],
  ),
  Leccion(
    id: 'onomatopeya',
    grupo: Grupo.sonido,
    titulo: 'Onomatopeya',
    resumen: 'Palabras que imitan un ruido',
    explicacion:
        'Usas una palabra que suena como lo que nombra: bum, tac, zas, '
        'clic. En una batalla funciona como un efecto de sonido hecho '
        'con la boca.',
    ejemplos: [
      Ejemplo(
        '*Tic, tac*, se te acaba el turno;\n'
            '*pum*, cayó el rey de Saturno.',
        'El reloj mete presión y el golpe seco marca la caída.',
      ),
      Ejemplo(
        'Hago *clic* y se apaga tu voz.',
        'Un sonido mínimo para una idea grande: basta un botón.',
      ),
    ],
    consejo:
        'Déjala sola, con un silencio al lado. Si la tapas con más '
        'palabras, pierde el efecto.',
    preguntas: [
      Pregunta(
        '¿Cuál es una onomatopeya?',
        ['Silencio', 'Campana', 'Tintín'],
        2,
        'Tintín imita el sonido. Campana nombra el objeto.',
      ),
      Pregunta(
        '¿Qué gana un verso con una onomatopeya?',
        [
          'Que se oiga la acción',
          'Que tenga más sílabas',
          'Que no haga falta rimar',
        ],
        0,
        'Pone al público dentro de la escena.',
      ),
    ],
  ),
  Leccion(
    id: 'encabalgamiento',
    grupo: Grupo.sonido,
    titulo: 'Encabalgamiento',
    resumen: 'La frase no termina donde termina el verso',
    explicacion:
        'Cortas la línea en medio de una frase y la completas en la '
        'siguiente. El oído queda esperando, y ahí puedes poner una '
        'sorpresa.',
    ejemplos: [
      Ejemplo(
        'Dicen que eres el mejor *amigo\n'
            'de lo ajeno*, y yo lo digo.',
        'Al final de la primera línea suena a elogio. La segunda lo da '
            'vuelta.',
      ),
      Ejemplo(
        'Te voy a dar un *consejo\n'
            'viejo*: cuídate del espejo.',
        '«Consejo» queda en el aire y el adjetivo cae en la línea '
            'siguiente.',
      ),
    ],
    consejo:
        'Haz la pausa del verso aunque la frase siga. Ese medio '
        'segundo es el que arma la trampa.',
    preguntas: [
      Pregunta(
        '¿Cuándo hay encabalgamiento?',
        [
          'Cuando dos versos riman',
          'Cuando la frase sigue en el verso siguiente',
          'Cuando se repite una palabra',
        ],
        1,
        'El verso se acaba, pero la oración no.',
      ),
      Pregunta(
        '¿Por qué sirve para un remate?',
        [
          'Porque lo siguiente puede cambiar el sentido',
          'Porque alarga la canción',
          'Porque evita la rima',
        ],
        0,
        'El público completa la frase en su cabeza y tú se la cambias.',
      ),
    ],
  ),
  Leccion(
    id: 'palindromo',
    grupo: Grupo.palabras,
    titulo: 'Palíndromo',
    resumen: 'Se lee igual al derecho y al revés',
    explicacion:
        'Es una palabra o frase con las mismas letras de ida y de '
        'vuelta. No cuentan los espacios, las tildes ni los signos.',
    ejemplos: [
      Ejemplo(
        '*Reconocer*',
        'Léela desde la última letra: es la misma palabra.',
      ),
      Ejemplo(
        '*Anita lava la tina*',
        'El más famoso en español. Quita los espacios y compruébalo.',
        origen: 'Frase popular',
      ),
      Ejemplo(
        'Soy de los que saben *reconocer*:\n'
            'al derecho y al revés te voy a vencer.',
        'El truco se explica solo en la segunda línea.',
      ),
    ],
    consejo:
        'Improvisar una frase palíndroma es casi imposible. Lleva una '
        'palabra lista, como «reconocer» u «oso», y juega con la idea '
        'de ir y volver.',
    taller: Taller(
      consigna: 'Escribe una palabra o frase y la leo al revés.',
      campos: [(etiqueta: 'Tu palabra o frase', ejemplo: 'anilina')],
      revisar: revisarPalindromo,
    ),
    preguntas: [
      Pregunta(
        '¿Cuál es un palíndromo?',
        ['Camino', 'Radar', 'Rima'],
        1,
        'R-a-d-a-r se lee igual en los dos sentidos.',
      ),
      Pregunta(
        '«Amor» al revés da «Roma». ¿Es un palíndromo?',
        [
          'Sí, porque existe al revés',
          'Solo si se escribe junto',
          'No, porque sale otra palabra',
        ],
        2,
        'Un palíndromo da la misma palabra. Amor y Roma son un '
            'anagrama.',
      ),
    ],
  ),
  Leccion(
    id: 'retruecano',
    grupo: Grupo.palabras,
    titulo: 'Retruécano',
    resumen: 'Repetir la frase, pero dada vuelta',
    explicacion:
        'Dices una frase y luego usas las mismas palabras en orden '
        'inverso, para que el sentido cambie o se oponga. También se '
        'le llama quiasmo, que es su versión más libre.',
    ejemplos: [
      Ejemplo(
        'No *vivo* para *rimar*,\n'
            '*rimo* para *vivir*.',
        'Las mismas dos ideas cambian de lugar, y cambia lo que '
            'importa.',
      ),
      Ejemplo(
        'Tú *hablas* sin *pensar*;\n'
            'yo *pienso* antes de *hablar*.',
        'El orden invertido te deja a ti del lado inteligente.',
      ),
      Ejemplo(
        'Hay que *comer* para *vivir*,\n'
            'y no *vivir* para *comer*.',
        'El modelo clásico: afirma una cosa y niega su reverso.',
        origen: 'Dicho tradicional',
      ),
    ],
    consejo:
        'Escucha una frase de tu rival con dos ideas unidas y dásela '
        'vuelta. Es una respuesta que no puede traer preparada.',
    preguntas: [
      Pregunta(
        '¿Cuál es un retruécano?',
        [
          'El que ríe al último ríe mejor',
          'No busco la fama, la fama me busca',
          'Canto, bailo y escribo',
        ],
        1,
        'Buscar y fama se repiten en orden inverso.',
      ),
      Pregunta(
        '¿Qué se invierte?',
        [
          'El orden de las palabras o ideas',
          'Las letras de una palabra',
          'El tono de la voz',
        ],
        0,
        'Si se invierten letras es un anagrama o un palíndromo.',
      ),
    ],
  ),
  Leccion(
    id: 'personificacion',
    grupo: Grupo.ideas,
    titulo: 'Personificación',
    resumen: 'Darle vida a lo que no la tiene',
    explicacion:
        'Haces que una cosa, un animal o una idea actúe como persona: '
        'que hable, se canse o tenga miedo. También se llama '
        'prosopopeya.',
    ejemplos: [
      Ejemplo(
        'Hasta *el micrófono bosteza*\n'
            'cuando tu verso empieza.',
        'El micrófono hace la crítica por ti.',
      ),
      Ejemplo(
        '*La calle me crio*, *la noche me abrió la puerta*.',
        'La calle es madre y la noche es anfitriona: cuentan una vida '
            'en una línea.',
      ),
    ],
    consejo:
        'Mira lo que hay alrededor y hazlo opinar: el parlante, la '
        'silla, tus zapatillas. Demuestra que estás improvisando.',
    preguntas: [
      Pregunta(
        '¿Dónde hay personificación?',
        [
          'El parlante es negro',
          'El parlante suena fuerte',
          'El parlante me pide que te calles',
        ],
        2,
        'Pedir es algo que hacen las personas.',
      ),
      Pregunta(
        '¿Qué se personifica en «el miedo te saludó en la entrada»?',
        ['El miedo', 'La entrada', 'El saludo'],
        0,
        'Una emoción que saluda como si fuera alguien.',
      ),
    ],
  ),
  Leccion(
    id: 'ironia',
    grupo: Grupo.ideas,
    titulo: 'Ironía',
    resumen: 'Decir lo contrario de lo que piensas',
    explicacion:
        'Dices algo con un sentido opuesto al literal, y el contexto '
        'deja claro lo que quieres decir. Si va con intención de '
        'herir, ya es sarcasmo.',
    ejemplos: [
      Ejemplo(
        '*Qué bien rimas*, de verdad te felicito:\n'
            'ya casi alcanzas a mi hermanito.',
        'El elogio es falso, y la segunda línea lo revela.',
      ),
      Ejemplo(
        '*Tranquilo, no te apures con esa rima*,\n'
            'solo nos cayó el invierno encima.',
        'Finge paciencia para decir que demoró demasiado.',
      ),
    ],
    consejo:
        'La voz hace la mitad del trabajo. Di el elogio serio, casi '
        'amable, y guarda la sonrisa para el remate.',
    preguntas: [
      Pregunta(
        'Tu rival se queda en blanco. ¿Qué respuesta es irónica?',
        [
          'Te quedaste callado',
          'Por favor, no hables tan rápido',
          'Ahora me toca a mí',
        ],
        1,
        'Le pide que hable más lento justo cuando no dijo nada.',
      ),
      Pregunta(
        '¿Qué necesita la ironía para entenderse?',
        [
          'Un contexto claro',
          'Muchas palabras difíciles',
          'Una rima consonante',
        ],
        0,
        'Si no se nota la situación, el público la toma en serio.',
      ),
    ],
  ),
  Leccion(
    id: 'paradoja',
    grupo: Grupo.ideas,
    titulo: 'Paradoja y oxímoron',
    resumen: 'Contradicciones que tienen sentido',
    explicacion:
        'La paradoja es una idea que parece imposible, pero dice algo '
        'cierto. El oxímoron hace lo mismo en miniatura: junta dos '
        'palabras que se contradicen.',
    ejemplos: [
      Ejemplo(
        'Escucha mi *silencio ruidoso*.',
        'Oxímoron: dos palabras que chocan, una al lado de la otra.',
      ),
      Ejemplo(
        '*Mientras más pierdo, más gano*:\n'
            'cada derrota me hizo un artesano.',
        'Paradoja: suena absurdo, hasta que la segunda línea lo '
            'explica.',
      ),
      Ejemplo(
        'Es *hielo abrasador*, es *fuego helado*.',
        'Dos oxímoron seguidos para explicar el amor.',
        origen: 'Francisco de Quevedo',
      ),
    ],
    consejo:
        'Úsala para hablar de ti con profundidad. Después de una '
        'contradicción, el público espera la explicación: dásela en la '
        'línea que sigue.',
    preguntas: [
      Pregunta(
        '¿Cuál es un oxímoron?',
        ['Noche oscura', 'Muerto viviente', 'Fuego ardiente'],
        1,
        'Muerto y viviente se contradicen y están juntos.',
      ),
      Pregunta(
        '¿En qué se diferencia de la antítesis?',
        [
          'La paradoja siempre rima',
          'No hay diferencia',
          'La paradoja une los contrarios en una misma cosa',
        ],
        2,
        'La antítesis los pone frente a frente: tú esto, yo lo otro.',
      ),
    ],
  ),
  Leccion(
    id: 'pregunta-retorica',
    grupo: Grupo.ideas,
    titulo: 'Pregunta retórica',
    resumen: 'Preguntar sin esperar respuesta',
    explicacion:
        'Haces una pregunta que se responde sola. Obliga al público a '
        'pensar la respuesta, y así la conclusión parece suya.',
    ejemplos: [
      Ejemplo(
        '*¿A eso le llamas rima?*\n'
            'Mi abuela rapea mejor, y está encima.',
        'La pregunta ya contiene el juicio. La segunda línea solo lo '
            'confirma.',
      ),
      Ejemplo(
        '*¿Quién te contó que esto era un juego?*',
        'Nadie va a contestar, y el rival queda como un principiante.',
      ),
    ],
    consejo:
        'Haz la pregunta, espera un instante mirando a tu rival y '
        'contéstala tú. Ese silencio lo deja sin palabras.',
    preguntas: [
      Pregunta(
        '¿Cuál es una pregunta retórica?',
        ['¿Qué hora es?', '¿Acaso no ves que ya perdiste?', '¿Cómo te llamas?'],
        1,
        'No pide un dato: afirma que ya perdió.',
      ),
      Pregunta(
        '¿Qué efecto busca?',
        [
          'Que el público llegue solo a la conclusión',
          'Que el rival conteste con datos',
          'Ganar tiempo para respirar',
        ],
        0,
        'Una idea que uno completa convence más que una que le dicen.',
      ),
    ],
  ),
  Leccion(
    id: 'gradacion',
    grupo: Grupo.ideas,
    titulo: 'Gradación',
    resumen: 'Subir o bajar por una escalera de ideas',
    explicacion:
        'Ordenas palabras o ideas de menor a mayor, o al revés. Cada '
        'paso aumenta la tensión hasta el último.',
    ejemplos: [
      Ejemplo(
        'Fui *chispa*, fui *fuego*, fui *incendio*, fui *sol*.',
        'Cada imagen es más grande que la anterior.',
      ),
      Ejemplo(
        'Hoy *dudas*, mañana *tiemblas*, después te *vas*.',
        'Hacia abajo: el rival se va apagando paso a paso.',
      ),
      Ejemplo(
        'en *tierra*, en *humo*, en *polvo*, en *sombra*, en *nada*',
        'Una escalera que baja hasta desaparecer.',
        origen: 'Luis de Góngora',
      ),
    ],
    consejo:
        'Tres pasos y remate. Sube la voz junto con las palabras, y '
        'corta en seco en la última.',
    preguntas: [
      Pregunta(
        '¿Cuál está en gradación?',
        ['Mesa, árbol, zapato', 'Grito, susurro, voz', 'Gota, río, mar'],
        2,
        'Va de lo más pequeño a lo más grande.',
      ),
      Pregunta(
        '¿Dónde va lo más fuerte si la escalera sube?',
        ['Al final', 'Al comienzo', 'En el medio'],
        0,
        'Si lo dices antes, lo que sigue se siente como una caída.',
      ),
    ],
  ),
  Leccion(
    id: 'epifora',
    grupo: Grupo.ideas,
    titulo: 'Epífora',
    resumen: 'Terminar varias frases con lo mismo',
    explicacion:
        'Es el espejo de la anáfora: la palabra repetida va al final '
        'de cada frase. Suena a sentencia y es fácil que el público la '
        'coree.',
    ejemplos: [
      Ejemplo(
        'Hablas de calle y no conoces *la calle*,\n'
            'yo no la nombro porque soy *la calle*.',
        'La repetición cambia de sentido: primero es un lugar, después '
            'una identidad.',
      ),
      Ejemplo(
        'Si hay miedo, *canto*; si hay hambre, *canto*;\n'
            'si todo se cae, me levanto y *canto*.',
        'La respuesta es siempre la misma, y por eso convence.',
      ),
    ],
    consejo:
        'Elige una palabra corta y con peso. A la tercera vez, detente '
        'antes de decirla: el público la dirá por ti.',
    preguntas: [
      Pregunta(
        '¿Dónde va la repetición en una epífora?',
        [
          'Al comienzo de cada frase',
          'Al final de cada frase',
          'Solo en el título',
        ],
        1,
        'Al comienzo sería una anáfora.',
      ),
      Pregunta(
        'Rimar una palabra consigo misma suele ser pobre. ¿Por qué '
            'aquí funciona?',
        [
          'Porque se nota que es a propósito',
          'Porque nadie se da cuenta',
          'Porque la palabra es larga',
        ],
        0,
        'La repetición es el recurso, no un descuido.',
      ),
    ],
  ),
  Leccion(
    id: 'metonimia',
    grupo: Grupo.ideas,
    titulo: 'Metonimia',
    resumen: 'Nombrar una cosa por otra que está a su lado',
    explicacion:
        'Cambias una palabra por otra muy relacionada: la parte por el '
        'todo, el lugar por su gente, el objeto por quien lo usa. '
        'Cuando es una parte por el todo, se llama sinécdoque.',
    ejemplos: [
      Ejemplo(
        'Toda *la plaza* se puso de pie.',
        'No se paró la plaza, sino la gente que estaba en ella.',
      ),
      Ejemplo(
        'Vengo por *la corona*, no por el *aplauso*.',
        'La corona es el título, y el aplauso, la fama.',
      ),
    ],
    consejo:
        'Te ahorra palabras y suena más grande. «El barrio me '
        'respalda» dice más que «mis vecinos me apoyan».',
    preguntas: [
      Pregunta(
        '¿Qué significa «necesito más manos»?',
        ['Más guantes', 'Más tiempo', 'Más personas que ayuden'],
        2,
        'Una parte, la mano, representa a toda la persona.',
      ),
      Pregunta(
        '¿Cuál es una metonimia?',
        ['Me tomé una copa', 'Me tomé el jugo', 'Me tomé un descanso largo'],
        0,
        'Se bebe lo que hay en la copa, no la copa.',
      ),
    ],
  ),
  Leccion(
    id: 'sinestesia',
    grupo: Grupo.ideas,
    titulo: 'Sinestesia',
    resumen: 'Mezclar los sentidos',
    explicacion:
        'Juntas sensaciones de sentidos distintos: colores que suenan, '
        'voces que se tocan, palabras con sabor. La imagen sorprende '
        'porque el cuerpo la entiende antes que la cabeza.',
    ejemplos: [
      Ejemplo(
        'Tengo la *voz áspera* y el *verso amargo*.',
        'La voz se oye, pero lo áspero se toca. El verso se escucha, y '
            'aquí tiene sabor.',
      ),
      Ejemplo(
        'Suena un *bajo oscuro* que *huele a tormenta*.',
        'Oído, vista y olfato en una sola línea.',
      ),
    ],
    consejo:
        'Describe cómo suena tu rap con algo que se toque, se huela o '
        'se pruebe. Vas a encontrar imágenes que nadie más usa.',
    preguntas: [
      Pregunta(
        '¿Cuál es una sinestesia?',
        ['Una luz brillante', 'Un silencio helado', 'Una voz fuerte'],
        1,
        'El silencio pertenece al oído, y el frío, al tacto.',
      ),
      Pregunta(
        '¿Qué sentidos mezcla «palabras dulces»?',
        ['Oído y gusto', 'Vista y tacto', 'Olfato y vista'],
        0,
        'Las palabras se oyen y lo dulce se saborea.',
      ),
    ],
  ),
];
