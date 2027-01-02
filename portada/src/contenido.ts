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

/**
 * Algunas de lib/voz/pistas.dart, con su archivo. Suenan desde los archivos de la app.
 * Las de productores llevan el crédito que pide su licencia.
 */
const ccBy = (version: string) => ({ nombre: `CC BY ${version}`, url: `https://creativecommons.org/licenses/by/${version}/` });
const sk = { autor: 'SK', fuente: 'https://freemusicarchive.org/music/SK/20160923191558199/', licencia: ccBy('4.0') };
const diesel = {
  autor: 'Tricky Diesel',
  fuente: 'https://freemusicarchive.org/music/Tricky_Diesel/Give_Me_a_Beat/',
  licencia: ccBy('3.0'),
};
export const pistas = [
  { archivo: 'bottles.ogg', nombre: 'Bottles After Bottles', bpm: 70, credito: sk },
  { archivo: 'heat.ogg', nombre: 'Heat', bpm: 76, credito: diesel },
  { archivo: 'did_it_all.flac', nombre: 'Did It All for the Money', bpm: 88, credito: sk },
  { archivo: 'my_love.ogg', nombre: 'My Love', bpm: 90, credito: diesel },
  { archivo: 'lets_get_it.ogg', nombre: "Let's Get It", bpm: 95, credito: sk },
  { archivo: 'boombap.flac', nombre: 'Boom bap', bpm: 90, credito: null },
].map((p) => ({ ...p, id: p.archivo, audio: `${APP}assets/assets/pistas/${p.archivo}` }));
