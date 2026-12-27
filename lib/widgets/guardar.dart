import 'package:material_ui/material_ui.dart';

import '../perfil/perfil.dart';
import '../tema.dart';
import 'pagina.dart';

/// Marcador para guardar los versos de un turno en el perfil. Si es uno solo,
/// lo guarda o lo quita; si son más, pregunta cuáles.
class Guardar extends StatelessWidget {
  const Guardar(this.lineas, this.perfil, {super.key, required this.delBot});

  final List<String> lineas;
  final Perfil perfil;
  final bool delBot;

  void _tocar(BuildContext context, RimaGuardada? guardada) {
    if (lineas.length > 1) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: Colores.de(context).tarjeta,
        builder: (_) => _Elegir(lineas, perfil, guardada, delBot: delBot),
      );
    } else if (guardada != null) {
      perfil.quitarRima(guardada);
    } else {
      perfil.guardarRima(RimaGuardada(lineas.single, delBot: delBot));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: perfil,
    builder: (context, _) {
      final guardada = perfil.guardadaDe(lineas, delBot: delBot);
      return IconButton(
        onPressed: () => _tocar(context, guardada),
        isSelected: guardada != null,
        color: Colores.de(context).tinta,
        tooltip: switch ((guardada != null, delBot)) {
          (true, _) when lineas.length > 1 => 'Cambiar lo guardado',
          (true, _) => 'Quitar de guardadas',
          (false, true) => 'Guardar la rima de Hipbot',
          (false, false) => 'Guardar mi verso',
        },
        icon: Icon(guardada != null ? Icons.bookmark : Icons.bookmark_border),
      );
    },
  );
}

/// La hoja donde se marcan las líneas que se quieren guardar.
class _Elegir extends StatefulWidget {
  const _Elegir(
    this.lineas,
    this.perfil,
    this.guardada, {
    required this.delBot,
  });

  final List<String> lineas;
  final Perfil perfil;

  /// Lo que ya estaba guardado de estas líneas. Lo elegido lo reemplaza.
  final RimaGuardada? guardada;
  final bool delBot;

  @override
  State<_Elegir> createState() => _ElegirState();
}

class _ElegirState extends State<_Elegir> {
  late final Set<int> _elegidas = {
    ...?widget.guardada?.lugaresEn(widget.lineas),
  };

  bool get _todas => _elegidas.length == widget.lineas.length;

  void _marcarTodas() => setState(
    () => _todas
        ? _elegidas.clear()
        : _elegidas.addAll(Iterable.generate(widget.lineas.length)),
  );

  void _guardar() {
    final antes = widget.guardada;
    if (_elegidas.isEmpty) {
      if (antes != null) widget.perfil.quitarRima(antes);
    } else {
      final texto = [
        for (final (i, linea) in widget.lineas.indexed)
          if (_elegidas.contains(i)) linea,
      ].join('\n');
      widget.perfil.guardarRima(
        RimaGuardada(texto, delBot: widget.delBot),
        enVezDe: antes,
      );
    }
    Navigator.of(context).pop();
  }

  Widget _casilla(
    Colores c,
    String texto, {
    required bool? marcada,
    required VoidCallback alTocar,
    FontWeight? peso,
  }) => CheckboxListTile(
    value: marcada,
    tristate: marcada == null,
    onChanged: (_) => alTocar(),
    controlAffinity: ListTileControlAffinity.leading,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    activeColor: c.acento,
    checkColor: c.sobreAcento,
    title: Text(
      texto,
      style: TextStyle(
        fontSize: 17,
        height: 1.3,
        fontWeight: peso,
        color: c.tinta,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final quita = _elegidas.isEmpty && widget.guardada != null;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('¿Qué líneas guardas?', style: titular(c.tinta, 20)),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _casilla(
                    c,
                    'Todas',
                    marcada: _todas
                        ? true
                        : _elegidas.isEmpty
                        ? false
                        : null,
                    alTocar: _marcarTodas,
                    peso: FontWeight.w600,
                  ),
                  for (final (i, linea) in widget.lineas.indexed)
                    _casilla(
                      c,
                      linea,
                      marcada: _elegidas.contains(i),
                      alTocar: () => setState(
                        () => _elegidas.remove(i) || _elegidas.add(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: FilledButton(
              onPressed: _elegidas.isEmpty && !quita ? null : _guardar,
              style: botonLleno(c),
              child: Text(switch (_elegidas.length) {
                0 when quita => 'Quitar de guardadas',
                0 => 'Elige al menos una',
                1 => 'Guardar 1 línea',
                final n => 'Guardar $n líneas',
              }),
            ),
          ),
        ],
      ),
    );
  }
}
