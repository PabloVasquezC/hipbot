import { type CSSProperties, type FormEvent, useEffect, useState } from 'react';
import { abrirCerebro, type Contestacion } from '../cerebro';
import { rivales, titular } from '../contenido';
import { Obtener } from '../piezas/Obtener';
import { VersoPintado } from '../piezas/VersoPintado';

type Props = { lugar: number; onElegir: (lugar: number) => void };

/** La tarima: se elige rival y se le tira una línea ahí mismo. */
export function Batalla({ lugar, onElegir }: Props) {
  const rival = rivales[lugar];
  const [texto, setTexto] = useState('');
  const [dicho, setDicho] = useState<Contestacion | null>(null);
  const [nota, setNota] = useState('');
  const [pensando, setPensando] = useState(false);
  const [habla, setHabla] = useState(false);

  useEffect(() => {
    if (!habla) return;
    const fin = setTimeout(() => setHabla(false), 1800);
    return () => clearTimeout(fin);
  }, [habla, dicho, lugar]);

  function elegir(nuevo: number) {
    onElegir(nuevo);
    setDicho(null);
    setHabla(true);
  }

  async function rimar(e: FormEvent) {
    e.preventDefault();
    setNota('');
    if (!texto.trim()) return setNota('Escribe una línea para que te responda.');
    setPensando(true);
    try {
      const contestar = await abrirCerebro();
      const c = contestar(texto.trim());
      if (!c) return setNota('Escribe al menos una palabra.');
      setDicho(c);
      setHabla(!('aviso' in c));
      setTexto('');
    } catch {
      setNota('No se pudo cargar al rival. Revisa tu conexión y toca Rimar otra vez.');
    } finally {
      setPensando(false);
    }
  }

  return (
    <section id="batalla" className="tarima">
      <div className="humo blanco" />
      <div className="humo color" />

      <div className="elenco" aria-hidden="true">
        {rivales.map((r, i) => {
          // A cuántos lugares está del elegido, hacia uno u otro lado.
          const vuelta = (i - lugar + rivales.length) % rivales.length;
          const lado = vuelta > rivales.length / 2 ? vuelta - rivales.length : vuelta;
          return (
            <button
              key={r.id}
              type="button"
              tabIndex={-1}
              className="figura"
              data-lado={lado}
              data-habla={lado === 0 && habla}
              style={{ '--lado': lado, '--lejos': Math.abs(lado) } as CSSProperties}
              onClick={() => lado && elegir(i)}
            >
              <img src={r.figura} alt="" draggable={false} />
              <img className="boca" src={r.boca} alt="" draggable={false} />
            </button>
          );
        })}
      </div>

      <div className="presentacion">
        <h1>
          {titular.map((verso, i) => (
            <span key={i} className="renglon">
              <VersoPintado verso={verso} />{' '}
            </span>
          ))}
        </h1>
        <p>
          Hipbot es una app de freestyle en español. Tiras tu línea, hablada o escrita, y el rival te la
          devuelve rimando sobre la pista.
        </p>
        <Obtener />
      </div>

      <div className="duelo">
        <fieldset className="rivales">
          <legend>Contra quién</legend>
          {rivales.map((r, i) => (
            <label key={r.id} style={{ '--suyo': r.color } as CSSProperties}>
              <input type="radio" name="rival" checked={i === lugar} onChange={() => elegir(i)} />
              <span>{r.nombre}</span>
            </label>
          ))}
        </fieldset>

        <div className="cruce" aria-live="polite">
          {dicho && 'aviso' in dicho ? (
            <p className="aviso">{dicho.aviso}</p>
          ) : (
            <>
              <p className="tuyo">{dicho ? <VersoPintado verso={dicho.tuyo} /> : rival.estilo}</p>
              <p className="suyo" key={dicho ? JSON.stringify(dicho.suyo) : rival.id}>
                {dicho ? <VersoPintado verso={dicho.suyo} /> : rival.saludo}
              </p>
            </>
          )}
        </div>

        <form onSubmit={rimar}>
          <label className="oculto" htmlFor="verso">
            Tu verso contra {rival.nombre}
          </label>
          <input
            id="verso"
            value={texto}
            maxLength={120}
            autoComplete="off"
            placeholder="Tira tu verso"
            aria-describedby="nota"
            onFocus={() => void abrirCerebro().catch(() => {})}
            onChange={(e) => setTexto(e.target.value)}
          />
          <button className="boton" disabled={pensando}>
            Rimar
          </button>
          <p id="nota" role="status">
            {nota}
          </p>
        </form>
      </div>
    </section>
  );
}
