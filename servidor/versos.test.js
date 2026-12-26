import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { after, before, test } from 'node:test';

import Anthropic from '@anthropic-ai/sdk';

import { contestar } from './versos.js';

// Un modelo de mentira que habla el mismo idioma que el de verdad.
let servidor, baseURL, recibido, contesta;
before(async () => {
  servidor = createServer(async (req, res) => {
    let texto = '';
    for await (const parte of req) texto += parte;
    recibido = JSON.parse(texto);
    const [estado, cuerpo] = contesta();
    res.writeHead(estado, { 'content-type': 'application/json' });
    res.end(JSON.stringify(cuerpo));
  });
  await new Promise((listo) => servidor.listen(0, listo));
  baseURL = `http://localhost:${servidor.address().port}`;
});
after(() => servidor.close());

const mensaje = (salida, stop_reason = 'end_turn') => () => [
  200,
  {
    id: 'msg_1',
    type: 'message',
    role: 'assistant',
    model: 'x',
    content: [{ type: 'text', text: JSON.stringify(salida) }],
    stop_reason,
    usage: { input_tokens: 1, output_tokens: 1 },
  },
];

const pedir = (cuerpo, modelo = 'anthropic/prueba') =>
  contestar(
    new Request('http://x/api/versos', {
      method: 'POST',
      body: typeof cuerpo === 'string' ? cuerpo : JSON.stringify(cuerpo),
    }),
    {
      modelo,
      cliente: async () =>
        new Anthropic({ apiKey: 'x', baseURL, maxRetries: 0 }),
    },
  );

const pedido = {
  lineas: ['Soy el rey de la calle'],
  versos: [{ rima_con: 'calle' }],
};

test('devuelve los versos del modelo', async () => {
  const salida = { crisis: false, versos: ['Rey sin trono, te falta el detalle'] };
  contesta = mensaje(salida);
  const r = await pedir(pedido);
  assert.equal(r.status, 200);
  assert.deepEqual(await r.json(), salida);
  assert.equal(recibido.model, 'anthropic/prueba');
  assert.equal(recibido.output_config.effort, 'low');
  assert.deepEqual(JSON.parse(recibido.messages[0].content).lineas, pedido.lineas);
});

test('apagado no llama al modelo', async () => {
  recibido = null;
  assert.equal((await pedir(pedido, '')).status, 503);
  assert.equal(recibido, null);
});

test('rechaza pedidos raros sin llamar al modelo', async () => {
  recibido = null;
  for (const malo of [
    'no es json',
    {},
    { ...pedido, lineas: [] },
    { ...pedido, lineas: Array(9).fill('a') },
    { ...pedido, lineas: ['a'.repeat(201)] },
  ]) {
    assert.equal((await pedir(malo)).status, 400);
  }
  assert.equal(recibido, null);
});

test('avisa cuando el modelo no responde bien', async () => {
  contesta = mensaje({ crisis: false, versos: [] }, 'refusal');
  assert.equal((await pedir(pedido)).status, 502);
  const falla = (estado) => () => [estado, { error: { message: 'x' } }];
  contesta = falla(402);
  assert.equal((await pedir(pedido)).status, 503);
  contesta = falla(429);
  assert.equal((await pedir(pedido)).status, 429);
  contesta = falla(500);
  assert.equal((await pedir(pedido)).status, 502);
});
