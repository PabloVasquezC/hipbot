import 'package:material_ui/material_ui.dart';

import '../cerebro/pares.dart';
import '../cerebro/puntaje.dart';
import '../tema.dart';
import 'pagina.dart';
import 'verso.dart';

String _contar(int n) => n == 1 ? '1 punto' : '$n puntos';

/// El puntaje de un turno. Al tocarlo se ve de dónde salió cada punto.
class Puntos extends StatelessWidget {
  const Puntos(
    this.puntajes, {
    super.key,
    required this.lineas,
    required this.colores,
    this.texto,
  });

  /// Uno por cada una de las [lineas].
  final List<Puntaje> puntajes;
  final List<String> lineas;
  final List<List<Tramo>> colores;

  /// Lo que dice el botón, si no es el total.
  final String? texto;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colores.de(context).fondo,
      builder: _detalle,
    ),
    style: botonTexto(Colores.de(context)),
    child: Text(texto ?? _contar(sumar(puntajes))),
  );

  Widget _detalle(BuildContext context) {
    final c = Colores.de(context);
    final cuerpo = TextStyle(fontSize: 16, height: 1.4, color: c.tinta);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(_contar(sumar(puntajes)), style: titular(c.tinta, 36)),
          ),
          for (final (i, linea) in lineas.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Tarjeta(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Expanded(
                          child: Verso(
                            linea,
                            estilo: TextStyle(
                              fontSize: 18,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: c.tinta,
                            ),
                            tramos: colores.elementAtOrNull(i) ?? const [],
                            marcas: marcasDe(puntajes, i),
                          ),
                        ),
                        Text(
                          '${puntajes[i].puntos}',
                          semanticsLabel: _contar(puntajes[i].puntos),
                          style: titular(c.tinta, 24),
                        ),
                      ],
                    ),
                    if (puntajes[i].nota case final nota?)
                      Text(nota, style: cuerpo),
                    for (final m in puntajes[i].meritos)
                      _Fila(m.puntos, m.motivo, cuerpo),
                  ],
                ),
              ),
            ),
          const Subtitulo('Qué da puntos'),
          for (final (puntos, regla) in reglasDelPuntaje)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _Fila(puntos, regla, cuerpo),
            ),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.puntos, this.texto, this.estilo);

  final int puntos;
  final String texto;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 36,
          child: Text(
            '+$puntos',
            style: estilo.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Expanded(child: Text(texto, style: estilo)),
      ],
    ),
  );
}
