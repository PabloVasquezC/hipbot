import 'package:material_ui/material_ui.dart';

import '../cerebro/fonetica.dart';
import '../entrena/calza.dart';
import '../entrena/sesion.dart';
import '../tema.dart';
import '../widgets/carriles.dart';
import '../widgets/estrellas.dart';
import '../widgets/opciones.dart';
import '../widgets/pagina.dart';
import 'entrenamiento.dart';

/// El juego de calzar terminaciones que llegan con la pista.
class Calza extends PantallaDeEntrenamiento {
  const Calza({
    super.key,
    required super.cerebro,
    required super.perfil,
    required super.voz,
  });

  @override
  State<Calza> createState() => _CalzaState();
}

class _CalzaState extends EstadoDeEntrenamiento<Calza> {
  final _campo = TextEditingController();
  final _foco = FocusNode();
  var _nivel = Nivel.facil;
  late JuegoDeCalzar _juego;
  var _record = false;

  @override
  void dispose() {
    _campo.dispose();
    _foco.dispose();
    super.dispose();
  }

  @override
  String get titulo => 'Calza la rima';

  @override
  Sesion crearSesion() {
    final pista = widget.perfil.pista;
    _juego = JuegoDeCalzar(
      _nivel,
      segundosPorCompas: pista.compas,
      tildar: widget.cerebro.tildar,
      hablando: hablando,
    );
    _campo.clear();
    if (!hablando) _foco.requestFocus();
    late final Sesion nueva;
    return nueva = Sesion(
      voz: widget.voz,
      pista: pista,
      compases: _juego.compases,
      hablando: hablando,
      vsync: this,
      alMarcar: (van) {
        if (_juego.pasar(van)) setState(() {});
      },
      alOir: () => setState(() => _juego.oir(nueva.oidas, nueva.llegadas)),
      alTerminar: alTerminar,
      alFallar: cortar,
    );
  }

  @override
  void alTerminar() {
    _juego.pasar(double.infinity);
    mostrarResultado();
    if (crisis) return;
    _record = widget.perfil.anotarMarca(_nivel.marca, _juego.puntos);
  }

  void _escribir(String texto) {
    _campo.clear();
    _foco.requestFocus();
    if (palabras(texto).isNotEmpty) sesion?.escribir(texto);
  }

  @override
  List<Widget> presentar(Colores c) => [
    Text(
      'Cada ficha trae una terminación. Cuando toque la línea, di una palabra '
      'que termine así: con «-ado» sirve «cansado». El color es su vocal.',
      style: cuerpo(c),
    ),
    const SizedBox(height: 16),
    Opciones(
      titulo: 'Nivel',
      opciones: {for (final n in Nivel.values) n: n.nombre},
      elegida: _nivel,
      alElegir: (n) => setState(() => _nivel = n),
    ),
    Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(switch (_nivel) {
        Nivel.facil =>
          'Una ficha cada dos compases, con terminaciones comunes.',
        Nivel.medio => 'Una ficha por compás.',
        Nivel.dificil =>
          'Dos fichas por compás, con esdrújulas. Cada terminación se repite '
              'cuatro veces.',
      }, style: cuerpo(c)),
    ),
    ...preparativos(c),
    const Subtitulo('Cómo se gana'),
    for (final regla in const [
      'Si suena todo igual desde el golpe de voz, son 3 puntos. Si solo '
          'calzan las vocales, 2.',
      'Decirla justo a tiempo suma 1 más.',
      'Con 5 seguidas los puntos valen doble, y con 10, triple.',
      'Repetir una palabra no cuenta.',
      'El micrófono demora en entregar cada palabra. El juego mide esa demora '
          'y la descuenta.',
    ])
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(regla, style: cuerpo(c)),
      ),
  ];

  /// Cómo estuvo la última ficha.
  (String, Color) _juicio(Colores c) {
    Nota? ultima;
    for (final n in _juego.notas) {
      if (n.resuelta == null) continue;
      if (ultima == null || n.resuelta! >= ultima.resuelta!) ultima = n;
    }
    if (ultima == null) return ('', c.tinta);
    if (ultima.perdida) return ('Se fue', c.apagada);
    final color = Colores.timbres[ultima.terminacion.timbre]!;
    return switch ((ultima.tipo, ultima.aTiempo)) {
      (TipoRima.consonante, true) => ('¡Clavada!', color),
      (TipoRima.consonante, false) => ('Calzó', color),
      (_, true) => ('Casi igual, a tiempo', color),
      (_, false) => ('Casi igual', color),
    };
  }

  @override
  Widget jugar(Colores c) {
    final s = sesion!;
    final (juicio, color) = _juicio(c);
    final oidas = s.oidas;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
          child: Row(
            children: [
              Text(
                '${_juego.puntos}',
                semanticsLabel: '${_juego.puntos} puntos',
                style: titular(c.tinta, 40),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    juicio,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: titular(color, 26),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _juego.multiplicador > 1
                    ? '×${_juego.multiplicador}'
                    : 'Racha ${_juego.racha}',
                style: _juego.multiplicador > 1
                    ? titular(c.acento, 40)
                    : TextStyle(fontSize: 16, color: c.tinta),
              ),
            ],
          ),
        ),
        ValueListenableBuilder(
          valueListenable: s.van,
          builder: (_, van, _) => LinearProgressIndicator(
            value: ((van ?? 0) / _juego.compases).clamp(0, 1),
            minHeight: 3,
            color: c.acento,
            backgroundColor: c.borde,
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  label: switch (_juego.siguiente) {
                    null => 'No quedan fichas',
                    final n => 'Viene -${n.terminacion.texto}',
                  },
                  liveRegion: true,
                  child: Carriles(_juego, s.van),
                ),
              ),
              Center(
                child: ValueListenableBuilder(
                  valueListenable: s.van,
                  builder: (_, van, _) => Text(
                    cuenta(van) ?? '',
                    style: titular(c.tinta, van == null ? 32 : 84),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: hablando
              ? Row(
                  children: [
                    Icon(Icons.mic, color: c.acento),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        oidas.isEmpty
                            ? 'Te escucho'
                            : oidas
                                  .skip(oidas.length > 3 ? oidas.length - 3 : 0)
                                  .join(' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, color: c.tinta),
                      ),
                    ),
                    TextButton(
                      onPressed: s.cerrar,
                      style: botonTexto(c),
                      child: const Text('Terminar'),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _campo,
                        focusNode: _foco,
                        maxLength: 60,
                        autocorrect: false,
                        textInputAction: TextInputAction.send,
                        // Sin esto el teclado se cierra con cada palabra.
                        onEditingComplete: () {},
                        onSubmitted: _escribir,
                        style: TextStyle(fontSize: 17, color: c.tinta),
                        cursorColor: c.rima,
                        decoration: decorarCampo(c, ejemplo: 'Tu palabra'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => _escribir(_campo.text),
                      style: botonLleno(c),
                      child: const Text('Tirar'),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  @override
  List<Widget> resultado(Colores c) {
    final j = _juego, puntos = j.puntos;
    final grupos = <List<Nota>>[
      for (var i = 0; i < j.notas.length; i += j.nivel.grupo)
        j.notas.sublist(i, i + j.nivel.grupo),
    ];
    return [
      const SizedBox(height: 8),
      Center(child: Estrellas(j.estrellas, tamano: 48)),
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Text(
          puntos == 1 ? '1 punto' : '$puntos puntos',
          textAlign: TextAlign.center,
          style: titular(c.tinta, 52),
        ),
      ),
      Text(
        _record
            ? 'Es tu nuevo récord en ${_nivel.nombre}.'
            : 'Tu récord en ${_nivel.nombre} es ${widget.perfil.marca(_nivel.marca)}.',
        textAlign: TextAlign.center,
        style: cuerpo(c),
      ),
      const SizedBox(height: 16),
      Text(
        'Calzaste ${j.calzadas} de ${j.notas.length}, ${j.aTiempo} justo a '
        'tiempo. Tu mejor racha fue de ${j.mejorRacha}.',
        textAlign: TextAlign.center,
        style: cuerpo(c),
      ),
      const SizedBox(height: 20),
      ...botonesDelFinal(c, 'Jugar otra vez'),
      const Subtitulo('Tus rimas'),
      Tarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [for (final g in grupos) _fila(c, g)],
        ),
      ),
    ];
  }

  /// Una terminación, lo que se dijo y, si faltó alguna, qué podía ser.
  Widget _fila(Colores c, List<Nota> grupo) {
    final t = grupo.first.terminacion;
    final dichas = [for (final n in grupo) ?n.palabra];
    final faltan = grupo.length - dichas.length;
    final ideas = t.ejemplos.where((e) => !dichas.contains(e)).take(2);
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              '-${t.texto}',
              style: titular(Colores.timbres[t.timbre]!, 24),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dichas.isNotEmpty)
                  Text(
                    dichas.join(', '),
                    style: cuerpo(c).copyWith(fontWeight: FontWeight.w600),
                  ),
                if (faltan > 0)
                  Text(
                    '${faltan == 1 ? 'Faltó 1' : 'Faltaron $faltan'}. Podía ser '
                    '«${ideas.join('» o «')}».',
                    style: cuerpo(c).copyWith(color: c.apagada),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
