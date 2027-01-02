import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../cerebro/acierto.dart';
import '../cerebro/compases.dart';
import '../cerebro/puntaje.dart';
import '../entrena/marcas.dart';
import '../entrena/minuto.dart';
import '../entrena/sesion.dart';
import '../imagen/lamina.dart';
import '../tema.dart';
import '../widgets/compartir.dart';
import '../widgets/escenario.dart';
import '../widgets/guardar.dart';
import '../widgets/opciones.dart';
import '../widgets/pagina.dart';
import '../widgets/puntos.dart';
import '../widgets/truco.dart';
import '../widgets/verso.dart';
import 'entrenamiento.dart';

/// Rapear solo hasta que se acabe el tiempo, y ver qué rimó.
class Minuto extends PantallaDeEntrenamiento {
  const Minuto({
    super.key,
    required super.cerebro,
    required super.perfil,
    required super.voz,
  });

  @override
  State<Minuto> createState() => _MinutoState();
}

class _MinutoState extends EstadoDeEntrenamiento<Minuto> {
  final _campo = TextEditingController();
  final _foco = FocusNode();
  var _segundos = 60;
  Analisis? _analisis;
  var _record = false;

  /// Se está corrigiendo lo que el micrófono entendió.
  var _corrigiendo = false;

  @override
  void dispose() {
    _campo.dispose();
    _foco.dispose();
    super.dispose();
  }

  @override
  String get titulo => 'Minuto libre';

  @override
  Sesion crearSesion() {
    final pista = widget.perfil.pista;
    _campo.clear();
    _corrigiendo = false;
    if (!hablando) _foco.requestFocus();
    return Sesion(
      voz: widget.voz,
      pista: pista,
      compases: (_segundos / pista.compas).round(),
      hablando: hablando,
      vsync: this,
      alMarcar: (_) {},
      alOir: () => setState(() {}),
      alTerminar: alTerminar,
      alFallar: cortar,
    );
  }

  @override
  void alTerminar() {
    final s = sesion!;
    if (!hablando) s.texto = _campo.text;
    final letra = partirMinuto(s.texto, hablando ? s.llegadas : const []);
    if (letra.versos.isEmpty) {
      return cortar(
        hablando
            ? 'No te escuché. Revisa el micrófono y prueba otra vez.'
            : 'No alcanzaste a escribir nada. Prueba otra vez.',
      );
    }
    mostrarResultado();
    if (crisis) return;
    for (final v in letra.versos) {
      widget.perfil.anotarVerso(
        primero: false,
        cierre: widget.cerebro.leer(v)?.palabraFinal,
      );
    }
    _record = false;
    _analizar(letra);
  }

  void _analizar(Letra letra) {
    final a = Analisis(
      letra.versos,
      pausas: letra.pausas,
      tildar: widget.cerebro.tildar,
    );
    final record = widget.perfil.anotarMarca(marcaDeMinuto(_segundos), a.total);
    setState(() {
      _analisis = a;
      _record = _record || record;
    });
  }

  void _corregir() {
    _campo.text = escribirLetra(_analisis!.lineas, _analisis!.pausas);
    setState(() => _corrigiendo = true);
  }

  void _listo() {
    final texto = _campo.text;
    final letra = partirMinuto(texto, const []);
    if (letra.versos.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (widget.cerebro.hayCrisis(texto)) return setState(() => crisis = true);
    setState(() => _corrigiendo = false);
    _analizar(letra);
  }

  @override
  List<Widget> presentar(Colores c) => [
    Text(
      'Solo tú y la pista. Rapea lo que quieras hasta que se acabe el tiempo: '
      'al final ordeno tu letra, un verso por compás, pinto lo que rima y te doy '
      'tu puntaje.',
      style: cuerpo(c),
    ),
    const SizedBox(height: 16),
    Opciones(
      titulo: 'Cuánto dura',
      opciones: duraciones,
      elegida: _segundos,
      alElegir: (s) => setState(() => _segundos = s),
    ),
    ...preparativos(c),
  ];

  @override
  Widget jugar(Colores c) {
    final s = sesion!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder(
          valueListenable: s.van,
          builder: (_, van, _) {
            final palabra = cuenta(van);
            final quedan = min(
              _segundos,
              (max(0, s.compases - (van ?? 0)) * s.pista.compas).ceil(),
            );
            final porAcabar = palabra == null && quedan <= 10;
            final chico = MediaQuery.viewInsetsOf(context).bottom > 0;
            return Column(
              children: [
                SizedBox(
                  height: chico ? 84 : 190,
                  child: Escenario(
                    golpe: van == null
                        ? null
                        : Duration(microseconds: s.pista.compas * 1e6 ~/ 4),
                    child: Center(
                      child: FittedBox(
                        child: Text(
                          palabra ?? '$quedan',
                          semanticsLabel: palabra ?? 'Quedan $quedan segundos',
                          style:
                              titular(
                                porAcabar ? c.rima : c.tinta,
                                van == null ? 36 : (chico ? 72 : 140),
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
                LinearProgressIndicator(
                  value: ((van ?? 0) / s.compases).clamp(0, 1),
                  minHeight: 4,
                  color: porAcabar ? c.rima : c.acento,
                  backgroundColor: c.borde,
                ),
              ],
            );
          },
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: hablando
                // Al revés, para que siempre se vea lo último que se oyó.
                ? Align(
                    alignment: Alignment.bottomLeft,
                    child: SingleChildScrollView(
                      reverse: true,
                      child: Text(
                        s.texto.isEmpty ? 'Te escucho, suéltate' : s.texto,
                        style: titular(
                          s.texto.isEmpty ? c.apagada : c.tinta,
                          26,
                        ).copyWith(height: 1.3),
                      ),
                    ),
                  )
                : TextField(
                    controller: _campo,
                    focusNode: _foco,
                    expands: true,
                    maxLines: null,
                    maxLength: 3000,
                    textAlignVertical: TextAlignVertical.top,
                    textCapitalization: TextCapitalization.sentences,
                    style: TextStyle(fontSize: 18, color: c.tinta),
                    cursorColor: c.rima,
                    decoration: decorarCampo(
                      c,
                      ejemplo: 'Un verso por renglón',
                    ),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: FilledButton(
            onPressed: s.cerrar,
            style: botonLleno(c),
            child: const Text('Terminar y ver mi puntaje'),
          ),
        ),
      ],
    );
  }

  @override
  List<Widget> resultado(Colores c) {
    final a = _analisis!;
    final n = a.lineas.length;
    final porVerso = (a.total / n).toStringAsFixed(1).replaceFirst('.', ',');
    return [
      const SizedBox(height: 8),
      if (Acierto.de(a.lineas, a.puntajes) case final acierto?)
        ..._mejorLinea(c, a, acierto),
      Semantics(
        liveRegion: true,
        child: Text(
          a.total == 1 ? '1 punto' : '${a.total} puntos',
          style: titular(c.tinta, 60),
        ),
      ),
      Text(
        _record
            ? 'Es tu nuevo récord en ${duraciones[_segundos]}.'
            : 'Tu récord en ${duraciones[_segundos]} es '
                  '${widget.perfil.marca(marcaDeMinuto(_segundos))}.',
        style: cuerpo(c),
      ),
      const SizedBox(height: 16),
      Tarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dato(c, 'Versos que riman', '${a.conRima} de $n'),
            const SizedBox(height: 2),
            Barra(valor: a.conRima, total: n),
            const SizedBox(height: 6),
            _dato(c, 'Puntos por verso', porVerso),
            for (final MapEntry(key: recurso, value: veces)
                in a.recursos.entries)
              _dato(c, recurso, veces == 1 ? '1 vez' : '$veces veces'),
            if (a.repetida case (final palabra, final veces))
              _dato(c, 'Palabra más repetida', '«$palabra», $veces veces'),
            if (a.masLarga case final p?) ...[
              const SizedBox(height: 8),
              Text(
                'Tu rima más larga: «${p.una}» con «${p.otra}», '
                '${p.silabas} sílabas.',
                style: cuerpo(c),
              ),
            ],
          ],
        ),
      ),
      const Subtitulo('Qué practicar'),
      Text(a.consejo, style: cuerpo(c)),
      const Subtitulo('Tu letra'),
      if (_corrigiendo) ..._correccion(c) else ..._letra(c, a),
      const SizedBox(height: 20),
      ...botonesDelFinal(c, 'Rapear otra vez'),
    ];
  }

  /// Lo que mejor salió, antes que cualquier número.
  List<Widget> _mejorLinea(Colores c, Analisis a, Acierto acierto) => [
    Semantics(
      header: true,
      child: Text('Tu mejor línea', style: titular(c.acento, 24)),
    ),
    const SizedBox(height: 8),
    for (final i in acierto.lineas)
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Verso(
          a.lineas[i],
          estilo: titular(c.tinta, 32),
          tramos: a.rimario.tramos[i],
          marcas: marcasDe(a.puntajes, i),
        ),
      ),
    const SizedBox(height: 6),
    Text(acierto.frase, style: cuerpo(c).copyWith(fontSize: 18)),
    const SizedBox(height: 28),
  ];

  Widget _dato(Colores c, String nombre, String valor) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(nombre, style: cuerpo(c))),
          Text(valor, style: cuerpo(c).copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    ),
  );

  List<Widget> _letra(Colores c, Analisis a) => [
    if (a.puntajes.any((p) => p.meritos.any((m) => m.donde.isNotEmpty))) ...[
      Text(
        'Las palabras con fondo arman un recurso literario. Toca su nombre para '
        'ver qué hiciste.',
        style: cuerpo(c),
      ),
      const SizedBox(height: 10),
    ],
    Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final (i, linea) in a.lineas.indexed) ...[
            if (a.pausas.contains(i)) const SizedBox(height: 14),
            Verso(
              linea,
              estilo: titular(c.tinta, 22).copyWith(height: 1.25),
              tramos: a.rimario.tramos[i],
              marcas: marcasDe(a.puntajes, i),
            ),
            SellosDeTrucos(
              a.puntajes[i],
              cerebro: widget.cerebro,
              perfil: widget.perfil,
            ),
          ],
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
        Guardar(a.lineas, widget.perfil, delBot: false),
        Compartir(
          () => Lamina([
            Estrofa(a.lineas, a.rimario.tramos, pausas: a.pausas),
          ], titulo: widget.perfil.nombre),
          soloIcono: true,
        ),
      ],
    ),
  ];

  List<Widget> _correccion(Colores c) => [
    Text(
      'Si el micrófono entendió mal, arréglalo y vuelvo a contar. Un renglón en '
      'blanco separa estrofas.',
      style: cuerpo(c),
    ),
    const SizedBox(height: 10),
    TextField(
      controller: _campo,
      maxLength: 3000,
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
