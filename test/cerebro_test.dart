import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hipbot/cerebro/cerebro.dart';
import 'package:hipbot/cerebro/fonetica.dart';

final lexico = File('assets/lexico.json').readAsStringSync();
Cerebro cerebro() => Cerebro(lexico, azar: Random(7));

void main() {
  test('responde con una rima real y con otra palabra', () {
    final c = cerebro();
    const lineas = [
      'soy el rey de la calle', 'me levanto temprano', 'tengo 20 años',
      'vengo de Valparaíso', 'mi perro come pan', 'hoy hace mucho calor',
      'no me gusta el reloj', 'vamos a jugar', 'tengo hambre y frio',
      'me gusta el rap', 'traigo buen flow', 'estoy en el bus', //
    ];
    for (final linea in lineas) {
      final r = c.responder(linea)!;
      expect(r.rima, isNotNull, reason: linea);
      expect(tipoDeRima(r.palabraFinal!, r.palabraUsuario!), r.rima);
      expect(r.palabraFinal, isNot(r.palabraUsuario));
      expect(r.texto, endsWith(r.palabraFinal!));
    }
  });

  test('las palabras comunes riman siempre y casi siempre en consonante', () {
    final c = cerebro();
    final clases = (jsonDecode(lexico) as Map)['clases'] as Map;
    final comunes = [
      for (final k in ['nm', 'nf', 'inf', 'am', 'nmp'])
        ...(clases[k] as String).split(' ').take(60),
    ];
    final rimas = [for (final p in comunes) c.responder(p)!.rima];
    expect(rimas, isNot(contains(null)));
    // Palabras como «tiempo» o «jefe» casi no tienen rima consonante.
    expect(
      rimas.where((r) => r == TipoRima.consonante).length / comunes.length,
      greaterThan(0.85),
    );
  });

  test('a una esdrújula le contesta con otra esdrújula', () {
    final c = cerebro();
    const lineas = [
      'mi flow es muy rápido', 'nado en lo acuatico', 'esto lleva cúrcuma',
      'me visto de púrpura', 'quiero un helado de lúcuma', 'escuchame',
      'apaga el teléfono', 'vengo de otro océano', 'nosotros ganabamos',
      'me gustan los plátanos', 'tu verso es ridículo', //
    ];
    for (final linea in lineas) {
      final r = c.responder(linea)!;
      expect(r.acentuacion, Acentuacion.esdrujula, reason: linea);
      expect(
        analizar(r.palabraFinal!).vocalesFinales,
        analizar(r.palabraUsuario!).vocalesFinales,
        reason: '$linea: ${r.texto}',
      );
    }
  });

  test('una batalla larga en esdrújulas no se queda sin rimas', () {
    final c = cerebro(), historial = <Respuesta>[];
    for (var i = 0; i < 10; i++) {
      historial.add(c.responder('rimo muy rápido', historial)!);
    }
    expect({for (final r in historial) r.palabraFinal}, hasLength(10));
    expect(
      historial.map((r) => r.acentuacion),
      everyElement(Acentuacion.esdrujula),
    );
  });

  test('una llana o una aguda no recibe esdrújulas', () {
    final c = cerebro();
    for (final l in ['quiero una pizza', 'dame un respiro', 'tomo un café']) {
      expect(c.responder(l)!.acentuacion, isNotNull, reason: l);
    }
  });

  test('repone tildes que el usuario no escribe', () {
    expect(cerebro().leer('esta es mi cancion')!.palabraFinal, 'canción');
  });

  test('ignora al final lo que no se pronuncia', () {
    expect(cerebro().leer('traigo una rima xd')!.palabraFinal, 'rima');
  });

  test('no repite respuestas en una batalla', () {
    final c = cerebro(), historial = <Respuesta>[];
    for (var i = 0; i < 12; i++) {
      historial.add(c.responder('te canto una canción', historial)!);
    }
    expect({for (final h in historial) h.texto}, hasLength(12));
  });

  test('sin palabras no responde, y en una crisis no se burla', () {
    final c = cerebro();
    expect(c.responder('  !!! 🎤 '), isNull);
    expect(c.responder('a veces me quiero morir')!.crisis, isTrue);
    expect(c.responder('me quiero morir de la risa')!.crisis, isFalse);
  });

  test('respeta las últimas vocales y el acento de cada línea', () {
    final c = cerebro();
    const cierres = {
      'yo aprendi': 'a-e-i (aguda)',
      'no hay nadie como tú': 'o-o-u (aguda)',
      'soy el rey de la calle': 'a-a-e (llana)',
      'mi vida es un poema': 'o-e-a (llana)',
      'me siento vacio': 'a-i-o (llana)',
      'la noche está fría': 'a-i-a (llana)',
      'rimo muy rapido': 'a-i-o (esdrújula)',
      'esto lleva cúrcuma': 'u-u-a (esdrújula)',
      'apaga el teléfono': 'e-o-o (esdrújula)',
      'cuéntamelo': 'e-a-e-o (sobresdrújula)',
      'repítemelo': 'i-e-e-o (sobresdrújula)',
      'traigo buen flow': 'o-e-o (aguda)',
      'tengo 20 años': 'e-a-o (llana)', //
    };
    cierres.forEach((linea, cierre) {
      final suyo = Cierre.de(linea, tildar: c.tildar);
      expect('$suyo', cierre, reason: linea);
      final texto = c.responder(linea)!.texto;
      expect(suyo.respetadoPor(Cierre.de(texto)), isTrue, reason: texto);
    });
  });

  test('en 4x4 y 8x8 cada verso respeta el cierre de una línea', () {
    final c = cerebro(), historial = <Respuesta>[];
    const lineas = [
      'yo vengo de abajo', 'me mato en el trabajo', //
      'no le temo a nadie', 'soy dueño de la calle',
      'me levanto temprano', 'con el micro en la mano',
      'tú no tienes flow', 'yo soy el dueño del show',
    ];
    for (final turno in [lineas.sublist(0, 4), lineas.sublist(4), lineas]) {
      final r = c.contestar(turno, historial, turno.length);
      expect(r.versos, hasLength(turno.length));
      for (final v in r.versos) {
        expect(
          turno.any((l) => Cierre.de(l).respetadoPor(Cierre.de(v.texto))),
          isTrue,
          reason: v.texto,
        );
      }
      historial.addAll(r.versos);
    }
  });
}
