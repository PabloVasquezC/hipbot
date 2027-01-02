import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../entrena/marcas.dart';
import '../entrena/minuto.dart';
import '../entrena/sesion.dart';
import '../imagen/lamina.dart';
import '../tema.dart';
import '../widgets/analisis.dart';
import '../widgets/compartir.dart';
import '../widgets/escenario.dart';
import '../widgets/guardar.dart';
import '../widgets/opciones.dart';
import '../widgets/pagina.dart';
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
    final versos = partirMinuto(s.texto, hablando ? s.llegadas : const []);
    if (versos.isEmpty) {
      return cortar(
        hablando
            ? 'No te escuché. Revisa el micrófono y prueba otra vez.'
            : 'No alcanzaste a escribir nada. Prueba otra vez.',
      );
    }
    mostrarResultado();
    if (crisis) return;
    for (final v in versos) {
      widget.perfil.anotarVerso(
        primero: false,
        cierre: widget.cerebro.leer(v)?.palabraFinal,
      );
    }
    _record = false;
    _analizar(versos);
  }

  void _analizar(List<String> versos) {
    final a = Analisis(versos, tildar: widget.cerebro.tildar);
    final record = widget.perfil.anotarMarca(marcaDeMinuto(_segundos), a.total);
    setState(() {
      _analisis = a;
      _record = _record || record;
    });
  }

  bool _corregir(String texto) {
    final versos = partirMinuto(texto, const []);
    if (versos.isEmpty) return false;
    if (widget.cerebro.hayCrisis(texto)) {
      setState(() => crisis = true);
    } else {
      _analizar(versos);
    }
    return true;
  }

  @override
  List<Widget> presentar(Colores c) => [
    Text(
      'Solo tú y la pista. Rapea lo que quieras hasta que se acabe el tiempo: '
      'al final separo tus versos, pinto lo que rima y te doy tu puntaje.',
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
    return [
      const SizedBox(height: 8),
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
      DatosDeAnalisis(a, masLarga: 'Tu rima más larga'),
      const Subtitulo('Qué practicar'),
      Text(a.consejo, style: cuerpo(c)),
      const Subtitulo('Tu letra'),
      LetraAnalizada(
        a,
        porQueCorregir:
            'Si el micrófono entendió mal, arréglalo y vuelvo a contar.',
        alCorregir: _corregir,
        acciones: [
          Guardar(a.lineas, widget.perfil, delBot: false),
          Compartir(
            () => Lamina([
              Estrofa(a.lineas, a.rimario.tramos),
            ], titulo: widget.perfil.nombre),
            soloIcono: true,
          ),
        ],
      ),
      const SizedBox(height: 20),
      ...botonesDelFinal(c, 'Rapear otra vez'),
    ];
  }
}
