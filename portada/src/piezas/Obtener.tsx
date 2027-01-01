import { APP, GOOGLE_PLAY } from '../enlaces';

/** Cómo conseguir la app: descargarla si ya se puede, o jugar en la web. */
export function Obtener() {
  if (GOOGLE_PLAY) {
    return (
      <div className="obtener">
        <a className="boton" href={GOOGLE_PLAY}>
          Descargar en Google Play
        </a>
        <a className="enlace" href={APP}>
          Jugar en el navegador
        </a>
      </div>
    );
  }
  return (
    <div className="obtener">
      <a className="boton" href={APP}>
        Jugar en el navegador
      </a>
      <p className="pronto">
        <svg viewBox="0 0 24 24" aria-hidden="true">
          <rect x="6.5" y="2.5" width="11" height="19" rx="2.2" />
          <path d="M10.5 18.5h3" />
        </svg>
        Pronto en Google Play
      </p>
    </div>
  );
}
