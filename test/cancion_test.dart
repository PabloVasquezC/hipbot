import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cancion/letra.dart';
import 'package:hipbot/cancion/transcriptor.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/pantalla_encendida/pantalla_encendida.dart';
import 'package:hipbot/pantallas/cancion.dart';
import 'package:hipbot/tema.dart';
import 'package:hipbot/widgets/verso.dart';
import 'package:material_ui/material_ui.dart';

/// [texto] dicho parejo desde el segundo [desde], a [paso] por palabra.
List<Dicha> decir(String texto, {double desde = 0, double paso = 0.3}) => [
  for (final (i, p) in texto.split(' ').indexed)
    Dicha(p, desde + i * paso, desde + (i + 1) * paso),
];

const versos = [
  'Traigo la calle metida en la mente',
  'camino despacio y saludo a mi gente',
  'la noche se apaga y enciendo el motor',
  'escribo mis penas y canto mejor',
];

class TranscriptorFalso implements Transcriptor {
  final avisos = StreamController<Aviso>();
  double? dura = 20;
  var suena = false, suelto = false;

  @override
  double segundo = 0;
  @override
  bool termino = false;
  @override
  Future<double?> abrir(Uint8List bytes) async => dura;
  @override
  Stream<Aviso> transcribir() => avisos.stream;
  @override
  Future<bool> sonar() async => suena = true;
  @override
  void pausar() => suena = false;
  @override
  void volverAlInicio() => segundo = 0;
  @override
  void soltar() => suelto = true;
}

void main() {
  final cerebro = Cerebro(File('assets/lexico.json').readAsStringSync());
  List<String> textos(List<Linea> ls) => [for (final l in ls) l.texto];

  group('la letra', () {
    test('se corta en las rimas aunque venga de corrido', () {
      expect(textos(partirCancion(decir(versos.join(' ')))), versos);
    });

    test('un silencio largo siempre cierra el verso', () {
      final dichas = [
        ...decir('yo sigo aquí'),
        ...decir('parado en la esquina', desde: 5),
      ];
      expect(textos(partirCancion(dichas)), [
        'yo sigo aquí',
        'parado en la esquina',
      ]);
      expect(partirCancion(const []), isEmpty);
    });

    test('lo que ya se vio no se vuelve a cortar', () {
      final letra = Letra()..sumar(decir('${versos[0]} camino despacio'));
      final antes = textos(letra.lineas);
      letra.sumar(decir('y saludo a mi gente', desde: 2.7), visto: 60);
      expect(textos(letra.lineas).take(antes.length), antes);
      final otra = Letra()
        ..sumar(decir('${versos[0]} camino despacio'))
        ..sumar(decir('y saludo a mi gente', desde: 2.7), visto: 0.5);
      expect(textos(otra.lineas), versos.take(2));
    });

    test('saca lo que el modelo inventa', () {
      String limpio(String s) =>
          [for (final d in sinInventos(decir(s))) d.texto].join(' ');
      expect(limpio('¡Suscríbete! Vengo de abajo'), 'Vengo de abajo');
      expect(
        limpio('Subtítulos realizados por la comunidad de Amara.org'),
        isEmpty,
      );
      expect(limpio('♪ Vengo ♪'), 'Vengo');
      expect(limpio(List.filled(40, 'no').join(' ')).split(' '), hasLength(6));
      expect(limpio('gracias por venir'), 'gracias por venir');
    });
  });

  group('la pantalla', () {
    late TranscriptorFalso t;
    Future<void> abrir(WidgetTester tester) async {
      t = TranscriptorFalso();
      await tester.pumpWidget(
        MaterialApp(
          theme: crearTema(Colores.aprende),
          home: Cancion(
            tildar: cerebro.tildar,
            crear: () => t,
            elegirArchivo: () async => ('Mi tema.mp3', Uint8List(4)),
          ),
        ),
      );
    }

    Future<void> elegir(WidgetTester tester) async {
      await tester.tap(find.text('Elegir una canción'));
      await tester.pump();
      await tester.pump();
    }

    String visible(WidgetTester tester) =>
        [for (final v in tester.widgetList<Verso>(find.byType(Verso))) v.texto]
            .join(' ');

    testWidgets('la letra aparece al sonar, espera si falta y da puntaje', (
      tester,
    ) async {
      final pantalla = <bool>[];
      final original = PantallaEncendida.encender;
      PantallaEncendida.encender = (si) async => pantalla.add(si);
      addTearDown(() => PantallaEncendida.encender = original);
      await abrir(tester);
      expect(pantalla, isEmpty);
      await elegir(tester);
      expect(find.text('Mi tema'), findsOneWidget);
      expect(pantalla, [true]);
      t.avisos.add(const Bajando(0.5));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('50 %'), findsOneWidget);
      t.avisos
        ..add(const Oyendo())
        ..add(MasLetra(decir('${versos[0]} ${versos[1]}'), 5));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text('Escuchar'));
      t.segundo = 0.7;
      await tester.pump(const Duration(milliseconds: 100));
      expect(visible(tester), 'Traigo la calle');
      expect(find.text('0 puntos'), findsOneWidget);

      // Alcanza a la letra y se detiene sola.
      t.segundo = 4.9;
      await tester.pump(const Duration(milliseconds: 100));
      expect(t.suena, isFalse);
      expect(visible(tester), '${versos[0]} ${versos[1]}');
      expect(find.text('0 puntos'), findsNothing);
      t.avisos.add(MasLetra(decir('${versos[2]} ${versos[3]}', desde: 5), 20));
      unawaited(t.avisos.close());
      await tester.pump();
      await tester.pump();
      expect(t.suena, isTrue);

      t.termino = true;
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.text('4 de 4'), findsOneWidget);
      expect(pantalla, [true, false]);
      expect(visible(tester), versos.join(' '));

      await tester.ensureVisible(find.text('Corregir la letra'));
      await tester.tap(find.text('Corregir la letra'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), versos.take(2).join('\n'));
      await tester.ensureVisible(find.text('Volver a contar'));
      await tester.tap(find.text('Volver a contar'));
      await tester.pump();
      expect(find.text('2 de 2'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      expect(t.suelto, isTrue);
    });

    testWidgets('avisa si no puede leerla o no oye letra', (tester) async {
      await abrir(tester);
      t.dura = null;
      await elegir(tester);
      expect(find.textContaining('No pude leer'), findsOneWidget);
      t.dura = 20;
      await elegir(tester);
      unawaited(t.avisos.close());
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('No oí ninguna letra'), findsOneWidget);
    });

    testWidgets('avisa si se cae la transcripción', (tester) async {
      await abrir(tester);
      await elegir(tester);
      t.avisos.addError(StateError('sin memoria'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('No pude sacar la letra'), findsOneWidget);
    });
  });
}
