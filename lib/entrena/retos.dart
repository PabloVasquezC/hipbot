/// Lo que se puede pedir en «Calza la rima»: una terminación o un recurso.
library;

import '../cerebro/fonetica.dart';
import '../cerebro/opuestos.dart';
import '../cerebro/pares.dart';
import '../cerebro/rimario.dart';
import 'calza.dart';

/// Cómo se cumplió un reto: con qué palabras y si fue de lleno o casi.
typedef Calce = ({String dicho, bool pleno});

sealed class Reto {
  Reto(this.ejemplos);

  /// Lo que dice la ficha.
  String get texto;

  /// Cómo se cumple, para mostrarlo cuando se falla.
  final List<String> ejemplos;

  /// Si la palabra [i] de [ps] lo cumple, con las que tiene antes. Vienen con sus
  /// tildes.
  Calce? juzgar(List<String> ps, int i);
}

/// Una palabra que termine igual.
class Terminacion extends Reto {
  Terminacion(this.cola, String ejemplos) : super(ejemplos.split(' '));

  /// Sin guion: «ado».
  final String cola;

  @override
  String get texto => '-$cola';

  late final Sonido sonido = analizar(ejemplos.first);

  /// Su color y su carril: la vocal del golpe de voz.
  late final Timbre timbre = Timbre.values.byName(
    sonido.vocales[sonido.tonica],
  );

  /// La asonante vale como casi, y pide también el golpe de voz en el mismo lugar.
  @override
  Calce? juzgar(List<String> ps, int i) {
    final palabra = ps[i];
    if (atonas.contains(palabra) || sinMarcas(palabra) == sinMarcas(cola)) {
      return null;
    }
    final suyo = analizar(palabra);
    if (suyo.vocales.isEmpty) return null;
    if (suyo.consonante == sonido.consonante) {
      return (dicho: palabra, pleno: true);
    }
    return suyo.asonante == sonido.asonante &&
            suyo.acentuacion == sonido.acentuacion
        ? (dicho: palabra, pleno: false)
        : null;
  }
}

/// Un reto que no es una terminación. Cruza todos los carriles.
sealed class Recurso extends Reto {
  Recurso(super.ejemplos);

  /// Cómo se llama: «Antítesis».
  String get nombre;

  /// Qué es, en una línea.
  String get explicacion;
}

class Antitesis extends Recurso {
  Antitesis(this.palabra, String ejemplos) : super(ejemplos.split(' '));

  final String palabra;

  @override
  String get nombre => 'Antítesis';
  @override
  String get explicacion => 'Di lo opuesto de la palabra que aparece.';
  @override
  String get texto => 'Lo opuesto de «$palabra»';

  @override
  Calce? juzgar(List<String> ps, int i) =>
      sonOpuestas(palabra, ps[i]) ? (dicho: ps[i], pleno: true) : null;
}

class Aliteracion extends Recurso {
  Aliteracion(this.letra, String ejemplo) : super([ejemplo]);

  final String letra;

  @override
  String get nombre => 'Aliteración';
  @override
  String get explicacion =>
      'Di dos palabras seguidas que empiecen con el mismo sonido.';
  @override
  String get texto => 'Dos palabras con «$letra»';

  late final _sonido = _comienzo(palabras(ejemplos.first).first);

  static String? _comienzo(String palabra) {
    final f = analizar(palabra).silabas.first.firstOrNull;
    return f == null || f.vocal ? null : f.sonido;
  }

  @override
  Calce? juzgar(List<String> ps, int i) {
    if (atonas.contains(ps[i]) || _comienzo(ps[i]) != _sonido) return null;
    final previa = ps
        .take(i)
        .lastWhere((p) => !atonas.contains(p), orElse: () => '');
    if (previa.isEmpty || previa == ps[i] || _comienzo(previa) != _sonido) {
      return null;
    }
    return (dicho: '$previa ${ps[i]}', pleno: true);
  }
}

class Simil extends Recurso {
  Simil() : super(const ['rápido como un rayo', 'frío como el hielo']);

  @override
  String get nombre => 'Símil';
  @override
  String get explicacion => 'Compara algo usando «como».';
  @override
  String get texto => 'Compara con «como»';

  @override
  Calce? juzgar(List<String> ps, int i) {
    if (atonas.contains(ps[i])) return null;
    var j = i - 1;
    while (j >= 0 && ps[j] != 'como' && atonas.contains(ps[j])) {
      j--;
    }
    return j >= 0 && ps[j] == 'como'
        ? (dicho: ps.sublist(j, i + 1).join(' '), pleno: true)
        : null;
  }
}

class Esdrujula extends Recurso {
  Esdrujula() : super(const ['micrófono', 'rápido', 'música', 'lírica']);

  @override
  String get nombre => 'Esdrújula';
  @override
  String get explicacion =>
      'Di una palabra con el golpe de voz en la antepenúltima sílaba.';
  @override
  String get texto => 'Una esdrújula';

  @override
  Calce? juzgar(List<String> ps, int i) =>
      analizar(ps[i]).acentuacion == Acentuacion.esdrujula
      ? (dicho: ps[i], pleno: true)
      : null;
}

class Anagrama extends Recurso {
  Anagrama(this.palabra, String ejemplos) : super(ejemplos.split(' '));

  final String palabra;

  @override
  String get nombre => 'Anagrama';
  @override
  String get explicacion => 'Ordena las mismas letras para decir otra palabra.';
  @override
  String get texto => 'Anagrama de «$palabra»';

  /// Solo las de la lista: no cualquier orden de letras es una palabra.
  @override
  Calce? juzgar(List<String> ps, int i) =>
      ejemplos.contains(ps[i]) ? (dicho: ps[i], pleno: true) : null;
}

class Medida extends Recurso {
  Medida(this.silabas, String ejemplos) : super(ejemplos.split(' '));

  final int silabas;

  @override
  String get nombre => 'Medida';
  @override
  String get explicacion => 'Di una sola palabra con las sílabas que pide.';
  @override
  String get texto => 'Palabra de $silabas sílabas';

  @override
  Calce? juzgar(List<String> ps, int i) {
    final suyo = analizar(ps[i]);
    return suyo.vocales.length == silabas ? (dicho: ps[i], pleno: true) : null;
  }
}

/// Las terminaciones de cada nivel, con palabras que las cumplen.
final terminaciones = {
  Nivel.facil: [
    Terminacion('ado', 'cansado callado pecado'),
    Terminacion('ido', 'sonido latido perdido'),
    Terminacion('ente', 'valiente gente frente'),
    Terminacion('ón', 'canción corazón razón'),
    Terminacion('ar', 'ganar soñar lugar'),
    Terminacion('ero', 'dinero obrero sincero'),
    Terminacion('ía', 'alegría poesía día'),
    Terminacion('or', 'amor calor valor'),
    Terminacion('ura', 'locura altura cultura'),
    Terminacion('ada', 'mirada nada parada'),
    Terminacion('ento', 'viento momento talento'),
    Terminacion('illo', 'brillo cuchillo bolsillo'),
    Terminacion('oso', 'famoso hermoso peligroso'),
    Terminacion('ad', 'verdad ciudad libertad'),
    Terminacion('uda', 'duda ayuda desnuda'),
  ],
  Nivel.medio: [
    Terminacion('alle', 'calle detalle valle'),
    Terminacion('ombre', 'hombre nombre asombre'),
    Terminacion('undo', 'mundo segundo profundo'),
    Terminacion('orte', 'norte corte deporte'),
    Terminacion('igo', 'amigo castigo testigo'),
    Terminacion('ego', 'juego fuego ciego'),
    Terminacion('ista', 'artista pista vista'),
    Terminacion('ora', 'ahora hora señora'),
    Terminacion('anza', 'confianza lanza esperanza'),
    Terminacion('erra', 'tierra guerra sierra'),
    Terminacion('ina', 'esquina rutina cocina'),
    Terminacion('ante', 'elegante diamante gigante'),
    Terminacion('ucho', 'mucho lucho escucho'),
    Terminacion('ela', 'escuela abuela novela'),
    Terminacion('oche', 'noche coche derroche'),
    Terminacion('ío', 'río frío vacío'),
    Terminacion('unto', 'punto junto asunto'),
    Terminacion('aña', 'montaña hazaña maraña'),
  ],
  Nivel.dificil: [
    Terminacion('ático', 'acuático fanático dramático'),
    Terminacion('ónico', 'icónico irónico electrónico'),
    Terminacion('ística', 'artística mística estadística'),
    Terminacion('ético', 'poético atlético magnético'),
    Terminacion('ótico', 'robótico exótico caótico'),
    Terminacion('órico', 'histórico eufórico teórico'),
    Terminacion('estro', 'maestro nuestro secuestro'),
    Terminacion('ujo', 'lujo dibujo brujo'),
    Terminacion('arco', 'barco marco charco'),
    Terminacion('isco', 'disco risco mordisco'),
    Terminacion('erso', 'verso universo disperso'),
    Terminacion('ugo', 'jugo verdugo yugo'),
  ],
};

final _opuestos = [
  Antitesis('noche', 'día'),
  Antitesis('vida', 'muerte'),
  Antitesis('cielo', 'suelo infierno'),
  Antitesis('amor', 'odio olvido'),
  Antitesis('blanco', 'negro'),
  Antitesis('guerra', 'paz'),
  Antitesis('arriba', 'abajo'),
  Antitesis('verdad', 'mentira'),
  Antitesis('ganar', 'perder'),
  Antitesis('siempre', 'nunca jamás'),
];

final _sonidos = [
  Aliteracion('R', 'rima rota'),
  Aliteracion('M', 'mi mente manda'),
  Aliteracion('P', 'puro plomo'),
  Aliteracion('L', 'luna loca'),
  Aliteracion('T', 'tu trono tiembla'),
  Aliteracion('F', 'flow fino'),
];

/// Los recursos de cada nivel, en familias: se sortea una y después un reto.
final recursosDelJuego = <Nivel, List<List<Recurso>>>{
  Nivel.facil: [
    _opuestos,
    _sonidos,
    [Simil()],
  ],
  Nivel.medio: [
    _opuestos,
    _sonidos,
    [Simil()],
    [Esdrujula()],
    [Medida(4, 'caminante escenario mentiroso')],
  ],
  Nivel.dificil: [
    [
      Antitesis('silencio', 'ruido grito'),
      Antitesis('valiente', 'cobarde'),
      Antitesis('éxito', 'fracaso'),
      Antitesis('antes', 'después'),
      Antitesis('fuerza', 'debilidad'),
      Antitesis('futuro', 'pasado'),
    ],
    _sonidos,
    [Esdrujula()],
    [
      Anagrama('roma', 'amor ramo mora armo'),
      Anagrama('calor', 'coral claro'),
      Anagrama('frase', 'fresa'),
      Anagrama('sopa', 'paso posa'),
      Anagrama('cabo', 'boca'),
      Anagrama('nave', 'vena'),
      Anagrama('caso', 'cosa saco'),
    ],
    [Medida(5, 'electricidad improvisando temperamento')],
  ],
};
