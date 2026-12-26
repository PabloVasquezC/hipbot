import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Las estrellas ganadas en una etapa, de 0 a 3.
class Estrellas extends StatelessWidget {
  const Estrellas(this.ganadas, {super.key, required this.tamano});

  final int ganadas;
  final double tamano;

  @override
  Widget build(BuildContext context) => Semantics(
    label: ganadas == 1 ? '1 estrella de 3' : '$ganadas estrellas de 3',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < ganadas ? Icons.star : Icons.star_border,
            size: tamano,
            color: Colores.de(context).tinta,
          ),
      ],
    ),
  );
}
