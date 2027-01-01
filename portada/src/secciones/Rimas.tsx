import { type CSSProperties, useState } from 'react';
import { letra } from '../contenido';
import { VersoPintado } from '../piezas/VersoPintado';

const sonidos = [...new Set(letra.flat().flatMap(([, t]) => t ?? []))].sort(
  (a, b) => a.length - b.length || a.localeCompare(b),
);

/** Una letra pintada. Al tocar un sonido, solo queda encendido ese. */
export function Rimas() {
  const [solo, setSolo] = useState<string | null>(null);

  return (
    <section id="rimas" className="rimas">
      <div className="explica">
        <h2>Cada sonido tiene su color</h2>
        <p>
          La app pinta las sílabas que riman, también las de adentro del verso. Así ves de un vistazo dónde
          golpea una línea y dónde le falta.
        </p>
      </div>
      <div className="letra" data-solo={solo ?? undefined}>
        {solo && <style>{`.letra .timbre[data-timbre='${solo}'] { opacity: 1 }`}</style>}
        {letra.map((verso, i) => (
          <p key={i}>
            <VersoPintado verso={verso} />
          </p>
        ))}
      </div>
      <div className="sonidos" role="group" aria-label="Ver un solo sonido">
        {sonidos.map((s) => (
          <button
            key={s}
            type="button"
            aria-pressed={s === solo}
            style={{ '--timbre': `var(--t-${s})` } as CSSProperties}
            onClick={() => setSolo(s === solo ? null : s)}
          >
            {s}
          </button>
        ))}
      </div>
    </section>
  );
}
