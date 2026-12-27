/// Palabras que se oponen, para reconocer una antítesis.
library;

import 'fonetica.dart';

/// Un par por línea, con las formas de cada lado. Van solo oposiciones que no
/// dependen del contexto.
const _pares = '''
día días | noche noches
luz luces | sombra sombras oscuridad
sol | luna
vida vidas vivir | muerte muertes morir
vivo viva vivos vivas | muerto muerta muertos muertas
nace nacer nací | muere morir morí
cielo cielos | infierno infiernos
cielo cielos | suelo suelos
ángel ángeles | demonio demonios diablo diablos
dios | diablo demonio
amor amores amar | odio odios odiar
amor amores | olvido
amo amas ama | odio odias odia
amigo amiga amigos amigas | enemigo enemiga enemigos enemigas
paz | guerra guerras
fuego fuegos | hielo hielos agua
calor | frío
caliente calientes | frío fría fríos frías
blanco blanca blancos blancas | negro negra negros negras
claro clara claros claras | oscuro oscura oscuros oscuras
arriba | abajo
alto alta altos altas | bajo baja bajos bajas
subo subes sube suben subir | bajo bajas baja bajan bajar
sube suben subes subir | cae caen caes caer
levanto levantas levanta levantar | caigo caes cae caer
dentro adentro | fuera afuera
cerca | lejos
entrar entro entras entra entrada | salir salgo sales sale salida
abrir abro abres abre | cerrar cierro cierras cierra
abierto abierta abiertos abiertas | cerrado cerrada cerrados cerradas
primero primera primeros primeras | último última últimos últimas
principio inicio comienzo | fin final
empieza empiezo empiezas empezar | acaba acabo acabas acabar termina termino terminas terminar
antes | después
ayer | hoy mañana
pasado | futuro
joven jóvenes | viejo vieja viejos viejas
nuevo nueva nuevos nuevas | viejo vieja viejos viejas
grande grandes | pequeño pequeña pequeños pequeñas chico chica chicos chicas
gigante gigantes | enano enana enanos enanas
largo larga largos largas | corto corta cortos cortas
fuerte fuertes | débil débiles
fuerza | debilidad
rápido rápida rápidos rápidas | lento lenta lentos lentas
lleno llena llenos llenas | vacío vacía vacíos vacías
rico rica ricos ricas | pobre pobres
riqueza | pobreza
bueno buena buenos buenas | malo mala malos malas
bien | mal
mejor mejores | peor peores
verdad verdades | mentira mentiras
verdadero verdadera verdaderos verdaderas | falso falsa falsos falsas
ganar gano ganas gana gané ganador | perder pierdo pierdes pierde perdí perdedor
victoria victorias | derrota derrotas
éxito éxitos | fracaso fracasos
mucho mucha muchos muchas | poco poca pocos pocas
más | menos
todo todos toda todas | nada nadie ninguno
siempre | nunca jamás
reír río ríes ríe risa risas | llorar lloro lloras llora llanto llantos
alegría alegrías | tristeza tristezas pena penas
alegre alegres feliz felices | triste tristes
placer | dolor
valiente valientes | cobarde cobardes
silencio silencios | ruido ruidos grito gritos
hablar hablo hablas habla | callar callo callas calla
rey reyes | plebeyo plebeyos peón peones
maestro maestros maestra | alumno alumnos alumna
libre libres libertad | preso presos presa cárcel cadenas
despierto despierta despiertos despiertas | dormido dormida dormidos dormidas
recuerdo recuerdos recordar | olvido olvidos olvidar
construir construyo construye | destruir destruyo destruye
norte | sur
''';

final _opuestas = () {
  final mapa = <String, Set<String>>{};
  for (final par in _pares.trim().split('\n')) {
    final [unas, otras] = [
      for (final lado in par.split('|')) lado.trim().split(' ').map(sinTildes),
    ];
    for (final a in unas) {
      for (final b in otras) {
        (mapa[a] ??= {}).add(b);
        (mapa[b] ??= {}).add(a);
      }
    }
  }
  return mapa;
}();

bool sonOpuestas(String a, String b) =>
    _opuestas[sinTildes(a)]?.contains(sinTildes(b)) ?? false;
