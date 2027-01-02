import 'package:material_ui/material_ui.dart';

import '../tema.dart';
import '../voz/pistas.dart';
import '../widgets/pagina.dart';

/// De quién es cada pista. Las licencias piden nombrar al autor, enlazar la
/// licencia y decir qué se cambió.
class Creditos extends StatelessWidget {
  const Creditos({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final texto = TextStyle(fontSize: 16, height: 1.4, color: c.tinta);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: fondoDeBarra(c),
        foregroundColor: c.tinta,
      ),
      body: SelectionArea(
        child: Pagina(
          hijos: [
            Semantics(
              header: true,
              child: Text(
                'Créditos de las pistas',
                style: titular(c.tinta, 36),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Estas bases son de productores que las publicaron con licencia '
              'Creative Commons Atribución. Hipbot usa un tramo de cada una, '
              'con el volumen emparejado. Ellos no patrocinan la app.',
              style: texto,
            ),
            for (final p in Pista.reales)
              if (p.credito case final credito?)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p.nombre}, de ${credito.autor}',
                        style: texto.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text('Disco: ${credito.disco}', style: texto),
                      Text(
                        '${credito.nombreDeLicencia}: ${credito.licencia}',
                        style: texto,
                      ),
                      Text(credito.fuente, style: texto),
                    ],
                  ),
                ),
            const SizedBox(height: 24),
            Text(
              '${[for (final p in Pista.nuestras) p.nombre].join(', ')}: '
              'hechas para Hipbot.',
              style: texto,
            ),
          ],
        ),
      ),
    );
  }
}
