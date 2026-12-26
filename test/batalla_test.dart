import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final lexico = File('assets/lexico.json').readAsStringSync();

  Future<void> abrir(WidgetTester tester) =>
      tester.pumpWidget(HipbotApp(cerebro: Cerebro(lexico, azar: Random(7))));
  Future<void> esperarRespuesta(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  }

  testWidgets('el usuario tira un verso, recibe rima y pide otra', (t) async {
    await abrir(t);
    await t.enterText(find.byType(TextField), 'traigo una canción');
    await t.tap(find.text('Rimar'));
    await t.pump();
    expect(find.text('Buscando la rima…'), findsOneWidget);
    await esperarRespuesta(t);
    expect(find.textContaining('Rima consonante'), findsOneWidget);

    await t.tap(find.text('Otra rima'));
    await esperarRespuesta(t);
    expect(find.textContaining('Rima consonante'), findsOneWidget);
  });

  testWidgets('destaca la rima aunque falte la tilde', (t) async {
    await abrir(t);
    await t.enterText(find.byType(TextField), 'traigo una cancion');
    await t.tap(find.text('Rimar'));
    await esperarRespuesta(t);
    final linea = t.widget<Text>(
      find.textContaining('traigo una cancion', findRichText: false),
    );
    final partes = (linea.textSpan! as TextSpan).children!.cast<TextSpan>();
    expect(partes[1].text, 'on');
  });

  testWidgets('una línea vacía no crea un turno', (t) async {
    await abrir(t);
    await t.tap(find.text('Rimar'));
    await t.pump();
    expect(find.text('Buscando la rima…'), findsNothing);
  });

  testWidgets('empezar de nuevo se puede deshacer', (t) async {
    await abrir(t);
    await t.tap(find.text('Soy el rey de la calle'));
    await esperarRespuesta(t);
    await t.tap(find.text('Nueva batalla'));
    await t.pumpAndSettle();
    expect(find.text('Otra rima'), findsNothing);
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(find.text('Otra rima'), findsOneWidget);
  });
}
