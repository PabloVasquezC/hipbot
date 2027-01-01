import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Botones para elegir una de pocas opciones, con su rótulo encima.
class Opciones<T> extends StatelessWidget {
  const Opciones({
    super.key,
    required this.titulo,
    required this.opciones,
    required this.elegida,
    required this.alElegir,
  });

  final String titulo;
  final Map<T, String> opciones;
  final T elegida;
  final ValueChanged<T> alElegir;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Rotulo(titulo),
          SegmentedButton<T>(
            segments: [
              for (final MapEntry(:key, :value) in opciones.entries)
                ButtonSegment(value: key, label: Text(value)),
            ],
            selected: {elegida},
            showSelectedIcon: false,
            onSelectionChanged: (s) => alElegir(s.single),
            style: SegmentedButton.styleFrom(
              foregroundColor: c.tinta,
              selectedForegroundColor: c.sobreAcento,
              selectedBackgroundColor: c.acento,
              side: BorderSide(color: c.borde),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              minimumSize: const Size(72, 48),
              textStyle: const TextStyle(
                fontFamily: 'Barlow',
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// El nombre de un grupo de opciones.
class Rotulo extends StatelessWidget {
  const Rotulo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      texto,
      style: TextStyle(fontSize: 15, color: Colores.de(context).apagada),
    ),
  );
}
