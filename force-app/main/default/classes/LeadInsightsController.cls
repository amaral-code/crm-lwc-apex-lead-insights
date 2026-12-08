/**
 * Ponte do componente leadInsights: recebe o registro da página (Lead ou Opportunity) e devolve os insights.
 * Na oportunidade, usa o lead que a originou; sem lead de origem, devolve null e o componente diz isso.
 */
public with sharing class LeadInsightsController {
    @AuraEnabled(cacheable=true)
    public static LeadScoreService.Insight getInsights(Id recordId) {
        if (recordId == null) {
            throw erro('Registro não informado.');
        }
        try {
            Id leadId = leadDoRegistro(recordId);
            return leadId == null ? null : LeadScoreService.insights(new Set<Id>{ leadId }).get(leadId);
        } catch (QueryException e) {
            // WITH USER_MODE sem leitura do campo ou do registro
            throw erro('Sem acesso ao score do lead. Peça o conjunto de permissões NovaTech_Lead_Insights.');
        }
    }

    private static Id leadDoRegistro(Id recordId) {
        Schema.SObjectType tipo = recordId.getSobjectType();
        if (tipo == Lead.SObjectType) {
            return recordId;
        }
        if (tipo == Opportunity.SObjectType) {
            List<Lead> origem = [SELECT Id FROM Lead WHERE ConvertedOpportunityId = :recordId WITH USER_MODE LIMIT 1];
            return origem.isEmpty() ? null : origem[0].Id;
        }
        throw erro('O componente funciona em Lead e Oportunidade, não em ' + tipo + '.');
    }

    private static AuraHandledException erro(String msg) {
        AuraHandledException e = new AuraHandledException(msg);
        e.setMessage(msg);
        return e;
    }
}
