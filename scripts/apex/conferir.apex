// Confere na org: a Rating de todo lead com score bate com os cortes do Custom Metadata.
Integer total = 0, ratingCerto = 0;
Map<String, Integer> porRating = new Map<String, Integer>();
for (Lead l : [SELECT Rating, Score_do_Lead__c FROM Lead WHERE Score_do_Lead__c != null AND IsConverted = false]) {
    total++;
    ratingCerto += l.Rating == LeadScoreService.prioridade(l.Score_do_Lead__c) ? 1 : 0;
    String k = String.valueOf(l.Rating);
    porRating.put(k, (porRating.containsKey(k) ? porRating.get(k) : 0) + 1);
}
System.debug(LoggingLevel.ERROR, 'CONFERE total=' + total + ' ratingCerto=' + ratingCerto + ' porRating=' + porRating);
