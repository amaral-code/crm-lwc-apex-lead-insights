@IsTest
private class LeadInsightsControllerTest {
    private static Lead leadDe(Id dono) {
        Lead l = LeadInsightsTestData.lead('ctrl', 45);
        l.OwnerId = dono;
        l.Pediu_Demonstracao__c = true;
        l.Motivos_do_Score__c = '+ pediu demo; + cargo gerente; - canal e-mail';
        l.Faixa_do_Score__c = 'Quente';
        System.runAs(LeadInsightsTestData.carga()) {
            insert l;
            // o Flow de distribuição do projeto 02 manda o lead novo para uma fila; o teste devolve ao dono
            update new Lead(Id = l.Id, OwnerId = dono);
        }
        return l;
    }

    @IsTest
    static void vendedorComPermissaoVeOsInsights() {
        User u = LeadInsightsTestData.vendedor(true);
        Lead l = leadDe(u.Id);
        LeadScoreService.Insight i;
        System.runAs(u) {
            i = LeadInsightsController.getInsights(l.Id);
        }
        System.assertEquals(45, i.score);
        System.assertEquals('Quente', i.faixa);
        System.assertEquals('Hot', i.prioridade);
        System.assertEquals(3, i.fatores.size());
        System.assertEquals('Agendar a demonstração em até 24 h.', i.proximoPasso);
    }

    @IsTest
    static void semPermissaoRecebeErroENaoODado() {
        User u = LeadInsightsTestData.vendedor(false);
        Lead l = leadDe(u.Id);
        String msg;
        System.runAs(u) {
            try {
                LeadInsightsController.getInsights(l.Id);
            } catch (AuraHandledException e) {
                msg = e.getMessage();
            }
        }
        System.assert(msg != null && msg.contains('NovaTech_Lead_Insights'), msg);
    }

    @IsTest
    static void oportunidadeUsaOLeadDeOrigem() {
        User carga = LeadInsightsTestData.carga();
        Lead l = leadDe(carga.Id);
        System.runAs(carga) {
            LeadStatus convertido = [SELECT MasterLabel FROM LeadStatus WHERE IsConverted = true LIMIT 1];
            Database.LeadConvert lc = new Database.LeadConvert();
            lc.setLeadId(l.Id);
            lc.setConvertedStatus(convertido.MasterLabel);
            lc.setOwnerId(carga.Id);
            Database.LeadConvertResult r = Database.convertLead(lc);
            System.assert(r.isSuccess(), String.valueOf(r.getErrors()));

            LeadScoreService.Insight i = LeadInsightsController.getInsights(r.getOpportunityId());
            System.assertEquals(l.Id, i.leadId);
            System.assertEquals('Lead convertido: acompanhar a oportunidade.', i.proximoPasso);
        }
    }

    @IsTest
    static void oportunidadeSemLeadDeOrigemDevolveNull() {
        Account a = new Account(Name = 'NovaTech Teste');
        insert a;
        Opportunity o = new Opportunity(Name = 'Teste', AccountId = a.Id, StageName = 'Prospecção', CloseDate = Date.today());
        Database.SaveResult sr = Database.insert(o, false);
        if (!sr.isSuccess()) {
            // a org pode ter outra etapa inicial: usa a primeira ativa
            o.StageName = [SELECT ApiName FROM OpportunityStage WHERE IsActive = true ORDER BY SortOrder LIMIT 1].ApiName;
            insert o;
        }
        System.assertEquals(null, LeadInsightsController.getInsights(o.Id));
    }

    @IsTest
    static void registroNuloOuDeOutroObjetoDaErro() {
        Integer erros = 0;
        try {
            LeadInsightsController.getInsights(null);
        } catch (AuraHandledException e) {
            erros++;
        }
        Account a = new Account(Name = 'NovaTech Teste');
        insert a;
        try {
            LeadInsightsController.getInsights(a.Id);
        } catch (AuraHandledException e) {
            erros++;
            System.assert(e.getMessage().contains('Account'), e.getMessage());
        }
        System.assertEquals(2, erros);
    }
}
