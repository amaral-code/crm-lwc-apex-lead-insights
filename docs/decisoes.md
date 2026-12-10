# Decisões do projeto 21

Escritas antes do código. Onde o resultado desviar, o desvio fica registrado no fim.

## O que existe antes

| Peça | De onde vem | O que faz |
| --- | --- | --- |
| `Score_do_Lead__c` (0 a 100) | projeto 02, CRM | campo numérico no lead |
| `Faixa_do_Score__c`, `Motivos_do_Score__c`, `Score_Calculado_em__c` | projeto 14, lead scoring | faixa exata do modelo, 3 motivos SHAP e data |
| Flow `Priorizar_Lead_Quente` | projeto 14 | lead que vira Quente ganha tarefa de ligar |
| Carga Bulk API | projeto 14 | grava score, faixa e motivos de 697 leads em aberto |

O vendedor vê esses campos soltos na página do lead, sem dizer o que fazer com eles.

## O que este projeto acrescenta

1. **`LeadScoreService` (Apex).** Uma consulta para qualquer número de leads, `WITH USER_MODE`: quem não pode ler o score recebe erro, e não o dado.
2. **Trigger `LeadTrigger`.** Quando o score muda, o campo padrão `Rating` (a prioridade do lead: Hot, Warm, Cold) acompanha. Antes do save, sem consulta e sem DML: 200 leads custam o mesmo que 1.
3. **`leadInsights` (LWC).** Na página do lead e da oportunidade: score, faixa, os 3 fatores e o próximo passo.
4. **Testes Apex** com meta de 85% de cobertura e lote de 200 registros; **Jest** no componente.

## D1. Cortes da prioridade

A faixa do projeto 14 é decidida na probabilidade; o score gravado é essa probabilidade arredondada. O trigger só vê o número inteiro, então os cortes precisam ser inteiros.

Medido nos 697 leads em aberto do projeto 14 (cortes na probabilidade: 0,3119 e 0,1624):

| Regra no inteiro | Quente a partir de | Morno a partir de | Iguais à faixa do modelo |
| --- | ---: | ---: | ---: |
| arredondar o corte | 31 | 16 | 678 de 697 |
| **arredondar para cima** | **32** | **17** | **689 de 697** |

Fica 32 e 17, guardados em Custom Metadata (`Corte_de_Score__mdt`), e não no código: o próximo treino muda os cortes sem deploy de Apex. Os 8 leads que discordam estão na fronteira (score 31 ou 16 com probabilidade acima do corte). Por isso `Rating` é a prioridade de trabalho, e `Faixa_do_Score__c` continua sendo a faixa oficial do modelo: o componente mostra a faixa quando ela existe.

## D2. Quando o trigger mexe na prioridade

- Só quando `Score_do_Lead__c` muda (ou no insert com score). Editar outro campo não sobrescreve a `Rating` que o vendedor escolheu.
- Score apagado: `Rating` também é apagada, para não ficar uma prioridade sem base.

## D3. Próximo passo

Regras fixas e explicáveis, na ordem:

| Situação | Próximo passo |
| --- | --- |
| lead convertido | acompanhar a oportunidade |
| lead descartado | nenhuma ação |
| sem score | aguardar a próxima carga do modelo |
| Quente e pediu demonstração | agendar a demonstração em até 24 h |
| Quente | ligar até amanhã (o Flow do projeto 14 já criou a tarefa) |
| Morno e participou de webinar | enviar o material do webinar e propor conversa |
| Morno | e-mail com case do setor e ligação em 3 dias |
| Frio | manter na nutrição por e-mail |

Não é um segundo modelo: é a tradução da faixa para a rotina do vendedor.

## D4. Oportunidade

Na oportunidade o componente procura o lead que a originou (`Lead.ConvertedOpportunityId`). Sem lead de origem, mostra isso, e não um score inventado.

## D5. Segurança

- Classes `with sharing`, SOQL `WITH USER_MODE` (FLS e compartilhamento do usuário).
- Conjunto de permissões `NovaTech_Lead_Insights`: acesso às 2 classes e leitura dos 4 campos do score. Sem ele, o componente mostra "sem acesso" em vez de quebrar.

## Alternativas consideradas

Acrescentado na revisão de 10/12/2026. A escolha não mudou; o registro do que foi descartado, e do que a escolha custa, faltava.

| Decisão | Escolhida | Descartada | Por quê | Custo da escolha |
| --- | --- | --- | --- | --- |
| Prioridade acompanha o score | trigger before save em Apex | Flow de registro (before save) | o Flow já existe para a tarefa (projeto 14), mas a regra dos cortes precisa de teste unitário com lote de 200 e cobertura medida; em Apex ela é testada como função | mais um trigger no Lead: quem mexer no objeto precisa saber que ele existe ([runbook](runbook.md)) |
| Onde guardar os cortes | Custom Metadata | constante no Apex; Custom Setting | constante exige deploy a cada treino; Custom Setting é dado, e não vai com o pacote de metadados | trocar o corte é um deploy de metadado, não um clique, e passa pelo CI |
| Onde gravar a prioridade | `Rating`, campo padrão | campo novo `Prioridade__c` | listas, relatórios e regras de atribuição já usam `Rating` | o vendedor pode sobrescrever; por isso o trigger só age quando o score muda (D2) |
| Como mostrar | LWC com Apex | Dynamic Forms com os campos; Einstein Lead Scoring | campos soltos eram o problema; Einstein pede licença e treina outro modelo, que não é o do projeto 14 | um componente para manter, com Jest |
| Segurança | `WITH USER_MODE` e `with sharing` | `WITH SECURITY_ENFORCED`; `stripInaccessible` | USER_MODE cobre FLS e compartilhamento também na cláusula WHERE e é o modo que a Salesforce recomenda para código novo | falta de permissão em 1 dos 7 campos derruba a consulta inteira (desvio 3), e o componente mostra "sem acesso" |

## Critérios de acerto

1. Cobertura Apex de pelo menos 85% nas classes e no trigger, medida na org.
2. Lote de 200 leads no trigger e no serviço sem estourar limite, com 1 consulta no serviço.
3. Na org, a `Rating` dos 697 leads com score bate com os cortes 32/17.

## Desvios, depois de rodar

1. **Critérios cumpridos.** 99% de cobertura (102 de 103 linhas; falta só o erro de Custom Metadata ausente), lote de 200 com 1 consulta, e 697 de 697 leads com a prioridade dos cortes na org (689 iguais à faixa, como medido em D1).
2. **Permissão de campo também no DML.** A org recusa gravar campo sem permissão até no Apex de teste. Os testes passaram a gravar o score com `NovaTech_Score_Carga` (projeto 14) e `NovaTech_Vendas` (projeto 02), como a carga real.
3. **O conjunto de permissões cresceu de 4 para 7 campos.** O serviço também lê `Pediu_Demonstracao__c`, `Participou_de_Webinar__c` e `Rating`; com `WITH USER_MODE`, faltar um deles derruba a consulta inteira.
4. **`WITH USER_MODE` no `for` direto sobre a consulta perdeu o bind** (`Variable does not exist: tmpVar1`). A consulta vai para uma lista antes do laço.
5. **Demo e webinar vazios na org.** 0 de 6.347 leads com os dois campos marcados; a carga do projeto 03 saiu com as colunas vazias. A regra D3 de demo está pronta e testada, mas não dispara na org até a correção lá. Corrigido no projeto 03 em 08/12/2026: 64 dos 697 leads com score pediram demo, e 46 leads Quentes passaram a receber o passo de demonstração.
6. **Custo medido na org, e não só "sem SOQL" (revisão de 10/12/2026).** `scripts/apex/custo_e_falhas.apex` cria leads dentro de um savepoint e desfaz tudo no fim; sobraram 0. Inserir 200 leads gastou 444 ms de CPU, 1 consulta e 2 DML, mas a lógica do trigger, medida sozinha, gastou **3 ms** e 0 consultas. O resto vem de outra automação da org no Lead. Com 10.000 leads em memória, o trigger gastou 129 ms. O CPU varia de uma rodada para outra: a primeira deu 530 ms no insert de 200.
7. **A regra de duplicidade da org barrou os leads de teste.** O script passou a salvar com `DuplicateRuleHeader.allowSave`, que é como uma carga em lote que aceita o aviso faria.
8. **Falhas provocadas.** Score 150 e score -5 são recusados pela regra `Score_Entre_0_e_100` do projeto 02, com a mensagem "O score do lead vai de 0 a 100.", antes de o trigger gravar uma prioridade. Um lead sem score fica sem prioridade. O score 32, que fica na fronteira, vira Hot. Uma oportunidade sem lead de origem devolve nulo, e não um score.
