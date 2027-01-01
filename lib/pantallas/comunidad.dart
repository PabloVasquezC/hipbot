import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cerebro/estrofa.dart';
import '../cerebro/fonetica.dart';
import '../cerebro/rimario.dart';
import '../comunidad/comunidad.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';
import '../widgets/publicar.dart';
import '../widgets/verso.dart';

void _avisar(BuildContext context, String texto) =>
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(texto),
          behavior: SnackBarBehavior.floating,
          persist: false,
        ),
      );

/// Lo que comparte la gente, con lo necesario para publicar y para cuidarse.
class PantallaComunidad extends StatefulWidget {
  const PantallaComunidad({
    super.key,
    required this.comunidad,
    required this.perfil,
    required this.tildar,
  });

  final Comunidad comunidad;
  final Perfil perfil;
  final Tildar tildar;

  @override
  State<PantallaComunidad> createState() => _PantallaComunidadState();
}

class _PantallaComunidadState extends State<PantallaComunidad> {
  var _mias = false;
  var _rimas = <RimaPublicada>[];
  var _bloqueados = const <Mc>[];
  var _cargando = false;
  var _hayMas = false;
  String? _error;

  /// Sube con cada carga desde cero: lo que llegue de una anterior se descarta.
  var _vuelta = 0;

  Comunidad get _comunidad => widget.comunidad;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar({bool mas = false}) async {
    final vuelta = mas ? _vuelta : ++_vuelta;
    setState(() {
      _cargando = true;
      _error = null;
      if (!mas) _rimas = [];
    });
    try {
      final (rimas, bloqueados) = await (
        _comunidad.leer(antesDe: mas ? _rimas.last.id : null, mias: _mias),
        mas ? Future.value(_bloqueados) : _comunidad.bloqueados(),
      ).wait;
      if (!mounted || vuelta != _vuelta) return;
      setState(() {
        _rimas = [..._rimas, ...rimas];
        _bloqueados = bloqueados;
        _hayMas = rimas.length == Comunidad.porPagina;
        _cargando = false;
      });
    } on ParallelWaitError {
      if (!mounted || vuelta != _vuelta) return;
      setState(() {
        _cargando = false;
        _error = 'No se pudo leer la comunidad.';
      });
    }
  }

  /// Hace [pedido] y avisa cómo salió. Devuelve si salió bien.
  Future<bool> _hacer(Future<void> Function() pedido, String listo) async {
    try {
      await pedido();
      if (mounted) _avisar(context, listo);
      return true;
    } on Rechazo catch (e) {
      if (mounted) _avisar(context, e.mensaje);
      return false;
    }
  }

  Future<void> _publicar() async {
    final publico = await publicarRima(context, _comunidad, widget.perfil);
    if (publico && mounted) await _cargar();
  }

  Future<void> _borrar(RimaPublicada r) async {
    if (!await _confirmar(
      '¿Borrar esta rima?',
      'Deja de verse en la comunidad. No se puede deshacer.',
      'Borrar',
    )) {
      return;
    }
    if (await _hacer(() => _comunidad.borrar(r.id), 'Rima borrada') &&
        mounted) {
      setState(() => _rimas.remove(r));
    }
  }

  Future<void> _reportar(RimaPublicada r) async {
    final motivo = await showDialog<Motivo>(
      context: context,
      builder: (context) => SimpleDialog(
        backgroundColor: Colores.de(context).tarjeta,
        title: const Text('¿Por qué la reportas?'),
        children: [
          for (final m in Motivo.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(m),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Text(m.texto, style: const TextStyle(fontSize: 16)),
            ),
        ],
      ),
    );
    if (motivo == null || !mounted) return;
    if (!await asegurarCuenta(context, _comunidad, widget.perfil)) return;
    if (await _hacer(
          () => _comunidad.reportar(r.id, motivo),
          'Gracias. Ya no la verás aquí.',
        ) &&
        mounted) {
      setState(() => _rimas.remove(r));
    }
  }

  Future<void> _bloquear(Mc mc) async {
    if (!await asegurarCuenta(context, _comunidad, widget.perfil)) return;
    if (await _hacer(
          () => _comunidad.bloquear(mc.id),
          'Ya no verás rimas de ${mc.nombre}',
        ) &&
        mounted) {
      setState(() {
        _rimas.removeWhere((r) => r.autor.id == mc.id);
        _bloqueados = [..._bloqueados, mc];
      });
    }
  }

  Future<void> _desbloquear(Mc mc) async {
    if (await _hacer(
          () => _comunidad.desbloquear(mc.id),
          'Vuelves a ver a ${mc.nombre}',
        ) &&
        mounted) {
      await _cargar();
    }
  }

  Future<void> _borrarCuenta() async {
    if (!await _confirmar(
      '¿Borrar tu cuenta de la comunidad?',
      'Se borra todo lo que publicaste. Tu perfil de este dispositivo queda '
          'igual. No se puede deshacer.',
      'Borrar cuenta',
    )) {
      return;
    }
    if (await _hacer(_comunidad.borrarCuenta, 'Cuenta borrada') && mounted) {
      _mias = false;
      await _cargar();
    }
  }

  Future<bool> _confirmar(String titulo, String texto, String accion) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) {
          final c = Colores.de(context);
          return AlertDialog(
            backgroundColor: c.tarjeta,
            title: Text(titulo),
            content: Text(texto),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: TextButton.styleFrom(foregroundColor: c.rima),
                child: Text(accion),
              ),
            ],
          );
        },
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final cuerpo = TextStyle(fontSize: 16, height: 1.4, color: c.tinta);
    final sinRelleno = botonTexto(c)
        .copyWith(padding: const WidgetStatePropertyAll(EdgeInsets.zero));
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: fondoDeBarra(c),
        foregroundColor: c.tinta,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Volver a Mi perfil',
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: _cargando ? null : _cargar,
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Pagina(
        figura: const Objeto('perfil'),
        cabeza: [
          const SizedBox(height: 64),
          Semantics(
            header: true,
            child: Text('Comunidad', style: titular(c.tinta, 48)),
          ),
          const SizedBox(height: 8),
          Text('Las rimas de todos.', style: cuerpo),
        ],
        hijos: [
          FilledButton(
            onPressed: _publicar,
            style: botonLleno(c),
            child: const Text('Publicar una rima'),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final (mias, nombre) in const [
                (false, 'Todas'),
                (true, 'Mías'),
              ])
                ChoiceChip(
                  label: Text(nombre),
                  selected: _mias == mias,
                  onSelected: (_) {
                    _mias = mias;
                    unawaited(_cargar());
                  },
                  showCheckmark: false,
                  backgroundColor: c.fondo,
                  selectedColor: c.acento,
                  side: BorderSide(color: c.borde),
                  labelStyle: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 15,
                    color: _mias == mias ? c.sobreAcento : c.tinta,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (final r in _rimas)
            Padding(
              key: ValueKey(r.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: _Publicada(
                r,
                tildar: widget.tildar,
                onBorrar: () => _borrar(r),
                onReportar: () => _reportar(r),
                onBloquear: () => _bloquear(r.autor),
              ),
            ),
          if (_cargando)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(semanticsLabel: 'Cargando'),
              ),
            )
          else if (_error case final error?) ...[
            Veredicto(bien: false, texto: error),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _cargar(mas: _rimas.isNotEmpty),
                style: sinRelleno,
                child: const Text('Probar otra vez'),
              ),
            ),
          ] else if (_rimas.isEmpty)
            Text(
              _mias
                  ? 'Todavía no publicas nada.'
                  : 'Todavía no hay rimas. Publica la primera.',
              style: cuerpo,
            )
          else if (_hayMas)
            TextButton(
              onPressed: () => _cargar(mas: true),
              style: botonTexto(c),
              child: const Text('Ver más'),
            ),
          if (_bloqueados.isNotEmpty) ...[
            const Subtitulo('MC bloqueados'),
            for (final mc in _bloqueados)
              Row(
                children: [
                  Expanded(child: Text(mc.nombre, style: cuerpo)),
                  TextButton(
                    onPressed: () => _desbloquear(mc),
                    style: botonTexto(c),
                    child: const Text('Desbloquear'),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 20,
              children: [
                TextButton(
                  onPressed: () => verNormas(context),
                  style: sinRelleno,
                  child: const Text('Normas'),
                ),
                if (_comunidad.tieneCuenta)
                  TextButton(
                    onPressed: _borrarCuenta,
                    style: sinRelleno,
                    child: const Text('Borrar mi cuenta'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Una rima de la comunidad, con sus rimas pintadas.
class _Publicada extends StatefulWidget {
  const _Publicada(
    this.rima, {
    required this.tildar,
    required this.onBorrar,
    required this.onReportar,
    required this.onBloquear,
  });

  final RimaPublicada rima;
  final Tildar tildar;
  final VoidCallback onBorrar;
  final VoidCallback onReportar;
  final VoidCallback onBloquear;

  @override
  State<_Publicada> createState() => _PublicadaState();
}

class _PublicadaState extends State<_Publicada> {
  late final _versos = lineasDe(widget.rima.texto);
  late final _rimario = buscarRimas(_versos, tildar: widget.tildar);

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final r = widget.rima;
    return Tarjeta(
      relleno: const EdgeInsets.fromLTRB(16, 4, 4, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.delBot ? '${r.autor.nombre} con Hipbot' : r.autor.nombre,
                  style: TextStyle(fontSize: 15, color: c.apagada),
                ),
              ),
              PopupMenuButton<VoidCallback>(
                tooltip: 'Opciones de la rima de ${r.autor.nombre}',
                color: c.tarjeta,
                iconColor: c.tinta,
                onSelected: (accion) => accion(),
                itemBuilder: (_) => [
                  if (r.mia)
                    PopupMenuItem(
                      value: widget.onBorrar,
                      child: const Text('Borrar'),
                    )
                  else ...[
                    PopupMenuItem(
                      value: widget.onReportar,
                      child: const Text('Reportar'),
                    ),
                    PopupMenuItem(
                      value: widget.onBloquear,
                      child: Text('Bloquear a ${r.autor.nombre}'),
                    ),
                  ],
                ],
              ),
            ],
          ),
          for (final (i, verso) in _versos.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6, right: 12),
              child: Verso(
                verso,
                estilo: TextStyle(
                  fontSize: 18,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: c.tinta,
                ),
                tramos: _rimario.tramos[i],
              ),
            ),
          if (r.oculta)
            Padding(
              padding: const EdgeInsets.only(top: 10, right: 12),
              child: Text(
                'La reportaron varias personas. Nadie más la ve mientras se '
                'revisa.',
                style: TextStyle(fontSize: 15, height: 1.4, color: c.rima),
              ),
            ),
        ],
      ),
    );
  }
}
