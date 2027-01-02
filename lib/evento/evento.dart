/// Quién lleva la batalla y dónde ocurre. Son personajes y lugares inventados.
library;

import '../cerebro/estrofa.dart';
import '../cerebro/jurado.dart';

/// Presenta la batalla y anuncia el fallo.
const host = 'Lola Bulla';
const aspectoDeHost =
    'presentadora de sombrero, pelo largo y cadena de oro, con micrófono';

/// Pone la pista.
const dj = 'DJ Surco';

enum Lugar {
  club('El club', 'en el club', 'humo y dos focos'),
  plaza('La plaza', 'en la plaza', 'faroles, árboles y edificios de noche'),
  azotea('La azotea', 'en la azotea', 'ampolletas y la ciudad encendida'),
  anden('El andén', 'en el andén', 'un tren de metro detenido'),
  arena('La arena', 'en la arena', 'focos y graderías llenas');

  const Lugar(this.nombre, this.donde, this.aspecto);

  final String nombre;

  /// Para decirlo en una frase.
  final String donde;

  /// Cómo se ve, para quien usa lector de pantalla.
  final String aspecto;

  /// Su imagen, hecha con herramientas/crear_lugares.py. El club es solo el humo.
  String? get imagen => this == club ? null : 'assets/escena/lugar_$name.webp';
}

const _numeros = ['cero', 'una', 'dos', 'tres', 'cuatro', 'cinco', 'seis'];

/// Lo que dice el host antes de empezar.
String presentar({
  required String mc,
  required String rival,
  required Lugar lugar,
  required Formato formato,
  required int pasadas,
}) {
  final quien = mc.isEmpty ? 'tú' : mc;
  final reglas = formato == Formato.libre
      ? 'Formato libre'
      : '${formato.nombre} a ${_numeros.elementAtOrNull(pasadas) ?? pasadas} '
            '${pasadas == 1 ? 'pasada' : 'pasadas'}';
  return '¡Hoy se batalla ${lugar.donde}! De un lado, $quien; del otro, $rival. '
      '$reglas y deciden tres jueces. $dj, ¡suelta la pista!';
}

/// Cómo anuncia el resultado. [mc] es el nombre del usuario, o vacío.
String anunciar(Resultado v, {required String mc, required String rival}) {
  if (v.ganador == Voto.replica) {
    return '¡Réplica! Los jueces no se deciden: una pasada más y lo que vale es '
        'esa.';
  }
  final gano = v.ganador == Voto.usuario;
  final favor = v.votos(v.ganador);
  final contra = v.votos(gano ? Voto.rival : Voto.usuario);
  final como = favor == v.fallos.length
      ? 'Por decisión unánime'
      : 'Por ${_votos(favor)} contra ${contra == 0 ? 'ninguno' : _numero(contra)}';
  final quien = gano ? (mc.isEmpty ? 'ganas tú' : 'gana $mc') : 'gana $rival';
  return '$como, ¡$quien!';
}

String _numero(int n) => const ['cero', 'uno', 'dos', 'tres'][n];
String _votos(int n) => n == 1 ? 'un voto' : '${_numero(n)} votos';
