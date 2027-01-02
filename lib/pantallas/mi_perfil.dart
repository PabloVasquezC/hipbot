import 'package:material_ui/material_ui.dart';

import '../aprende/lecciones.dart';
import '../cerebro/compases.dart';
import '../cerebro/fonetica.dart';
import '../cerebro/rimario.dart';
import '../entrena/marcas.dart';
import '../comunidad/comunidad.dart';
import '../etapas/etapas.dart';
import '../imagen/lamina.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../widgets/compartir.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';
import '../widgets/publicar.dart';

enum _Filtro {
  todas('Todas'),
  mias('Mías'),
  hipbot('De Hipbot');

  const _Filtro(this.nombre);

  final String nombre;

  bool acepta(RimaGuardada r) => this == todas || r.delBot == (this == hipbot);
}

class MiPerfil extends StatefulWidget {
  const MiPerfil({
    super.key,
    required this.perfil,
    required this.tildar,
    required this.onAprender,
    required this.onBatalla,
    required this.onComunidad,
    this.comunidad,
  });

  final Perfil perfil;
  final Tildar tildar;
  final VoidCallback onAprender;
  final VoidCallback onBatalla;
  final ValueChanged<Comunidad> onComunidad;

  /// Es null si no hay servidor.
  final Comunidad? comunidad;

  @override
  State<MiPerfil> createState() => _MiPerfilState();
}

class _MiPerfilState extends State<MiPerfil> {
  var _filtro = _Filtro.todas;

  Perfil get _perfil => widget.perfil;

  Future<void> _cambiarNombre() async {
    final nombre = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoNombre(_perfil.nombre),
    );
    if (nombre != null) _perfil.nombre = nombre;
  }

  Future<void> _borrar() async {
    final c = Colores.de(context);
    final borrar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: c.tarjeta,
        title: const Text('¿Borrar tu perfil?'),
        content: const Text(
          'Se borran tu nombre, tus números, tus etapas, tus récords, tus '
          'lecciones y tus rimas guardadas. No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: c.rima),
            child: const Text('Borrar perfil'),
          ),
        ],
      ),
    );
    if (borrar ?? false) {
      _perfil.borrarTodo();
      if (mounted) setState(() => _filtro = _Filtro.todas);
    }
  }

  String _enEstrofas(String texto) {
    final lineas = texto.split('\n');
    return escribirLetra(lineas, pausasDeEstrofa(lineas));
  }

  Lamina _lamina(RimaGuardada rima) {
    final lineas = rima.texto.split('\n');
    final tramos = buscarRimas(lineas, tildar: widget.tildar).tramos;
    return Lamina([
      Estrofa(lineas, tramos, pausas: pausasDeEstrofa(lineas)),
    ], titulo: rima.delBot ? 'Hipbot' : _perfil.nombre);
  }

  Future<void> _publicar(Comunidad comunidad, RimaGuardada rima) async {
    if (!await publicarRima(context, comunidad, _perfil, rima: rima)) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Rima publicada'),
          behavior: SnackBarBehavior.floating,
          persist: false,
          action: SnackBarAction(
            label: 'Ver',
            onPressed: () => widget.onComunidad(comunidad),
          ),
        ),
      );
  }

  void _quitar(RimaGuardada rima) {
    final deshacer = _perfil.quitarRima(rima);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Rima quitada'),
          behavior: SnackBarBehavior.floating,
          persist: false,
          action: SnackBarAction(label: 'Deshacer', onPressed: deshacer),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _perfil,
    builder: (context, _) {
      final c = Colores.de(context);
      final nombre = _perfil.nombre;
      return Pagina(
        figura: const Objeto('perfil'),
        cabeza: [
          Text('Mi perfil', style: TextStyle(fontSize: 16, color: c.tinta)),
          const SizedBox(height: 48),
          Text(
            nombre.isEmpty ? 'Sin nombre todavía' : nombre,
            style: titular(c.tinta, 48),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _cambiarNombre,
              style: botonTexto(c).copyWith(
                padding: const WidgetStatePropertyAll(EdgeInsets.zero),
              ),
              child: Text(
                nombre.isEmpty ? 'Elegir nombre de MC' : 'Cambiar nombre',
              ),
            ),
          ),
        ],
        hijos: [
          if (widget.comunidad case final comunidad?) ...[
            const Subtitulo('Comunidad'),
            Text(
              'Lee lo que rapean los demás y comparte tus rimas.',
              style: TextStyle(fontSize: 16, height: 1.4, color: c.tinta),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => widget.onComunidad(comunidad),
              style: botonLleno(c),
              child: const Text('Entrar a la comunidad'),
            ),
          ],
          const Subtitulo('Mi progreso'),
          _progreso(c),
          const Subtitulo('Rimas guardadas'),
          ..._rimas(c),
          const SizedBox(height: 28),
          Text(
            widget.comunidad == null
                ? 'Tu perfil se guarda solo en este dispositivo.'
                : 'Tu perfil se guarda solo en este dispositivo. Lo que '
                      'publicas en la comunidad lo ve cualquiera.',
            style: TextStyle(fontSize: 14, height: 1.4, color: c.tinta),
          ),
          if (!_perfil.vacio)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _borrar,
                style: botonTexto(c).copyWith(
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                ),
                child: const Text('Borrar mi perfil'),
              ),
            ),
        ],
      );
    },
  );

  Widget _progreso(Colores c) {
    final hechas = lecciones.where((l) => _perfil.aprendio(l.id)).length;
    final superadas = etapas.where((e) => _perfil.estrellas(e.id) > 0).length;
    final cierres = Acentuacion.values.map(_perfil.acentos);
    final total = cierres.reduce((a, b) => a + b);
    final texto = TextStyle(fontSize: 16, height: 1.4, color: c.tinta);
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Dato('Rango', rangoPor(superadas)),
          _Dato('Etapas superadas', '$superadas de ${etapas.length}'),
          _Dato('Batallas jugadas', '${_perfil.batallas}'),
          _Dato('Versos tirados', '${_perfil.versos}'),
          for (final MapEntry(key: marca, value: nombre)
              in entrenamientos.entries)
            if (_perfil.marca(marca) > 0)
              _Dato(nombre, '${_perfil.marca(marca)} puntos'),
          _Dato('Lecciones aprobadas', '$hechas de ${lecciones.length}'),
          const SizedBox(height: 6),
          Barra(valor: hechas, total: lecciones.length),
          if (hechas < lecciones.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: widget.onAprender,
                style: botonTexto(c).copyWith(
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                ),
                child: const Text('Ir a las lecciones'),
              ),
            ),
          if (total > 0) ...[
            const SizedBox(height: 16),
            Text(
              'Cómo cierras tus versos',
              style: texto.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            for (final a in Acentuacion.values)
              // Las sobresdrújulas son raras: solo aparecen si usó alguna.
              if (a != Acentuacion.sobresdrujula || _perfil.acentos(a) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Dato('Con ${a.nombre}', '${_perfil.acentos(a)}'),
                      Barra(valor: _perfil.acentos(a), total: total),
                    ],
                  ),
                ),
            if (_perfil.acentos(Acentuacion.esdrujula) == 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Aún no cierras con una esdrújula. Prueba terminar una línea '
                  'en «rápido» o «micrófono».',
                  style: texto,
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<Widget> _rimas(Colores c) {
    final texto = TextStyle(fontSize: 16, height: 1.4, color: c.tinta);
    final todas = _perfil.rimas;
    if (todas.isEmpty) {
      return [
        Text(
          'Aquí quedan las rimas que más te gusten, tuyas o de Hipbot. En la '
          'batalla, toca el marcador que aparece junto a cada verso.',
          style: texto,
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: widget.onBatalla,
          style: botonLleno(c),
          child: const Text('Ir a la batalla'),
        ),
      ];
    }
    final visibles = todas.where(_filtro.acepta).toList();
    return [
      Wrap(
        spacing: 8,
        children: [
          for (final f in _Filtro.values)
            ChoiceChip(
              label: Text('${f.nombre} (${todas.where(f.acepta).length})'),
              selected: _filtro == f,
              onSelected: (_) => setState(() => _filtro = f),
              showCheckmark: false,
              backgroundColor: c.fondo,
              selectedColor: c.acento,
              side: BorderSide(color: c.borde),
              labelStyle: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 15,
                color: _filtro == f ? c.sobreAcento : c.tinta,
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
      if (visibles.isEmpty)
        Text(
          _filtro == _Filtro.mias
              ? 'Todavía no guardas ninguna tuya.'
              : 'Todavía no guardas ninguna de Hipbot.',
          style: texto,
        ),
      for (final r in visibles)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Tarjeta(
            relleno: const EdgeInsets.fromLTRB(16, 12, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.delBot ? 'Hipbot' : 'Yo',
                        style: TextStyle(fontSize: 14, color: c.apagada),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _enEstrofas(r.texto),
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: c.tinta,
                        ),
                      ),
                    ],
                  ),
                ),
                Compartir(() => _lamina(r), soloIcono: true, entera: true),
                if (widget.comunidad case final comunidad?)
                  IconButton(
                    onPressed: () => _publicar(comunidad, r),
                    tooltip: 'Publicar en la comunidad',
                    color: c.tinta,
                    icon: const Icon(Icons.campaign_outlined),
                  ),
                IconButton(
                  onPressed: () => _quitar(r),
                  tooltip: 'Quitar de guardadas',
                  color: c.tinta,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.nombre, this.valor);

  final String nombre;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final estilo = TextStyle(
      fontSize: 16,
      height: 1.4,
      color: Colores.de(context).tinta,
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(nombre, style: estilo)),
            Text(valor, style: estilo.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _DialogoNombre extends StatefulWidget {
  const _DialogoNombre(this.nombre);

  final String nombre;

  @override
  State<_DialogoNombre> createState() => _DialogoNombreState();
}

class _DialogoNombreState extends State<_DialogoNombre> {
  late final _campo = TextEditingController(text: widget.nombre);

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _guardar() => Navigator.of(context).pop(_campo.text);

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return AlertDialog(
      backgroundColor: c.tarjeta,
      title: const Text('Nombre de MC'),
      content: TextField(
        controller: _campo,
        autofocus: true,
        maxLength: 20,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (_) => _guardar(),
        cursorColor: c.rima,
        decoration: decorarCampo(c, ejemplo: 'Cómo te presentan'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}
