import aprende from '../capturas/aprende.webp';
import entrena from '../capturas/entrena.webp';
import inicio from '../capturas/inicio.webp';
import { GOOGLE_PLAY } from '../enlaces';
import { Obtener } from '../piezas/Obtener';

/** El cierre: la app en el teléfono y cómo conseguirla. */
export function Descarga() {
  return (
    <section id="descarga" className="descarga">
      <div className="humo blanco" />
      <div className="humo color" />
      <div className="explica">
        <h2>Llévate la batalla en el teléfono</h2>
        <p>
          Hipbot está pensada para el celular: la abres, prendes el micrófono y rapeas.
          {!GOOGLE_PLAY && ' Mientras llega a la tienda, se juega completa desde el navegador.'}
        </p>
        <Obtener />
      </div>
      <div className="telefonos">
        <img src={entrena} alt="Los entrenamientos de la app, para practicar sin rival" loading="lazy" />
        <img src={inicio} alt="La app lista para batallar contra Hipbot" loading="lazy" />
        <img src={aprende} alt="Las lecciones del módulo Aprende" loading="lazy" />
      </div>
    </section>
  );
}
