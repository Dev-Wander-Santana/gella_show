# Plano de capacidade e desempenho sob carga — Gella Show

## 1. Calendário do negócio

| Período | Movimento | Fator sobre a média |
|---|---|---|
| Dias comuns (mar–nov) | 3 a 4 vendas fiado por dia | 1× |
| Fim de expediente (17h–19h) | funcionários conferem o saldo ao mesmo tempo | pico de concorrência |
| Verão, Carnaval, festas de fim de ano (dez–fev) | mais funcionários vendendo, mais reposição | **5×** |

O **fator de pico 5×** foi escolhido porque, no verão e nos feriados, a venda de picolé chega a 4 ou 5 vezes a de um mês comum. Assim, o pico cobre o pior caso.

## 2. Usuários

- 1 administrador e 20 funcionários.
- **Simultâneos no dia comum:** até 21, todos abrindo o app no fim do expediente.
- **Simultâneos no pico (teste):** 100 usuários virtuais. É uma margem de quase 5× sobre o número real.

## 3. Leituras e gravações por dia

| Operação | Documentos lidos | Gravados | Quantas por dia (comum) |
|---|---|---|---|
| Funcionário abre o app (cadastro + pendências + 1 página de compras + 1 de pagamentos) | ~66 | 1 (log de login) | 60 (20 × 3) |
| Admin abre o painel | ~91 | 0 | 10 |
| Admin abre listas (vendas, pagamentos, funcionários) | ~90 | 0 | 10 |
| Venda (venda + estoque de ~3 produtos + 3 movimentações + funcionário + log) | ~4 | ~9 | 4 |
| Pagamento (pagamento + ~2 vendas + funcionário + log) | ~3 | ~5 | 4 |

**Totais estimados:**

| | Dia comum | Pico (5×) | Cota grátis do Firestore (Spark) |
|---|---|---|---|
| Leituras/dia | ~6.000 | ~30.000 | 50.000 |
| Gravações/dia | ~150 | ~750 | 20.000 |
| Exclusões/dia | < 10 | < 50 | 20.000 |

**Operações por segundo no pior momento:** 21 pessoas abrindo o app dentro de 1 minuto dá 21 × 66 / 60 ≈ **23 leituras/s**. O limite do Firestore é muito maior que isso.

Conclusão: mesmo no pico, o uso fica **abaixo de 60% da cota gratuita**. Se um dia passar disso, a mudança para o plano Blaze custa centavos por dia.

## 4. Modelo de dados contra pontos quentes

- **IDs aleatórios:** vendas, pagamentos, movimentações e atividades usam o ID automático do Firestore. Não existe ID sequencial.
- **Nenhum documento é atualizado por todos os usuários:**
  - o documento do funcionário só muda quando o admin lança uma venda ou um pagamento dele;
  - o documento do produto muda a cada venda, e são cerca de 4 por dia, muito abaixo do limite de 1 gravação por segundo por documento.
- **Não há contador global**, como "total de vendas da empresa". O painel soma no aparelho a partir das vendas do período.
- **Contadores usam incremento** (`FieldValue.increment`), que não sofre conflito entre gravações.

## 5. Comportamento do app sob lentidão e falha

| Mecanismo | Onde está no código |
|---|---|
| **Tempo limite:** 10 s nas leituras e 8 s nas transações | `comRetentativa` e `ExecutorAtomico` (`lib/dados/firestore/infra.dart`) |
| **Retentativa com backoff exponencial e jitter:** 3 tentativas, espera 400 ms → 800 ms → 1,6 s, mais um valor aleatório | `comRetentativa` |
| **Fila offline:** sem conexão, a gravação vai para um lote local e é enviada ao reconectar | `ExecutorAtomico` (modo lote) + cache persistente do Firestore |
| **Estados claros na tela:** carregando, vazio, erro com "Tentar de novo" e faixa "Sem conexão / aguardando envio" | `EstadoView`, `BannerConexao` |
| **Paginação** de 30 em 30 itens com "Carregar mais" | `ListaPaginadaViewModel` |

## 6. Degradação gradual

1. **Lentidão:** o app mostra os dados do cache com a faixa "Sem conexão" e continua funcionando.
2. **Sem internet:** consultas pelo cache. As vendas e pagamentos ficam na fila, com o aviso "será enviado quando a conexão voltar".
3. **Cota estourada** (`resource-exhausted`): a retentativa com backoff evita martelar o servidor. As telas continuam com o cache e o erro aparece com mensagem clara.
4. **Painel pesado:** o período máximo é de 30 dias, ou o mês atual, para limitar as leituras.

## 7. Teste de carga

- **Ferramenta:** k6 (`carga/teste_carga.js`), rodando contra o **Firestore Emulator** para não consumir a cota real.
- **Cenário 1:** de 0 a 20 funcionários, depois **100 simultâneos** (pico 5×) por 2 minutos, consultando o cadastro e as vendas.
- **Cenário 2:** o admin grava **2 vendas por segundo** por 3 minutos. É uma carga muitas vezes acima da real.
- **Metas:**
  - taxa de erro < 1%;
  - p95 < 500 ms;
  - p99 < 1 s.

### Resultados (preencher após rodar)

| Métrica | Meta | Resultado |
|---|---|---|
| Requisições totais | — | |
| Vazão (req/s) | — | |
| Taxa de erro (`http_req_failed`) | < 1% | |
| p50 / p95 / p99 (`http_req_duration`) | p95 < 500 ms, p99 < 1 s | |
| Leitura p95 (`tempo_leitura_ms`) | < 500 ms | |
| Escrita p95 (`tempo_escrita_ms`) | < 500 ms | |
| Saturação (CPU da máquina do emulador) | < 80% | |

Anexe a captura da saída do `k6 run` como evidência.
