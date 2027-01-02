# Hipbot

App móvil de freestyle en español para Android y iPhone: rapeas o escribes una
línea y el bot te responde rimando, sobre una pista de rap. Las rimas se piensan en el
dispositivo, sin servicios externos, salvo lo que se comparte en la comunidad; la voz de los rivales la genera el servidor de la
app. Pasar la voz a texto lo hace el navegador o el teléfono, que puede enviar el audio
a su propio servicio (Google o Apple) y necesitar internet.

## Módulos

- **Inicio** (`lib/pantallas/menu.dart`): el menú que se ve al abrir la app. Lleva a la
  batalla, a la cabina del DJ y a los demás módulos, que también están en la barra.
- **Batalla** (`lib/pantallas/batalla.dart`): el duelo de rimas. Primero se arma (rival,
  formato, concepto, escenario y pista) y después se rapea. Si se sale a medias, queda
  esperando en el menú. El marcador junto a
  cada verso lo guarda en el perfil; si el turno tiene varias líneas, se elige cuáles.
  Con el micrófono la batalla es hablada: ver «Voz y pistas».
  El bot contesta con las mismas líneas que tira el usuario. En los formatos 4x4 y 8x8
  son 4 u 8 por turno, y la batalla termina al completar las pasadas elegidas.
  En el modo Concepto los dos rapean sobre un tema, y en Objetos meten en sus versos los
  que salen en cada turno (`lib/cerebro/temas.dart`).
  La llevan una host, un DJ y tres jueces, en el lugar que se elija
  (`lib/evento/evento.dart`). Al terminar las pasadas, o cuando el usuario lo pide en el
  formato libre, cada juez vota por una sola cosa: cuánto riman los cierres, qué recursos
  se usaron o cuán parejos miden los versos (`lib/cerebro/jurado.dart`). Con los mismos
  votos hay réplica, y se juzga solo lo nuevo.
- **Cabina** (`lib/pantallas/cabina.dart`): ser el DJ. Es el único lugar con la tornamesa,
  su velocidad y el scratch; donde se rapea, la pista solo se elige y se oye. Al salir, la
  pista vuelve a su velocidad normal.
- **Etapas** (`lib/etapas/etapas.dart`): diez etapas que se abren en orden. Hipbot
  tira una línea y hay que responderla cumpliendo la regla de la etapa, con vidas y,
  en algunas, reloj. Cada reto trae un ejemplo que las pruebas revisan.
- **Pantalla encendida** (`lib/pantalla_encendida/`): quien rapea no toca el teléfono, así
  que `PantallaEncendida` impide que se bloquee. Envuelve toda pantalla donde se rapee.
- **Entrena** (`lib/entrena/`): practicar sin rival, hablando o escribiendo, sobre la
  pista elegida. En **Calza la rima** (`calza.dart`) bajan retos hasta una línea y
  hay que cumplirlos a tiempo: terminaciones, cada una en el carril de su vocal, y
  recursos que cruzan la pista (antítesis, aliteración, símil, esdrújula, anagrama y
  medida). Todos están en `retos.dart`, con ejemplos que las pruebas revisan. Para sumar
  otro tipo, crea una clase `Recurso` y agrégala a `recursosDelJuego`. La ficha espera en la
  línea lo que demora el micrófono en entregar la palabra, y esa demora se descuenta.
  En **Minuto libre** (`minuto.dart`) se rapea de corrido y al final se ordena la
  letra, un verso por compás de la pista y en estrofas; los versos se pintan, se puntúan con las mismas reglas de la batalla y se dice qué practicar.
  Antes del puntaje va la mejor línea y qué tuvo de bueno (`lib/cerebro/acierto.dart`): solo
  lo que las reglas comprobaron; si nada sumó, no hay elogio.
  `sesion.dart` lleva la pista, el micrófono y el reloj de los dos: otro entrenamiento
  parte de ahí y de `lib/pantallas/entrenamiento.dart`. El perfil guarda los récords.
- **Aprende** (`lib/aprende/`): lecciones de recursos literarios y estructuras
  poéticas (décima, copla, soneto…) con
  ejemplos, preguntas y, en algunas, un taller que revisa lo que escribes
  (`lib/cerebro/taller.dart`). Para sumar una lección, agrégala a la lista `lecciones`.
  Desde ahí se abre **Colorea tus rimas** (`lib/pantallas/colorear.dart`): pegas una letra
  y la app pinta lo que rima.
- **Compartir imagen** (`lib/imagen/`): de la batalla, Minuto libre, Colorea tus rimas y
  las rimas guardadas sale una imagen con la letra pintada, sin botones. `lamina.dart` la
  dibuja y `entrega.dart` la comparte o la descarga. Antes se
  eligen las líneas que van. Desde la web no se puede publicar directo en Instagram: en el
  teléfono se llega por el menú de compartir y en el computador se descarga y se abre
  Instagram; en Android la app instalada sí lo abre con la imagen puesta. Para ofrecerla en otra pantalla, usa
  el botón `Compartir` (`lib/widgets/compartir.dart`).
- **Mi perfil** (`lib/perfil/perfil.dart`): nombre de MC, progreso, estrellas y rimas guardadas.
  Todo queda en el dispositivo, con `shared_preferences`.
- **Comunidad** (`lib/comunidad/`, se abre desde Mi perfil): leer y publicar rimas propias
  o del bot, reportar y bloquear. Solo aparece si la app tiene servidor: ver «Servidor».

## Correr la app

```sh
flutter pub get
flutter run            # en el teléfono o emulador conectado
flutter test           # pruebas
flutter build apk      # instalador para Android
```

Para iPhone hace falta una Mac con Xcode: abre `ios/Runner.xcworkspace`, elige tu
equipo en Signing & Capabilities y ejecuta `flutter run`.

El APK de release se firma con la clave de depuración. Antes de publicar en Google
Play hay que configurar una clave propia en `android/app/build.gradle.kts`.

## La web

Vercel compila `main` con `herramientas/compilar_web.sh` cada vez que hay un cambio:

- https://hipbot.vercel.app es la portada, hecha en React (`portada/`): presenta la app
  y lleva a ella.
- https://hipbot.vercel.app/app/ es la app de Flutter, para probarla.

Las imágenes, las fuentes y el léxico de la portada salen de `assets`; los textos de
rivales, etapas y lecciones los escribe `herramientas/contenido_portada.dart`, y la
batalla usa el cerebro de la app pasado a JavaScript (`lib/cerebro/para_la_web.dart`).
Cuando la app esté en Google Play, basta con poner su enlace en `portada/src/enlaces.ts`.

Para verla completa: `bash herramientas/compilar_web.sh` y después
`python3 -m http.server -d build/web`. Para trabajar en ella, tras compilar una vez:
`cd portada && npm run dev` (ahí no suenan las pistas ni abre la app).

Al subir la versión de Flutter, actualiza también `VERSION` en ese archivo.

## Servidor

Lo que se comparte vive en [Supabase](https://supabase.com). `lib/servidor/servidor.dart`
abre la conexión y la cuenta; todo lo que junte a más de una persona parte de ahí. Leer no
pide cuenta. Para publicar se crea una anónima, con el nombre de MC y las normas aceptadas.

La dirección y la clave pública del proyecto están en ese archivo. Para probar contra otro:

```sh
flutter run --dart-define=SERVIDOR=https://….supabase.co --dart-define=CLAVE_PUBLICA=…
```

`supabase/migrations` crea las tablas y las reglas: qué puede hacer cada uno, qué no se
publica y cuánto por hora. En el proyecto hay que activar los ingresos anónimos
(Authentication, Sign In / Providers). `supabase/tests/probar.sh` revisa las reglas en un
Postgres local.

Moderar se hace en el panel de Supabase. Con tres reportes una rima se oculta sola.
`select * from privado.por_revisar` muestra lo reportado. Para devolver una rima, pon
`revisada` en true y `oculta` en false en `rimas`; para sacar a alguien, `suspendido` en
true en `mcs`. Las palabras que no se publican están en `privado.vetadas`.

## Cómo piensa

1. `lib/cerebro/fonetica.dart` pasa cada palabra a sonidos: separa sílabas, ubica el
   acento y calcula sus claves de rima consonante y asonante. También mide la
   métrica del verso y cuántas sílabas finales coinciden (multisilábica).
   Clasifica cada palabra en aguda, llana, esdrújula o sobresdrújula, y el bot
   contesta con la misma clase: a «rápido» le responde «acuático», que además
   repite todas las vocales (á-i-o).
   `Cierre` guarda las últimas vocales del verso (tres, o todas desde el último
   acento) y su acentuación, con diptongos, hiatos y sinalefas resueltos.
2. `lib/cerebro/cerebro.dart` lee la línea: repone tildes (por
   diccionario y por reglas de terminación) y elige la mejor propuesta. Manda respetar el `Cierre` del usuario; entre las que lo
   respetan, prefiere la rima consonante.
   `lib/cerebro/rimario.dart` busca las rimas de una letra completa, también adentro
   del verso, y decide qué se pinta; las reglas están al comienzo del archivo. El color
   marca la vocal: a verde, e turquesa, i amarillo, o rojo, u fucsia, con morado y
   naranja para los diptongos con u y con i. `lib/cerebro/pares.dart` compara solo el
   cierre de dos líneas.
   `lib/cerebro/estrofa.dart` separa en versos lo que se dicta de corrido y decide a
   qué línea le rima cada respuesta: el bot copia el esquema del usuario (AABB, ABAB).
   `lib/cerebro/compases.dart` ordena lo rapeado de corrido según los compases reales de
   la pista, con tolerancia si la voz se atrasa, y agrupa los versos en estrofas.
   `lib/cerebro/estructura.dart` revisa estrofas: esquema de rima y medida.
   `lib/cerebro/puntaje.dart` da puntos a cada verso, del usuario y del rival, y guarda
   el motivo de cada uno. Solo suma lo que se comprueba en el texto; las antítesis salen
   de la lista de `lib/cerebro/opuestos.dart`.
   `lib/cerebro/trucos.dart` reconoce los recursos que cruzan varios versos: paronomasia
   (piso, paso, peso), doble sentido, retruécano, comparación y derivación. El doble
   sentido solo sale de una lista de palabras con dos significados y las pistas que los
   delatan; para sumar otra, agrega un renglón a `_sentidos`. `Verso(marcas:)` pone un
   fondo detrás de las palabras de un recurso, y `SellosDeTrucos` muestra su nombre y lo
   explica.
3. `lib/cerebro/recursos.dart` contiene los recursos literarios. Cada uno propone
   respuestas con un puntaje. Hoy existen `Rima` y `RimaEsdrujula`; antítesis, calambur y anagrama se
   suman creando otra clase `Recurso` y agregándola a la lista `recursos`.
4. `lib/cerebro/temas.dart` trae los conceptos y objetos. Si la batalla pide uno, se suma
   `RimaConMotivo`: usa versos y palabras del tema, o una apertura que lo nombra («en
   alta mar…») con un final que rima. Respetar el `Cierre` sigue mandando. Un objeto
   nuevo necesita también su dibujo en `lib/widgets/consigna.dart`.
5. `lib/cerebro/versos.dart` es el repertorio: remates y moldes. Agregar
   una línea basta para que el bot la use.

## Voz y pistas

- `lib/voz/voz.dart` define qué hace el sonido: pista, voz de los rivales y oído.
  `voz_web.dart` usa las API del navegador; `voz_nativa.dart`, plugins para Android y
  iPhone. Los turnos los lleva `lib/pantallas/batalla.dart`.
- `lib/voz/flujo.dart` es el flow: cada verso ocupa un compás, la sílaba acentuada de
  la rima cae en el cuarto golpe y las demás se reparten hacia atrás por semicorcheas.
- `api/voz.py` dice cualquier verso con cada sílaba en su lugar. Corre como función en
  Vercel, con un modelo de voz abierto y sin servicios pagos. `lib/voz/rapeo.dart` se lo
  pide y lo ajusta al tempo de la pista. Sin conexión habla la voz del teléfono.
- `lib/voz/rivales.dart` lista a los rivales: qué voz usa cada uno y con qué tono. Su
  figura es un modelo 3D propio: `herramientas/crear_raperos.py` lo fotografía con
  Blender y `herramientas/luces_raperos.py` deja las imágenes en `assets/escena`. Las
  caras son inventadas: mezclan rasgos del modelo humano de
  [MakeHuman](http://www.makehumancommunity.org) (CC0).
- Los personajes llevan el ritmo solo con la cabeza. `lib/widgets/figura.dart` pone la
  imagen sobre una malla que se dobla en el cuello, así que no hace falta otra imagen.
- La pista no cambia de volumen en toda la batalla. En 4x4 y 8x8 el turno lo mide el
  reloj: un compás por línea. En libre lo cierra una pausa larga, y los compases dicen
  cuántos versos fueron. La cuenta suena solo al principio: «3, 2, 1» en los
  tiempos 2, 3 y 4 de un compás, para entrar en el 1 del siguiente. Después los turnos se pasan sin perder un compás, hasta completar las pasadas o hasta
  que el usuario calla o toca «Terminar».
- El rival no espera a que el usuario termine: la voz demora 1,6 s por verso. Mientras
  rapea, `partirATiempo` separa sus líneas por los compases en que llegó cada palabra, y
  `Replica` va armando los versos y pidiendo sus voces, de a una. Cada verso espera a que
  se conozca también la línea que sigue, para copiar el esquema de rimas.
- El micrófono abre antes de cada turno, porque encenderlo puede cortar el sonido un
  momento, y descarta lo que alcance a oír de la cuenta o del rival.
- Todo sigue un solo reloj, el del audio que se oye, con lo que demoran los audífonos.
  La cuenta lleva un golpe de baquetas en cada tiempo. La voz entra un poco antes de su
  golpe si la sílaba empieza con una consonante larga (`ataque` en `rapeo.dart`).
- En iPhone, Safari a veces deja de entregar lo que oye
  ([WebKit 321436](https://bugs.webkit.org/show_bug.cgi?id=321436)). Por eso hay un
  tope de espera, y el texto siempre está disponible.
- `assets/pistas` trae 27 pistas. Las 21 de `Pista.reales` son de productores que las
  publicaron con licencia CC BY: `herramientas/pistas_reales.json` dice de dónde sale cada
  una, su tempo y el segundo de su primer tiempo, y `herramientas/recortar_pistas.py` las
  corta en compases enteros desde ahí. La licencia pide nombrar al autor: está en
  `lib/pantallas/creditos.dart` y bajo el nombre de la pista. No sumes una con licencia NC
  (no comercial), ND (sin cambios) ni SA. Van en Ogg Vorbis, que un iPhone antiguo no lee;
  la que viene puesta va en FLAC, que suena en todos.
  Las seis de `Pista.nuestras` las genera `herramientas/crear_pistas.py`, sin muestras de
  terceros.
- El usuario puede traer su pista (`lib/widgets/selector_pistas.dart`). De un archivo,
  `lib/voz/tempo.dart` saca el tempo y el primer golpe del compás, siempre que el tempo
  no cambie. En `lib/pantallas/ajustar_pista.dart` se comprueba con baquetas y se corrige
  con toques. El archivo queda en el dispositivo. En los teléfonos la app no puede
  analizarlo, y el pulso se marca con toques.
- Un link de YouTube suena en su reproductor oficial (`lib/voz/youtube_web.dart`), solo en
  la web. Sus condiciones piden que el video se vea, sin nada encima, y no dejan sacar el
  audio: el pulso lo marca el usuario. La voz sigue el reloj del video. Si el video se
  corta o vuelve a empezar, el compás se pierde un momento.
  Al abrir la app un video no queda puesto: se elige de «Tus pistas guardadas».
- La pista elegida se ve en una tornamesa (`lib/widgets/tornamesa.dart`), que se hace con
  `herramientas/crear_tornamesa.py`. El vinilo de un video lleva su miniatura.
  La perilla cambia la velocidad (`Pista.velocidad`): el compás, la cuenta y la voz del
  rival la siguen. YouTube solo permite pasos de un cuarto.
- Al arrastrar el vinilo se scratchea (`web/scratch.js`, un AudioWorklet). La pista sigue
  corriendo callada, así que al soltar vuelve a tiempo. El audio de YouTube no se puede
  tocar: ahí se scratchea una voz propia. En Android lo hace `Scratch.kt`, con la misma
  cuenta (`Aguja.kt`) y la pista decodificada en memoria. En iPhone falta.
- La voz es [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M), con licencia Apache
  2.0. `herramientas/bajar_voz.sh` baja el modelo (90 MB) al desplegar.

## Datos

`assets/lexico.json` se genera con `herramientas/crear_lexico.py` y se distribuye
bajo CC BY-SA 4.0. Deriva de:

- [UD Spanish AnCora](https://github.com/UniversalDependencies/UD_Spanish-AnCora), CC BY 4.0
- `herramientas/esdrujulas.txt`, una lista propia de esdrújulas
- [FrequencyWords](https://github.com/hermitdave/FrequencyWords), CC BY-SA 4.0

Las fuentes Barlow y Barlow Condensed usan la licencia SIL Open Font License 1.1.
