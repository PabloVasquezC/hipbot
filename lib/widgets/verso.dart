import 'package:material_ui/material_ui.dart';

import '../cerebro/fonetica.dart';

/// Una línea de texto con la parte que rima destacada.
class Verso extends StatelessWidget {
  const Verso(
    this.texto, {
    super.key,
    required this.estilo,
    this.palabra,
    this.colorRima,
  });

  final String texto;
  final TextStyle estilo;

  /// La palabra que rima, con sus tildes aunque en el texto falten.
  /// Sin ella no se destaca nada.
  final String? palabra;
  final Color? colorRima;

  @override
  Widget build(BuildContext context) {
    final palabra = this.palabra;
    if (palabra == null) return Text(texto, style: estilo);
    final lugar = RegExp('[a-záéíóúüñ]+', caseSensitive: false)
        .allMatches(texto)
        .where((m) => sinMarcas(m[0]!.toLowerCase()) == sinMarcas(palabra))
        .lastOrNull;
    // Un número escrito en cifras no tiene letras que destacar.
    if (lugar == null) return Text(texto, style: estilo);

    final corte = lugar.start + inicioDeRima(palabra);
    return Text.rich(
      TextSpan(
        style: estilo,
        children: [
          TextSpan(text: texto.substring(0, corte)),
          TextSpan(
            text: texto.substring(corte, lugar.end),
            style: TextStyle(
              color: colorRima,
              decoration: TextDecoration.underline,
              decorationColor: colorRima,
              decorationThickness: 2,
            ),
          ),
          TextSpan(text: texto.substring(lugar.end)),
        ],
      ),
    );
  }
}
