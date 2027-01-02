import 'package:material_ui/material_ui.dart';

import '../entrena/minuto.dart';
import '../tema.dart';
import 'pagina.dart';
import 'puntos.dart';
import 'verso.dart';

TextStyle _cuerpo(Colores c) =>
    TextStyle(fontSize: 16, height: 1.45, color: c.tinta);

/// Lo que se encontró en una letra: cuánto rima, con qué recursos y cuál es la
/// rima más larga.
class DatosDeAnalisis extends StatelessWidget {
  const DatosDeAnalisis(this.analisis, {super.key, required this.masLarga});

  final Analisis analisis;

  /// Cómo se presenta la rima más larga.
  final String masLarga;

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final a = analisis, n = a.lineas.length;
    final porVerso = (a.total / n).toStringAsFixed(1).replaceFirst('.', ',');
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _dato(c, 'Versos que riman', '${a.conRima} de $n'),
          const SizedBox(height: 2),
          Barra(valor: a.conRima, total: n),
          const SizedBox(height: 6),
          _dato(c, 'Puntos por verso', porVerso),
          for (final MapEntry(key: recurso, value: veces) in a.recursos.entries)
            _dato(c, recurso, veces == 1 ? '1 vez' : '$veces veces'),
          if (a.repetida case (final palabra, final veces))
            _dato(c, 'Palabra más repetida', '«$palabra», $veces veces'),
          if (a.masLarga case final p?) ...[
            const SizedBox(height: 8),
            Text(
              '$masLarga: «${p.una}» con «${p.otra}», ${p.silabas} sílabas.',
              style: _cuerpo(c),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dato(Colores c, String nombre, String valor) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(nombre, style: _cuerpo(c))),
          Text(valor, style: _cuerpo(c).copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    ),
  );
}

/// La letra pintada, con el detalle de sus puntos y un campo para corregirla.
class LetraAnalizada extends StatefulWidget {
  const LetraAnalizada(
    this.analisis, {
    super.key,
    required this.porQueCorregir,
    required this.alCorregir,
    this.maximo = 3000,
    this.acciones = const [],
  });

  final Analisis analisis;
  final String porQueCorregir;

  /// Recibe el texto corregido. Falso si no sirve y hay que seguir corrigiendo.
  final bool Function(String texto) alCorregir;

  /// Cuántas letras caben en el campo.
  final int maximo;

  /// Lo que va después de los botones de la letra.
  final List<Widget> acciones;

  @override
  State<LetraAnalizada> createState() => _LetraAnalizadaState();
}

class _LetraAnalizadaState extends State<LetraAnalizada> {
  final _campo = TextEditingController();
  var _corrigiendo = false;

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _corregir() {
    _campo.text = widget.analisis.lineas.join('\n');
    setState(() => _corrigiendo = true);
  }

  void _listo() {
    if (!widget.alCorregir(_campo.text)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _corrigiendo = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _corrigiendo ? _correccion(c) : _letra(c),
    );
  }

  List<Widget> _letra(Colores c) {
    final a = widget.analisis;
    return [
      Tarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            for (final (i, linea) in a.lineas.indexed)
              Verso(
                linea,
                estilo: titular(c.tinta, 22).copyWith(height: 1.25),
                tramos: a.rimario.tramos[i],
              ),
          ],
        ),
      ),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Puntos(
            a.puntajes,
            lineas: a.lineas,
            colores: a.rimario.tramos,
            texto: 'Ver punto por punto',
          ),
          TextButton(
            onPressed: _corregir,
            style: botonTexto(c),
            child: const Text('Corregir la letra'),
          ),
          ...widget.acciones,
        ],
      ),
    ];
  }

  List<Widget> _correccion(Colores c) => [
    Text(widget.porQueCorregir, style: _cuerpo(c)),
    const SizedBox(height: 10),
    TextField(
      controller: _campo,
      maxLength: widget.maximo,
      minLines: 4,
      maxLines: 14,
      style: TextStyle(fontSize: 17, color: c.tinta),
      cursorColor: c.rima,
      decoration: decorarCampo(c, ejemplo: 'Un verso por renglón'),
    ),
    const SizedBox(height: 10),
    FilledButton(
      onPressed: _listo,
      style: botonLleno(c),
      child: const Text('Volver a contar'),
    ),
  ];
}
