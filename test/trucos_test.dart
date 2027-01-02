import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/aprende/lecciones.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/puntaje.dart';
import 'package:hipbot/cerebro/trucos.dart';

void main() {
  final cerebro = Cerebro(File('assets/lexico.json').readAsStringSync());

  List<Puntaje> puntos(String letra) =>
      puntuar(letra.split('\n'), tildar: cerebro.tildar);
  String motivos(String letra) => [
    for (final p in puntos(letra))
      for (final m in p.meritos)
        if (m.donde.isNotEmpty) m.motivo,
  ].join('\n');

  /// Las palabras señaladas en cada verso.
  List<Set<String>> senaladas(String letra) {
    final ps = puntos(letra);
    return [
      for (final (i, l) in letra.split('\n').indexed)
        {for (final m in marcasDe(ps, i)) l.substring(m.inicio, m.fin)},
    ];
  }

  test('fin y principio: antítesis, doble sentido y retruécano', () {
    const letra =
        'ni siquiera un fin ni un principio\n'
        'pero yo no pierdo mis principios para llegar\n'
        'al fin así es como lo digo';
    expect(motivos(letra), contains('Antítesis: «fin» y «principio»'));
    expect(
      motivos(letra),
      contains('«principio» (comienzo) y «principios» (valores)'),
    );
    expect(motivos(letra), contains('Retruécano: «fin… principio»'));
    expect(senaladas(letra), [
      {'fin', 'principio'},
      {'principios'},
      {'fin'},
    ]);
  });

  test('piso, paso y peso: una sola paronomasia en varios versos', () {
    const letra =
        'y voy paso a paso por mi piso\n'
        'yo sé por dónde piso por donde paso\n'
        'pese al peso de lo que pasa';
    expect(
      motivos(letra),
      contains('Paronomasia: «paso», «piso», «pese», «peso» y «pasa»'),
    );
    expect('Paronomasia'.allMatches(motivos(letra)), hasLength(1));
    expect(senaladas(letra).last, {'pese', 'peso', 'pasa'});
  });

  test('se parecen sin ser la misma palabra ni una rima cualquiera', () {
    for (final (a, b) in [
      ('piso', 'paso'),
      ('hombre', 'hambre'),
      ('calor', 'color'),
      ('actitud', 'aptitud'),
      ('pausa', 'pasa'),
    ]) {
      expect(sonParecidas(a, b), isTrue, reason: '$a, $b');
    }
    for (final (a, b) in [
      ('niño', 'niña'),
      ('gato', 'pato'),
      ('canto', 'cantó'),
      ('pude', 'puede'),
      ('viene', 'vine'),
      ('hace', 'hice'),
      ('pasamos', 'pasemos'),
      ('paso', 'paso'),
    ]) {
      expect(sonParecidas(a, b), isFalse, reason: '$a, $b');
    }
    expect(motivos('me sobra talento\ny tú vas lento'), contains('«lento»'));
    expect(motivos('doy un paso\ny lo repaso'), isNot(contains('Paro')));
  });

  test('sin pistas de dos significados no hay doble sentido', () {
    expect(motivos('voy al banco\nvuelvo del banco'), isNot(contains('Doble')));
    expect(
      motivos('mis principios son firmes\nno pierdo mis principios'),
      isNot(contains('Doble')),
    );
    expect(
      motivos('saqué dinero del banco\nme quedé sentado en un banco'),
      contains('«banco» (banco de dinero) y «banco» (asiento)'),
    );
  });

  test('comparación y derivación', () {
    expect(motivos('caigo como un rayo'), contains('«como un rayo»'));
    expect(motivos('así como lo digo'), isEmpty);
    expect(motivos('yo como un pan'), isEmpty);
    expect(
      motivos('vivo de mi oficio oficialmente'),
      contains('Derivación: «oficio» y «oficialmente»'),
    );
    expect(motivos('no quiero que quieres'), isNot(contains('Derivación')));
  });

  test('un verso repetido no arma trucos', () {
    const letra = 'caigo como un rayo\ncaigo como un rayo';
    expect('Comparación'.allMatches(motivos(letra)), hasLength(1));
    expect(senaladas(letra).last, isEmpty);
  });

  test('cada recurso que se explica lleva a una lección que existe', () {
    final ids = {for (final l in lecciones) l.id};
    for (final MapEntry(:key, value: (texto: _, :leccion)) in queEs.entries) {
      if (leccion != null) expect(ids, contains(leccion), reason: key);
    }
  });
}
