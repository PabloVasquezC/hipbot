import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/comunidad/comunidad.dart';
import 'package:hipbot/main.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:material_ui/material_ui.dart';

import 'apoyo/comunidad_falsa.dart';
import 'apoyo/voz_falsa.dart';

void main() {
  final cerebro = Cerebro(File('assets/lexico.json').readAsStringSync());

  Future<void> abrir(WidgetTester t, Perfil perfil, Comunidad? comunidad) {
    t.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    return t.pumpWidget(
      HipbotApp(
        cerebro: cerebro,
        perfil: perfil,
        voz: VozFalsa(),
        comunidad: comunidad,
      ),
    );
  }

  Future<void> tocar(WidgetTester t, Finder donde) async {
    await t.ensureVisible(donde);
    await t.pumpAndSettle();
    await t.tap(donde);
    await t.pumpAndSettle();
  }

  Future<void> irAComunidad(WidgetTester t) async {
    await tocar(t, find.text('Mi perfil').last);
    await tocar(t, find.text('Entrar a la comunidad'));
  }

  RimaPublicada ajena(int id, String texto, {String mc = 'Zeta'}) =>
      RimaPublicada(
        id: id,
        autor: (id: mc, nombre: mc),
        texto: texto,
        delBot: false,
      );

  final opciones = find.byType(PopupMenuButton<VoidCallback>);

  testWidgets('sin servidor no se ofrece la comunidad', (t) async {
    final perfil = Perfil()
      ..guardarRima(const RimaGuardada('mi verso', delBot: false));
    await abrir(t, perfil, null);
    await tocar(t, find.text('Mi perfil').last);
    expect(find.text('Comunidad'), findsNothing);
    expect(find.byTooltip('Publicar en la comunidad'), findsNothing);
  });

  testWidgets('publicar una guardada pide aceptar las normas una vez', (
    t,
  ) async {
    final comunidad = ComunidadFalsa();
    final perfil = Perfil()
      ..guardarRima(const RimaGuardada('traigo el flow', delBot: true));
    await abrir(t, perfil, comunidad);
    await tocar(t, find.text('Mi perfil').last);
    await tocar(t, find.byTooltip('Publicar en la comunidad'));

    // Sin nombre no se sigue.
    await tocar(t, find.text('Aceptar las normas y seguir'));
    expect(comunidad.tieneCuenta, isFalse);
    await t.enterText(find.byType(TextField).last, 'MC Prueba');
    await t.pump();
    await tocar(t, find.text('Aceptar las normas y seguir'));
    expect(perfil.nombre, 'MC Prueba');

    // Si el servidor la rechaza, se dice por qué y se puede insistir.
    comunidad.rechazo = 'Ya publicaste esta rima.';
    await tocar(t, find.text('Publicar'));
    expect(find.text('Ya publicaste esta rima.'), findsOneWidget);
    await tocar(t, find.text('Publicar'));
    expect(comunidad.rimas.single.delBot, isTrue);

    await tocar(t, find.byTooltip('Publicar en la comunidad'));
    expect(find.text('¿Publicar esta rima?'), findsOneWidget);
  });

  testWidgets('se escribe una rima, se ve en la lista y se borra', (t) async {
    final comunidad = ComunidadFalsa([ajena(1, 'rima ajena')]);
    await comunidad.entrar('MC Prueba');
    await abrir(t, Perfil()..nombre = 'MC Prueba', comunidad);
    await irAComunidad(t);
    await tocar(t, find.text('Publicar una rima'));
    await t.enterText(find.byType(TextField), '\nuno\n\n  dos ');
    await t.pump();
    await tocar(t, find.text('Publicar'));
    expect(comunidad.rimas.first.texto, 'uno\ndos');
    expect(find.text('MC Prueba'), findsOneWidget);

    await tocar(t, find.text('Mías'));
    expect(find.text('rima ajena'), findsNothing);
    await tocar(t, opciones);
    expect(find.text('Reportar'), findsNothing);
    await tocar(t, find.text('Borrar'));
    await tocar(t, find.text('Borrar'));
    expect(find.text('Todavía no publicas nada.'), findsOneWidget);
    expect(comunidad.rimas.single.id, 1);
  });

  testWidgets('se puede reportar, bloquear y desbloquear', (t) async {
    final comunidad = ComunidadFalsa([
      ajena(3, 'tres'),
      ajena(2, 'dos', mc: 'Equis'),
      ajena(1, 'uno'),
    ]);
    await comunidad.entrar('MC Prueba');
    await abrir(t, Perfil(), comunidad);
    await irAComunidad(t);

    await tocar(t, opciones.at(1));
    await tocar(t, find.text('Reportar'));
    await tocar(t, find.text(Motivo.spam.texto));
    expect(comunidad.reportes, {2: Motivo.spam});
    expect(find.text('dos'), findsNothing);

    await tocar(t, opciones.first);
    await tocar(t, find.text('Bloquear a Zeta'));
    expect(opciones, findsNothing);
    await tocar(t, find.text('Desbloquear'));
    expect(find.text('uno'), findsOneWidget);
  });

  testWidgets('la lista sigue por páginas y se recupera de un error', (
    t,
  ) async {
    final comunidad = ComunidadFalsa([
      for (var i = 25; i > 0; i--) ajena(i, 'verso $i'),
    ])..rechazo = 'x';
    await abrir(t, Perfil(), comunidad);
    await irAComunidad(t);
    expect(opciones, findsNothing);
    await tocar(t, find.text('Probar otra vez'));
    expect(opciones, findsNWidgets(20));
    await tocar(t, find.text('Ver más'));
    expect(opciones, findsNWidgets(25));
    expect(find.text('Ver más'), findsNothing);
  });

  testWidgets('borrar la cuenta se lleva lo publicado', (t) async {
    final comunidad = ComunidadFalsa([ajena(1, 'uno')]);
    await comunidad.entrar('MC Prueba');
    await comunidad.publicar('mía', delBot: false);
    await abrir(t, Perfil(), comunidad);
    await irAComunidad(t);
    await tocar(t, find.text('Borrar mi cuenta'));
    await tocar(t, find.text('Borrar cuenta'));
    expect(find.text('mía'), findsNothing);
    expect(find.text('uno'), findsOneWidget);
    expect(find.text('Borrar mi cuenta'), findsNothing);
  });
}
