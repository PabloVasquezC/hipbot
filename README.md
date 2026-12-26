# Hipbot

App móvil de freestyle en español para Android y iPhone: rapeas o escribes una
línea y el bot te responde rimando, sobre una base. La respuesta la escribe un modelo
de lenguaje y la revisan las reglas del dispositivo; sin internet o sin modelo,
contestan las reglas solas. Tus versos se envían a ese modelo. Pasar la voz a texto lo hace el navegador o el
teléfono, que puede enviar el audio a su propio servicio (Google o Apple) y necesitar
internet.

## Módulos

- **Batalla** (`lib/pantallas/batalla.dart`): el duelo de rimas. El marcador junto a
  cada verso lo guarda en el perfil.
  Con el micrófono la batalla es hablada: ver «Voz y base».
  El bot contesta con las mismas líneas que tira el usuario. En los formatos 4x4 y 8x8
  son 4 u 8 por turno, y la batalla termina al completar las pasadas elegidas.
- **Etapas** (`lib/etapas/etapas.dart`): diez etapas que se abren en orden. Hipbot
  tira una línea y hay que responderla cumpliendo la regla de la etapa, con vidas y,
  en algunas, reloj. Cada reto trae un ejemplo que las pruebas revisan.
- **Aprende** (`lib/aprende/`): lecciones de recursos literarios y estructuras
  poéticas (décima, copla, soneto…) con
  ejemplos, preguntas y, en algunas, un taller que revisa lo que escribes
  (`lib/cerebro/taller.dart`). Para sumar una lección, agrégala a la lista `lecciones`.
- **Mi perfil** (`lib/perfil/perfil.dart`): nombre de MC, progreso, estrellas y rimas guardadas.
  Todo queda en el dispositivo, con `shared_preferences`.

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

## Versión web para probar

Vercel compila `main` con `herramientas/compilar_web.sh` cada vez que hay un cambio.
Al subir la versión de Flutter, actualiza también `VERSION` en ese archivo.

## Cómo piensa

1. `lib/cerebro/fonetica.dart` pasa cada palabra a sonidos: separa sílabas, ubica el
   acento y calcula sus claves de rima consonante y asonante. También mide la
   métrica del verso y cuántas sílabas finales coinciden (multisilábica).
   Clasifica cada palabra en aguda, llana, esdrújula o sobresdrújula, y el bot
   contesta con la misma clase: a «rápido» le responde «acuático», que además
   repite todas las vocales (á-i-o).
2. `lib/cerebro/cerebro.dart` lee la línea: repone tildes (por
   diccionario y por reglas de terminación) y elige la mejor propuesta.
   `lib/cerebro/pares.dart` empareja las sílabas que riman entre dos líneas para
   pintarlas del mismo color.
   `lib/cerebro/estrofa.dart` separa en versos lo que se dicta de corrido y decide a
   qué línea le rima cada respuesta: el bot copia el esquema del usuario (AABB, ABAB).
   `lib/cerebro/estructura.dart` revisa estrofas: esquema de rima y medida.
3. `lib/cerebro/recursos.dart` contiene los recursos literarios. Cada uno propone
   respuestas con un puntaje. Hoy existen `Rima` y `RimaEsdrujula`; antítesis, calambur y anagrama se
   suman creando otra clase `Recurso` y agregándola a la lista `recursos`.
4. `lib/cerebro/versos.dart` es el repertorio: remates y moldes. Agregar
   una línea basta para que el bot la use.

## El modelo de lenguaje

- `api/versos.js` es el servicio en Vercel que le pide los versos al modelo, y
  `servidor/instrucciones.js`, lo que el modelo sabe: cómo contestar, rimar y jugar.
- `lib/cerebro/mente.dart` lo consulta. `Cerebro.revisar` comprueba rima, acento, largo
  y repeticiones; si algo falla se le pide una corrección, y lo que siga mal lo
  reemplaza un verso de las reglas.
- Se enciende en Vercel con la variable `HIPBOT_MODELO` (por ejemplo
  `anthropic/claude-opus-5.6`). `HIPBOT_ESFUERZO` cambia cuánto piensa (`low` si
  falta). Sin `HIPBOT_MODELO` está apagado y no gasta nada.
- Se paga con el crédito de Vercel AI Gateway. No hay claves en la app ni en el repo.
- Las pruebas del servicio se corren con `npm ci && npm test`.

## Voz y base

- `lib/voz/voz.dart` define qué hace el sonido: base, voz del bot y oído.
  `voz_web.dart` usa las API del navegador; `voz_nativa.dart`, plugins para Android y
  iPhone. Los turnos los lleva `lib/pantallas/batalla.dart`.
- El bot entra en el golpe fuerte de la base, que baja de volumen mientras alguien
  habla. Una pausa corta separa versos y una larga cierra el turno; si al formato le
  faltan líneas, se espera más. La batalla sigue sola hasta que el usuario calla o toca «Terminar».
- En iPhone, Safari a veces deja de entregar lo que oye
  ([WebKit 321436](https://bugs.webkit.org/show_bug.cgi?id=321436)). Por eso hay un
  tope de espera, y el texto siempre está disponible.
- `assets/sonido/base.wav` se genera con `herramientas/crear_base.py`, sin muestras
  de terceros. Si cambias el tempo, cambia también `_medioCompas` en `voz.dart`.

## Datos

`assets/lexico.json` se genera con `herramientas/crear_lexico.py` y se distribuye
bajo CC BY-SA 4.0. Deriva de:

- [UD Spanish AnCora](https://github.com/UniversalDependencies/UD_Spanish-AnCora), CC BY 4.0
- `herramientas/esdrujulas.txt`, una lista propia de esdrújulas
- [FrequencyWords](https://github.com/hermitdave/FrequencyWords), CC BY-SA 4.0

Las fuentes Bowlby One y Rubik usan la licencia SIL Open Font License 1.1.
