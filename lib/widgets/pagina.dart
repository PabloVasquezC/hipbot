import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Títulos de la app.
TextStyle titular(Color color, double tamano) => TextStyle(
  fontFamily: 'Bowlby One',
  fontSize: tamano,
  height: 1.15,
  color: color,
);

ButtonStyle botonLleno(Colores c) => FilledButton.styleFrom(
  backgroundColor: c.tinta,
  foregroundColor: c.fondo,
  minimumSize: const Size(80, 52),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  textStyle: const TextStyle(
    fontFamily: 'Rubik',
    fontSize: 16,
    fontWeight: FontWeight.w600,
  ),
);

ButtonStyle botonTexto(Colores c) => TextButton.styleFrom(
  foregroundColor: c.tinta,
  minimumSize: const Size(48, 48),
  textStyle: const TextStyle(
    fontFamily: 'Rubik',
    fontSize: 15,
    fontWeight: FontWeight.w600,
    decoration: TextDecoration.underline,
  ),
);

InputDecoration decorarCampo(Colores c, {String? etiqueta, String? ejemplo}) =>
    InputDecoration(
      labelText: etiqueta,
      hintText: ejemplo,
      labelStyle: TextStyle(color: c.tinta),
      hintStyle: TextStyle(color: c.tinta.withValues(alpha: 0.65)),
      counterText: '',
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.tinta.withValues(alpha: 0.6)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.tinta, width: 2),
      ),
    );

/// Una pantalla que se desplaza, con el ancho cómodo para leer.
class Pagina extends StatelessWidget {
  const Pagina({super.key, required this.hijos});

  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: hijos,
            ),
          ),
        ),
      ),
    ),
  );
}

class Subtitulo extends StatelessWidget {
  const Subtitulo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 10),
    child: Semantics(
      header: true,
      child: Text(texto, style: titular(Colores.de(context).tinta, 20)),
    ),
  );
}

class Tarjeta extends StatelessWidget {
  const Tarjeta({
    super.key,
    required this.child,
    this.relleno = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets relleno;

  @override
  Widget build(BuildContext context) => Material(
    color: Colores.de(context).tarjeta,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: relleno, child: child),
  );
}

/// Avance de 0 a [total], con su lectura en texto al lado.
class Barra extends StatelessWidget {
  const Barra({super.key, required this.valor, required this.total});

  final int valor;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return ExcludeSemantics(
      child: LinearProgressIndicator(
        value: total == 0 ? 0 : valor / total,
        minHeight: 10,
        borderRadius: BorderRadius.circular(5),
        color: c.tinta,
        backgroundColor: c.tinta.withValues(alpha: 0.18),
      ),
    );
  }
}

/// Si algo estuvo bien o no, y por qué.
class Veredicto extends StatelessWidget {
  const Veredicto({super.key, required this.bien, required this.texto});

  final bool bien;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            bien ? Icons.check_circle : Icons.cancel_outlined,
            color: bien ? c.tinta : c.rima,
            semanticLabel: bien ? 'Bien' : 'Todavía no',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(fontSize: 16, height: 1.4, color: c.tinta),
            ),
          ),
        ],
      ),
    );
  }
}
