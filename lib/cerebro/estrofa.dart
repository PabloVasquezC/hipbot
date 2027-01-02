/// Los formatos de batalla y cómo se separa en versos lo que tira el usuario.
library;

import 'dart:math';

import 'fonetica.dart';

/// Cuántas líneas tira cada uno por turno.
enum Formato {
  /// Las que quiera el usuario: el bot contesta con las mismas.
  libre('Libre', 'Las líneas que quieras, sin final', null),
  cuatro('4x4', 'Cuatro líneas tú y cuatro el rival', 4),
  ocho('8x8', 'Ocho líneas tú y ocho el rival', 8);

  const Formato(this.nombre, this.resumen, this.lineas);

  final String nombre;
  final String resumen;
  final int? lineas;
}

/// Una línea más larga que esto, en sílabas, es en realidad más de un verso.
const _versoLargo = 17;

/// Y si las mitades quedan más cortas que esto, no vale la pena cortarla.
const _versoCorto = 5;

/// Palabras que nunca cierran un verso, sin tildes.
const enlaces = {
  'a', 'al', 'ante', 'aunque', 'como', 'con', 'cuando', 'de', 'del', 'desde',
  'donde', 'e', 'el', 'en', 'entre', 'es', 'esta', 'este', 'hasta', 'la',
  'las', 'le', 'les', 'lo', 'los', 'me', 'mi', 'mis', 'muy', 'ni', 'no',
  'nos', 'o', 'para', 'pero', 'por', 'porque', 'que', 'se', 'si', 'sin',
  'son',
  'soy',
  'su',
  'sus',
  'tan',
  'te',
  'tu',
  'tus',
  'un',
  'una',
  'y',
  'yo', //
};

/// Verbos que casi siempre piden algo después, sin tildes: cortar ahí deja la
/// frase colgando.
const _piden = {
  'tiene', 'tienen', 'tienes', 'tengo', 'tenia', 'hay', 'quiero', 'quiere',
  'quieres', 'quieren', 'puedo', 'puede', 'puedes', 'pueden', 'voy', 'va',
  'vas', 'van', 'estoy', 'estas', 'estan', 'eres', 'somos', 'fue', 'era', 'he',
  'ha', 'has', 'han', 'hemos', 'todo', 'cada', 'esa', 'ese', 'nuestro', //
};

/// Palabras que siguen la frase anterior, sin tildes: rara vez abren un verso.
const _siguen = {'de', 'del', 'al', 'a'};

/// Palabras con que suele empezar un verso, sin tildes.
const _abren = {
  'yo',
  'tu',
  'mi',
  'te',
  'me',
  'no',
  'si',
  'y',
  'pero',
  'por',
  'porque',
  'cuando',
  'vengo',
  'soy',
  'hoy',
  'aqui',
  'nunca',
  'ni',
  'que',
  'con', //
};

/// Las líneas de [texto] tal como están escritas.
List<String> lineasDe(String texto) => [
  for (final l in texto.split('\n'))
    if (palabras(l).isNotEmpty) l.trim(),
];

/// Separa [texto] en versos. Respeta los saltos de línea y corta lo que venga
/// de corrido, como lo que se dicta. Con [lineas] intenta llegar a ese número.
List<String> partirVersos(String texto, {int? lineas}) {
  final trozos = lineasDe(texto);
  if (lineas != null) {
    // Una pausa en medio de un verso deja trozos de más: se unen los cortos.
    while (trozos.length > lineas) {
      var corte = 0, menor = 1 << 30;
      for (var i = 0; i + 1 < trozos.length; i++) {
        final largo = metrica(trozos[i]) + metrica(trozos[i + 1]);
        if (largo < menor) (corte, menor) = (i, largo);
      }
      trozos[corte] = '${trozos[corte]} ${trozos.removeAt(corte + 1)}';
    }
  }
  final largos = [for (final t in trozos) metrica(t)];
  final partes = [for (final _ in trozos) 1];
  double porVerso(int i) => largos[i] / partes[i];
  while (trozos.isNotEmpty) {
    final total = partes.reduce((a, b) => a + b);
    if (lineas != null && total >= lineas) break;
    var i = 0;
    for (var j = 1; j < trozos.length; j++) {
      if (porVerso(j) > porVerso(i)) i = j;
    }
    final seguir = lineas == null
        ? porVerso(i) > _versoLargo
        : largos[i] / (partes[i] + 1) >= _versoCorto;
    if (!seguir) break;
    partes[i]++;
  }
  return [for (final (i, t) in trozos.indexed) ..._cortar(t, partes[i]).versos];
}

/// Separa en [lineas] versos lo que se rapeó hablando. Los renglones son
/// pausas: a veces cierran un verso y a veces solo son para tomar aire.
List<String> partirDictado(String texto, int lineas) {
  final trozos = lineasDe(texto);
  if (trozos.isEmpty) return const [];
  final pausas = <int>{};
  var van = 0;
  for (final t in trozos) {
    van += t.split(RegExp(r'\s+')).length;
    pausas.add(van - 1);
  }
  return _cortar(trozos.join(' '), min(lineas, van), pausas: pausas).versos;
}

/// Cómo va el usuario sobre la pista: cuándo entra, con la demora del micrófono, y
/// cuántos compases le toma cada línea. [castigo] son los puntos que pierde por
/// ser poco común.
typedef _Paso = ({double entra, double dura, double castigo});

typedef _Corte = ({List<String> versos, double puntos, _Paso paso});

const _Paso _aTiempo = (entra: 0, dura: 1, castigo: 0);

/// Los pasos posibles para quien parece haber entrado en [entrada]. Nadie rapea
/// como un metrónomo: se puede entrar tarde, o ir más lento que la pista.
List<_Paso> _pasos(double entrada) => [
  for (var e = -4; e <= 4; e++)
    if (entrada + 0.05 * e > 0)
      for (var d = -3; d <= 4; d++)
        (
          entra: entrada + 0.05 * e,
          dura: 1 + 0.05 * d,
          castigo: 1.5 * e * e + 3.75 * d * d,
        ),
];

/// Separa lo rapeado sobre la pista en [lineas] versos, cerca de un compás cada
/// uno. [llegadas] dice en qué compás del turno se oyó cada palabra.
List<String> partirATiempo(String texto, List<double> llegadas, int lineas) =>
    _partir(texto, llegadas, lineas).versos;

/// Las líneas que ya completó el usuario cuando va en el compás [ahora], y
/// cuántas de las primeras se pueden contestar sin miedo a que cambien.
({List<String> lineas, int seguras}) lineasEnVivo(
  String texto,
  List<double> llegadas,
  double ahora,
) {
  final van = _completas(llegadas, ahora);
  if (van < 1) return (lineas: const [], seguras: 0);
  final corte = _partir(texto, llegadas, van, ahora: ahora);
  if (corte.versos.length < van) return (lineas: corte.versos, seguras: 0);
  var palabra = 0, seguras = 0;
  for (final (i, v) in corte.versos.indexed) {
    palabra += v.split(' ').length;
    // Es segura si terminar esa línea en cualquier otra palabra suena peor.
    final otro = _partir(
      texto,
      llegadas,
      van,
      ahora: ahora,
      veto: (i + 1, palabra),
    );
    if (corte.puntos - otro.puntos < 10) break;
    seguras++;
  }
  return (lineas: corte.versos, seguras: seguras);
}

/// En qué compás terminará el usuario su línea número [lineas], si sigue como va
/// en [ahora].
double terminara(
  String texto,
  List<double> llegadas,
  int lineas,
  double ahora,
) {
  if (llegadas.isEmpty) return lineas.toDouble();
  final van = _completas(llegadas, ahora).clamp(1, lineas);
  final paso = _partir(texto, llegadas, van, ahora: ahora).paso;
  // La voz termina antes: ese corte trae la demora del micrófono y el respiro.
  return paso.entra + lineas * paso.dura - 0.3;
}

/// Cuándo empezó el usuario, con la demora del micrófono. La primera palabra
/// suele decirse apenas empieza.
double _entrada(List<double> llegadas) =>
    llegadas.isEmpty ? 0.2 : (llegadas.first - 0.13).clamp(0.05, 1.5);

int _completas(List<double> llegadas, double ahora) =>
    llegadas.isEmpty ? 0 : (ahora - _entrada(llegadas) + 0.1).floor();

/// Con [ahora], el usuario todavía rapea y lo que siga a la última línea queda
/// afuera. [veto] es un corte prohibido, ver [_cortar].
_Corte _partir(
  String texto,
  List<double> llegadas,
  int lineas, {
  double? ahora,
  (int, int)? veto,
}) {
  final ps = [for (final l in lineasDe(texto)) ...l.split(RegExp(r'\s+'))];
  if (ps.isEmpty || lineas < 1) {
    return (versos: const [], puntos: 0, paso: _aTiempo);
  }
  double llega(int i) => i < llegadas.length
      ? llegadas[i]
      : llegadas.isEmpty
      ? lineas.toDouble()
      : llegadas.last;
  return _cortar(
    ps.join(' '),
    min(lineas, ps.length),
    abierto: ahora != null,
    veto: veto,
    pasos: _pasos(_entrada(llegadas)),
    respiros: [
      for (var i = 1; i <= ps.length; i++)
        i < ps.length
            ? (llega(i - 1), llega(i))
            // Tras la última palabra no hay otra que diga dónde terminó.
            : ahora == null
            ? null
            : (llega(i - 1), max(ahora, llega(i - 1))),
    ],
  );
}

/// Cuántos versos se rapearon en formato libre. Con la pista cada uno ocupa un
/// compás, así que cuenta los [compases] que pasaron entre la primera y la
/// última palabra; sin pista es null y quedan las pausas y las sílabas.
int contarVersos(String texto, double? compases) {
  final trozos = lineasDe(texto);
  final silabas = trozos.fold(0, (n, t) => n + metrica(t));
  // Entre la rima de un verso y el comienzo del otro hay un respiro.
  final porTiempo = compases == null ? 0 : (compases + 0.35).round();
  final cuenta = [
    porTiempo,
    trozos.length,
    (silabas / _versoLargo).ceil(),
  ].reduce(max);
  return max(1, min(cuenta, silabas ~/ _versoCorto));
}

/// Qué tan bien termina un verso en la palabra [i] de [ps]: suma si rima con otro
/// final cercano o si hay un signo, y resta si la frase queda colgando. [hasta]
/// son las sílabas que van antes de cada palabra, e [ideal] las de un verso.
double cierreDeVerso(List<String> ps, int i, List<int> hasta, double ideal) {
  String limpia(String p) => sinMarcas(palabras(p).lastOrNull ?? '');
  var puntos = 0.0;
  if (RegExp(r'[,.;:!?]$').hasMatch(ps[i])) puntos += 12;
  final suya = limpia(ps[i]);
  if (suya.isEmpty || enlaces.contains(suya)) return puntos - 25;
  if (_piden.contains(suya)) puntos -= 10;
  if (i + 1 < ps.length) {
    final sigue = limpia(ps[i + 1]);
    if (_siguen.contains(sigue)) puntos -= 8;
    if (_abren.contains(sigue)) puntos += 2;
  }
  final sonido = analizar(palabras(ps[i]).last);
  var rima = 0.0;
  for (var j = 0; j < ps.length; j++) {
    final lejos = (hasta[j + 1] - hasta[i + 1]).abs();
    if (j == i || lejos <= ideal / 2 || lejos >= ideal * 2.6) continue;
    final otra = limpia(ps[j]);
    if (otra.isEmpty || otra == suya || enlaces.contains(otra)) continue;
    final suena = analizar(palabras(ps[j]).last);
    if (suena.consonante == sonido.consonante) return puntos + 15;
    if (suena.asonante == sonido.asonante) rima = 5;
  }
  return puntos + rima;
}

/// Corta [texto] en [n] versos parejos, buscando que terminen en rima o en una
/// de las [pausas], que son lugares de palabras.
///
/// Sobre la pista, [respiros] dice en qué compás llegó cada palabra y la que
/// sigue. Se prueba cada uno de los [pasos] y queda el que mejor explica las
/// rimas y los silencios. Un texto [abierto] puede dejar palabras afuera: son del
/// verso que sigue. Con un [veto], ese verso no puede terminar tras esa cantidad
/// de palabras.
_Corte _cortar(
  String texto,
  int n, {
  Set<int> pausas = const {},
  bool abierto = false,
  List<_Paso> pasos = const [_aTiempo],
  List<(double, double)?>? respiros,
  (int, int)? veto,
}) {
  final ps = texto.split(RegExp(r'\s+'));
  if (n == 1 && !abierto || ps.length < n) {
    return (versos: [texto], puntos: 0, paso: pasos.first);
  }

  // Las sílabas que van hasta cada palabra.
  final hasta = [0];
  for (final p in ps) {
    var silabas = 0;
    for (final q in palabras(p)) {
      silabas += analizar(q).silabas.length;
    }
    hasta.add(hasta.last + silabas);
  }
  final ideal = hasta.last / n;

  // Qué tan bien termina un verso en cada palabra.
  double cierre(int i) {
    var puntos = cierreDeVerso(ps, i, hasta, ideal);
    if (pausas.contains(i)) puntos += 14;
    if (respiros?[i] case (final llega, final sigue) when i + 1 < ps.length) {
      puntos += 15 * min(0.4, sigue - llega);
    }
    return puntos;
  }

  final cierres = [for (var i = 0; i < ps.length; i++) cierre(i)];

  // Cuánto pesa que los versos queden parejos.
  final parejo = abierto && respiros != null ? 0 : 1;
  var record = double.negativeInfinity;
  var suyo = pasos.first;
  var versos = <String>[];
  for (final paso in pasos) {
    // mejor[j]: puntos de cortar las primeras j palabras en k versos.
    var mejor = [
      0.0,
      for (var i = 0; i < ps.length; i++) double.negativeInfinity,
    ];
    final cortes = <List<int>>[];
    for (var k = 1; k <= n; k++) {
      final toca = paso.entra + k * paso.dura;
      final nuevo = List.filled(ps.length + 1, double.negativeInfinity);
      final desde = List.filled(ps.length + 1, 0);
      for (var j = k; j <= ps.length; j++) {
        if (veto == (k, j)) continue;
        var suyos = cierres[j - 1];
        if (respiros?[j - 1] case (final llega, final sigue)) {
          final lejos = (llega + sigue) / 2 - toca;
          suyos -= 60 * lejos * lejos;
        }
        for (var i = k - 1; i < j; i++) {
          final desvio = hasta[j] - hasta[i] - ideal;
          final puntos = mejor[i] + suyos - parejo * desvio * desvio;
          if (puntos <= nuevo[j]) continue;
          nuevo[j] = puntos;
          desde[j] = i;
        }
      }
      mejor = nuevo;
      cortes.add(desde);
    }
    var fin = ps.length;
    if (abierto) {
      for (var j = n; j < ps.length; j++) {
        if (mejor[j] > mejor[fin]) fin = j;
      }
    }
    final puntos = mejor[fin] - paso.castigo;
    if (puntos <= record) continue;
    record = puntos;
    suyo = paso;
    versos = [];
    for (final desde in cortes.reversed) {
      versos.add(ps.sublist(desde[fin], fin).join(' '));
      fin = desde[fin];
    }
  }
  return (versos: versos.reversed.toList(), puntos: record, paso: suyo);
}

/// A qué línea del usuario le rima cada una de las [largo] líneas del bot.
///
/// Se copia su esquema: si rimó AABB o ABAB, el bot también. Una línea suelta
/// toma la rima de su vecina, para que en la respuesta nada quede sin pareja.
List<int> esquema(List<String> finales, int largo) {
  final n = finales.length;
  bool riman(int a, int b) =>
      finales[a] == finales[b] || tipoDeRima(finales[a], finales[b]) != null;
  bool suelta(int i) =>
      ![for (var j = 0; j < n; j++) j].any((j) => j != i && riman(i, j));

  int destino(int i) {
    if (n == 1 || !suelta(i)) return i;
    final vecina = i.isOdd
        ? i - 1
        : i + 1 < n
        ? i + 1
        : i - 1;
    // De dos sueltas manda la segunda, que es la que cierra.
    return suelta(vecina) ? max(i, vecina) : vecina;
  }

  return [for (var i = 0; i < largo; i++) destino(min(i, n - 1))];
}

/// A qué línea le rima el verso que sigue a [previos], cuando el usuario todavía
/// rapea y solo se conocen los [finales] de sus primeras líneas. [previos] son
/// los destinos de los versos que ya se eligieron, y [largo] cuántos serán.
///
/// Copia su esquema como [esquema], pero no puede cambiar lo ya elegido: a un
/// verso que quedó sin pareja se la da el siguiente que esté libre.
int destinoEnVivo(List<String> finales, List<int> previos, int largo) {
  final i = min(previos.length, finales.length - 1);
  bool riman(int a, int b) =>
      finales[a] == finales[b] || tipoDeRima(finales[a], finales[b]) != null;
  for (var j = 0; j < finales.length; j++) {
    if (j != i && riman(i, j)) return i;
  }
  for (var v = previos.length - 1; v >= 0; v--) {
    final suya = previos[v];
    final conPareja = [
      for (var w = 0; w < previos.length; w++)
        if (w != v) previos[w],
      for (var k = previos.length; k < finales.length; k++) k,
    ].any((d) => d == suya || riman(d, suya));
    if (!conPareja) return suya;
  }
  final cierra = previos.isNotEmpty && previos.length == largo - 1;
  return cierra ? previos.last : i;
}
