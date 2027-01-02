import 'package:material_ui/material_ui.dart';

import '../cerebro/fonetica.dart';
import '../entrena/calza.dart';
import '../entrena/retos.dart';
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
  var _practica = Practica.todo;
  var _record = false;

  /// Lo que demora este micrófono, según la partida anterior.
  static double? _demora;

  String get _marca => marcaDeCalza(_nivel, _practica);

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
      practica: _practica,
      demora: _demora,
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
    if (hablando && _juego.calzadas > 2) _demora = _juego.demora;
    _juego.pasar(double.infinity);
    mostrarResultado();
    if (crisis) return;
    _record = widget.perfil.anotarMarca(_marca, _juego.puntos);
  }

  void _escribir(String texto) {
    _campo.clear();
    _foco.requestFocus();
    if (palabras(texto).isNotEmpty) sesion?.escribir(texto);
  }

  @override
  List<Widget> presentar(Colores c) => [
    Text(
      'Cada ficha trae un reto, y se cumple cuando toca la línea. Con «-ado» '
      'sirve «cansado», y su color es la vocal. Las barras que cruzan la pista '
      'piden un recurso: «Lo opuesto de noche» se cumple con «día».',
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
        Nivel.medio => 'Una ficha por compás y más recursos.',
        Nivel.dificil =>
          'Dos fichas por compás, con terminaciones esdrújulas y anagramas.',
      }, style: cuerpo(c)),
    ),
    Opciones(
      titulo: 'Qué practicas',
      opciones: {for (final p in Practica.values) p: p.nombre},
      elegida: _practica,
      alElegir: (p) => setState(() => _practica = p),
    ),
    ...preparativos(c),
    if (_practica != Practica.terminaciones) ...[
      const Subtitulo('Los recursos de este nivel'),
      for (final familia in recursosDelJuego[_nivel]!)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${familia.first.nombre}. ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: familia.first.explicacion),
              ],
            ),
            style: cuerpo(c),
          ),
        ),
    ],
    const Subtitulo('Cómo se gana'),
    for (final regla in const [
      'Una rima completa vale $puntosPorRima puntos. Si solo calzan las vocales, '
          '$puntosPorCasi.',
      'Un recurso vale $puntosPorRecurso.',
      'Cumplirlo justo a tiempo suma $puntosATiempo más.',
      'Con 5 seguidos los puntos valen doble, y con 10, triple.',
      'Repetir una palabra no cuenta.',
      'El micrófono demora en entregar cada palabra. Mientras llega, la ficha '
          'se queda esperando en la línea, y esa demora no te quita puntos.',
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
    if (ultima.perdida) {
      return ('Era «${ultima.reto.ejemplos.first}»', c.apagada);
    }
    final color = colorDeReto(ultima.reto, c.acento);
    return switch ((ultima.reto, ultima.calce!.pleno, ultima.aTiempo)) {
      (Recurso(:final nombre), _, _) => ('¡$nombre!', color),
      (_, true, true) => ('¡Clavada!', color),
      (_, true, false) => ('Calzó', color),
      (_, false, _) => ('Casi igual', color),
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
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(juicio, style: titular(color, 26)),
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
                    final n => 'Viene ${n.reto.texto}',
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
    // Las que piden lo mismo van juntas.
    final grupos = <Reto, List<Nota>>{};
    for (final n in j.notas) {
      (grupos[n.reto] ??= []).add(n);
    }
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
            : 'Tu récord en ${_nivel.nombre} es ${widget.perfil.marca(_marca)}.',
        textAlign: TextAlign.center,
        style: cuerpo(c),
      ),
      const SizedBox(height: 16),
      Text(
        'Cumpliste ${j.calzadas} de ${j.notas.length}, ${j.aTiempo} justo a '
        'tiempo. Tu mejor racha fue de ${j.mejorRacha}.',
        textAlign: TextAlign.center,
        style: cuerpo(c),
      ),
      const SizedBox(height: 20),
      ...botonesDelFinal(c, 'Jugar otra vez'),
      const Subtitulo('Reto por reto'),
      Tarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [for (final g in grupos.values) _fila(c, g)],
        ),
      ),
    ];
  }

  /// Un reto, lo que se dijo y, si faltó, qué podía ser.
  Widget _fila(Colores c, List<Nota> grupo) {
    final reto = grupo.first.reto;
    final dichas = [for (final n in grupo) ?n.calce?.dicho];
    final faltan = grupo.length - dichas.length;
    final ideas = reto.ejemplos.where((e) => !dichas.contains(e)).take(2);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(reto.texto, style: titular(colorDeReto(reto, c.acento), 24)),
          if (dichas.isNotEmpty)
            Text(
              dichas.join(', '),
              style: cuerpo(c).copyWith(fontWeight: FontWeight.w600),
            ),
          if (faltan > 0)
            Text(
              '${faltan == 1 ? 'Faltó 1' : 'Faltaron $faltan'}.'
              '${ideas.isEmpty ? '' : ' Podía ser «${ideas.join('» o «')}».'}',
              style: cuerpo(c).copyWith(color: c.apagada),
            ),
        ],
      ),
    );
  }
}
