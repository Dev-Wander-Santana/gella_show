// Teste de carga com k6 contra o Firestore Emulator (não gasta a cota real).
//
//   1) firebase emulators:start --only firestore --project demo-gella-show
//   2) k6 run carga/teste_carga.js
//
// Cenários:
//   - consulta_funcionarios: funcionários abrindo o app ao mesmo tempo (pico
//     de fim de expediente), lendo o próprio cadastro e as próprias vendas.
//   - operacao_admin: administrador lançando vendas e abrindo o painel.
// Metas (thresholds): erro < 1%, p95 < 500 ms, p99 < 1 s.

import http from 'k6/http';
import { check, sleep } from 'k6';
import { Trend } from 'k6/metrics';

const BASE = 'http://127.0.0.1:8080/v1/projects/demo-gella-show/databases/(default)/documents';
// "owner" = acesso administrativo do emulador (ignora regras; mede só o servidor)
const CAB = { headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' } };
const leitura = new Trend('tempo_leitura_ms', true);
const escrita = new Trend('tempo_escrita_ms', true);

export const options = {
  scenarios: {
    consulta_funcionarios: {
      executor: 'ramping-vus',
      exec: 'consultaFuncionario',
      startVUs: 0,
      stages: [
        { duration: '30s', target: 20 },   // dia normal: 20 funcionários
        { duration: '1m', target: 100 },   // PICO: fator 5 (verão/feriado)
        { duration: '1m', target: 100 },
        { duration: '30s', target: 0 },
      ],
    },
    operacao_admin: {
      executor: 'constant-arrival-rate',
      exec: 'operacaoAdmin',
      rate: 2,                // 2 operações por segundo (muito acima do real: ~8 por dia)
      timeUnit: '1s',
      duration: '3m',
      preAllocatedVUs: 5,
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<500', 'p(99)<1000'],
  },
};

const valor = (v) => (typeof v === 'number' ? { integerValue: String(v) } : { stringValue: String(v) });

export function setup() {
  // 20 funcionários e 11 produtos, como na empresa.
  for (let i = 1; i <= 20; i++) {
    http.patch(`${BASE}/funcionarios/f${i}`, JSON.stringify({
      fields: { nome: valor(`Funcionario ${i}`), saldoCentavos: valor(0), compradoCentavos: valor(0), pagoCentavos: valor(0) },
    }), CAB);
  }
  for (let i = 1; i <= 11; i++) {
    http.patch(`${BASE}/produtos/p${i}`, JSON.stringify({
      fields: { nome: valor(`Produto ${i}`), precoCentavos: valor(400), estoque: valor(100000) },
    }), CAB);
  }
}

export function consultaFuncionario() {
  const id = `f${1 + Math.floor(Math.random() * 20)}`;
  const r1 = http.get(`${BASE}/funcionarios/${id}`, CAB);
  leitura.add(r1.timings.duration);
  const consulta = {
    structuredQuery: {
      from: [{ collectionId: 'vendas' }],
      where: { fieldFilter: { field: { fieldPath: 'funcionarioId' }, op: 'EQUAL', value: { stringValue: id } } },
      limit: 30,
    },
  };
  const r2 = http.post(`${BASE}:runQuery`, JSON.stringify(consulta), CAB);
  leitura.add(r2.timings.duration);
  check(r1, { 'cadastro 200': (r) => r.status === 200 });
  check(r2, { 'vendas 200': (r) => r.status === 200 });
  sleep(1 + Math.random() * 2); // usuário olhando a tela
}

export function operacaoAdmin() {
  const id = `f${1 + Math.floor(Math.random() * 20)}`;
  const p = `p${1 + Math.floor(Math.random() * 11)}`;
  // Venda = vários documentos numa gravação atômica (como a transação do app).
  const commit = {
    writes: [
      { update: { name: `projects/demo-gella-show/databases/(default)/documents/vendas/${Date.now().toString(36)}${Math.random().toString(36).slice(2)}`,
          fields: { funcionarioId: valor(id), totalCentavos: valor(400), unidades: valor(1) } } },
      { transform: { document: `projects/demo-gella-show/databases/(default)/documents/produtos/${p}`,
          fieldTransforms: [{ fieldPath: 'estoque', increment: { integerValue: '-1' } }] } },
      { transform: { document: `projects/demo-gella-show/databases/(default)/documents/funcionarios/${id}`,
          fieldTransforms: [{ fieldPath: 'saldoCentavos', increment: { integerValue: '400' } }] } },
    ],
  };
  const r = http.post(`${BASE}:commit`, JSON.stringify(commit), CAB);
  escrita.add(r.timings.duration);
  check(r, { 'venda gravada': (x) => x.status === 200 });
}
