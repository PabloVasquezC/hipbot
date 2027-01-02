import 'package:material_ui/material_ui.dart';

import '../aprende/lecciones.dart';
import '../cerebro/cerebro.dart';
import '../cerebro/puntaje.dart';
import '../cerebro/trucos.dart';
import '../pantallas/leccion.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import 'pagina.dart';

/// El nombre de cada recurso que se completa en un verso. Al tocarlo se ve con
/// qué palabras se armó y qué es.
class SellosDeTrucos extends StatelessWidget {
  const SellosDeTrucos(
    this.puntaje, {
    super.key,
    required this.cerebro,
    required this.perfil,
  });

  final Puntaje puntaje;
  final Cerebro cerebro;
  final Perfil perfil;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final trucos = <String, List<Merito>>{};
    for (final m in puntaje.meritos) {
      if (m.donde.isEmpty || !queEs.containsKey(m.recurso)) continue;
      (trucos[m.recurso!] ??= []).add(m);
    }
    if (trucos.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      children: [
        for (final MapEntry(key: nombre, value: suyos) in trucos.entries)
          ActionChip(
            onPressed: () => _explicar(context, nombre, suyos),
            label: Text(nombre),
            labelStyle: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: c.tinta,
            ),
            backgroundColor: c.marca,
            side: BorderSide.none,
            shape: const StadiumBorder(),
          ),
      ],
    );
  }

  void _explicar(BuildContext context, String nombre, List<Merito> suyos) {
    final c = Colores.de(context);
    final (:texto, leccion: id) = queEs[nombre]!;
    final leccion = lecciones.where((l) => l.id == id).firstOrNull;
    final cuerpo = TextStyle(fontSize: 17, height: 1.45, color: c.tinta);
    final puntos = suyos.fold(0, (n, m) => n + m.puntos);
    String detalle(Merito m) {
      final d = m.motivo.substring(nombre.length + 2);
      return '${d[0].toUpperCase()}${d.substring(1)}.';
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: c.fondo,
      builder: (hoja) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          24 + MediaQuery.paddingOf(hoja).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(nombre, style: titular(c.tinta, 36)),
            ),
            const SizedBox(height: 10),
            Text(texto, style: cuerpo),
            const SizedBox(height: 14),
            for (final m in suyos)
              Text(
                detalle(m),
                style: cuerpo.copyWith(fontWeight: FontWeight.w600),
              ),
            const SizedBox(height: 14),
            Text(
              puntos == 1 ? 'Sumó 1 punto.' : 'Sumó $puntos puntos.',
              style: cuerpo,
            ),
            if (leccion != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    Navigator.of(hoja).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ConAcento(
                          Colores.aprende,
                          child: PantallaLeccion(
                            leccion: leccion,
                            cerebro: cerebro,
                            perfil: perfil,
                            volver: 'Volver a tu letra',
                          ),
                        ),
                      ),
                    );
                  },
                  style: botonTexto(c),
                  child: const Text('Ver la lección'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
