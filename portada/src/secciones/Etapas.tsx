import type { CSSProperties } from 'react';
import trofeo from '../../../assets/escena/etapas.webp';
import { etapas } from '../contenido';

/** Las etapas como una escalera que sube hasta el trofeo. */
export function Etapas() {
  return (
    <section id="etapas" className="etapas">
      <div className="explica">
        <h2>Diez etapas hasta la final</h2>
        <p>
          El rival tira una línea y tú la respondes cumpliendo una regla. Cada etapa pide algo más difícil, con
          vidas contadas y, en algunas, con reloj.
        </p>
      </div>
      <ol style={{ '--total': etapas.length } as CSSProperties}>
        {etapas.map((e, i) => (
          <li key={e.nombre} style={{ '--n': i } as CSSProperties}>
            <span className="numero">{i + 1}</span>
            <strong>{e.nombre}</strong>
            <span>{e.resumen}</span>
            {i === etapas.length - 1 && <img className="trofeo" src={trofeo} alt="" loading="lazy" />}
          </li>
        ))}
      </ol>
    </section>
  );
}
