import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/aprende/lecciones.dart';
import 'package:hipbot/cerebro/fonetica.dart';
import 'package:hipbot/cerebro/pares.dart';

void main() {
  /// Las parejas desde el final: «ca/da bi/pi lá/rá».
  String pares(String a, String b) {
    final (x, y) = parear(a, b);
    return [
      for (final (i, t) in x.indexed.toList().reversed)
        '${a.substring(t.inicio, t.fin)}/${b.substring(y[i].inicio, y[i].fin)}',
    ].join(' ');
  }

  test('separa las sílabas como se escriben', () {
    String silabas(String p) {
      final c = [...cortesDeSilaba(p)!, p.length];
      return [
        for (var i = 0; i + 1 < c.length; i++) p.substring(c[i], c[i + 1]),
      ].join('-');
    }

    for (final s in [
      'mul-ti-si-lá-bi-ca', 'ca-lle', 'a-ho-ra', 'pe-rro', 'gui-ta-rra',
      'ta-xi', 'de-rre-tir', 'al-ha-ja', 'mu-cha-cho', 'que-so', 'po-e-ta',
      'ciu-dad', 'pin-güi-no', 'o-tro', //
    ]) {
      expect(silabas(s.replaceAll('-', '')), s);
    }
  });

  test('empareja cada sílaba con la suya', () {
    expect(pares('multisilábica', 'rápida'), 'ca/da bi/pi lá/rá');
    expect(
      pares('la calle mojada', 'esta base cortada'),
      'da/da ja/ta mo/cor lle/se ca/ba la/ta',
    );
    expect(pares('soy de la calle', 'cuido el detalle'), 'lle/lle ca/ta');
  });

  test('en la asonante solo pinta lo que calza', () {
    // Lo del medio de una esdrújula puede cambiar o faltar.
    expect(pares('rápido', 'árbol'), 'do/bol rá/ár');
    expect(pares('cántaro', 'rápido'), 'ro/do cán/rá');
    expect(pares('casa', 'perro'), '');
    expect(pares('canto', 'cantó'), '');
  });

  test('aguanta números, préstamos, mayúsculas y signos', () {
    expect(pares('MI RIMA!', 'tu lima...'), 'MA/ma RI/li');
    expect(pares('tengo flow', 'es un show'), 'flow/show');
    expect(pares('tengo 20', 'mucha gente'), '20/te 20/gen');
    expect(pares('', 'nada'), '');
    expect(pares('xd', 'nada'), '');
  });

  test('los ejemplos pareados de las lecciones calzan', () {
    var revisados = 0;
    for (final l in lecciones) {
      for (final e in l.ejemplos.where((e) => e.pareado)) {
        final trozos = e.texto.split('*');
        final claves = {
          for (var i = 1; i < trozos.length; i += 2)
            palabras(trozos[i]).expand((p) => analizar(p).vocales).join('-'),
        };
        expect(claves, hasLength(1), reason: e.texto);
        revisados++;
      }
    }
    expect(revisados, 7);
  });
}
