import { type CSSProperties, useEffect, useRef, useState } from 'react';
import { pistas } from '../contenido';

/** Las pistas de la app, para escucharlas. La que suena late a su tempo. */
export function Pistas() {
  const audio = useRef<HTMLAudioElement>(null);
  const [suena, setSuena] = useState<string | null>(null);
  const [fallo, setFallo] = useState(false);
  const pista = pistas.find((p) => p.id === suena);

  useEffect(() => {
    const a = audio.current;
    if (!a || !pista) return;
    a.src = pista.audio;
    // Cambiar de pista interrumpe la anterior, y eso no es una falla.
    a.play().catch((e: DOMException) => {
      if (e.name === 'AbortError') return;
      setFallo(true);
      setSuena(null);
    });
    return () => a.pause();
  }, [pista]);

  return (
    <section id="pistas" className="pistas">
      <ul>
        {pistas.map((p) => (
          <li key={p.id}>
            <button
              type="button"
              aria-pressed={p.id === suena}
              style={{ '--golpe': `${60 / p.bpm}s` } as CSSProperties}
              onClick={() => {
                setFallo(false);
                setSuena(p.id === suena ? null : p.id);
              }}
            >
              <svg viewBox="0 0 24 24" aria-hidden="true">
                {p.id === suena ? <path d="M6 5h4v14H6zM14 5h4v14h-4z" /> : <path d="M7 4.5v15l12-7.5z" />}
              </svg>
              <span className="nombre">{p.nombre}</span>
              <span className="tempo">{p.bpm} BPM</span>
            </button>
          </li>
        ))}
      </ul>
      <div className="explica">
        <h2>Elige la pista y rapea encima</h2>
        <p>
          Trae 27, casi todas de productores de verdad, y también puedes cargar la tuya. El rival entra a tiempo, con cada sílaba en su lugar del
          compás.
        </p>
        <p>Batalla libre, en 4x4 o en 8x8, sobre un concepto o con objetos que salen en cada turno.</p>
        {pista?.credito && (
          <p>
            «{pista.nombre}» es de <a href={pista.credito.fuente}>{pista.credito.autor}</a>, con licencia{' '}
            <a href={pista.credito.licencia.url}>{pista.credito.licencia.nombre}</a>. Es un tramo, con el volumen
            emparejado.
          </p>
        )}
        <p role="status">{fallo && 'La pista no cargó. Revisa tu conexión y tócala otra vez.'}</p>
      </div>
      <audio ref={audio} loop preload="none" />
    </section>
  );
}
