import lexico from '../../assets/lexico.json?url';
import type { Verso } from './contenido';

/** Lo que contesta el rival. Con `aviso` la batalla se detiene. */
export type Contestacion = { tuyo: Verso; suyo: Verso } | { aviso: string };
type Contestar = (texto: string) => Contestacion | null;

declare global {
  /** La deja lib/cerebro/para_la_web.dart, compilado a JavaScript. */
  var crearCerebro: ((lexico: string) => (texto: string) => string | null) | undefined;
}

let cargando: Promise<Contestar> | undefined;

/** El mismo cerebro de la app. Se baja una sola vez, cuando hace falta. */
export function abrirCerebro(): Promise<Contestar> {
  cargando ??= cargar().catch((error) => {
    cargando = undefined;
    throw error;
  });
  return cargando;
}

async function cargar(): Promise<Contestar> {
  const [palabras] = await Promise.all([bajarTexto(lexico), correr('/cerebro.js')]);
  const contestar = globalThis.crearCerebro!(palabras);
  return (texto) => {
    const json = contestar(texto);
    return json === null ? null : JSON.parse(json);
  };
}

async function bajarTexto(url: string) {
  const respuesta = await fetch(url);
  if (!respuesta.ok) throw new Error(`${url}: ${respuesta.status}`);
  return respuesta.text();
}

function correr(url: string) {
  return new Promise<void>((listo, fallo) => {
    const script = document.createElement('script');
    script.src = url;
    script.onload = () => listo();
    script.onerror = () => {
      script.remove();
      fallo(new Error(url));
    };
    document.head.append(script);
  });
}
