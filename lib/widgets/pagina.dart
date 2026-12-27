import 'package:material_ui/material_ui.dart';

import '../tema.dart';
import 'escenario.dart';

/// Títulos de la app.
TextStyle titular(Color color, double tamano) => TextStyle(
  fontFamily: 'Barlow Condensed',
  fontSize: tamano,
  fontWeight: FontWeight.w600,
  height: 1.1,
  color: color,
);

ButtonStyle botonLleno(Colores c) => FilledButton.styleFrom(
  backgroundColor: c.acento,
  foregroundColor: c.sobreAcento,
  minimumSize: const Size(80, 52),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
  textStyle: const TextStyle(
    fontFamily: 'Barlow',
    fontSize: 16,
    fontWeight: FontWeight.w600,
  ),
);

/// Transparente arriba del todo y oscura al desplazar la página.
Color fondoDeBarra(Colores c) => WidgetStateColor.resolveWith(
  (estados) => estados.contains(WidgetState.scrolledUnder)
      ? c.tarjeta
      : c.tarjeta.withValues(alpha: 0),
);

ButtonStyle botonTexto(Colores c) => TextButton.styleFrom(
  foregroundColor: c.tinta,
  minimumSize: const Size(48, 48),
  textStyle: const TextStyle(
    fontFamily: 'Barlow',
    fontSize: 15,
    fontWeight: FontWeight.w600,
    decoration: TextDecoration.underline,
    decorationThickness: 1,
  ),
);

InputDecoration decorarCampo(Colores c, {String? etiqueta, String? ejemplo}) =>
    InputDecoration(
      labelText: etiqueta,
      hintText: ejemplo,
      labelStyle: TextStyle(color: c.apagada),
      hintStyle: TextStyle(color: c.apagada),
      counterText: '',
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: c.tinta.withValues(alpha: 0.35)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: c.tinta, width: 1.5),
      ),
    );

/// Una pantalla que se desplaza, con el ancho cómodo para leer.
class Pagina extends StatelessWidget {
  const Pagina({
    super.key,
    this.cabeza = const [],
    this.figura,
    required this.hijos,
  });

  /// Lo que va arriba, sobre el escenario.
  final List<Widget> cabeza;

  /// Quien está en la tarima, detrás de la cabeza.
  final Widget? figura;
  final List<Widget> hijos;

  Widget _columna(List<Widget> hijos, EdgeInsets relleno) => SafeArea(
    top: false,
    bottom: false,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: relleno,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: hijos,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final margen = MediaQuery.paddingOf(context);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (cabeza.isNotEmpty)
            Escenario(
              figura: figura == null ? null : (_) => figura!,
              child: _columna(
                cabeza,
                EdgeInsets.fromLTRB(
                  20,
                  16 + margen.top,
                  figura is Objeto ? 20 + Objeto.ancho : 20,
                  24,
                ),
              ),
            ),
          _columna(
            hijos,
            EdgeInsets.fromLTRB(
              20,
              cabeza.isEmpty ? 16 + margen.top : 12,
              20,
              32 + margen.bottom,
            ),
          ),
        ],
      ),
    );
  }
}

class Subtitulo extends StatelessWidget {
  const Subtitulo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 10),
    child: Semantics(
      header: true,
      child: Text(texto, style: titular(Colores.de(context).tinta, 24)),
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
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
      side: BorderSide(color: Colores.de(context).borde),
    ),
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
    final color = Colores.de(context).acento;
    return ExcludeSemantics(
      child: TweenAnimationBuilder(
        tween: Tween(end: total == 0 ? 0.0 : valor / total),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (_, avance, _) => LinearProgressIndicator(
          value: avance,
          minHeight: 3,
          borderRadius: BorderRadius.circular(2),
          color: color,
          backgroundColor: color.withValues(alpha: 0.24),
        ),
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
