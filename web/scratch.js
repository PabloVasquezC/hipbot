// El vinilo bajo el dedo: lee un trozo de la pista hacia adelante y hacia atrás,
// a la velocidad de la mano. Lo usa lib/voz/scratch_web.dart.

// Qué tan rápido la aguja alcanza a la mano, en 1/s. El navegador avisa dónde
// está el dedo 60 veces por segundo: seguirlo más de cerca se oiría como zumbido.
const AGARRE = 60;

class Scratch extends AudioWorkletProcessor {
  constructor() {
    super();
    this.canales = null;
    this.volumen = 0;
    this.port.onmessage = ({ data }) => {
      if (data.canales) {
        this.canales = data.canales;
        this.nivel = data.nivel;
        this.van = data.desde;
        // Lo que alcanza a girar mientras la mano lo frena.
        this.va = data.velocidad * sampleRate;
        this.base = this.van + this.va / AGARRE;
        this.mano = this.base;
        this.tomado = true;
      } else if (data.soltar) {
        this.tomado = false;
      } else if (this.tomado) {
        this.mano = this.base + data.segundos * sampleRate;
      }
    };
  }

  process(_, [salida]) {
    const canales = this.canales;
    if (!canales) return true;
    const largo = canales[0].length, dt = 1 / sampleRate, tope = 8 * sampleRate;
    for (let i = 0; i < salida[0].length; i++) {
      const fuerza = AGARRE * AGARRE * (this.mano - this.van) - 2 * AGARRE * this.va;
      this.va = Math.max(-tope, Math.min(tope, this.va + fuerza * dt));
      this.van += this.va * dt;
      // Un vinilo quieto no suena.
      const quiere = this.tomado ? Math.min(1, (4 * Math.abs(this.va)) / sampleRate) : 0;
      this.volumen += (quiere - this.volumen) * Math.min(1, 250 * dt);
      const lugar = ((this.van % largo) + largo) % largo;
      const a = Math.floor(lugar) % largo, b = (a + 1) % largo, f = lugar - Math.floor(lugar);
      for (let c = 0; c < salida.length; c++) {
        const x = canales[c % canales.length];
        salida[c][i] = (x[a] + (x[b] - x[a]) * f) * this.volumen * this.nivel;
      }
    }
    if (!this.tomado && this.volumen < 1e-4) this.canales = null;
    return true;
  }
}

registerProcessor('scratch', Scratch);
