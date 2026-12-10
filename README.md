# Score do lead na tela do vendedor: LWC + Apex · NovaTech

[![CI](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/ci.yml/badge.svg)](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/ci.yml) [![Deploy](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/deploy.yml/badge.svg)](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/deploy.yml)

[English below](#english)

Um Lightning Web Component na página do lead e da oportunidade que mostra o score do [modelo de lead scoring](https://github.com/amaral-code/lead-scoring-ml) (projeto 14), os 3 fatores que mais pesaram e o próximo passo. A lógica fica em Apex, com SOQL no modo do usuário, e um trigger mantém a prioridade do lead em dia quando o score muda. Roda na mesma org do [CRM](https://github.com/amaral-code/crm-sales-cloud-b2b) (projeto 02); a NovaTech é fictícia e os leads são sintéticos. É o projeto 21 da série.

## Problema

O projeto 14 gravou score, faixa e motivos em 697 leads em aberto, mas em campos soltos no meio da página. O vendedor via "68" e "+ pediu demo; + setor Serviços Financeiros" sem saber o que fazer, e a prioridade padrão do Salesforce (`Rating`) não acompanhava o score.

## Solução

| Peça | O que faz |
| --- | --- |
| [`LeadScoreService`](force-app/main/default/classes/LeadScoreService.cls) | prioridade pelo score e insights de qualquer lote com **1 consulta**, `WITH USER_MODE` |
| [`LeadTrigger`](force-app/main/default/triggers/LeadTrigger.trigger) | before save, sem SOQL e sem DML: `Rating` muda só quando o score muda |
| `Corte_de_Score__mdt` | cortes 32 e 17 em Custom Metadata: o próximo treino troca sem deploy de Apex |
| [`leadInsights`](force-app/main/default/lwc/leadInsights) (LWC) | score, faixa, prioridade, 3 fatores com seta e próximo passo; na oportunidade, o lead de origem |
| `NovaTech_Lead_Insights` | conjunto de permissões: 2 classes e leitura de 7 campos; sem ele, mensagem de "sem acesso" e não o dado |
| 2 páginas Lightning | o componente ativo em Lead e Oportunidade, no desktop |

As decisões, com os cortes medidos antes do código, estão em [`docs/decisoes.md`](docs/decisoes.md).

## Resultado

| Medida | Valor |
| --- | ---: |
| Testes Apex na org | **17 de 17** |
| Cobertura Apex (2 classes + trigger) | **99%** (102 de 103 linhas) |
| Consultas para os insights de 200 leads | **1** |
| Testes Jest do componente | 8 de 8, 97% das linhas |
| Leads com prioridade gravada na org | 697 de 697, todos iguais aos cortes |
| Prioridade igual à faixa do modelo | **689 de 697** (98,9%) |

**Os cortes no score inteiro.** A faixa do projeto 14 é decidida na probabilidade; o trigger só vê o score arredondado. Arredondar o corte para cima (32 e 17) acerta 689 dos 697 leads; arredondar para o mais próximo, 678. Os 8 que discordam estão na fronteira (score 31 ou 16), e por isso o componente mostra a faixa do modelo quando ela existe, e a prioridade fica como a fila de trabalho.

| Prioridade na org | Leads |
| --- | ---: |
| Hot | 87 |
| Warm | 209 |
| Cold | 401 |

**O lote de 200.** Os testes inserem e atualizam 200 leads de uma vez (o tamanho do lote do trigger e da Bulk API) e conferem que o serviço monta os 200 insights com 1 consulta. Na atualização, metade muda o score e vira Hot; a outra metade muda só o cargo e mantém a prioridade escolhida pelo vendedor.

**Segurança testada.** Um usuário de acesso mínimo sem o conjunto de permissões recebe "Sem acesso ao score do lead", e não o número; com o conjunto, vê os insights. A org aplica a permissão de campo também no DML, então os testes gravam o score como a carga de verdade grava: com o conjunto `NovaTech_Score_Carga` do projeto 14.

## O que os dados mostraram

**Demo e webinar chegaram vazios na org, e a correção destravou o passo de demonstração.** Na primeira medição, 0 de 6.347 leads tinham "Pediu demonstração" ou "Participou de webinar" marcados: o arquivo de carga da [migração](https://github.com/amaral-code/crm-data-migration) (projeto 03) saiu com as duas colunas vazias. Depois da correção lá, a org tem 600 leads com demo e 795 com webinar, e entre os 697 em aberto com score, 64 e 82, os mesmos números dos dados do modelo.

Próximo passo que o componente mostra hoje, nos 697 leads:

| Próximo passo | Leads |
| --- | ---: |
| Agendar a demonstração em até 24 h | 46 |
| Ligar até amanhã | 43 |
| Enviar o material do webinar e propor uma conversa | 37 |
| E-mail com case do setor e ligação em 3 dias | 176 |
| Manter na nutrição por e-mail | 395 |

Antes da correção, os 46 da primeira linha recebiam "Ligar até amanhã", mesmo com "+ pediu demo" entre os motivos.

## Custo e falhas provocadas

Medido na org com [`custo_e_falhas.apex`](scripts/apex/custo_e_falhas.apex). O script cria os leads dentro de um savepoint e desfaz tudo no fim; sobraram 0 ([`medicoes/custo.json`](medicoes/custo.json)).

| Lote | CPU do insert | CPU do update | Consultas nos insights |
| ---: | ---: | ---: | ---: |
| 1 lead | 40 ms | 10 ms | 1 |
| 50 leads | 139 ms | 87 ms | 1 |
| 200 leads | 444 ms | 238 ms | 1 |

- **O trigger não é o custo.** A lógica dele, medida sozinha, gasta **3 ms em 200 leads** e 129 ms em 10.000, sem nenhuma consulta. O resto do insert vem de outra automação da org no Lead. 444 ms são 4% do limite de 10 s de CPU de uma transação.
- **Abrir o componente** gasta **2 ms de CPU** na mediana e 3 ms no p95, em 20 chamadas num lead real.

| Falha provocada | O que aconteceu |
| --- | --- |
| score 150 ou -5 | recusado pela regra do projeto 02 ("O score do lead vai de 0 a 100."); nenhuma prioridade gravada |
| lead sem score | salvo, sem prioridade |
| score 32, na fronteira | Hot |
| oportunidade sem lead de origem | o componente recebe nulo e diz isso, sem inventar score |
| usuário sem o conjunto de permissões | "Sem acesso ao score do lead" (teste Apex) |
| leads parecidos num lote | barrados pela regra de duplicidade da org; o script precisou de `allowSave` |

## Limites

- **A prioridade segue o score inteiro.** 8 dos 697 leads, todos na fronteira, ficam numa prioridade diferente da faixa do modelo. O componente mostra a faixa oficial.
- **O próximo passo é uma regra fixa, não um modelo.** Ele não aprende com o que funcionou.
- **O score é o da última carga do projeto 14.** O componente mostra a data do cálculo, mas não avisa quando o score fica velho.
- **A falta de 1 dos 7 campos no conjunto de permissões derruba a consulta inteira:** é o preço do `WITH USER_MODE`.
- **A linha sem cobertura** é o erro de Custom Metadata ausente. Ela não dá para provocar em teste sem apagar o registro da org.
- **Org Developer Edition, com dados sintéticos.** O custo de CPU numa org de produção, com mais automação no Lead, vai ser outro.

O que fazer quando algo dá errado está no [runbook](docs/runbook.md).

## Como rodar

Pré-requisitos: Salesforce CLI, Node 22 e uma org com os campos dos projetos 02 e 14.

```bash
npm ci && npm test                                   # Jest, sem org
sf project deploy start --manifest manifest/package.xml --target-org novatech \
  --test-level RunSpecifiedTests --tests LeadScoreServiceTest --tests LeadInsightsControllerTest
sf org assign permset -n NovaTech_Lead_Insights -o novatech
sf apex run -f scripts/apex/prioridade_inicial.apex -o novatech   # prioridade dos leads que já tinham score
sf apex run -f scripts/apex/conferir.apex -o novatech             # confere os cortes na org
```

## Deploy

O workflow **Deploy na org** faz um deploy de teste (`--dry-run`) com os testes Apex a cada push que mexe em metadado. Implantar é manual pelo Actions. A credencial é o segredo `SF_AUTH_URL` (`sf org display --verbose -o novatech`, campo Sfdx Auth Url); sem ele, o job avisa e não falha.

## Tecnologias

Salesforce DX · Apex · Lightning Web Components · SOQL `WITH USER_MODE` · Custom Metadata · Jest (`@salesforce/sfdx-lwc-jest`) · GitHub Actions

---

<a id="english"></a>

# Lead score on the rep's screen: LWC + Apex · NovaTech

A Lightning Web Component on the Lead and Opportunity pages that shows the score from the [lead scoring model](https://github.com/amaral-code/lead-scoring-ml) (project 14), the 3 factors that weighed most and the suggested next step. Logic lives in Apex with user-mode SOQL, and a trigger keeps the lead's priority in sync when the score changes. Same org as the [CRM](https://github.com/amaral-code/crm-sales-cloud-b2b) (project 02); NovaTech is fictional and the leads are synthetic. Project 21 of the series.

## Problem

Project 14 wrote score, band and reasons into 697 open leads, but as loose fields in the middle of the page. Reps saw "68" and "+ requested demo" with no next action, and the standard `Rating` field did not follow the score.

## Solution

| Piece | What it does |
| --- | --- |
| `LeadScoreService` | priority from score, and insights for any batch with **1 query**, `WITH USER_MODE` |
| `LeadTrigger` | before save, no SOQL and no DML: `Rating` changes only when the score changes |
| `Corte_de_Score__mdt` | cutoffs 32 and 17 in Custom Metadata, changeable without an Apex deploy |
| `leadInsights` (LWC) | score, band, priority, 3 factors with arrows and next step; on Opportunity, the originating lead |
| `NovaTech_Lead_Insights` | permission set: 2 classes and read on 7 fields; without it, a "no access" message instead of the data |

## Result

| Measure | Value |
| --- | ---: |
| Apex tests in the org | **17 of 17** |
| Apex coverage (2 classes + trigger) | **99%** (102 of 103 lines) |
| Queries for 200 leads' insights | **1** |
| Jest tests | 8 of 8, 97% of lines |
| Leads with priority written in the org | 697 of 697 |
| Priority equal to the model's band | **689 of 697** (98.9%) |

The model's band is decided on the probability; the trigger only sees the rounded score. Rounding the cutoffs up (32/17) matches 689 of 697 leads; rounding to nearest, 678. The 8 mismatches sit on the boundary, so the component shows the model's band when present.

**What the data showed:** demo and webinar flags first arrived empty in the org (0 of 6,347 leads); the [migration](https://github.com/amaral-code/crm-data-migration) (project 03) load file had both columns blank. After the fix there, 64 of the 697 scored open leads have a demo request, and 46 hot leads now get "book the demo within 24 h" instead of "call by tomorrow".

## Cost and provoked failures

Measured in the org inside a savepoint that is rolled back; 0 test leads were left behind.

- **Insert cost.** Inserting 200 leads used 444 ms of CPU, but the trigger logic alone used **3 ms**, and 129 ms for 10,000 leads in memory. The rest is other Lead automation in the org.
- **Opening the component** uses **2 ms** of CPU at the median and 3 ms at p95.
- **Out-of-range scores** (150 and -5) are rejected by project 02's validation rule before any priority is written.
- **An opportunity with no originating lead** returns null instead of an invented score.

## Limits

- **8 of 697 leads** on the boundary get a priority that differs from the model's band.
- **The next step is a fixed rule,** not a model.
- **There is no warning** when the score gets old.
- **Missing permission on 1 of the 7 fields** fails the whole query.
- **The only uncovered line** is the missing-Custom-Metadata error.
- **Measured on a Developer Edition org.** See the [runbook](docs/runbook.md).

## Tech

Salesforce DX · Apex · Lightning Web Components · user-mode SOQL · Custom Metadata · Jest · GitHub Actions
