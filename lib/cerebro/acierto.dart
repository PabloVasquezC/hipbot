/// La mejor línea de una letra y qué tuvo de bueno, para partir por ahí antes
/// de hablar de puntos.
///
/// Solo celebra lo que las reglas de puntaje.dart comprobaron en el texto. Si no
/// hay nada que mostrar, no inventa un elogio.
library;

import 'fonetica.dart';
import 'puntaje.dart';
import 'trucos.dart';

class Acierto {
  const Acierto(this.lineas, this.frase);

  /// Los lugares de la línea y de las que la completan, en orden.
  final List<int> lineas;

  /// Qué hizo bien, con sus propias palabras.
  final String frase;

  /// Lo mejor de [lineas], o null si ninguna sumó.
  static Acierto? de(List<String> lineas, List<Puntaje> puntajes) {
    var mejor = -1;
    for (final (i, p) in puntajes.indexed) {
      if (p.puntos > (mejor < 0 ? 0 : puntajes[mejor].puntos)) mejor = i;
    }
    if (mejor < 0) return null;
    final meritos = puntajes[mejor].meritos;
    final elegido = meritos.reduce((a, b) => _peso(b) > _peso(a) ? b : a);

    // Con qué palabra rima el cierre, si esa rima es lo que se celebra.
    final pareja = meritos
        .map((m) => _pareja.firstMatch(m.motivo)?[1])
        .nonNulls
        .firstOrNull;
    final van = {mejor, for (final l in elegido.donde) l.linea};
    if (elegido.donde.isEmpty && !elegido.motivo.startsWith('Riman')) {
      int? cerca;
      for (final (i, l) in lineas.indexed) {
        if (i == mejor || _cierre(l) != sinTildes(pareja ?? '')) continue;
        if (cerca == null || (i - mejor).abs() < (cerca - mejor).abs()) {
          cerca = i;
        }
      }
      if (cerca != null) van.add(cerca);
    }
    return Acierto(van.toList()..sort(), _redactar(elegido, pareja));
  }
}

final _pareja = RegExp(r'^Rima (?:consonante|asonante) con «(.+)»$');

/// La última palabra, sin tildes: [puntuar] las pone donde faltan.
String? _cierre(String linea) =>
    dichasDe(linea, 0, sinTildes).lastOrNull?.texto;

/// Un recurso se celebra antes que la rima simple, que es lo más común.
double _peso(Merito m) => _pareja.hasMatch(m.motivo) ? 0.5 : m.puntos + 0.0;

String _redactar(Merito m, String? pareja) {
  final corte = m.motivo.indexOf(': ');
  final detalle = corte < 0 ? '' : m.motivo.substring(corte + 2);
  return switch (m.recurso) {
    'Paronomasia' => 'Jugaste con $detalle, que suenan casi igual.',
    'Doble sentido' => 'Le diste dos sentidos a una palabra: $detalle.',
    'Retruécano' => 'Diste vuelta la frase: $detalle.',
    'Juego de palabras' =>
      'Suena igual y dice otra cosa: $detalle. Eso es un calambur.',
    'Anagrama' => 'Con las mismas letras armaste $detalle.',
    'Antítesis' => 'Hiciste chocar $detalle.',
    'Aliteración' => 'Encadenaste el mismo sonido: $detalle.',
    'Comparación' => 'Lo dijiste con una comparación: $detalle.',
    'Derivación' => 'Jugaste con $detalle, que nacen de la misma raíz.',
    'Anáfora' =>
      'Partiste dos versos seguidos con '
          '${detalle.replaceFirst('repite el comienzo ', '')}.',
    'Riman adentro del verso' => 'Metiste rima adentro del verso: $detalle.',
    'Multisilábica' =>
      'Hiciste calzar ${RegExp(r'\d+').firstMatch(detalle)![0]} sílabas '
          'seguidas con «$pareja».',
    _ when m.motivo.startsWith('Esdrújula') =>
      'Rimaste una esdrújula con otra: «$pareja».',
    _ => 'Cerraste rimando con «$pareja».',
  };
}
