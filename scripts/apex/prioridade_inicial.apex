// Carga única: os leads que já tinham score antes do trigger ganham a prioridade (Rating) pelos mesmos cortes.
// Idempotente: só atualiza quem está diferente. Rodar: sf apex run -f scripts/apex/prioridade_inicial.apex -o novatech
List<Lead> mudar = new List<Lead>();
Integer comScore = 0;
for (Lead l : [SELECT Id, Rating, Score_do_Lead__c FROM Lead WHERE Score_do_Lead__c != null AND IsConverted = false]) {
    comScore++;
    String p = LeadScoreService.prioridade(l.Score_do_Lead__c);
    if (l.Rating != p) {
        mudar.add(new Lead(Id = l.Id, Rating = p));
    }
}
List<Database.SaveResult> r = Database.update(mudar, false);
Integer falhas = 0;
for (Database.SaveResult s : r) {
    if (!s.isSuccess()) {
        falhas++;
        System.debug(LoggingLevel.ERROR, 'FALHA ' + s.getErrors());
    }
}
System.debug(LoggingLevel.ERROR, 'RESUMO comScore=' + comScore + ' atualizados=' + (mudar.size() - falhas) + ' falhas=' + falhas);
