# Score do lead na tela do vendedor: LWC + Apex · NovaTech

[![CI](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/ci.yml/badge.svg)](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/ci.yml) [![Deploy](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/deploy.yml/badge.svg)](https://github.com/amaral-code/crm-lwc-apex-lead-insights/actions/workflows/deploy.yml) [![Release](https://img.shields.io/github/v/release/amaral-code/crm-lwc-apex-lead-insights)](https://github.com/amaral-code/crm-lwc-apex-lead-insights/releases)

[English](README.en.md)

Um Lightning Web Component na página do lead e da oportunidade que mostra o score do [modelo de lead scoring](https://github.com/amaral-code/lead-scoring-ml) (projeto 14), os 3 fatores que mais pesaram e o próximo passo. A lógica fica em Apex, com SOQL no modo do usuário, e um trigger mantém a prioridade do lead em dia quando o score muda. Roda na mesma org do [CRM](https://github.com/amaral-code/crm-sales-cloud-b2b) (projeto 02); a NovaTech é fictícia e os leads são sintéticos. É o projeto 21 da série.

## Como explicar em 1 minuto

1. **Problema:** o score do projeto 14 estava em campos soltos na página do lead. O vendedor via "68" e não sabia o que fazer, e a prioridade padrão (`Rating`) não acompanhava o score.
2. **Decisão:** lógica em Apex com SOQL no modo do usuário, cortes em Custom Metadata (o próximo treino troca sem deploy de Apex), trigger sem consulta e um LWC com score, 3 fatores e próximo passo. Alternativas e custo em [docs/decisoes.md](docs/decisoes.md).
3. **Engenharia:** 17 testes Apex com lotes de 200, 99% de cobertura; 8 testes Jest sem org; deploy de teste (`--dry-run`) a cada push que mexe em metadado; custo de CPU medido na org dentro de um savepoint desfeito.
4. **Prova:** 1 consulta para os insights de 200 leads; o trigger gasta 3 ms em 200 leads; a prioridade bate com a faixa do modelo em 695 de 697 leads.
5. **O que deu errado:** demo e webinar chegaram vazios na org (0 de 6.347): o arquivo de carga do projeto 03 saiu com as colunas em branco. Corrigido lá, o passo "agendar a demonstração" passou a aparecer.

## Onde ele entra

```mermaid
flowchart LR
    P14["14 lead scoring<br/>score, faixa, motivos"] --> L["Lead na org<br/>projeto 02"]
    L --> T["LeadTrigger<br/>Rating pelo score"]
    M["Corte_de_Score__mdt"] --> T
    L --> S["LeadScoreService<br/>1 consulta, USER_MODE"]
    S --> C["leadInsights (LWC)<br/>Lead e Oportunidade"]
```

## O que rodou e onde

| Peça | Ferramenta | Onde roda | Por quê |
| --- | --- | --- | --- |
| Serviço e trigger | Apex, SOQL `WITH USER_MODE` | org Developer Edition | a permissão de campo vale também para o componente |
| Cortes | Custom Metadata | org | trocar sem deploy de Apex |
| Componente | LWC | páginas Lightning de Lead e Oportunidade | o vendedor vê sem sair da tela |
| Testes do componente | Jest (`sfdx-lwc-jest`) | CI, sem org | rápido e sem credencial |
| Deploy de teste | Salesforce CLI `--dry-run` | GitHub Actions com `SF_AUTH_URL` | compila e roda os testes Apex sem gravar |
| Medição de custo | Apex anônimo com savepoint | org | CPU real, sem deixar lead de teste |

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
| Prioridade igual à faixa do modelo | **695 de 697** (era 689 antes da recarga do 14 v1.1.0) |

**Os cortes no score inteiro.** A faixa do projeto 14 é decidida na probabilidade; o trigger só vê o score arredondado. Arredondar o corte para cima (32 e 17) acerta 689 dos 697 leads; arredondar para o mais próximo, 678. Os 8 que discordam estão na fronteira (score 31 ou 16), e por isso o componente mostra a faixa do modelo quando ela existe, e a prioridade fica como a fila de trabalho.

| Prioridade na org | Na primeira carga | Depois da recarga do 14 v1.1.0 (11/12/2026) |
| --- | ---: | ---: |
| Hot | 87 | 20 |
| Warm | 209 | 40 |
| Cold | 401 | 637 |

O projeto 14 v1.1.0 passou a descontar quem está aberto há tempo sem converter. O trigger refez a prioridade dos 697 leads sozinho, porque o score mudou; os 2 que discordam são Mornos com score 16, na fronteira.

**O lote de 200.** Os testes inserem e atualizam 200 leads de uma vez (o tamanho do lote do trigger e da Bulk API) e conferem que o serviço monta os 200 insights com 1 consulta. Na atualização, metade muda o score e vira Hot; a outra metade muda só o cargo e mantém a prioridade escolhida pelo vendedor.

**Segurança testada.** Um usuário de acesso mínimo sem o conjunto de permissões recebe "Sem acesso ao score do lead", e não o número; com o conjunto, vê os insights. A org aplica a permissão de campo também no DML, então os testes gravam o score como a carga de verdade grava: com o conjunto `NovaTech_Score_Carga` do projeto 14.

## O que os dados mostraram

**Demo e webinar chegaram vazios na org, e a correção destravou o passo de demonstração.** Na primeira medição, 0 de 6.347 leads tinham "Pediu demonstração" ou "Participou de webinar" marcados: o arquivo de carga da [migração](https://github.com/amaral-code/crm-data-migration) (projeto 03) saiu com as duas colunas vazias. Depois da correção lá, a org tem 600 leads com demo e 795 com webinar, e entre os 697 em aberto com score, 64 e 82, os mesmos números dos dados do modelo.

Próximo passo que o componente mostra nos 697 leads:

| Próximo passo | Na primeira carga | Depois da recarga do 14 v1.1.0 |
| --- | ---: | ---: |
| Agendar a demonstração em até 24 h | 46 | 15 |
| Ligar até amanhã | 43 | 5 |
| Enviar o material do webinar e propor uma conversa | 37 | 7 |
| E-mail com case do setor e ligação em 3 dias | 176 | 35 |
| Manter na nutrição por e-mail | 395 | 635 |

Em 438 dos 697 leads, o primeiro fator agora é "aberto há N dias", com seta para baixo, e o terceiro fator do modelo sai da tela.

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

## Falhas e achados

| O que aconteceu | Como apareceu | O que mudou |
| --- | --- | --- |
| Demo e webinar vazios na org: 0 de 6.347 leads | primeira medição na org | corrigido no arquivo de carga do projeto 03; 600 e 795 leads |
| Arredondar o corte para o mais próximo acertava 678 de 697 | conferência na org | corte para cima (32 e 17): 689, e 695 depois da recarga do 14 |
| Leads parecidos no lote de teste barrados | regra de duplicidade da org | o script usa `allowSave` |
| A recarga do 14 v1.1.0 mudou a prioridade de quase todos | consulta na org em 11/12/2026 | o trigger refez sozinho; o README traz os dois retratos |

## Limites

- **A prioridade segue o score inteiro.** 2 dos 697 leads (eram 8), todos na fronteira, ficam numa prioridade diferente da faixa do modelo. O componente mostra a faixa oficial.
- **A idade do lead ocupa um dos 3 fatores** quando ele está aberto há mais de 30 dias.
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

## Release

Cada tag `v*` roda o Jest, converte os metadados como o deploy faz e publica o pacote do Salesforce, os metadados convertidos e as medições de custo.

## Tecnologias

Salesforce DX · Apex · Lightning Web Components · SOQL `WITH USER_MODE` · Custom Metadata · Jest (`@salesforce/sfdx-lwc-jest`) · GitHub Actions

## Licença

MIT
