import 'package:material_ui/material_ui.dart';

import '../aprende/lecciones.dart';
import '../cerebro/cerebro.dart';
import '../cerebro/estrofa.dart';
import '../cerebro/estructura.dart';
import '../cerebro/pares.dart';
import '../cerebro/taller.dart';
import '../perfil/perfil.dart';
import '../tema.dart';
import '../widgets/estrofa.dart';
import '../widgets/escenario.dart';
import '../widgets/pagina.dart';
import '../widgets/verso.dart';

class PantallaLeccion extends StatefulWidget {
  const PantallaLeccion({
    super.key,
    required this.leccion,
    required this.cerebro,
    required this.perfil,
    this.volver = 'Volver a las lecciones',
  });

  final Leccion leccion;
  final Cerebro cerebro;
  final Perfil perfil;

  /// El texto del botón de salida, según desde dónde se abrió.
  final String volver;

  @override
  State<PantallaLeccion> createState() => _PantallaLeccionState();
}

class _PantallaLeccionState extends State<PantallaLeccion> {
  final _acertadas = <Pregunta>{};

  void _acertar(Pregunta pregunta) {
    setState(() => _acertadas.add(pregunta));
    if (_acertadas.length == widget.leccion.preguntas.length) {
      widget.perfil.completarLeccion(widget.leccion.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final l = widget.leccion;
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
          tooltip: widget.volver,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: Pagina(
        figura: const Objeto('aprende'),
        cabeza: [
          const SizedBox(height: 64),
          Semantics(
            header: true,
            child: Text(l.titulo, style: titular(c.tinta, 44)),
          ),
        ],
        hijos: [
          Text(l.explicacion, style: cuerpo),
          if (l.pasos.isNotEmpty) ...[
            const Subtitulo('Cómo se arma'),
            Tarjeta(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, paso) in l.pasos.indexed) ...[
                    if (i > 0) const SizedBox(height: 14),
                    Text(
                      paso.titulo,
                      style: cuerpo.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(paso.texto, style: cuerpo),
                  ],
                ],
              ),
            ),
          ],
          const Subtitulo('Ejemplos'),
          for (final e in l.ejemplos)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _EjemploVista(e, tildar: widget.cerebro.tildar),
            ),
          const Subtitulo('En la batalla'),
          Text(l.consejo, style: cuerpo),
          if (l.taller case final taller?) ...[
            const Subtitulo('Prueba tú'),
            _TallerVista(taller, cerebro: widget.cerebro),
          ],
          const Subtitulo('¿Lo tienes?'),
          for (final p in l.preguntas)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _PreguntaVista(p, onAcierto: () => _acertar(p)),
            ),
          if (_acertadas.length == l.preguntas.length)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Lección aprobada', style: titular(c.tinta, 22)),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: botonLleno(c),
                      child: Text(widget.volver),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EjemploVista extends StatelessWidget {
  const _EjemploVista(this.ejemplo, {required this.tildar});

  final Ejemplo ejemplo;
  final Tildar tildar;

  Widget _estrofa(String esquema) {
    // Un renglón vacío separa las partes de la estrofa.
    final pausas = <int>{};
    var versos = 0;
    for (final parte in ejemplo.texto.split('\n\n')) {
      versos += lineasDe(parte).length;
      pausas.add(versos);
    }
    return EstrofaVista(
      medirEstrofa(lineasDe(ejemplo.texto), esquema, tildar),
      pausas: pausas,
    );
  }

  static Widget _pareado(List<String> trozos, TextStyle estilo) {
    final tramos = <Tramo>[];
    var inicio = 0;
    for (final (i, trozo) in trozos.indexed) {
      if (i.isOdd) {
        // Cada trozo destacado se compara con otro de los que riman con él.
        for (final t in parear(trozo, trozos[i == 1 ? 3 : 1]).$1) {
          tramos.add((
            inicio: inicio + t.inicio,
            fin: inicio + t.fin,
            timbre: t.timbre,
            juego: false,
          ));
        }
      }
      inicio += trozo.length;
    }
    return Verso(trozos.join(), estilo: estilo, tramos: tramos);
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    // Los trozos impares estaban entre asteriscos.
    final trozos = ejemplo.texto.split('*');
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ejemplo.esquema case final esquema?)
            _estrofa(esquema)
          else if (ejemplo.pareado)
            _pareado(trozos, titular(c.tinta, 18).copyWith(height: 1.4))
          else
            Text.rich(
              TextSpan(
                style: titular(c.tinta, 18).copyWith(height: 1.35),
                children: [
                  for (final (i, trozo) in trozos.indexed)
                    TextSpan(
                      text: trozo,
                      style: i.isOdd
                          ? TextStyle(
                              color: c.rima,
                              decoration: TextDecoration.underline,
                              decorationColor: c.rima,
                              decorationThickness: 2,
                            )
                          : null,
                    ),
                ],
              ),
              semanticsLabel: trozos.join(),
            ),
          if (ejemplo.origen case final origen?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                origen,
                style: TextStyle(
                  fontSize: 14,
                  fontStyle: FontStyle.italic,
                  color: c.tinta,
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            ejemplo.nota,
            style: TextStyle(fontSize: 15, height: 1.4, color: c.tinta),
          ),
        ],
      ),
    );
  }
}

class _TallerVista extends StatefulWidget {
  const _TallerVista(this.taller, {required this.cerebro});

  final Taller taller;
  final Cerebro cerebro;

  @override
  State<_TallerVista> createState() => _TallerVistaState();
}

class _TallerVistaState extends State<_TallerVista> {
  late final _campos = [
    for (final _ in widget.taller.campos) TextEditingController(),
  ];
  Revision? _revision;

  @override
  void dispose() {
    for (final campo in _campos) {
      campo.dispose();
    }
    super.dispose();
  }

  void _revisar() => setState(
    () => _revision = widget.taller.revisar([
      for (final campo in _campos) campo.text,
    ], widget.cerebro.tildar),
  );

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final campos = widget.taller.campos;
    final renglones = widget.taller.renglones;
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.taller.consigna,
            style: TextStyle(fontSize: 16, height: 1.4, color: c.tinta),
          ),
          for (final (i, campo) in campos.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: TextField(
                controller: _campos[i],
                maxLength: 80 * renglones,
                minLines: renglones,
                // Los versos largos ocupan más de un renglón en pantalla.
                maxLines: renglones == 1 ? 1 : renglones + 4,
                textCapitalization: renglones == 1
                    ? TextCapitalization.none
                    : TextCapitalization.sentences,
                textInputAction: renglones > 1
                    ? TextInputAction.newline
                    : i + 1 < campos.length
                    ? TextInputAction.next
                    : TextInputAction.done,
                onChanged: (_) {
                  if (_revision != null) setState(() => _revision = null);
                },
                onSubmitted: renglones > 1 || i + 1 < campos.length
                    ? null
                    : (_) => _revisar(),
                style: TextStyle(fontSize: 17, color: c.tinta),
                cursorColor: c.rima,
                decoration: decorarCampo(
                  c,
                  etiqueta: campo.etiqueta,
                  ejemplo: renglones == 1
                      ? 'Ej.: ${campo.ejemplo}'
                      : 'Un verso por renglón',
                ).copyWith(alignLabelWithHint: true),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _revisar,
            style: botonLleno(c),
            child: const Text('Revisar'),
          ),
          if (_revision case final r?) ...[
            for (final (linea, tramos) in r.lineas)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Verso(
                  linea,
                  estilo: titular(c.tinta, 18).copyWith(height: 1.4),
                  tramos: tramos,
                ),
              ),
            if (r.estrofa.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: EstrofaVista(r.estrofa, medidas: true),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Veredicto(bien: r.logrado, texto: r.mensaje),
            ),
          ],
        ],
      ),
    );
  }
}

class _PreguntaVista extends StatefulWidget {
  const _PreguntaVista(this.pregunta, {required this.onAcierto});

  final Pregunta pregunta;
  final VoidCallback onAcierto;

  @override
  State<_PreguntaVista> createState() => _PreguntaVistaState();
}

class _PreguntaVistaState extends State<_PreguntaVista> {
  int? _elegida;

  void _elegir(int i) {
    setState(() => _elegida = i);
    if (i == widget.pregunta.correcta) widget.onAcierto();
  }

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    final p = widget.pregunta;
    final acerto = _elegida == p.correcta;
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.texto,
            style: TextStyle(
              fontSize: 17,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: c.tinta,
            ),
          ),
          const SizedBox(height: 10),
          for (final (i, opcion) in p.opciones.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                selected: _elegida == i,
                child: OutlinedButton(
                  // Una vez resuelta ya no cambia.
                  onPressed: acerto ? null : () => _elegir(i),
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    backgroundColor: _elegida == i ? c.acento : null,
                    disabledBackgroundColor: _elegida == i ? c.acento : null,
                    foregroundColor: _elegida == i ? c.sobreAcento : c.tinta,
                    disabledForegroundColor: _elegida == i
                        ? c.sobreAcento
                        : c.tinta,
                    side: BorderSide(color: c.tinta.withValues(alpha: 0.6)),
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  child: Text(
                    opcion,
                    style: const TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 16,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
          if (_elegida != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Veredicto(
                bien: acerto,
                texto: acerto ? p.porque : 'Esa no es. Prueba con otra.',
              ),
            ),
        ],
      ),
    );
  }
}
