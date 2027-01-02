import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/acierto.dart';
import 'package:hipbot/cerebro/puntaje.dart';

void main() {
  (List<int>, String)? de(List<String> lineas) {
    final a = Acierto.de(lineas, puntuar(lineas));
    return a == null ? null : (a.lineas, a.frase);
  }

  test('celebra el recurso con las palabras del usuario', () {
    final (lineas, frase) = de([
      'hoy salí a caminar',
      'voy paso a paso por mi piso',
      'pese al peso de lo que pasa',
    ])!;
    expect(lineas, [1, 2]);
    expect(frase, startsWith('Jugaste con «paso», «piso»'));
  });

  test('una rima simple se muestra con su pareja', () {
    final (lineas, frase) = de([
      'tengo frío',
      'soy el rey de la Calle',
      'nunca olvido un detalle',
    ])!;
    expect(lineas, [1, 2]);
    expect(frase, contains(RegExp('«(calle|detalle)»')));
  });

  test('cada recurso tiene su frase, sin huecos', () {
    for (final (nombre, letra) in [
      ('chocar', ['de noche y de día camino']),
      ('mismas letras', ['por amor me fui hasta Roma']),
      ('comparación', ['corro como un rayo']),
      ('mismo sonido', ['rompo rimas raras']),
      ('adentro', ['la letra completa y concreta']),
      ('esdrújula', ['yo rimo muy rápido', 'mi flow es acuático']),
      ('Partiste', ['nunca me caigo', 'nunca te dejo']),
    ]) {
      final (_, frase) = de(letra)!;
      expect(frase, contains(nombre));
      expect(frase, isNot(contains('null')));
    }
  });

  test('sin nada comprobado no hay elogio', () {
    expect(de(['hola cómo estás', 'me gusta la música']), isNull);
    expect(de([]), isNull);
  });
}
