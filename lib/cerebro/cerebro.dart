/// El cerebro: lee la línea del usuario, junta propuestas y elige la respuesta.
library;

import 'dart:convert';
import 'dart:math';

import 'fonetica.dart';
import 'pares.dart';
import 'recursos.dart';
import 'versos.dart';

/// Se revisan en orden, sobre el texto sin tildes.
final _intenciones = {
  Intencion.saludo: RegExp(
    r'^\W*(hola|buenas|buenos dias|que tal|hey|ey|saludos|holi)\b',
  ),
  Intencion.carino: RegExp(
    r'\b(te quiero|te amo|gracias|me caes bien|eres genial|eres el mejor)\b',
  ),
  Intencion.ataque: RegExp(
    r'\b(no sabes|no puedes|perdedor|malo|mala|basura|tonto|tonta|idiota|'
    r'chatarra|lata|robot|maquina|te gano|te voy a|te destruyo|te humillo|'
    r'callate|aburrido)\b',
  ),
  Intencion.ego: RegExp(
    r'\b(soy|mi flow|mis rimas|mi rima|nadie me gana|yo gano)\b',
  ),
  Intencion.pregunta: RegExp(
    r'\?|^\W*(quien|como|cuando|donde|por que|cual|cuanto)\b',
  ),
};

/// «Me quiero morir de la risa» es un modismo y no cuenta.
final _crisis = RegExp(
  r'\b(quiero (morir(me)?\b(?! de )|matarme|suicidarme)|'
  r'me quiero (morir\b(?! de )|matar|suicidar)|'
  r'no quiero (seguir )?(vivir|viviendo)|suicidarme|quitarme la vida|'
  r'hacerme dano|cortarme las venas)',
);

const mensajeCrisis =
    'Paro la batalla un momento, porque lo que escribes me importa más que '
    'rimar. Si estás pensando en hacerte daño, habla ahora con alguien de '
    'confianza o con la línea de emergencias o de ayuda de tu país. No tienes '
    'que pasar por esto a solas.';

/// Sustantivos que no dicen nada, ni como tema ni para rellenar un molde.
const _vacias = {
  'todo', 'nada', 'algo', 'cosa', 'cosas', 'parte', 'tanto', 'mejor', 'vista',
  'manera', 'forma', 'bien', 'poco', 'mucho', 'menos', 'modo', 'nadie', 'caso',
  'tipo', 'vez', 'veces', 'lado', 'partes', 'algún', 'resto', 'demás', //
};

class Respuesta {
  const Respuesta({
    required this.texto,
    this.entrada,
    this.moldeEntrada,
    this.palabraFinal,
    this.palabraUsuario,
    this.rima,
    this.silabas = 0,
    this.paresUsuario = const [],
    this.pares = const [],
    this.crisis = false,
  });

  /// El verso que rima con el usuario.
  final String texto;

  /// La primera línea, que prepara el remate.
  final String? entrada;
  final String? moldeEntrada;
  final String? palabraFinal;
  final String? palabraUsuario;
  final TipoRima? rima;

  /// Sílabas finales que comparten vocal con la línea del usuario.
  final int silabas;

  /// Las sílabas que riman, en la línea del usuario y en [texto].
  final List<Tramo> paresUsuario;
  final List<Tramo> pares;
  final bool crisis;

  /// La clase de acento que comparten las dos palabras, o null si no coincide.
  Acentuacion? get acentuacion {
    final mia = palabraFinal, suya = palabraUsuario;
    if (mia == null || suya == null) return null;
    final a = analizar(mia).acentuacion;
    return a == analizar(suya).acentuacion ? a : null;
  }
}

class Cerebro {
  /// [lexico] es el contenido de assets/lexico.json.
  Cerebro(String lexico, {Random? azar}) : _azar = azar ?? Random() {
    final datos = jsonDecode(lexico) as Map<String, dynamic>;
    for (final p in (datos['tildes'] as String).split(' ')) {
      _tildes[sinMarcas(p)] = p;
    }
    for (final texto in remates) {
      final ultima = palabras(texto).last;
      _saber.remates.add((
        texto: texto,
        palabraFinal: ultima,
        sonido: analizar(ultima),
      ));
    }
    for (final molde in moldes) {
      final clase = RegExp(r'\{(\w+)\}').firstMatch(molde)![1]!;
      (_saber.moldes[clase] ??= []).add(molde);
    }
    (datos['clases'] as Map<String, dynamic>).forEach((clase, lista) {
      final todas = (lista as String).split(' ');
      for (var i = 0; i < todas.length; i++) {
        final palabra = todas[i], sonido = analizar(palabra);
        if (_vacias.contains(palabra)) continue;
        if (RegExp('^n[mf]').hasMatch(clase) && palabra.length > 3) {
          _temas.add(palabra);
        }
        // «La agua» sonaría mal: los femeninos con a tónica no van en moldes.
        if (clase == 'nf' &&
            sonido.tonica == 0 &&
            RegExp('^h?[aá]').hasMatch(palabra)) {
          continue;
        }
        final entrada = (palabra: palabra, clase: clase, puesto: i);
        (_saber.porConsonante[sonido.consonante] ??= []).add(entrada);
        (_saber.porAsonante[sonido.asonante] ??= []).add(entrada);
        if (sonido.acentuacion.index >= Acentuacion.esdrujula.index) {
          (_saber.porVocales[sonido.vocalesFinales] ??= []).add(entrada);
        }
      }
    });
  }

  final Random _azar;
  final Saber _saber = Saber();
  final Map<String, String> _tildes = {};
  final Set<String> _temas = {};

  /// Repone la tilde de una palabra, por diccionario o por su terminación.
  String tildar(String palabra) => _tildes[palabra] ?? ponerTilde(palabra);

  /// Entiende la línea, o devuelve null si no trae palabras.
  Lectura? leer(String texto) {
    final ps = palabras(texto).map(tildar).toList();
    if (ps.isEmpty) return null;
    // «Te gané xd» rima con «gané»: lo que no tiene vocales no se pronuncia.
    final ultima = ps.lastWhere(
      (p) => analizar(p).vocales.isNotEmpty,
      orElse: () => ps.last,
    );
    final linea = ps.join(' ');
    // Se conserva el signo de pregunta, que ayuda a reconocer la intención.
    final plano = sinMarcas(linea) + (texto.contains('?') ? '?' : '');

    Intencion? intencion;
    for (final MapEntry(:key, :value) in _intenciones.entries) {
      if (value.hasMatch(plano)) {
        intencion = key;
        break;
      }
    }
    String? tema;
    for (final p in ps.take(ps.length - 1)) {
      if (_temas.contains(p) && p.length > (tema?.length ?? 0)) tema = p;
    }
    return Lectura(
      texto: linea,
      palabraFinal: ultima,
      sonido: analizar(ultima),
      silabas: metrica(linea),
      intencion: intencion,
      tema: tema,
      crisis: _crisis.hasMatch(plano),
    );
  }

  /// Responde a una línea, o null si no trae palabras.
  /// [historial] son las respuestas anteriores, para no repetirse.
  Respuesta? responder(String texto, [List<Respuesta> historial = const []]) {
    final lectura = leer(texto);
    if (lectura == null) return null;
    if (lectura.crisis) {
      return const Respuesta(texto: mensajeCrisis, crisis: true);
    }

    final mejor = _elegir(lectura, historial);
    if (mejor == null) {
      // Palabra muy rara: el bot lo reconoce en vez de fingir una rima.
      return Respuesta(
        texto: 'con «${lectura.palabraFinal}» me ganaste, no encuentro la rima',
      );
    }
    final molde = _elegirEntrada(lectura, historial);
    final (paresUsuario, pares) = parear(texto, mejor.texto, tildar: tildar);
    return Respuesta(
      entrada: molde.replaceFirst('{x}', lectura.tema ?? ''),
      moldeEntrada: molde,
      texto: mejor.texto,
      palabraFinal: mejor.palabraFinal,
      palabraUsuario: lectura.palabraFinal,
      rima: mejor.rima,
      silabas: vocalesEnComun(lectura.texto, mejor.texto),
      paresUsuario: paresUsuario,
      pares: pares,
    );
  }

  /// Puntos que se pierden si las palabras no llevan el mismo acento: a una
  /// esdrújula se le contesta con otra esdrújula.
  static double _desajuste(Sonido suyo, Sonido mio) {
    final a = suyo.acentuacion, b = mio.acentuacion;
    var puntos = 0.0;
    if (a != b) {
      // Una sobresdrújula sin pareja se conforma con una esdrújula.
      final cercanas = min(a.index, b.index) >= Acentuacion.esdrujula.index;
      puntos += cercanas ? 40 : 100;
    }
    // Mejor plural con plural: «romántico» y «ámbitos» suenan algo cojas.
    if (suyo.consonante.endsWith('s') != mio.consonante.endsWith('s')) {
      puntos += 12;
    }
    return puntos;
  }

  Propuesta? _elegir(Lectura lectura, List<Respuesta> historial) {
    final suya = lectura.palabraFinal;
    final usados = {for (final h in historial) h.texto};
    final finales = {
      for (final h in historial.reversed.take(8)) h.palabraFinal,
    };

    final propuestas = <(Propuesta, double)>[];
    for (final recurso in recursos) {
      for (final p in recurso.proponer(lectura, _saber)) {
        final mia = p.palabraFinal;
        if (mia == suya) continue;
        var puntos = p.puntos + _azar.nextDouble() * 18;
        puntos -= _desajuste(lectura.sonido, analizar(mia));
        if (usados.contains(p.texto)) puntos -= 80;
        if (finales.contains(mia)) puntos -= 25;
        // «Mando» y «comando» riman, pero suena a repetir la palabra.
        if (mia.endsWith(suya) || suya.endsWith(mia)) puntos -= 20;
        propuestas.add((p, puntos));
      }
    }
    propuestas.sort((a, b) => b.$2.compareTo(a.$2));

    // La métrica y la multisilábica cuestan más: solo para las finalistas.
    Propuesta? mejor;
    var record = double.negativeInfinity;
    for (final (p, base) in propuestas.take(60)) {
      final iguales = min(5, vocalesEnComun(lectura.texto, p.texto));
      final desfase = min(8, (metrica(p.texto) - lectura.silabas).abs());
      final puntos = base + 6 * iguales - 1.5 * desfase;
      if (puntos > record) {
        record = puntos;
        mejor = p;
      }
    }
    return mejor;
  }

  String _elegirEntrada(Lectura lectura, List<Respuesta> historial) {
    final intencion = lectura.intencion;
    final hayTema = lectura.tema != null;
    final grupo = intencion != null && (!hayTema || _azar.nextDouble() < 0.6)
        ? intencion
        : hayTema
        ? Intencion.tema
        : Intencion.libre;
    final recientes = {
      for (final h in historial.reversed.take(4)) h.moldeEntrada,
    };
    final frescas = [
      for (final e in entradas[grupo]!)
        if (!recientes.contains(e)) e,
    ];
    final opciones = frescas.isEmpty ? entradas[Intencion.libre]! : frescas;
    return opciones[_azar.nextInt(opciones.length)];
  }
}
