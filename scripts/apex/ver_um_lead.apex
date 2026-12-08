// O que o componente recebe para um lead real (LEA-007781, o de maior score da carga do projeto 14).
Lead l = [SELECT Id FROM Lead WHERE ID_NovaTech__c = 'LEA-007781' LIMIT 1];
System.debug(LoggingLevel.ERROR, 'INSIGHT ' + JSON.serialize(LeadInsightsController.getInsights(l.Id)));
