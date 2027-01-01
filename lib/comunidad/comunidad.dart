/// Las rimas que la gente comparte.
library;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../servidor/servidor.dart';

/// Quien publica. El nombre se puede repetir; el [id] no.
typedef Mc = ({String id, String nombre});

@immutable
class RimaPublicada {
  const RimaPublicada({
    required this.id,
    required this.autor,
    required this.texto,
    required this.delBot,
    this.mia = false,
    this.oculta = false,
  });

  final int id;
  final Mc autor;
  final String texto;
  final bool delBot;
  final bool mia;

  /// La reportaron varias personas y espera revisión. Solo la ve su autor.
  final bool oculta;
}

/// Por qué se reporta una rima. El nombre es el que guarda el servidor.
enum Motivo {
  odio('Insulta a un grupo de personas'),
  acoso('Amenaza o acosa a alguien'),
  sexual('Es contenido sexual'),
  datos('Muestra datos personales'),
  spam('Es publicidad o spam'),
  otro('Otro motivo');

  const Motivo(this.texto);

  final String texto;
}

/// El servidor no aceptó lo pedido, y [mensaje] le dice al usuario por qué.
class Rechazo implements Exception {
  const Rechazo(this.mensaje);

  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Todos los métodos lanzan [Rechazo] si algo sale mal.
abstract interface class Comunidad {
  static const porPagina = 20;
  static const maximo = 1000;

  /// Si este dispositivo ya aceptó las normas y puede publicar.
  bool get tieneCuenta;

  /// Las rimas de la más nueva a la más antigua, anteriores a [antesDe].
  Future<List<RimaPublicada>> leer({int? antesDe, bool mias = false});

  /// Acepta las normas y queda con [nombre], o lo cambia si ya tenía cuenta.
  Future<void> entrar(String nombre);
  Future<void> publicar(String texto, {required bool delBot});
  Future<void> borrar(int rima);
  Future<void> reportar(int rima, Motivo motivo);
  Future<List<Mc>> bloqueados();
  Future<void> bloquear(String mc);
  Future<void> desbloquear(String mc);

  /// Borra la cuenta y todo lo que publicó.
  Future<void> borrarCuenta();
}

class ComunidadEnLinea implements Comunidad {
  ComunidadEnLinea(this._servidor);

  final SupabaseClient _servidor;

  String? get _yo => _servidor.auth.currentUser?.id;

  @override
  bool get tieneCuenta => _yo != null;

  @override
  Future<List<RimaPublicada>> leer({int? antesDe, bool mias = false}) =>
      _pedir(() async {
        final yo = _yo;
        if (mias && yo == null) return const [];
        var pedido = _servidor
            .from('rimas')
            .select(
              'id, autor, texto, del_bot, oculta, mcs!rimas_autor_fkey(nombre)',
            );
        if (antesDe != null) pedido = pedido.lt('id', antesDe);
        if (mias) pedido = pedido.eq('autor', yo!);
        final filas = await pedido
            .order('id', ascending: false)
            .limit(Comunidad.porPagina);
        return [
          for (final f in filas)
            RimaPublicada(
              id: f['id'] as int,
              autor: (
                id: f['autor'] as String,
                nombre: f['mcs']['nombre'] as String,
              ),
              texto: f['texto'] as String,
              delBot: f['del_bot'] as bool,
              mia: f['autor'] == yo,
              oculta: f['oculta'] as bool,
            ),
        ];
      });

  @override
  Future<void> entrar(String nombre) => _pedir(() async {
    await abrirCuenta(_servidor);
    await _servidor.rpc<void>('entrar', params: {'nombre': nombre});
  });

  @override
  Future<void> publicar(String texto, {required bool delBot}) => _pedir(
    () => _servidor.from('rimas').insert({'texto': texto, 'del_bot': delBot}),
  );

  @override
  Future<void> borrar(int rima) =>
      _pedir(() => _servidor.from('rimas').delete().eq('id', rima));

  @override
  Future<void> reportar(int rima, Motivo motivo) => _pedir(() async {
    try {
      await _servidor.from('reportes').insert({
        'rima': rima,
        'motivo': motivo.name,
      });
    } on PostgrestException catch (e) {
      if (e.code != _repetido) rethrow;
    }
  });

  @override
  Future<List<Mc>> bloqueados() => _pedir(() async {
    if (_yo == null) return const [];
    final filas = await _servidor
        .from('bloqueos')
        .select('bloqueado, mcs!bloqueos_bloqueado_fkey(nombre)');
    return [
      for (final f in filas)
        (id: f['bloqueado'] as String, nombre: f['mcs']['nombre'] as String),
    ];
  });

  @override
  Future<void> bloquear(String mc) => _pedir(() async {
    try {
      await _servidor.from('bloqueos').insert({'bloqueado': mc});
    } on PostgrestException catch (e) {
      if (e.code != _repetido) rethrow;
    }
  });

  @override
  Future<void> desbloquear(String mc) =>
      _pedir(() => _servidor.from('bloqueos').delete().eq('bloqueado', mc));

  @override
  Future<void> borrarCuenta() => _pedir(() async {
    await _servidor.rpc<void>('borrar_cuenta');
    await _servidor.auth.signOut();
  });

  /// Lo que dice Postgres cuando la fila ya estaba.
  static const _repetido = '23505';

  static const _mensajes = {
    'vetada':
        'Tiene un insulto contra un grupo de personas, y eso no se publica '
        'aquí.',
    'enlace': 'No se publican enlaces, arrobas ni números de teléfono.',
    'repetida': 'Ya publicaste esta rima.',
    'larga': 'Es muy larga: el máximo son 16 líneas.',
    'limite': 'Ya publicaste diez rimas en una hora. Vuelve en un rato.',
    'suspendido': 'Tu cuenta no puede publicar.',
  };

  static Future<T> _pedir<T>(Future<T> Function() pedido) async {
    try {
      return await pedido();
    } on PostgrestException catch (e) {
      debugPrint('La comunidad rechazó el pedido: $e');
      throw Rechazo(
        _mensajes[e.message] ?? 'No se pudo completar. Prueba otra vez.',
      );
    } catch (e) {
      debugPrint('No se pudo hablar con la comunidad: $e');
      throw const Rechazo('No hay conexión con la comunidad. Prueba otra vez.');
    }
  }
}
