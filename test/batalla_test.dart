import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/main.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final lexico = File('assets/lexico.json').readAsStringSync();

  late Perfil perfil;
  setUp(() => perfil = Perfil());

  Future<void> abrir(WidgetTester tester) => tester.pumpWidget(
    HipbotApp(
      cerebro: Cerebro(lexico, azar: Random(7)),
      perfil: perfil,
    ),
  );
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

  testWidgets('guarda en el perfil un verso mío y uno del bot', (t) async {
    await abrir(t);
    await t.tap(find.text('Soy el rey de la calle'));
    await esperarRespuesta(t);
    await t.tap(find.byTooltip('Guardar mi verso'));
    await t.tap(find.byTooltip('Guardar la rima de Hipbot'));
    await t.pumpAndSettle();
    expect(perfil.rimas.map((r) => r.delBot), [true, false]);
    expect((perfil.batallas, perfil.versos), (1, 1));

    // Pedir otra rima no suma versos.
    await t.tap(find.text('Otra rima'));
    await esperarRespuesta(t);
    expect(perfil.versos, 1);

    await t.tap(find.text('Mi perfil'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Mías (1)'));
    await t.tap(find.text('Mías (1)'));
    await t.pumpAndSettle();
    expect(find.text('Yo'), findsOneWidget);
    await t.ensureVisible(find.byTooltip('Quitar de guardadas').last);
    await t.tap(find.byTooltip('Quitar de guardadas').last);
    await t.pumpAndSettle();
    expect(perfil.rimas, hasLength(1));
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(perfil.rimas, hasLength(2));
  });

  testWidgets('una crisis no se anota ni se puede guardar', (t) async {
    await abrir(t);
    await t.enterText(find.byType(TextField), 'me quiero morir');
    await t.tap(find.text('Rimar'));
    await esperarRespuesta(t);
    expect(perfil.vacio, isTrue);
    expect(find.byTooltip('Guardar mi verso'), findsNothing);
  });

  testWidgets('el nombre de MC se elige y saluda en la batalla', (t) async {
    await abrir(t);
    await t.tap(find.text('Mi perfil'));
    await t.pumpAndSettle();
    await t.tap(find.text('Elegir nombre'));
    await t.pumpAndSettle();
    await t.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      ' MC Prueba ',
    );
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(perfil.nombre, 'MC Prueba');
    await t.tap(find.text('Batalla'));
    await t.pumpAndSettle();
    expect(find.textContaining('MC Prueba, escribe'), findsOneWidget);
  });

  testWidgets('aprobar una lección la marca en el perfil', (t) async {
    await abrir(t);
    await t.tap(find.text('Aprende'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Calambur'));
    await t.tap(find.text('Calambur'));
    await t.pumpAndSettle();

    final campos = find.byType(TextField);
    await t.ensureVisible(campos.first);
    await t.enterText(campos.at(0), 'plátano es');
    await t.enterText(campos.at(1), 'plata no es');
    await t.ensureVisible(find.text('Revisar'));
    await t.tap(find.text('Revisar'));
    await t.pumpAndSettle();
    expect(find.textContaining('Es un calambur'), findsOneWidget);

    Future<void> responder(String opcion) async {
      await t.ensureVisible(find.text(opcion));
      await t.tap(find.text(opcion));
      await t.pumpAndSettle();
    }

    await responder('Amor / Roma');
    expect(find.textContaining('Esa no es'), findsOneWidget);
    await responder('Condados / con dados');
    expect(perfil.aprendio('calambur'), isFalse);
    await responder('El reino muere');
    expect(perfil.aprendio('calambur'), isTrue);

    await responder('Volver a las lecciones');
    expect(find.text('1 de 13 lecciones aprobadas'), findsOneWidget);
  });
}
