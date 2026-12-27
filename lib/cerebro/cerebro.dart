/// El cerebro: lee la línea del usuario, junta propuestas y elige la respuesta.
library;

import 'dart:convert';
import 'dart:math';

import 'estrofa.dart';
import 'fonetica.dart';
import 'pares.dart';
import 'rimario.dart';
import 'recursos.dart';
import 'temas.dart';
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
    this.apertura,
    this.motivo,
    this.palabraFinal,
    this.palabraUsuario,
    this.rima,
    this.crisis = false,
  });

  /// El verso que rima con el usuario.
  final String texto;

  /// La frase con hueco de la que salió [texto], si no es un remate.
  final String? molde;

  /// El comienzo de [texto] que nombra el motivo, si se armó con uno.
  final String? apertura;

  /// De qué habla, si la batalla lo pide y el bot encontró cómo decirlo.
  final Motivo? motivo;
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
      _saber.remates.add(_remate(texto));
    }
    for (final molde in moldes.map(Molde.new)) {
      (_saber.moldes[molde.clase] ??= []).add(molde);
    }
    for (final cola in colas.map(Molde.new)) {
      (_saber.colas[cola.clase] ??= []).add(cola);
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

  final Map<Motivo, SaberDeMotivo> _motivos = {};

  static Remate _remate(String texto) {
    final ultima = palabras(texto).last;
    return (
      texto: texto,
      palabraFinal: ultima,
      sonido: analizar(ultima),
      cierre: Cierre.de(texto),
    );
  }

  SaberDeMotivo _saberDe(Motivo motivo) => _motivos[motivo] ??= SaberDeMotivo(
    motivo,
    [for (final r in motivo.remates) _remate(r)],
    [
      for (final MapEntry(key: clase, value: lista) in motivo.palabras.entries)
        for (final p in lista.split(' '))
          (palabra: p, clase: clase, puesto: 0, sonido: analizar(p)),
    ],
  );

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
  /// [historial] son las respuestas anteriores, para no repetirse. Si hay un
  /// [motivo], intenta hablar de él.
  Respuesta? responder(
    String texto, [
    List<Respuesta> historial = const [],
    Motivo? motivo,
  ]) {
    final lectura = leer(texto);
    if (lectura == null) return null;
    if (lectura.crisis) {
      return const Respuesta(texto: mensajeCrisis, crisis: true);
    }

    final (mejor, delMotivo) = _elegir(lectura, historial, motivo);
    if (mejor == null) {
      // Palabra muy rara: el bot lo reconoce en vez de fingir una rima.
      return Respuesta(
        texto: 'con «${lectura.palabraFinal}» me ganaste, no encuentro la rima',
      );
    }
    return Respuesta(
      texto: mejor.texto,
      molde: mejor.molde,
      apertura: mejor.apertura,
      motivo: delMotivo ? motivo : null,
      palabraFinal: mejor.palabraFinal,
      palabraUsuario: lectura.palabraFinal,
      rima: mejor.rima,
    );
  }

  /// Contesta un turno de varias [lineas] con otras tantas, o con [largo] si
  /// el formato lo fija. Cada respuesta rima con una línea del usuario.
  ///
  /// Con un concepto, todas las líneas hablan de él. Los objetos de la
  /// [consigna] se reparten: cada uno entra en una línea.
  Contestacion contestar(
    List<String> lineas, [
    List<Respuesta> historial = const [],
    int? largo,
    Consigna consigna = Consigna.ninguna,
  ]) {
    final lecturas = [for (final l in lineas) leer(l)!];
    if (lecturas.any((l) => l.crisis) || leer(lineas.join(' '))!.crisis) {
      return const Contestacion([
        Respuesta(texto: mensajeCrisis, crisis: true),
      ]);
    }
    final total = largo ?? lineas.length;
    final replica = Replica(this, historial, consigna);
    for (final d in esquema([
      for (final l in lecturas) l.palabraFinal,
    ], total)) {
      replica._agregar(lineas, d, total);
    }
    return replica._cerrar(lineas);
  }

  /// Si [texto] habla de hacerse daño.
  bool hayCrisis(String texto) => leer(texto)?.crisis ?? false;

  /// Los colores de cada línea, las del usuario y después las del bot.
  List<List<Tramo>> _pintar(List<String> lineas, List<Respuesta> versos) =>
      buscarRimas(
        [...lineas, for (final v in versos) v.texto],
        tildar: tildar,
        // Que cada respuesta alcance al verso que contesta.
        alcance: lineas.length + 1,
      ).tramos;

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

  /// La mejor propuesta, y si habla del [motivo].
  (Propuesta?, bool) _elegir(
    Lectura lectura,
    List<Respuesta> historial,
    Motivo? motivo,
  ) {
    final suya = lectura.palabraFinal;
    final usados = {for (final h in historial) h.texto};
    final finales = {
      for (final h in historial.reversed.take(8)) h.palabraFinal,
    };

    final moldes = {for (final h in historial.reversed.take(8)) h.molde};

    final propuestas = <(Propuesta, double, bool)>[];
    for (final recurso in [
      ...recursos,
      if (motivo != null)
        RimaConMotivo(_saberDe(motivo), _apertura(motivo, historial)),
    ]) {
      for (final p in recurso.proponer(lectura, _saber)) {
        final mia = p.palabraFinal;
        if (mia == suya) continue;
        var puntos = p.puntos + _azar.nextDouble() * 18;
        puntos += _respeto(lectura, p);
        if (finales.contains(mia)) puntos -= 90;
        if (p.molde != null && moldes.contains(p.molde)) puntos -= 20;
        // «Mando» y «comando» riman, pero suena a repetir la palabra.
        if (mia.endsWith(suya) || suya.endsWith(mia)) puntos -= 20;
        propuestas.add((p, puntos, recurso is RimaConMotivo));
      }
    }
    propuestas.sort((a, b) => b.$2.compareTo(a.$2));

    // La métrica y la multisilábica cuestan más: solo para las finalistas.
    Propuesta? mejor;
    var delMotivo = false;
    var record = double.negativeInfinity;
    for (final (p, base, conMotivo) in propuestas.take(60)) {
      final iguales = min(5, vocalesEnComun(lectura.texto, p.texto));
      final silabas = metrica(p.texto);
      final desfase = min(8, (silabas - lectura.silabas).abs());
      var puntos = base + 6 * iguales - 1.5 * desfase;
      if (usados.contains(p.texto)) puntos -= 300;
      // Con apertura y palabra larga no cabría en el compás.
      if (conMotivo) puntos -= 25 * max(0, silabas - 13);
      if (puntos > record) {
        record = puntos;
        mejor = p;
        delMotivo = conMotivo;
      }
    }
    return (mejor, delMotivo);
  }

  /// La apertura del [motivo] que lleva más tiempo sin usarse.
  String _apertura(Motivo motivo, List<Respuesta> historial) {
    final dichas = [for (final h in historial) h.apertura];
    final aperturas = [...motivo.aperturas]..shuffle(_azar);
    return aperturas.reduce(
      (a, b) => dichas.lastIndexOf(b) < dichas.lastIndexOf(a) ? b : a,
    );
  }
}

/// Una respuesta que se arma verso a verso, para empezarla antes de que el
/// usuario termine.
class Replica {
  Replica(this._cerebro, List<Respuesta> historial, this._consigna)
    : _dicho = [...historial],
      _pendientes = [..._consigna.motivos];

  final Cerebro _cerebro;
  final Consigna _consigna;
  final List<Respuesta> _dicho;
  final List<Motivo> _pendientes;
  final _destinos = <int>[];

  /// Las líneas del usuario a las que ya se les contestó.
  final _lineas = <int, String>{};

  final versos = <Respuesta>[];

  /// Las primeras líneas del usuario que no pueden cambiar, porque alguna ya
  /// tiene respuesta.
  int get fijas => _destinos.isEmpty ? 0 : _destinos.reduce(max) + 1;

  /// Si lo que ya se contestó vale también para [lineas].
  bool sirve(List<String> lineas) =>
      versos.length <= lineas.length &&
      _lineas.entries.every(
        (l) => l.key < lineas.length && lineas[l.key] == l.value,
      );

  /// Agrega un verso con las [lineas] que se conocen hasta ahora, de una
  /// respuesta que tendrá [largo].
  Respuesta seguir(List<String> lineas, int largo) => _agregar(
    lineas,
    destinoEnVivo(
      [for (final l in lineas) _cerebro.leer(l)!.palabraFinal],
      _destinos,
      largo,
    ),
    largo,
  );

  /// Completa los versos que faltan, con el turno del usuario ya terminado.
  Contestacion terminar(List<String> lineas, int largo) {
    if (_cerebro.hayCrisis(lineas.join(' ')) ||
        lineas.any(_cerebro.hayCrisis)) {
      return const Contestacion([
        Respuesta(texto: mensajeCrisis, crisis: true),
      ]);
    }
    // Sin nada dicho todavía, el esquema se copia entero.
    if (versos.isEmpty) {
      return _cerebro.contestar(lineas, _dicho, largo, _consigna);
    }
    while (versos.length < largo) {
      seguir(lineas, largo);
    }
    return _cerrar(lineas);
  }

  Contestacion _cerrar(List<String> lineas) =>
      Contestacion(versos, _cerebro._pintar(lineas, versos));

  Respuesta _agregar(List<String> lineas, int destino, int largo) {
    final i = versos.length;
    final motivo = switch (_consigna.modo) {
      Modo.concepto => _consigna.motivos.single,
      // Si en su línea no cupo un objeto, se intenta en la siguiente.
      Modo.objetos
          when _pendientes.isNotEmpty &&
              i * _consigna.motivos.length >=
                  (_consigna.motivos.length - _pendientes.length) * largo =>
        _pendientes.first,
      _ => null,
    };
    var verso = _cerebro.responder(lineas[destino], _dicho, motivo)!;
    // Si una palabra no tiene rima, se sigue con la de otra línea.
    for (final otra in lineas.reversed) {
      if (verso.rima != null) break;
      final intento = _cerebro.responder(otra, _dicho, motivo)!;
      if (intento.rima != null) verso = intento;
    }
    // Sin ninguna rima posible, el bot lo reconoce una sola vez y completa
    // sus líneas rimando con esa.
    if (verso.rima == null && versos.any((v) => v.rima == null)) {
      verso = _cerebro.responder('rima', _dicho, motivo)!;
    }
    versos.add(verso);
    _dicho.add(verso);
    _destinos.add(destino);
    _lineas[destino] = lineas[destino];
    _pendientes.remove(verso.motivo);
    return verso;
  }
}
