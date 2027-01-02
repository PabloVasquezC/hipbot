import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Las líneas de una letra, para marcar una, varias o todas.
class ListaDeLineas extends StatelessWidget {
  const ListaDeLineas(
    this.lineas, {
    super.key,
    required this.elegidas,
    required this.alTocar,
    required this.alTocarTodas,
    this.voces = const {},
  });

  final List<String> lineas;

  /// Los lugares de las marcadas.
  final Set<int> elegidas;
  final ValueChanged<int> alTocar;
  final VoidCallback alTocarTodas;

  /// Desde qué línea habla cada quien, si hay más de una voz.
  final Map<int, String> voces;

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
    final todas = elegidas.length == lineas.length;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _casilla(
            c,
            'Todas',
            marcada: todas
                ? true
                : elegidas.isEmpty
                ? false
                : null,
            alTocar: alTocarTodas,
            peso: FontWeight.w600,
          ),
          for (final (i, linea) in lineas.indexed) ...[
            if (voces[i] case final quien?)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 20, 0),
                child: Text(
                  quien,
                  style: TextStyle(fontSize: 14, color: c.apagada),
                ),
              ),
            _casilla(
              c,
              linea,
              marcada: elegidas.contains(i),
              alTocar: () => alTocar(i),
            ),
          ],
        ],
      ),
    );
  }
}
