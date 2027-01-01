/// Las hojas para publicar en la comunidad y aceptar sus normas.
library;

import 'package:material_ui/material_ui.dart';

import '../cerebro/estrofa.dart';
import '../comunidad/comunidad.dart';
import '../comunidad/normas.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import 'pagina.dart';

Future<T?> _abrirHoja<T>(BuildContext context, Widget hoja) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colores.de(context).tarjeta,
      builder: (_) => hoja,
    );

/// Se asegura de que el usuario tenga cuenta. Si no, le muestra las normas y le
/// pide un nombre. Devuelve si quedó con cuenta.
Future<bool> asegurarCuenta(
  BuildContext context,
  Comunidad comunidad,
  Perfil perfil,
) async =>
    comunidad.tieneCuenta ||
    (await _abrirHoja<bool>(context, _Entrar(comunidad, perfil)) ?? false);

/// Publica una [rima] guardada, o una que se escribe en el momento. Devuelve si
/// se publicó.
Future<bool> publicarRima(
  BuildContext context,
  Comunidad comunidad,
  Perfil perfil, {
  RimaGuardada? rima,
}) async {
  if (!await asegurarCuenta(context, comunidad, perfil)) return false;
  if (!context.mounted) return false;
  return await _abrirHoja<bool>(context, _Publicar(comunidad, perfil, rima)) ??
      false;
}

Future<void> verNormas(BuildContext context) => _abrirHoja<void>(
  context,
  const _Hoja(titulo: 'Normas de la comunidad', hijos: [_Normas()]),
);

class _Hoja extends StatelessWidget {
  const _Hoja({required this.titulo, required this.hijos});

  final String titulo;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: titular(Colores.de(context).tinta, 24)),
          const SizedBox(height: 14),
          ...hijos,
        ],
      ),
    ),
  );
}

class _Normas extends StatelessWidget {
  const _Normas();

  @override
  Widget build(BuildContext context) {
    final cuerpo = TextStyle(
      fontSize: 16,
      height: 1.4,
      color: Colores.de(context).tinta,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final (titulo, texto) in normas)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$titulo ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: texto),
              ],
            ),
            style: cuerpo,
          ),
        Text(avisoDeNormas, style: cuerpo),
      ],
    );
  }
}

/// Lo común de las hojas que mandan algo: esperar, y mostrar el rechazo.
mixin _Envio<T extends StatefulWidget> on State<T> {
  var _enviando = false;
  String? _rechazo;

  Future<void> _enviar(Future<void> Function() pedido) async {
    setState(() {
      _enviando = true;
      _rechazo = null;
    });
    try {
      await pedido();
      if (mounted) Navigator.of(context).pop(true);
    } on Rechazo catch (e) {
      if (mounted) setState(() => _rechazo = e.mensaje);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  List<Widget> _pie(String accion, VoidCallback? alTocar) => [
    if (_rechazo case final rechazo?) ...[
      const SizedBox(height: 12),
      Veredicto(bien: false, texto: rechazo),
    ],
    const SizedBox(height: 16),
    FilledButton(
      onPressed: _enviando ? null : alTocar,
      style: botonLleno(Colores.de(context)),
      child: Text(_enviando ? 'Enviando…' : accion),
    ),
  ];
}

class _Entrar extends StatefulWidget {
  const _Entrar(this.comunidad, this.perfil);

  final Comunidad comunidad;
  final Perfil perfil;

  @override
  State<_Entrar> createState() => _EntrarState();
}

class _EntrarState extends State<_Entrar> with _Envio {
  late final _campo = TextEditingController(text: widget.perfil.nombre);

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _aceptar() => _enviar(() async {
    final nombre = _campo.text.trim();
    await widget.comunidad.entrar(nombre);
    widget.perfil.nombre = nombre;
  });

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return _Hoja(
      titulo: 'Antes de entrar a la comunidad',
      hijos: [
        const _Normas(),
        const SizedBox(height: 18),
        TextField(
          controller: _campo,
          maxLength: 20,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          style: TextStyle(fontSize: 17, color: c.tinta),
          cursorColor: c.rima,
          decoration: decorarCampo(c, etiqueta: 'Nombre de MC'),
        ),
        ..._pie(
          'Aceptar las normas y seguir',
          _campo.text.trim().isEmpty ? null : _aceptar,
        ),
      ],
    );
  }
}

class _Publicar extends StatefulWidget {
  const _Publicar(this.comunidad, this.perfil, this.rima);

  final Comunidad comunidad;
  final Perfil perfil;

  /// La que se publica tal cual, o null para escribirla.
  final RimaGuardada? rima;

  @override
  State<_Publicar> createState() => _PublicarState();
}

class _PublicarState extends State<_Publicar> with _Envio {
  late final _campo = TextEditingController(text: widget.rima?.texto);

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _mandar() => _enviar(() async {
    // El nombre pudo cambiar en el perfil desde la última vez.
    final nombre = widget.perfil.nombre;
    if (nombre.isNotEmpty) await widget.comunidad.entrar(nombre);
    await widget.comunidad.publicar(
      lineasDe(_campo.text).join('\n'),
      delBot: widget.rima?.delBot ?? false,
    );
  });

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return _Hoja(
      titulo: widget.rima == null
          ? 'Publicar una rima'
          : '¿Publicar esta rima?',
      hijos: [
        if (widget.rima case final rima?)
          Text(
            rima.texto,
            style: TextStyle(
              fontSize: 18,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: c.tinta,
            ),
          )
        else
          TextField(
            controller: _campo,
            autofocus: true,
            maxLength: Comunidad.maximo,
            minLines: 4,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: 17, color: c.tinta),
            cursorColor: c.rima,
            decoration: decorarCampo(
              c,
              etiqueta: 'Tu rima',
              ejemplo: 'Un verso por renglón',
            ).copyWith(alignLabelWithHint: true),
          ),
        ..._pie('Publicar', lineasDe(_campo.text).isEmpty ? null : _mandar),
      ],
    );
  }
}
