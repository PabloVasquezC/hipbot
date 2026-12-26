# Hipbot

App móvil de freestyle en español para Android y iPhone: escribes una línea y el
bot te responde rimando. Funciona sin internet y no usa servicios externos.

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
2. `lib/cerebro/cerebro.dart` lee la línea: repone tildes, detecta la intención
   (saludo, pregunta, ataque, ego, cariño) y el tema, y elige la mejor propuesta.
3. `lib/cerebro/recursos.dart` contiene los recursos literarios. Cada uno propone
   respuestas con un puntaje. Hoy existe `Rima`; antítesis, calambur y anagrama se
   suman creando otra clase `Recurso` y agregándola a la lista `recursos`.
4. `lib/cerebro/versos.dart` es el repertorio: remates, moldes y entradas. Agregar
   una línea basta para que el bot la use.

## Datos

`assets/lexico.json` se genera con `herramientas/crear_lexico.py` y se distribuye
bajo CC BY-SA 4.0. Deriva de:

- [UD Spanish AnCora](https://github.com/UniversalDependencies/UD_Spanish-AnCora), CC BY 4.0
- [FrequencyWords](https://github.com/hermitdave/FrequencyWords), CC BY-SA 4.0

Las fuentes Bowlby One y Rubik usan la licencia SIL Open Font License 1.1.
