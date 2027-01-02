/// El sonido de la batalla: la pista, la voz del rival y el oído que entiende al
/// usuario. La web usa el navegador directamente y los teléfonos, plugins.
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Widget;

import 'pistas.dart';
import 'rivales.dart';
import 'tempo.dart';
import 'voz_nativa.dart' if (dart.library.js_interop) 'voz_web.dart';

/// Por qué no se pudo escuchar al usuario.
enum Falla {
  permiso(
    'No tengo permiso para usar el micrófono. Actívalo y vuelve a tocar.',
  ),
  microfono('No encuentro un micrófono en este dispositivo.'),
  servicio(
    'El reconocimiento de voz no responde. Revisa tu conexión o escribe '
    'tu verso.',
  );

  const Falla(this.mensaje);

  final String mensaje;
}

class FallaDeVoz implements Exception {
  const FallaDeVoz(this.falla);

  final Falla falla;
}

/// Los segundos que se han oído desde un golpe de la pista; negativos si todavía
/// no llega. Sigue al audio de verdad: descuenta lo que demora en salir
/// por el parlante o los audífonos, y si el audio se detiene, se detiene.
typedef Pulso = double Function();

abstract class Voz {
  factory Voz() => crearVoz();

  /// Falso si el navegador no trae reconocimiento de voz.
  bool get puedeEscuchar;

  /// Pone [pista] a sonar en bucle, siempre al mismo volumen. En la web hay que
  /// llamarla al tocar algo, porque el navegador no deja sonar nada antes. Si ya
  /// suena y solo le cambió el ritmo o la velocidad, la ajusta sin cortarla.
  ///
  /// Falso si no pudo: un video de YouTube puede exigir que toquen su play.
  Future<bool> sonarPista(Pista pista);
  void pararPista();

  /// El segundo de la pista que se está oyendo, o null si no suena.
  double? get avance;

  /// Lleva el video que suena unos [segundos] más adelante. Falso si no puede o
  /// si no queda tanto.
  bool saltar(double segundos);

  /// Si el usuario puede scratchear.
  bool get puedeScratchear;

  /// La mano cae sobre el vinilo que suena. La pista sigue corriendo callada, así
  /// que al [soltar] vuelve a tiempo. Falso si no hay nada que agarrar.
  bool agarrar();

  /// La mano lleva el vinilo a [segundos] de donde lo agarró.
  void girar(double segundos);
  void soltar();

  /// Marca con baquetas cada golpe de la pista, más agudo en el uno.
  set marcarGolpes(bool valor);
  bool get puedeMarcarGolpes;

  /// Oye una grabación del usuario para buscarle el ritmo. Null si no la puede
  /// abrir: en los teléfonos el ritmo lo marca el usuario.
  Future<Huella?> leerPista(Uint8List bytes);

  /// Guarda en el dispositivo la grabación de la pista [id].
  Future<void> guardarPista(String id, Uint8List bytes);

  /// Borra las grabaciones guardadas, menos las de [ids].
  Future<void> conservarPistas(Set<String> ids);

  /// Si puede usar videos de YouTube, con su reproductor oficial.
  bool get puedeYoutube;

  /// El reproductor de [pista], que tiene que verse mientras suena.
  Widget? video(Pista pista);

  /// Cómo se llama el video, cuando ya cargó.
  String? get tituloDelVideo;

  /// Va pidiendo la voz de la cuenta, para que esté lista al empezar.
  void preparar(Rival rival, Pista pista);

  /// [rival] cuenta «tres, dos, uno» en los tiempos 2, 3 y 4 del compás
  /// siguiente, con un golpe de baquetas en cada tiempo. Termina al dejarla programada, y
  /// devuelve el [Pulso] que dice por dónde va lo que se oye.
  Future<Pulso> contar(Rival rival, Pista pista);

  /// Va pidiendo la voz de los [versos] que [rival] rapeará después, en orden. Lo
  /// que se había adelantado y aún no se pide deja de hacer falta.
  void adelantar(List<String> versos, Rival rival);

  /// [rival] rapea un verso por compás, a tiempo con la pista si está sonando.
  /// Entra en el primer compás que pueda, pero no antes de [faltan] segundos.
  /// [verso] entrega cada uno cuando esté listo, y null al terminar.
  /// [alEmpezar] avisa que ya entró.
  ///
  /// Termina un poco antes de cerrar el último, para que alcance a abrirse el
  /// micrófono. El [Pulso] que devuelve está en cero en el compás siguiente, y
  /// el de [alEmpezar], en el primero del rival.
  Future<Pulso> rapear(
    Future<String?> Function(int i) verso,
    Rival rival,
    Pista pista, {
    double faltan = 0,
    void Function(Pulso pulso)? alEmpezar,
  });

  /// Dice [texto] con la voz del dispositivo, sin ritmo. Termina cuando se
  /// calla, y si no hay voz termina igual.
  Future<void> decir(String texto);

  /// Escucha un turno. [conReloj] espera a [cerrarVerso], haya o no silencio;
  /// si no, lo cierra la primera pausa larga. Nada cuenta hasta [tuTurno], así
  /// el micrófono puede abrirse durante la cuenta. [alAbrir] avisa que ya oye,
  /// que la primera vez es después de que el usuario da permiso. [recien] es lo
  /// que sonó justo antes del turno, por si el micrófono lo alcanza a oír.
  ///
  /// Lo que se dijo entre pausas cortas va en renglones aparte. Devuelve null
  /// si no oyó nada y lanza [FallaDeVoz] si no pudo escuchar. En la web hay que
  /// llamarla al tocar algo, la primera vez.
  Future<String?> escuchar(
    void Function(String parcial) alOir, {
    required bool conReloj,
    String recien = '',
    void Function()? alAbrir,
  });

  /// Empieza el turno del usuario: lo oído hasta ahora era la cuenta o el rival.
  void tuTurno();

  /// Da el turno por terminado sin esperar la pausa.
  void cerrarVerso();

  /// Corta al rival y deja de escuchar. La pista sigue.
  void callar();
}

/// Tope para una frase, por si el motor de voz nunca avisa que terminó.
Duration topeAlDecir(String texto) =>
    Duration(milliseconds: 4000 + 130 * texto.length);

/// Si nadie habla en este tiempo, se deja de escuchar.
const esperaSinVoz = Duration(seconds: 12);

/// El silencio que cierra un turno sin reloj.
const pausaDeCierre = Duration(milliseconds: 1800);

/// Al cerrar el turno, cuánto se espera a que el reconocimiento entregue las
/// últimas palabras: siempre va un poco atrás de la voz.
const esperaFinal = Duration(milliseconds: 1200);

const _deCuenta = {'3', 'tres', '2', 'dos', '1', 'uno', '321', '32', '21'};

/// Lo que dijo el usuario en [oido], sin lo que el micrófono alcanzó a oír antes
/// de su turno: [antes], y el «¡tiempo!» de la cuenta o el final de [recien], que
/// es lo último que dijo el rival.
String sinCuenta(String oido, [String antes = '', String recien = '']) {
  final suyas = RegExp(r'\S+').allMatches(oido).toList();
  String limpia(Match m) =>
      m[0]!.toLowerCase().replaceAll(RegExp(r'[^\wáéíóúüñ]'), '');
  // El reconocimiento va atrasado: el final de la cuenta llega después.
  final previas = RegExp(r'\S+').allMatches(antes).length;
  var fuera = min(previas, suyas.length);
  for (var i = 0; i < suyas.length && i < previas + 4; i++) {
    final palabra = limpia(suyas[i]);
    if (palabra == 'tiempo') {
      fuera = max(fuera, i + 1);
      break;
    }
    if (i >= previas && !_deCuenta.contains(palabra)) break;
  }
  final cola = [for (final m in RegExp(r'\S+').allMatches(recien)) limpia(m)];
  for (var n = min(cola.length, suyas.length - fuera); n > 0; n--) {
    final dichas = [for (final m in suyas.skip(fuera).take(n)) limpia(m)];
    if (dichas.join(' ') != cola.skip(cola.length - n).join(' ')) continue;
    fuera += n;
    break;
  }
  return fuera < suyas.length ? oido.substring(suyas[fuera].start) : '';
}

/// Lo que dijo el usuario en [oido], sin el comienzo del verso del [rival] que el
/// micrófono alcanzó a oír al final. Puede haberlo entendido a medias.
String sinRival(String oido, String rival) {
  List<String> limpias(String texto) => [
    for (final m in RegExp(r'\S+').allMatches(texto))
      m[0]!.toLowerCase().replaceAll(RegExp(r'[^\wáéíóúüñ]'), ''),
  ];
  final suyas = RegExp(r'\S+').allMatches(oido).toList();
  final dichas = limpias(oido), ajenas = limpias(rival);
  // En ese rato no caben más palabras.
  for (var n = min(5, min(dichas.length - 1, ajenas.length)); n > 0; n--) {
    final a = dichas.sublist(dichas.length - n).join();
    final b = ajenas.take(n).join();
    if (_distancia(a, b) > 0.3 * max(a.length, b.length)) continue;
    return oido.substring(0, suyas[suyas.length - n].start).trimRight();
  }
  return oido;
}

/// Cuántas letras hay que cambiar para ir de [a] a [b].
int _distancia(String a, String b) {
  var fila = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final nueva = [i];
    for (var j = 1; j <= b.length; j++) {
      nueva.add(
        min(
          min(nueva[j - 1], fila[j]) + 1,
          fila[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
        ),
      );
    }
    fila = nueva;
  }
  return fila.last;
}

/// Une en renglones lo que el micrófono entregó por partes. Chrome en Android
/// repite en cada parte lo anterior: ahí queda solo la última versión.
String unirPartes(Iterable<String> partes) {
  final salida = <String>[];
  for (final parte in partes) {
    final texto = parte.trim();
    if (texto.isEmpty) continue;
    if (salida.isNotEmpty &&
        '$texto '.toLowerCase().startsWith('${salida.last} '.toLowerCase())) {
      salida.removeLast();
    }
    salida.add(texto);
  }
  return salida.join('\n');
}

/// Los acentos preferidos para la voz del dispositivo, del más cercano al más lejano.
const _acentos = ['es-419', 'es-us', 'es-mx', 'es-cl', 'es-co', 'es-ar', 'es'];

/// Elige la voz en español más latinoamericana, según el idioma de cada una.
T? elegirVoz<T>(Iterable<T> voces, String Function(T) idioma) {
  for (final acento in _acentos) {
    for (final v in voces) {
      final suyo = idioma(v).toLowerCase().replaceAll('_', '-');
      if (suyo.startsWith(acento)) return v;
    }
  }
  return null;
}
