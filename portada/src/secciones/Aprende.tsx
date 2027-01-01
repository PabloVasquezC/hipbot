import { useState } from 'react';
import microfono from '../../../assets/escena/aprende.webp';
import { lecciones } from '../contenido';

/** Todas las lecciones a la vista; la elegida muestra su ejemplo. */
export function Aprende() {
  const [lugar, setLugar] = useState(() => lecciones.findIndex((l) => l.titulo === 'Calambur'));
  const leccion = lecciones[lugar];

  return (
    <section id="aprende" className="aprende">
      <div className="explica">
        <h2>{lecciones.length} lecciones para rimar mejor</h2>
        <p>Recursos literarios y estructuras poéticas, con ejemplos y preguntas. Toca una para ver cómo suena.</p>
      </div>
      <div className="muro">
        {lecciones.map((l, i) => (
          <button key={l.titulo} type="button" aria-pressed={i === lugar} onClick={() => setLugar(i)}>
            {l.titulo}
          </button>
        ))}
      </div>
      <div className="ejemplo" aria-live="polite">
        <img src={microfono} alt="" loading="lazy" />
        <h3>{leccion.titulo}</h3>
        <p>{leccion.resumen}</p>
        <blockquote data-largo={leccion.ejemplo.split('\n').length > 6 || undefined}>
          {leccion.ejemplo.split('*').map((t, i) => (i % 2 ? <em key={i}>{t}</em> : t))}
        </blockquote>
      </div>
    </section>
  );
}
