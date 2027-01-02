// Escucha una canción y entrega su letra, palabra por palabra. Corre aparte
// para no trabar la pantalla, y el audio nunca sale del dispositivo.
//
// Usa Whisper (MIT) con transformers.js (Apache 2.0). La biblioteca la deja
// herramientas/bajar_oido.sh en oido/; el modelo se baja de Hugging Face la
// primera vez y el navegador lo guarda.
import { env, pipeline } from './oido/transformers.min.js';

const MODELO = 'onnx-community/whisper-small_timestamped';
const REVISION = '65caa70f294b46e1c33ff820aae6b16d048ab818';
const TASA = 16000;

// El modelo oye hasta 30 segundos. Lo que cae en el borde de una ventana puede
// quedar cortado, así que se vuelve a oír en la siguiente.
const VENTANA = 28;
const BORDE = 2;

env.allowLocalModels = false;
env.backends.onnx.wasm.wasmPaths = new URL('./oido/', import.meta.url).href;

let modelo;
let sinTarjeta = false;

async function conTarjeta() {
  if (sinTarjeta) return false;
  try {
    const tarjeta = await navigator.gpu?.requestAdapter();
    return !!tarjeta && !tarjeta.info?.isFallbackAdapter;
  } catch {
    return false;
  }
}

async function cargar() {
  const pesos = new Map();
  const abrir = (device, dtype) =>
    pipeline('automatic-speech-recognition', MODELO, {
      device,
      dtype,
      revision: REVISION,
      progress_callback: (p) => {
        // Los archivos chicos no cuentan: harían saltar el avance.
        if (p.status !== 'progress' || !(p.total > 1e7)) return;
        pesos.set(p.file, [p.loaded, p.total]);
        if (pesos.size < 2) return;
        let van = 0;
        let total = 0;
        for (const [a, b] of pesos.values()) {
          van += a;
          total += b;
        }
        postMessage({ tipo: 'baja', avance: van / total });
      },
    });
  if (await conTarjeta()) {
    try {
      return await abrir('webgpu', 'q4');
    } catch (e) {
      console.warn('La tarjeta gráfica no sirvió:', e);
      sinTarjeta = true;
      pesos.clear();
    }
  }
  sinTarjeta = true;
  // Sin tarjeta gráfica, esta versión demora la mitad.
  return abrir('wasm', 'q8');
}

async function oir(oyente, sonido, desde) {
  // Un trozo mudo hace que el modelo invente.
  let fuerza = 0;
  for (const s of sonido) fuerza += s * s;
  if (Math.sqrt(fuerza / sonido.length) < 0.002) return [];
  const { chunks = [] } = await oyente(sonido, {
    language: 'es',
    task: 'transcribe',
    return_timestamps: 'word',
  });
  return chunks
    .filter((c) => c.text.trim())
    .map(({ text, timestamp: [a, b] }) => ({
      texto: text.trim(),
      desde: desde + (a ?? 0),
      hasta: desde + (b ?? a ?? 0),
    }));
}

async function transcribir(sonido) {
  modelo ??= cargar();
  let oyente = await modelo;
  postMessage({ tipo: 'listo' });
  const fin = sonido.length / TASA;
  let pos = 0;
  while (pos < fin - 0.5) {
    const hasta = Math.min(fin, pos + VENTANA);
    const trozo = sonido.subarray(
      Math.round(pos * TASA),
      Math.round(hasta * TASA),
    );
    let palabras;
    try {
      palabras = await oir(oyente, trozo, pos);
    } catch (e) {
      // Un teléfono puede quedarse sin memoria de video a mitad de camino.
      if (sinTarjeta) throw e;
      console.warn('La tarjeta gráfica se cayó:', e);
      sinTarjeta = true;
      modelo = cargar();
      oyente = await modelo;
      postMessage({ tipo: 'listo' });
      palabras = await oir(oyente, trozo, pos);
    }
    let sigue = fin;
    if (hasta < fin) {
      sigue = hasta - BORDE;
      const corte = palabras.findIndex((p) => p.hasta > hasta - BORDE);
      if (corte >= 0) {
        // Siempre avanza, aunque los tiempos vengan mal.
        sigue = Math.max(pos + VENTANA / 2, palabras[corte].desde - 0.1);
        palabras = palabras.slice(0, corte);
      }
    }
    pos = sigue;
    postMessage({ tipo: 'letra', palabras, hasta: pos });
  }
  postMessage({ tipo: 'fin' });
}

onmessage = ({ data }) => {
  transcribir(data).catch((e) => {
    console.error(e);
    modelo = undefined;
    postMessage({ tipo: 'falla' });
  });
};
