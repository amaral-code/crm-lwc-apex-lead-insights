// Mede, na org, o custo do trigger e do serviço, e provoca falhas. Tudo dentro de um savepoint:
// no fim, Database.rollback desfaz cada lead criado, e a org fica como estava.
// sf apex run -f scripts/apex/custo_e_falhas.apex -o novatech --json  ->  node scripts/custo.mjs
Savepoint sp = Database.setSavepoint();
Map<String, Object> r = new Map<String, Object>();
// a regra de duplicidade da org barra leads parecidos; aqui ela avisa e deixa salvar, como na carga em lote
Database.DMLOptions dup = new Database.DMLOptions();
dup.DuplicateRuleHeader.allowSave = true;
try {
    List<Map<String, Object>> lotes = new List<Map<String, Object>>();
    for (Integer n : new List<Integer>{ 1, 50, 200 }) {
        List<Lead> ls = new List<Lead>();
        for (Integer i = 0; i < n; i++) {
            ls.add(new Lead(LastName = 'Custo ' + i, Company = 'Teste de custo', Email = 'custo' + i + '@exemplo.invalid',
                            Score_do_Lead__c = Math.mod(i * 7, 101)));
        }
        Integer cpu0 = Limits.getCpuTime(), q0 = Limits.getQueries(), d0 = Limits.getDmlStatements();
        Database.insert(ls, dup);
        Integer cpuIns = Limits.getCpuTime() - cpu0, qIns = Limits.getQueries() - q0, dIns = Limits.getDmlStatements() - d0;
        for (Lead l : ls) {
            l.Score_do_Lead__c = 100 - l.Score_do_Lead__c;
        }
        cpu0 = Limits.getCpuTime();
        q0 = Limits.getQueries();
        Database.update(ls, dup);
        Integer cpuUpd = Limits.getCpuTime() - cpu0, qUpd = Limits.getQueries() - q0;
        Set<Id> ids = new Map<Id, Lead>(ls).keySet();
        cpu0 = Limits.getCpuTime();
        q0 = Limits.getQueries();
        Map<Id, LeadScoreService.Insight> ins = LeadScoreService.insights(ids);
        lotes.add(new Map<String, Object>{
            'leads' => n,
            'insert_cpu_ms' => cpuIns, 'insert_consultas' => qIns, 'insert_dml' => dIns,
            'update_cpu_ms' => cpuUpd, 'update_consultas' => qUpd,
            'insights_cpu_ms' => Limits.getCpuTime() - cpu0, 'insights_consultas' => Limits.getQueries() - q0,
            'insights_montados' => ins.size()
        });
    }
    r.put('lotes', lotes);

    // só a lógica do trigger, sem salvar: separa o custo dela do resto da automação da org (Flow, duplicidade)
    List<Map<String, Object>> soTrigger = new List<Map<String, Object>>();
    for (Integer n : new List<Integer>{ 200, 10000 }) {
        List<Lead> mem = new List<Lead>();
        for (Integer i = 0; i < n; i++) {
            mem.add(new Lead(Score_do_Lead__c = Math.mod(i * 7, 101)));
        }
        Integer c0 = Limits.getCpuTime(), q0 = Limits.getQueries();
        LeadScoreService.atualizarPrioridade(mem, null);
        soTrigger.add(new Map<String, Object>{ 'leads' => n, 'cpu_ms' => Limits.getCpuTime() - c0, 'consultas' => Limits.getQueries() - q0 });
    }
    r.put('so_a_logica_do_trigger', soTrigger);

    // o que o componente chama ao abrir a página: 20 chamadas num lead real com score
    Id real = [SELECT Id FROM Lead WHERE Score_do_Lead__c != null AND IsConverted = false LIMIT 1].Id;
    List<Integer> tempos = new List<Integer>();
    for (Integer i = 0; i < 20; i++) {
        Integer c0 = Limits.getCpuTime();
        LeadInsightsController.getInsights(real);
        tempos.add(Limits.getCpuTime() - c0);
    }
    r.put('componente_cpu_ms', tempos);

    // falhas provocadas
    List<Lead> ruins = new List<Lead>{
        new Lead(LastName = 'Acima', Company = 'Falha', Email = 'a@exemplo.invalid', Score_do_Lead__c = 150),
        new Lead(LastName = 'Negativo', Company = 'Falha', Email = 'n@exemplo.invalid', Score_do_Lead__c = -5),
        new Lead(LastName = 'Sem score', Company = 'Falha', Email = 's@exemplo.invalid'),
        new Lead(LastName = 'Fronteira', Company = 'Falha', Email = 'f@exemplo.invalid', Score_do_Lead__c = 32)
    };
    List<Map<String, Object>> falhas = new List<Map<String, Object>>();
    dup.OptAllOrNone = false;
    Database.SaveResult[] sr = Database.insert(ruins, dup);
    Set<Id> salvos = new Set<Id>();
    for (Integer i = 0; i < ruins.size(); i++) {
        if (sr[i].isSuccess()) {
            salvos.add(sr[i].getId());
        }
    }
    Map<Id, Lead> lidos = new Map<Id, Lead>([SELECT Rating FROM Lead WHERE Id IN :salvos]);
    for (Integer i = 0; i < ruins.size(); i++) {
        falhas.add(new Map<String, Object>{
            'caso' => ruins[i].LastName,
            'score' => ruins[i].Score_do_Lead__c,
            'salvo' => sr[i].isSuccess(),
            'rating' => sr[i].isSuccess() ? lidos.get(sr[i].getId()).Rating : null,
            'erro' => sr[i].isSuccess() ? null : sr[i].getErrors()[0].getMessage()
        });
    }
    // lead convertido em oportunidade sem lead de origem: o componente diz isso, sem inventar score
    Opportunity semOrigem = [SELECT Id FROM Opportunity WHERE Id NOT IN (SELECT ConvertedOpportunityId FROM Lead WHERE IsConverted = true) LIMIT 1];
    LeadScoreService.Insight io = LeadInsightsController.getInsights(semOrigem.Id);
    falhas.add(new Map<String, Object>{ 'caso' => 'Oportunidade sem lead de origem', 'retorno' => io == null ? 'nulo' : 'score ' + io.score });
    // o componente numa conta lança AuraHandledException, que só existe em contexto Aura: coberto pelo teste Apex
    r.put('falhas', falhas);
} finally {
    Database.rollback(sp);
}
r.put('leads_de_teste_que_sobraram', [SELECT COUNT() FROM Lead WHERE Company IN ('Teste de custo', 'Falha')]);
System.debug(LoggingLevel.ERROR, 'RESULTADO ' + JSON.serialize(r));
