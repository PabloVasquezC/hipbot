/// El flow: en qué semicorchea del compás cae cada sílaba de un verso.
///
/// Cada verso ocupa un compás de 4/4, que son 16 semicorcheas. Como en el
/// freestyle, la sílaba acentuada de la rima cae siempre en el cuarto golpe, y
/// las demás se reparten hacia atrás buscando los tiempos fuertes.
library;

import '../cerebro/fonetica.dart';

/// Una sílaba tal como se canta: puede unir vocales de dos palabras.
class SilabaCantada {
  SilabaCantada(this.sonidos, {required this.palabra, this.acento = false});

  final List<Fonema> sonidos;

  /// A qué palabra del verso pertenece su comienzo.
  final int palabra;

  /// Lleva el golpe de voz de una palabra con peso.
  bool acento;
}

/// Palabras que se dicen sin golpe de voz, pegadas a la siguiente.
const atonas = {
  'a', 'al', 'ante', 'aunque', 'como', 'con', 'cuando', 'de', 'del', 'desde',
  'donde',
  'e',
  'el',
  'en',
  'es',
  'la',
  'las',
  'le',
  'les',
  'lo',
  'los',
  'me',
  'mi',
  'mis', 'ni', 'nos', 'o', 'para', 'pero', 'por', 'porque', 'que', 'se', 'si',
  'sin', 'su', 'sus', 'te', 'tu', 'tus', 'un', 'una', 'y', //
};

/// Las sílabas de [ps] como se cantan. Une las vocales vecinas de dos palabras
/// («que un»), salvo al entrar a la última, que lleva la rima.
List<SilabaCantada> cantar(List<String> ps) {
  final salida = <SilabaCantada>[];
  for (final (i, p) in ps.indexed) {
    final sonido = analizar(p);
    final conGolpe = !atonas.contains(p) || i == ps.length - 1;
    for (final (j, silaba) in sonido.silabas.indexed) {
      final acento = conGolpe && j == sonido.tonica;
      final previa = salida.isEmpty ? null : salida.last;
      if (j == 0 &&
          previa != null &&
          i < ps.length - 1 &&
          previa.palabra == i - 1 &&
          previa.sonidos.last.vocal &&
          silaba.first.vocal &&
          !(previa.acento && acento) &&
          !(ps[i - 1].length > 1 && ps[i - 1].endsWith('y')) &&
          !RegExp('^h[iu][eé]').hasMatch(p)) {
        previa.sonidos.addAll(silaba);
        previa.acento |= acento;
        continue;
      }
      salida.add(SilabaCantada([...silaba], palabra: i, acento: acento));
    }
  }
  return salida;
}

const semicorcheas = 16;

/// El cuarto golpe del compás.
const _golpeDeRima = 12;

/// La semicorchea en que cae cada una de [silabas].
List<double> lugares(List<SilabaCantada> silabas) =>
    calzar([for (final s in silabas) s.acento]);

/// La semicorchea en que cae cada sílaba. [acentos] dice cuáles llevan golpe
/// de voz; la última que lo lleva es la rima.
List<double> calzar(List<bool> acentos) {
  final rima = acentos.lastIndexOf(true);
  if (rima < 0) return [for (var i = 0; i < acentos.length; i++) i.toDouble()];
  final despues = [
    for (var i = rima + 1; i < acentos.length; i++)
      // Lo que sigue a la rima cabe antes del compás siguiente.
      _golpeDeRima + (i - rima) * (acentos.length - 1 - rima > 3 ? 0.75 : 1.0),
  ];
  // Un verso muy cargado se reparte parejo, más rápido que la semicorchea.
  if (rima > _golpeDeRima) {
    return [
      for (var i = 0; i <= rima; i++) i * _golpeDeRima / rima,
      ...despues,
    ];
  }

  // costo[s]: lo mejor que se puede hacer de la sílaba i en adelante si cae
  // en la semicorchea s.
  var costo = [
    for (var s = 0; s <= _golpeDeRima; s++)
      s == _golpeDeRima ? 0.0 : double.infinity,
  ];
  final saltos = <List<int>>[];
  for (var i = rima - 1; i >= 0; i--) {
    final nuevo = List.filled(_golpeDeRima + 1, double.infinity);
    final salto = List.filled(_golpeDeRima + 1, 0);
    for (var s = 0; s < _golpeDeRima; s++) {
      for (var g = 1; s + g <= _golpeDeRima; g++) {
        final total =
            costo[s + g] + _lugar(s, acentos[i]) + _espera(g, acentos[i]);
        if (total < nuevo[s]) {
          nuevo[s] = total;
          salto[s] = g;
        }
      }
    }
    costo = nuevo;
    saltos.add(salto);
  }
  var s = 0;
  for (var i = 1; i < costo.length; i++) {
    // Entrar tarde deja un silencio al principio, que cuesta un poco.
    if (costo[i] + 0.2 * i < costo[s] + 0.2 * s) s = i;
  }
  final lugares = [s.toDouble()];
  for (final salto in saltos.reversed) {
    s += salto[s];
    lugares.add(s.toDouble());
  }
  return [...lugares, ...despues];
}

/// Cuánto molesta una sílaba en una semicorchea: las fuertes van en los golpes.
double _lugar(int s, bool acento) => switch (s % 4) {
  0 => acento ? 0 : 1,
  2 => acento ? 0.8 : 0.3,
  _ => acento ? 3 : 0,
};

/// Cuánto molesta alargar una sílaba [g] semicorcheas.
double _espera(int g, bool acento) => switch (g) {
  1 => acento ? 0.2 : 0,
  2 => acento ? 0 : 0.5,
  3 => acento ? 1 : 2.5,
  _ => 3.0 * g,
};
