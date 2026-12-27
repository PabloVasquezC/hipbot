import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/perfil/perfil.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('el perfil se recupera al volver a abrir la app', () async {
    SharedPreferences.setMockInitialValues({});
    const rima = RimaGuardada('traigo el flow\ny gano', delBot: true);
    (await Perfil.abrir())
      ..nombre = '  MC Prueba '
      ..anotarVerso(primero: true, cierre: 'rápido')
      ..anotarVerso(primero: false)
      ..completarLeccion('rima')
      ..guardarRima(rima)
      ..guardarRima(rima);

    final otra = await Perfil.abrir();
    expect(otra.nombre, 'MC Prueba');
    expect((otra.batallas, otra.versos), (1, 2));
    expect(otra.acentos(Acentuacion.esdrujula), 1);
    expect(otra.aprendio('rima'), isTrue);
    expect(otra.rimas, [rima]);

    otra.borrarTodo();
    expect((await Perfil.abrir()).vacio, isTrue);
  });

  test('quitar una rima se puede deshacer en su lugar', () {
    RimaGuardada r(String t) => RimaGuardada(t, delBot: false);
    final p = Perfil()
      ..guardarRima(r('a'))
      ..guardarRima(r('b'))
      ..guardarRima(r('c'));
    p.quitarRima(r('b'))();
    expect(p.rimas, [r('c'), r('b'), r('a')]);
  });

  test('de un turno se reconoce lo guardado y se puede cambiar', () {
    RimaGuardada r(String t) => RimaGuardada(t, delBot: false);
    const turno = ['a', 'b', 'a', 'c'];
    expect(r('b\na').lugaresEn(turno), [1, 2]);
    expect(r('c\nb').lugaresEn(turno), isNull);

    final p = Perfil()
      ..guardarRima(r('b'))
      ..guardarRima(r('otra'));
    expect(p.guardadaDe(turno, delBot: true), isNull);
    expect(p.guardadaDe(turno, delBot: false), r('b'));
    p.guardarRima(r('a\nc'), enVezDe: r('b'));
    expect(p.rimas, [r('otra'), r('a\nc')]);
    // Si lo nuevo ya estaba, no queda repetido.
    p.guardarRima(r('otra'), enVezDe: r('a\nc'));
    expect(p.rimas, [r('otra')]);
  });

  test('datos dañados no impiden abrir la app', () {
    for (final d in ['no es json', '[]', '{"nombre":"x","batallas":"3"}']) {
      expect(Perfil(datos: d).vacio, isTrue, reason: d);
    }
  });
}
