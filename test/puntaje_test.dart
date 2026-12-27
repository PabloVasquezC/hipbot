import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/puntaje.dart';

void main() {
  final cerebro = Cerebro(File('assets/lexico.json').readAsStringSync());

  List<Puntaje> puntos(String lineas, [String rival = '']) => puntuar(
    lineas.split('\n'),
    rival: rival.isEmpty ? const [] : rival.split('\n'),
    tildar: cerebro.tildar,
  );
  List<int> totales(String lineas, [String rival = '']) => [
    for (final p in puntos(lineas, rival)) p.puntos,
  ];
  String motivos(String lineas, [String rival = '']) => [
    for (final p in puntos(lineas, rival))
      for (final m in p.meritos) m.motivo,
  ].join('\n');

  test('la consonante vale más que la asonante', () {
    expect(totales('soy de la calle\ntraigo un detalle'), [3, 3]);
    expect(totales('soy de la calle\nvoy con el aire'), [2, 2]);
  });

  test('un verso suelto no suma y explica por qué', () {
    expect(puntos('soy de la calle').single.nota, contains('Abre la batalla'));
    expect(
      puntos('soy del barrio\nquiero dormir').last.nota,
      contains('suelto'),
    );
  });

  test('repetir la palabra o el verso no suma', () {
    expect(totales('soy de la calle\nvivo en la calle'), [0, 0]);
    final p = puntos('voy por la calle\ncon un detalle\nvoy por la calle');
    expect(p.last.puntos, 0);
    expect(p.last.nota, contains('Repite'));
  });

  test('se puede rimar con lo que dijo el rival', () {
    expect(totales('traigo un detalle', 'soy de la calle'), [3]);
  });

  test('las sílabas de más suman, sin contar palabras repetidas', () {
    expect(motivos('mi rima mata\nla cinta plata'), contains('4 sílabas'));
    expect(
      motivos('esa bonita gata\nesa bonita rata'),
      isNot(contains('Multisilábica')),
    );
  });

  test('esdrújula con esdrújula suma aunque falte la tilde', () {
    expect(motivos('voy muy rapido\nsoy acuatico'), contains('Esdrújula con'));
    expect(
      motivos('soy de la calle\ntraigo un detalle'),
      isNot(contains('Esd')),
    );
  });

  test('las rimas de adentro suman, y las de una sola vocal no', () {
    expect(
      motivos('la letra concreta y la meta completa'),
      'Riman adentro del verso: «concreta», «meta» y «completa»',
    );
    expect(motivos('ya está acá y se va allá'), isEmpty);
  });

  test('reconoce el juego de palabras y se lo da a quien lo completa', () {
    expect(
      motivos('tu flow es consentido', 'mi verso va con sentido'),
      contains('Juego de palabras: «con sentido» y «consentido»'),
    );
    expect(motivos('mi verso va con sentido'), isEmpty);
    // El juego entre dos versos del rival no es mío.
    expect(
      motivos('hoy canto en la plaza', 'va con sentido\nes consentido'),
      isEmpty,
    );
  });

  test('reconoce anagrama, antítesis, aliteración y anáfora', () {
    expect(motivos('el amor llegó hasta roma'), contains('Anagrama: «amor» y'));
    expect(
      motivos('llegas de día con ruido\nentro de noche y te miro'),
      contains('Antítesis: «día» y «noche»'),
    );
    expect(motivos('tu tonto truco no trae talento'), contains('Aliteración'));
    expect(
      motivos('vengo del barrio\nvengo sin prisa'),
      contains('Anáfora: repite el comienzo «vengo»'),
    );
  });

  test('no inventa recursos donde no los hay', () {
    expect(motivos('camino solo por la ciudad'), isEmpty);
    expect(motivos('en la ciudad\nen la montaña'), isEmpty);
    expect(motivos('este año\neste ano'), isNot(contains('Anagrama')));
  });
}
