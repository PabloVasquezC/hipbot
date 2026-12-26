import 'package:material_ui/material_ui.dart';

import '../cerebro/estructura.dart';
import '../tema.dart';
import 'verso.dart';

/// Una estrofa verso a verso, con la letra de su rima y, si se pide, cuántas
/// sílabas mide cada uno.
class EstrofaVista extends StatelessWidget {
  const EstrofaVista(
    this.versos, {
    super.key,
    this.medidas = false,
    this.pausas = const {},
  });

  final List<VersoDeEstrofa> versos;
  final bool medidas;

  /// Después de cuántos versos va un espacio.
  final Set<int> pausas;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final apunte = TextStyle(fontSize: 14, height: 1.5, color: c.tinta);
    return Column(
      children: [
        for (final (i, v) in versos.indexed)
          Padding(
            padding: EdgeInsets.only(top: pausas.contains(i) ? 14 : 2),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    child: Text(
                      v.letra == '-' ? '–' : v.letra.toUpperCase(),
                      style: apunte,
                      semanticsLabel: v.letra == '-'
                          ? 'Suelto:'
                          : 'Rima ${v.letra.toUpperCase()}:',
                    ),
                  ),
                  Expanded(
                    child: Verso(
                      v.texto,
                      estilo: TextStyle(
                        fontSize: 16,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: c.tinta,
                      ),
                      tramos: v.tramos,
                    ),
                  ),
                  if (medidas)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        '${v.silabas}',
                        style: apunte,
                        semanticsLabel: '${v.silabas} sílabas',
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
