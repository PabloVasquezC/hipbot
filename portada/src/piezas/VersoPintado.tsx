import type { CSSProperties } from 'react';
import type { Verso } from '../contenido';

/** Un verso con sus rimas a color: el mismo color es el mismo sonido. */
export function VersoPintado({ verso }: { verso: Verso }) {
  return verso.map(([texto, timbre], i) =>
    timbre ? (
      <span key={i} className="timbre" data-timbre={timbre} style={{ '--timbre': `var(--t-${timbre})` } as CSSProperties}>
        {texto}
      </span>
    ) : (
      texto
    ),
  );
}
