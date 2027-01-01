import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/rimario.dart';
import 'package:hipbot/imagen/lamina.dart';
import 'package:hipbot/pantallas/colorear.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:hipbot/tema.dart';
import 'package:hipbot/widgets/verso.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final tildar = Cerebro(File('assets/lexico.json').readAsStringSync()).tildar;

  Lamina lamina(List<String> lineas) =>
      Lamina([Estrofa(lineas, buscarRimas(lineas, tildar: tildar).tramos)]);

  Future<void> abrir(WidgetTester tester, Widget pantalla) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: crearTema(Colores.aprende), home: pantalla),
    );
  }

  setUpAll(() async {
    for (final (familia, archivo) in [
      ('Barlow Condensed', 'BarlowCondensed-SemiBold'),
      ('Barlow', 'Barlow-Regular'),
    ]) {
      final letra = File('assets/fuentes/$archivo.ttf').readAsBytesSync();
      await (FontLoader(
        familia,
      )..addFont(Future.value(ByteData.sublistView(letra)))).load();
    }
  });

  testWidgets('la lámina crece solo cuando la letra es larga', (tester) async {
    Future<double> alto(List<String> lineas) async {
      await abrir(
        tester,
        SingleChildScrollView(child: FittedBox(child: lamina(lineas))),
      );
      expect(tester.takeException(), isNull);
      return tester.getSize(find.byType(Lamina)).height;
    }

    final ejemplo = letraDeEjemplo.split('\n');
    expect(await alto(['yo']), Lamina.alto);
    expect(await alto(ejemplo), Lamina.alto);
    expect(
      await alto([for (var i = 0; i < 6; i++) ...ejemplo]),
      inInclusiveRange(Lamina.alto + 1, Lamina.altoMaximo),
    );
    // Lo más largo que se puede pegar en Colorea tus rimas.
    expect(
      await alto(
        List.filled(60, 'traigo la letra concreta y la meta completa'),
      ),
      lessThanOrEqualTo(Lamina.altoMaximo),
    );
  });

  testWidgets('descarga la letra pintada como PNG', (tester) async {
    Uint8List? png;
    final canal = const MethodChannel('gal');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (
      llamada,
    ) async {
      if (llamada.method == 'putImageBytes') {
        png = (llamada.arguments as Map)['bytes'] as Uint8List;
        return null;
      }
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        canal,
        null,
      ),
    );

    final perfil = Perfil()..nombre = 'MC Prueba';
    await abrir(tester, Colorear(tildar: tildar, perfil: perfil));
    Future<void> tocar(String texto) async {
      await Scrollable.ensureVisible(
        tester.element(find.text(texto)),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(texto));
      await tester.pumpAndSettle();
    }

    await tocar('Ver un ejemplo');
    await tocar('Compartir imagen');
    Finder enLamina(Finder que) =>
        find.descendant(of: find.byType(Lamina), matching: que);
    expect(enLamina(find.text('MC Prueba')), findsOneWidget);
    expect(
      tester
          .widgetList<Verso>(enLamina(find.byType(Verso)))
          .every((v) => v.tramos.isNotEmpty),
      isTrue,
    );
    expect(enLamina(find.byType(ButtonStyleButton)), findsNothing);

    await tester.runAsync(() async {
      await tester.tap(find.text('Descargar'));
      for (var i = 0; i < 50 && png == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('Quedó en tu galería.'), findsOneWidget);
    // El ancho y el alto van en la cabecera del PNG.
    final cabecera = ByteData.sublistView(png!);
    expect(
      (cabecera.getUint32(16), cabecera.getUint32(20)),
      (Lamina.ancho, Lamina.alto),
    );
  });
}
