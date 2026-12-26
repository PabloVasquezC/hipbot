import Anthropic from '@anthropic-ai/sdk';
import { getVercelOidcToken } from '@vercel/oidc';

import { contestar } from '../servidor/versos.js';

export const config = { maxDuration: 20 };

/**
 * POST /api/versos. Se enciende con HIPBOT_MODELO, por ejemplo
 * «anthropic/claude-opus-5.6», y se paga con el crédito de AI Gateway del
 * proyecto. Vercel se identifica solo: no hay ninguna clave que guardar.
 */
export function POST(solicitud) {
  return contestar(solicitud, {
    modelo: process.env.HIPBOT_MODELO,
    esfuerzo: process.env.HIPBOT_ESFUERZO,
    cliente: async () =>
      new Anthropic({
        apiKey: await getVercelOidcToken(),
        baseURL: 'https://ai-gateway.vercel.sh',
        // La batalla no espera: si tarda, contestan las reglas de la app.
        timeout: 15_000,
        maxRetries: 0,
      }),
  });
}
