import alex from '../../assets/escena/alex.webp';
import alexBoca from '../../assets/escena/alex_boca.webp';
import bruno from '../../assets/escena/bruno.webp';
import brunoBoca from '../../assets/escena/bruno_boca.webp';
import chispa from '../../assets/escena/chispa.webp';
import chispaBoca from '../../assets/escena/chispa_boca.webp';
import dora from '../../assets/escena/dora.webp';
import doraBoca from '../../assets/escena/dora_boca.webp';
import hipbot from '../../assets/escena/hipbot.webp';
import hipbotBoca from '../../assets/escena/hipbot_boca.webp';
import { APP } from './enlaces';
// Lo escribe herramientas/contenido_portada.dart con los textos de la app.
import datos from './contenido.json';

/** Un pedazo de verso y, si rima, el sonido que le da color. */
export type Trozo = [texto: string, timbre: string | null];
export type Verso = Trozo[];

export const titular = datos.titular as Verso[];
export const letra = datos.letra as Verso[];
export const { etapas, lecciones } = datos;

const figuras: Record<string, [figura: string, boca: string]> = {
  hipbot: [hipbot, hipbotBoca],
  dora: [dora, doraBoca],
  bruno: [bruno, brunoBoca],
  alex: [alex, alexBoca],
  chispa: [chispa, chispaBoca],
};

export const rivales = datos.rivales.map((r) => {
  const [figura, boca] = figuras[r.id];
  return { ...r, figura, boca };
});
export type Rival = (typeof rivales)[number];

/** Las de lib/voz/pistas.dart. Suenan desde los archivos de la app. */
export const pistas = [
  { id: 'boombap', nombre: 'Boom bap', bpm: 90 },
  { id: 'trap', nombre: 'Trap', bpm: 70 },
  { id: 'lofi', nombre: 'Lo-fi', bpm: 80 },
  { id: 'vieja_escuela', nombre: 'Vieja escuela', bpm: 100 },
  { id: 'drill', nombre: 'Drill', bpm: 71 },
  { id: 'latina', nombre: 'Latina', bpm: 94 },
].map((p) => ({ ...p, audio: `${APP}assets/assets/pistas/${p.id}.flac` }));
