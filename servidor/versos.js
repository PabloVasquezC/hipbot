import Anthropic from '@anthropic-ai/sdk';
import { zodOutputFormat } from '@anthropic-ai/sdk/helpers/zod';
import { z } from 'zod';

import { instrucciones } from './instrucciones.js';

const linea = z.string().trim().min(1).max(200);
const estrofa = z.array(linea).min(1).max(8);

/** Lo que manda la app. Los topes evitan que alguien use el modelo para otra cosa. */
const Pedido = z.object({
  lineas: estrofa,
  versos: z
    .array(z.object({ rima_con: z.string().trim().min(1).max(40) }))
    .min(1)
    .max(8),
  antes: z.array(z.object({ rival: estrofa, tu: estrofa })).max(4).default([]),
  ya_dicho: z.array(linea).max(16).default([]),
  rechazados: z
    .array(z.object({ verso: linea, motivo: z.string().max(80) }))
    .max(8)
    .default([]),
});

const Respuesta = z.object({ crisis: z.boolean(), versos: z.array(z.string()) });

const responder = (estado, cuerpo) => Response.json(cuerpo, { status: estado });

/**
 * Pide al modelo la respuesta a un turno.
 *
 * Ante cualquier falla devuelve un error y la app contesta con sus reglas.
 *
 * @param {Request} solicitud
 * @param {{modelo?: string, esfuerzo?: string, cliente: () => Promise<Anthropic>}} opciones
 */
export async function contestar(solicitud, { modelo, esfuerzo, cliente }) {
  // Sin modelo configurado, el servicio está apagado y no gasta.
  if (!modelo) return responder(503, { error: 'apagado' });

  let pedido;
  try {
    pedido = Pedido.parse(await solicitud.json());
  } catch {
    return responder(400, { error: 'pedido' });
  }

  try {
    const respuesta = await (await cliente()).messages.parse({
      model: modelo,
      max_tokens: 4000,
      system: [
        {
          type: 'text',
          text: instrucciones,
          cache_control: { type: 'ephemeral' },
        },
      ],
      messages: [{ role: 'user', content: JSON.stringify(pedido) }],
      output_config: {
        effort: esfuerzo || 'low',
        format: zodOutputFormat(Respuesta),
      },
    });
    console.log(
      JSON.stringify({ modelo, fin: respuesta.stop_reason, ...respuesta.usage }),
    );
    const salida = respuesta.parsed_output;
    if (respuesta.stop_reason !== 'end_turn' || !salida) {
      return responder(502, { error: 'sin respuesta' });
    }
    return responder(200, salida);
  } catch (e) {
    // Sin saldo o con el tope del día cumplido, la app deja de insistir un rato.
    if (e instanceof Anthropic.APIError) {
      console.error('El modelo falló', e.status, e.message);
      if (e.status === 402) return responder(503, { error: 'sin saldo' });
      if (e.status === 429) return responder(429, { error: 'muchos pedidos' });
    } else {
      console.error('El modelo falló', e);
    }
    return responder(502, { error: 'modelo' });
  }
}
