/// El cerebro: lee la línea del usuario, junta propuestas y elige la respuesta.
library;

import 'dart:convert';
import 'dart:math';

import 'estrofa.dart';
import 'fonetica.dart';
import 'pares.dart';
import 'recursos.dart';
import 'versos.dart';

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

/// Sustantivos que no dicen nada: no sirven para rellenar un molde.
const _vacias = {
  'todo', 'nada', 'algo', 'cosa', 'cosas', 'parte', 'tanto', 'mejor', 'vista',
  'manera', 'forma', 'bien', 'poco', 'mucho', 'menos', 'modo', 'nadie', 'caso',
  'tipo', 'vez', 'veces', 'lado', 'partes', 'algún', 'resto', 'demás', //
};

class Respuesta {
  const Respuesta({
    required this.texto,
    this.molde,
    this.palabraFinal,
    this.palabraUsuario,
    this.rima,
    this.crisis = false,
  });

  /// El verso que rima con el usuario.
  final String texto;

  /// La frase con hueco de la que salió [texto], si no es un remate.
  final String? molde;
  final String? palabraFinal;
  final String? palabraUsuario;
  final TipoRima? rima;

  final bool crisis;

  /// La clase de acento que comparten las dos palabras, o null si no coincide.
  Acentuacion? get acentuacion {
    final mia = palabraFinal, suya = palabraUsuario;
    if (mia == null || suya == null) return null;
    final a = analizar(mia).acentuacion;
    return a == analizar(suya).acentuacion ? a : null;
  }
}

/// La respuesta del bot a un turno completo.
class Contestacion {
  const Contestacion(this.versos, [this.colores = const []]);

  final List<Respuesta> versos;

  /// Las sílabas pintadas de las líneas del usuario y, a continuación, de
  /// [versos].
  final List<List<Tramo>> colores;

  bool get crisis => versos.first.crisis;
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
        cierre: Cierre.de(texto),
      ));
    }
    for (final molde in moldes.map(Molde.new)) {
      (_saber.moldes[molde.clase] ??= []).add(molde);
    }
    (datos['clases'] as Map<String, dynamic>).forEach((clase, lista) {
      final todas = (lista as String).split(' ');
      for (var i = 0; i < todas.length; i++) {
        final palabra = todas[i], sonido = analizar(palabra);
        if (_vacias.contains(palabra)) continue;
        // «La agua» sonaría mal: los femeninos con a tónica no van en moldes.
        if (clase == 'nf' &&
            sonido.tonica == 0 &&
            RegExp('^h?[aá]').hasMatch(palabra)) {
          continue;
        }
        final entrada = (
          palabra: palabra,
          clase: clase,
          puesto: i,
          sonido: sonido,
        );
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
    return Lectura(
      texto: linea,
      palabraFinal: ultima,
      sonido: analizar(ultima),
      cierre: Cierre.de(linea, tildar: tildar),
      silabas: metrica(linea),
      crisis: _crisis.hasMatch(sinMarcas(linea)),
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
    return Respuesta(
      texto: mejor.texto,
      molde: mejor.molde,
      palabraFinal: mejor.palabraFinal,
      palabraUsuario: lectura.palabraFinal,
      rima: mejor.rima,
    );
  }

  /// Contesta un turno de varias [lineas] con otras tantas, o con [largo] si
  /// el formato lo fija. Cada respuesta rima con una línea del usuario.
  Contestacion contestar(
    List<String> lineas, [
    List<Respuesta> historial = const [],
    int? largo,
  ]) {
    final lecturas = [for (final l in lineas) leer(l)!];
    if (lecturas.any((l) => l.crisis) || leer(lineas.join(' '))!.crisis) {
      return const Contestacion([
        Respuesta(texto: mensajeCrisis, crisis: true),
      ]);
    }
    final total = largo ?? lineas.length;
    final destinos = esquema([for (final l in lecturas) l.palabraFinal], total);
    final dicho = [...historial], versos = <Respuesta>[];
    for (final d in destinos) {
      var verso = responder(lineas[d], dicho)!;
      // Si una palabra no tiene rima, se sigue con la de otra línea.
      for (final otra in lineas.reversed) {
        if (verso.rima != null) break;
        final intento = responder(otra, dicho)!;
        if (intento.rima != null) verso = intento;
      }
      versos.add(verso);
      dicho.add(verso);
      // Sin ninguna rima posible, el bot lo reconoce una sola vez.
      if (verso.rima == null) break;
    }
    return Contestacion(versos, _pintar(lineas, lecturas, versos));
  }

  /// Los colores de cada línea: los versos que riman entre sí los comparten.
  List<List<Tramo>> _pintar(
    List<String> lineas,
    List<Lectura> lecturas,
    List<Respuesta> versos,
  ) {
    // Cada rima distinta empieza en otro color.
    final rimas = <String>[];
    int grupo(String palabra) {
      final clave = analizar(palabra).asonante;
      if (!rimas.contains(clave)) rimas.add(clave);
      return rimas.indexOf(clave);
    }

    List<Tramo> correr(List<Tramo> tramos, String palabra) => [
      for (final t in tramos)
        (inicio: t.inicio, fin: t.fin, par: t.par + 2 * grupo(palabra)),
    ];

    final usuario = [for (final _ in lineas) const <Tramo>[]];
    final bot = <List<Tramo>>[];
    for (final v in versos) {
      var mios = const <Tramo>[];
      for (final (i, l) in lecturas.indexed) {
        if (v.palabraUsuario != l.palabraFinal) continue;
        final (a, b) = parear(lineas[i], v.texto, tildar: tildar);
        if (a.length > usuario[i].length) usuario[i] = a;
        if (b.length > mios.length) mios = b;
      }
      bot.add(correr(mios, v.palabraUsuario ?? ''));
    }
    return [
      for (final (i, l) in lecturas.indexed) correr(usuario[i], l.palabraFinal),
      ...bot,
    ];
  }

  /// Puntos por respetar el cierre del usuario. Pesa más que todo lo demás:
  /// primero el mismo acento, luego las mismas vocales y después las letras.
  static double _respeto(Lectura suya, Propuesta mia) {
    final a = suya.cierre, b = mia.cierre;
    final iguales = a.calzan(b);
    var puntos = 50.0 * iguales;
    if (iguales == a.vocales.length) puntos += 150;
    if (a.acentuacion != b.acentuacion) {
      // Una sobresdrújula sin pareja se conforma con una esdrújula.
      final cercanas =
          min(a.acentuacion.index, b.acentuacion.index) >=
          Acentuacion.esdrujula.index;
      puntos -= cercanas ? 100 : 500;
    }
    // Mejor plural con plural: «romántico» y «ámbitos» suenan algo cojas.
    if (suya.sonido.consonante.endsWith('s') !=
        mia.sonido.consonante.endsWith('s')) {
      puntos -= 12;
    }
    return puntos;
  }

  Propuesta? _elegir(Lectura lectura, List<Respuesta> historial) {
    final suya = lectura.palabraFinal;
    final usados = {for (final h in historial) h.texto};
    final finales = {
      for (final h in historial.reversed.take(8)) h.palabraFinal,
    };

    final moldes = {for (final h in historial.reversed.take(8)) h.molde};

    final propuestas = <(Propuesta, double)>[];
    for (final recurso in recursos) {
      for (final p in recurso.proponer(lectura, _saber)) {
        final mia = p.palabraFinal;
        if (mia == suya) continue;
        var puntos = p.puntos + _azar.nextDouble() * 18;
        puntos += _respeto(lectura, p);
        if (finales.contains(mia)) puntos -= 90;
        if (p.molde != null && moldes.contains(p.molde)) puntos -= 20;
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
      var puntos = base + 6 * iguales - 1.5 * desfase;
      if (usados.contains(p.texto)) puntos -= 300;
      if (puntos > record) {
        record = puntos;
        mejor = p;
      }
    }
    return mejor;
  }
}
