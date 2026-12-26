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

/// Un verso del modelo que no pasó la revisión, y por qué.
typedef Rechazo = ({String verso, String motivo});

/// Las sílabas que caben rapeando en un compás de la base.
const _compas = 14;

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

  /// La batalla se detiene: aquí no se rima.
  static const pausa = Contestacion([
    Respuesta(texto: mensajeCrisis, crisis: true),
  ]);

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
    if (enCrisis(lineas)) return Contestacion.pausa;
    final lecturas = [for (final l in lineas) leer(l)!];
    final dicho = [...historial], versos = <Respuesta>[];
    for (final d in _destinos(lecturas, largo)) {
      final verso = _rimarCon(lineas, d, dicho);
      versos.add(verso);
      dicho.add(verso);
      // Sin ninguna rima posible, el bot lo reconoce una sola vez.
      if (verso.rima == null) break;
    }
    return Contestacion(versos, _pintar(lineas, lecturas, versos));
  }

  /// Si el usuario habla de hacerse daño, en una línea o entre varias.
  bool enCrisis(List<String> lineas) =>
      lineas.any((l) => leer(l)!.crisis) || leer(lineas.join(' '))!.crisis;

  /// A qué línea del usuario le rima cada verso de la respuesta.
  List<int> _destinos(List<Lectura> lecturas, int? largo) => esquema([
    for (final l in lecturas) l.palabraFinal,
  ], largo ?? lecturas.length);

  /// La palabra con la que debe rimar cada verso de la respuesta.
  List<String> rimasPedidas(List<String> lineas, [int? largo]) {
    final lecturas = [for (final l in lineas) leer(l)!];
    return [
      for (final d in _destinos(lecturas, largo)) lecturas[d].palabraFinal,
    ];
  }

  /// Un verso propio que rima con la línea [d], o con otra si esa no tiene rima.
  Respuesta _rimarCon(List<String> lineas, int d, List<Respuesta> dicho) {
    final verso = responder(lineas[d], dicho)!;
    if (verso.rima != null) return verso;
    for (final otra in lineas.reversed) {
      final intento = responder(otra, dicho)!;
      if (intento.rima != null) return intento;
    }
    return verso;
  }

  /// Dónde cae el acento, sin separar esdrújulas de sobresdrújulas.
  static int _golpe(String palabra) =>
      min(analizar(palabra).acentuacion.index, Acentuacion.esdrujula.index);

  /// Revisa los versos que escribió el modelo para contestar a [lineas].
  ///
  /// Los que no cumplen van en `rechazos` y en la contestación los reemplaza un
  /// verso de las reglas. Si ninguno sirve, no hay contestación.
  ({Contestacion? contestacion, List<Rechazo> rechazos}) revisar(
    List<String> lineas,
    List<String> propuestos, [
    List<Respuesta> historial = const [],
    int? largo,
  ]) {
    final lecturas = [for (final l in lineas) leer(l)!];
    final destinos = _destinos(lecturas, largo);
    final rechazos = <Rechazo>[], versos = <Respuesta>[];
    final dicho = {for (final h in historial) sinMarcas(h.texto.toLowerCase())};
    final finales = <String>{};
    for (final (i, d) in destinos.indexed) {
      final texto = (propuestos.elementAtOrNull(i) ?? '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final suya = lecturas[d].palabraFinal;
      final mia = palabras(texto).lastOrNull;
      final rima = mia == null ? null : tipoDeRima(mia, suya);
      final motivo = switch (mia) {
        null => 'falta el verso',
        _ when mia == suya => 'termina con la misma palabra que él',
        _ when rima == null => '«$mia» no rima con «$suya»',
        // A una esdrújula se le contesta con otra: «cállate» no va con «calle».
        _ when _golpe(mia) != _golpe(suya) =>
          '«$mia» no lleva el acento en el mismo lugar que «$suya»',
        _ when metrica(texto) > _compas => 'es muy largo para un compás',
        _ when finales.contains(mia) => 'repite la palabra final «$mia»',
        _ when dicho.contains(sinMarcas(texto.toLowerCase())) =>
          'ya lo habías dicho',
        _ => null,
      };
      if (motivo != null) {
        rechazos.add((verso: texto, motivo: motivo));
        versos.add(_rimarCon(lineas, d, [...historial, ...versos]));
        continue;
      }
      finales.add(mia!);
      versos.add(
        Respuesta(
          texto: texto,
          palabraFinal: mia,
          palabraUsuario: suya,
          rima: rima,
        ),
      );
    }
    return (
      contestacion: rechazos.length == destinos.length
          ? null
          : Contestacion(versos, _pintar(lineas, lecturas, versos)),
      rechazos: rechazos,
    );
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

    final moldes = {for (final h in historial.reversed.take(8)) h.molde};

    final propuestas = <(Propuesta, double)>[];
    for (final recurso in recursos) {
      for (final p in recurso.proponer(lectura, _saber)) {
        final mia = p.palabraFinal;
        if (mia == suya) continue;
        var puntos = p.puntos + _azar.nextDouble() * 18;
        puntos -= _desajuste(lectura.sonido, analizar(mia));
        if (usados.contains(p.texto)) puntos -= 80;
        if (finales.contains(mia)) puntos -= 25;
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
      final puntos = base + 6 * iguales - 1.5 * desfase;
      if (puntos > record) {
        record = puntos;
        mejor = p;
      }
    }
    return mejor;
  }
}
