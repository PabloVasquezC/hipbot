/// Los formatos de batalla y cómo se separa en versos lo que tira el usuario.
library;

import 'dart:math';

import 'fonetica.dart';

/// Cuántas líneas tira cada uno por turno.
enum Formato {
  /// Las que quiera el usuario: el bot contesta con las mismas.
  libre('Libre', null),
  cuatro('4x4', 4),
  ocho('8x8', 8);

  const Formato(this.nombre, this.lineas);

  final String nombre;
  final int? lineas;
}

/// Una línea más larga que esto, en sílabas, es en realidad más de un verso.
const _versoLargo = 17;

/// Y si las mitades quedan más cortas que esto, no vale la pena cortarla.
const _versoCorto = 5;

/// Palabras que nunca cierran un verso, sin tildes.
const _enlaces = {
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
  return [for (final (i, t) in trozos.indexed) ..._cortar(t, partes[i])];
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
  return _cortar(trozos.join(' '), min(lineas, van), pausas: pausas);
}

/// Lo que demora el micrófono en entregar una palabra ya dicha, en compases. Se
/// mide con la primera del turno, que suele decirse apenas empieza.
double _atraso(List<double> llegadas) =>
    llegadas.isEmpty ? 0.2 : (llegadas.first - 0.13).clamp(0.05, 0.45);

/// Separa lo rapeado sobre la pista en [lineas] versos, uno por compás.
///
/// [llegadas] dice en qué compás del turno se oyó cada palabra. Las líneas que
/// ya se contestaron vienen en [fijas] y no se vuelven a repartir. Si el usuario
/// todavía rapea, [ahora] es el compás en que va y lo que siga a la última línea
/// queda afuera.
List<String> partirATiempo(
  String texto,
  List<double> llegadas,
  int lineas, {
  List<String> fijas = const [],
  double? ahora,
}) {
  final ps = [for (final l in lineasDe(texto)) ...l.split(RegExp(r'\s+'))];
  // El reconocimiento corrige palabras: se busca dónde quedó cada línea fija.
  var desde = 0;
  final salida = <String>[];
  for (final fija in fijas) {
    final suyas = fija.split(' ');
    var hasta = desde + suyas.length;
    for (final salto in const [0, -1, 1, -2, 2, -3, 3]) {
      final i = hasta + salto;
      if (i > desde && i <= ps.length && ps[i - 1] == suyas.last) {
        hasta = i;
        break;
      }
    }
    hasta = min(hasta, ps.length);
    // Si la última versión ya no la trae, vale lo que se contestó.
    salida.add(hasta > desde ? ps.sublist(desde, hasta).join(' ') : fija);
    desde = hasta;
  }
  final atraso = _atraso(llegadas);
  final resto = ps.sublist(desde);
  final faltan = min(lineas - fijas.length, resto.length);
  if (faltan < 1) return salida;
  double llega(int i) => i < llegadas.length
      ? llegadas[i]
      : llegadas.isEmpty
      ? lineas.toDouble()
      : llegadas.last;
  return [
    ...salida,
    ..._cortar(
      resto.join(' '),
      faltan,
      abierto: ahora != null,
      desfase: (palabra, verso) {
        final i = desde + palabra;
        final siguiente = i < ps.length ? llega(i) : ahora ?? lineas + atraso;
        return (llega(i - 1) + siguiente) / 2 - atraso - (fijas.length + verso);
      },
    ),
  ];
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

/// Corta [texto] en [n] versos parejos, buscando que terminen en rima o en una
/// de las [pausas], que son lugares de palabras.
///
/// [desfase] dice a cuántos compases de su lugar queda el corte número `verso`
/// si va tras esa cantidad de palabras. Un texto [abierto] puede dejar palabras
/// afuera: son del verso que sigue.
List<String> _cortar(
  String texto,
  int n, {
  Set<int> pausas = const {},
  bool abierto = false,
  double Function(int palabra, int verso)? desfase,
}) {
  final ps = texto.split(RegExp(r'\s+'));
  if (n == 1 && !abierto || ps.length < n) return [texto];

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

  final claves = [
    for (final p in ps)
      switch (palabras(p)) {
        [..., final ultima] when !_enlaces.contains(sinMarcas(ultima)) =>
          analizar(ultima).consonante,
        _ => null,
      },
  ];
  // Qué tan bien termina un verso en cada palabra.
  double cierre(int i) {
    var puntos = 0.0;
    if (RegExp(r'[,.;:!?]$').hasMatch(ps[i])) puntos += 12;
    if (pausas.contains(i)) puntos += 14;
    final clave = claves[i];
    if (clave == null) return puntos - 25;
    for (var j = 0; j < ps.length; j++) {
      final lejos = (hasta[j + 1] - hasta[i + 1]).abs();
      if (j != i &&
          claves[j] == clave &&
          lejos > ideal / 2 &&
          lejos < ideal * 2.6) {
        return puntos + 15;
      }
    }
    return puntos;
  }

  final cierres = [for (var i = 0; i < ps.length; i++) cierre(i)];

  // mejor[j]: puntos de cortar las primeras j palabras en k versos.
  var mejor = [
    0.0,
    for (var i = 0; i < ps.length; i++) double.negativeInfinity,
  ];
  final cortes = <List<int>>[];
  for (var k = 1; k <= n; k++) {
    final nuevo = List.filled(ps.length + 1, double.negativeInfinity);
    final desde = List.filled(ps.length + 1, 0);
    for (var j = k; j <= ps.length; j++) {
      for (var i = k - 1; i < j; i++) {
        final desvio = hasta[j] - hasta[i] - ideal;
        var puntos = mejor[i] + cierres[j - 1];
        if (desfase == null) {
          puntos -= desvio * desvio;
        } else {
          final d = desfase(j, k);
          puntos -= 60 * d * d + (abierto ? 0 : 0.6 * desvio * desvio);
        }
        if (puntos <= nuevo[j]) continue;
        nuevo[j] = puntos;
        desde[j] = i;
      }
    }
    mejor = nuevo;
    cortes.add(desde);
  }
  final versos = <String>[];
  var fin = ps.length;
  if (abierto) {
    for (var j = n; j < ps.length; j++) {
      if (mejor[j] > mejor[fin]) fin = j;
    }
  }
  for (final desde in cortes.reversed) {
    versos.add(ps.sublist(desde[fin], fin).join(' '));
    fin = desde[fin];
  }
  return versos.reversed.toList();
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
