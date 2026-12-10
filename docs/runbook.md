# Runbook

## O vendedor vê "Sem acesso ao score do lead"

Falta o conjunto de permissões, ou falta nele um dos 7 campos que o serviço lê.

```bash
sf org assign permset -n NovaTech_Lead_Insights -b <usuario> -o novatech
```

Se o conjunto já está atribuído, alguém tirou um campo dele: com `WITH USER_MODE`, faltar 1 campo derruba a consulta inteira. Compare com `force-app/main/default/permissionsets/` e faça o deploy de novo.

## O componente mostra "aguardar a próxima carga do modelo"

O lead não tem score. Ou ele entrou depois da última carga do projeto 14, ou a carga falhou. Confira a data em `Score_Calculado_em__c` dos outros leads; se for antiga, rode a carga do [lead-scoring-ml](https://github.com/amaral-code/lead-scoring-ml).

## O modelo foi retreinado e os cortes mudaram

1. Calcule os cortes inteiros como em `docs/decisoes.md` (D1): arredonde para cima os cortes de probabilidade x 100, e confira quantos leads batem com a faixa.
2. Mude `Quente_a_partir_de__c` e `Morno_a_partir_de__c` no registro `Modelo_Projeto_14` de `customMetadata/`.
3. Abra um PR: o CI converte os metadados, e o workflow **Deploy na org** valida com os testes Apex.
4. Depois do deploy, os leads antigos **não** mudam sozinhos (o trigger só age quando o score muda). Rode `sf apex run -f scripts/apex/prioridade_inicial.apex -o novatech` e confira com `conferir.apex`.

## A prioridade de um lead não bate com o score

- O vendedor mudou a `Rating` à mão: é permitido, e o trigger só sobrescreve na próxima mudança de score.
- Para a org inteira: `sf apex run -f scripts/apex/conferir.apex -o novatech` mostra quantos leads batem com os cortes.

## Carga em lote falha no Lead

- **"O score do lead vai de 0 a 100."**: a carga trouxe score fora da faixa. Corrija na origem; a regra é do projeto 02.
- **`DUPLICATES_DETECTED`**: a regra de duplicidade da org barrou o lote. Decida com o dono do CRM se a carga deve aceitar o aviso.
- **Limite de CPU**: medido, o trigger gasta 3 ms em 200 leads. Se o lote estoura, o custo está em outra automação do Lead; rode `custo_e_falhas.apex` para separar.

## Medir o custo de novo

```bash
sf apex run -f scripts/apex/custo_e_falhas.apex -o novatech --json > run.json
node scripts/custo.mjs run.json     # grava medicoes/custo.json
```

O script trabalha dentro de um savepoint e desfaz tudo; o campo `leads_de_teste_que_sobraram` precisa sair 0.

## Desfazer

O trigger e o componente saem com um deploy destrutivo das peças do `manifest/package.xml`. A `Rating` dos leads fica como está.
