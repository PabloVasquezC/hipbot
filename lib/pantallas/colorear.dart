import 'package:material_ui/material_ui.dart';

import '../cerebro/estrofa.dart';
import '../cerebro/fonetica.dart';
import '../cerebro/pares.dart';
import '../cerebro/rimario.dart';
import '../imagen/lamina.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../widgets/compartir.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';
import '../widgets/verso.dart';

/// Una letra con rimas de todos los tipos, para mostrar cómo se ve.
const letraDeEjemplo =
    'Traigo la letra concreta y la meta completa,\n'
    'mi verso va con sentido, tu flow es consentido.\n'
    'La cuerda no se rompe si el barrio se acuerda,\n'
    'y en cada esquina mi rutina ilumina el sonido.';

/// Pinta las rimas de una letra que escribe el usuario.
class Colorear extends StatefulWidget {
  const Colorear({super.key, required this.tildar, required this.perfil});

  final Tildar tildar;
  final Perfil perfil;

  @override
  State<Colorear> createState() => _ColorearState();
}

class _ColorearState extends State<Colorear> {
  final _campo = TextEditingController();
  List<String> _versos = const [];
  Rimario? _rimario;

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _pintar() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _versos = lineasDe(_campo.text);
      _rimario = buscarRimas(_versos, tildar: widget.tildar);
    });
  }

  void _verEjemplo() {
    _campo.text = letraDeEjemplo;
    _pintar();
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final cuerpo = TextStyle(fontSize: 16, height: 1.45, color: c.tinta);
    return Scaffold(
      // Las ondas de la cabeza siguen por detrás de la barra.
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: fondoDeBarra(c),
        foregroundColor: c.tinta,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Volver a Aprende',
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: Pagina(
        figura: const Objeto('aprende'),
        cabeza: [
          const SizedBox(height: 64),
          Semantics(
            header: true,
            child: Text('Colorea tus rimas', style: titular(c.tinta, 44)),
          ),
        ],
        hijos: [
          Text(
            'Escribe o pega una letra. Cada color es un sonido, y lo que queda '
            'en blanco no rima con nada cercano.',
            style: cuerpo,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _campo,
            maxLength: 3000,
            minLines: 4,
            maxLines: 10,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (_rimario != null) setState(() => _rimario = null);
            },
            style: TextStyle(fontSize: 17, color: c.tinta),
            cursorColor: c.rima,
            decoration: decorarCampo(
              c,
              etiqueta: 'Tu letra',
              ejemplo: 'Un verso por renglón',
            ).copyWith(alignLabelWithHint: true),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _pintar,
            style: botonLleno(c),
            child: const Text('Colorear'),
          ),
          TextButton(
            onPressed: _verEjemplo,
            style: botonTexto(c),
            child: const Text('Ver un ejemplo'),
          ),
          if (_rimario case final r?) ..._resultado(c, r),
          const Subtitulo('Qué cuenta como rima'),
          for (final (titulo, texto) in _reglas)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$titulo ',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(text: texto),
                  ],
                ),
                style: cuerpo,
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _resultado(Colores c, Rimario r) {
    if (r.vacio) {
      return [
        const SizedBox(height: 12),
        Veredicto(
          bien: false,
          texto: _versos.isEmpty
              ? 'Escribe algo para colorearlo.'
              : 'Todavía no hay rimas. Prueba a cerrar dos versos con las '
                    'mismas vocales.',
        ),
      ];
    }
    final presentes = {
      for (final verso in r.tramos)
        for (final t in verso) t.timbre,
    };
    return [
      const SizedBox(height: 12),
      Tarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, verso) in _versos.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                child: Verso(
                  verso,
                  estilo: TextStyle(
                    fontSize: 18,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: c.tinta,
                  ),
                  tramos: r.tramos[i],
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (final t in Timbre.values)
                  if (presentes.contains(t))
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, size: 12, color: Colores.timbres[t]),
                        const SizedBox(width: 6),
                        Text(
                          t.nombre,
                          style: TextStyle(fontSize: 15, color: c.tinta),
                        ),
                      ],
                    ),
              ],
            ),
          ],
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: Compartir(
          () => Lamina([
            Estrofa(_versos, r.tramos),
          ], titulo: widget.perfil.nombre),
        ),
      ),
      const Subtitulo('Lo que encontré'),
      for (final (titulo, lineas) in [
        ('Juegos de palabras', _parejas(r.juegos)),
        ('Multisilábicas', _parejas(r.multisilabicas)),
        ('Consonantes', _familias(r.consonantes)),
        ('Asonantes', _familias(r.asonantes)),
      ])
        if (lineas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: c.tinta,
                  ),
                ),
                for (final linea in lineas)
                  Text(
                    linea,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.45,
                      color: c.tinta,
                    ),
                  ),
              ],
            ),
          ),
    ];
  }

  // Con más de esto la lista deja de ayudar.
  static List<String> _parejas(List<Pareja> parejas) => [
    for (final p in parejas.take(5)) '«${p.una}» con «${p.otra}»',
  ];

  static List<String> _familias(List<List<String>> familias) => [
    for (final f in familias.take(8)) f.join(', '),
  ];
}

const _reglas = [
  (
    'El golpe de voz.',
    'Dos palabras riman desde su vocal acentuada, y el acento tiene que caer '
        'en el mismo lugar.',
  ),
  (
    'La cercanía.',
    'Los finales riman hasta a cuatro versos de distancia. Adentro del verso, '
        'solo con el mismo verso o el de al lado.',
  ),
  (
    'Las vocales seguidas.',
    'Cuatro o más sílabas con las mismas vocales y acentos también riman, '
        'aunque se repartan entre varias palabras.',
  ),
  (
    'El juego de palabras.',
    'Si tres o más sílabas suenan iguales y se cortan distinto, van '
        'subrayadas: «con sentido» y «consentido».',
  ),
  (
    'Lo que no cuenta.',
    'Repetir la misma palabra no es rimar. Y «de», «la» o «que» solo se '
        'pintan cuando acompañan a otra rima.',
  ),
  (
    'Los colores.',
    'Marcan la vocal. Los diptongos con u, como «cuerda», van en morado y los '
        'con i, como «ciencia», en naranja cuando riman con otro igual.',
  ),
];
