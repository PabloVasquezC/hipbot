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

/// Opciones una al lado de la otra, cada una con lo que significa.
class Fichas<T> extends StatelessWidget {
  const Fichas({
    super.key,
    required this.opciones,
    required this.elegida,
    required this.alElegir,
  });

  /// El nombre de cada una y su explicación.
  final Map<T, (String, String)> opciones;
  final T elegida;
  final ValueChanged<T> alElegir;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final MapEntry(:key, value: (nombre, texto)) in opciones.entries)
            Expanded(child: _ficha(c, key, nombre, texto)),
        ],
      ),
    );
  }

  Widget _ficha(Colores c, T valor, String nombre, String texto) {
    final puesta = valor == elegida;
    final tinta = puesta ? c.sobreAcento : c.tinta;
    return MergeSemantics(
      child: Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: puesta,
        child: Material(
          color: puesta ? c.acento : c.tarjeta,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: BorderSide(color: puesta ? c.acento : c.borde),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => alElegir(valor),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(9, 10, 6, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    nombre,
                    style: TextStyle(
                      fontFamily: 'Barlow Condensed',
                      fontSize: 18,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      color: tinta,
                    ),
                  ),
                  Text(
                    texto,
                    style: TextStyle(fontSize: 14, height: 1.25, color: tinta),
                  ),
                ],
              ),
            ),
          ),
        ),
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
