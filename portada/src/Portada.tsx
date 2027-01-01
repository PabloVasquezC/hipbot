import { type CSSProperties, useState } from 'react';
import { rivales } from './contenido';
import { APP } from './enlaces';
import { Aprende } from './secciones/Aprende';
import { Batalla } from './secciones/Batalla';
import { Descarga } from './secciones/Descarga';
import { Etapas } from './secciones/Etapas';
import { Pistas } from './secciones/Pistas';
import { Rimas } from './secciones/Rimas';

/** Negro o blanco, el que más contraste: como `Colores.tintaSobre` en la app. */
function tintaSobre(color: string) {
  const [r, g, b] = [1, 3, 5].map((i) => (parseInt(color.slice(i, i + 2), 16) / 255) ** 2.2);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.179 ? '#17150f' : '#fff';
}

export function Portada() {
  const [lugar, setLugar] = useState(0);
  const rival = rivales[lugar];

  return (
    // El rival elegido ilumina toda la página, como en la app.
    <div className="portada" style={{ '--acento': rival.color, '--sobre-acento': tintaSobre(rival.color) } as CSSProperties}>
      <header className="barra">
        <a className="marca" href="#batalla">
          Hipbot
        </a>
        <nav aria-label="Secciones">
          <a href="#rimas">Rimas</a>
          <a href="#etapas">Etapas</a>
          <a href="#aprende">Aprende</a>
          <a href="#pistas">Pistas</a>
        </nav>
        <a className="abrir" href={APP}>
          Abrir la app
        </a>
      </header>
      <main>
        <Batalla lugar={lugar} onElegir={setLugar} />
        <Rimas />
        <Etapas />
        <Aprende />
        <Pistas />
        <Descarga />
      </main>
    </div>
  );
}
