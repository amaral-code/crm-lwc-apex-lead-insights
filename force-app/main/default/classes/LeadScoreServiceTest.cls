@IsTest
private class LeadScoreServiceTest {
    private static final Integer LOTE = 200; // tamanho do lote do trigger e da Bulk API

    // ---------------------------------------------------------------- prioridade

    @IsTest
    static void cortesDoCustomMetadata() {
        System.assertEquals(LeadScoreService.HOT, LeadScoreService.prioridade(32));
        System.assertEquals(LeadScoreService.WARM, LeadScoreService.prioridade(31));
        System.assertEquals(LeadScoreService.WARM, LeadScoreService.prioridade(17));
        System.assertEquals(LeadScoreService.COLD, LeadScoreService.prioridade(16));
        System.assertEquals(LeadScoreService.COLD, LeadScoreService.prioridade(0));
        System.assertEquals(LeadScoreService.HOT, LeadScoreService.prioridade(100));
        System.assertEquals(null, LeadScoreService.prioridade(null));
    }

    @IsTest
    static void insertEmLoteDe200() {
        System.runAs(LeadInsightsTestData.carga()) {
            List<Lead> leads = new List<Lead>();
            for (Integer i = 0; i < LOTE; i++) {
                leads.add(LeadInsightsTestData.lead(String.valueOf(i), Math.mod(i, 101)));
            }
            Test.startTest();
            insert leads;
            Test.stopTest();

            Integer hot = 0;
            for (Lead l : [SELECT Score_do_Lead__c, Rating FROM Lead WHERE Id IN :leads]) {
                System.assertEquals(LeadScoreService.prioridade(l.Score_do_Lead__c), l.Rating, 'score ' + l.Score_do_Lead__c);
                hot += l.Rating == LeadScoreService.HOT ? 1 : 0;
            }
            System.assert(hot > 0, 'o lote precisa ter lead Hot');
        }
    }

    @IsTest
    static void updateEmLoteMudaSoQuemMudouScore() {
        System.runAs(LeadInsightsTestData.carga()) {
            List<Lead> leads = new List<Lead>();
            for (Integer i = 0; i < LOTE; i++) {
                leads.add(LeadInsightsTestData.lead(String.valueOf(i), 10));
            }
            insert leads;
            for (Integer i = 0; i < LOTE; i++) {
                if (Math.mod(i, 2) == 0) {
                    leads[i].Score_do_Lead__c = 80;       // muda o score: Rating vira Hot
                } else {
                    leads[i].Rating = LeadScoreService.HOT; // vendedor escolhe; score igual: fica a escolha
                    leads[i].Title = 'Gerente';
                }
            }
            Test.startTest();
            update leads;
            Test.stopTest();

            for (Lead l : [SELECT Rating FROM Lead WHERE Id IN :leads]) {
                System.assertEquals(LeadScoreService.HOT, l.Rating);
            }
        }
    }

    @IsTest
    static void scoreApagadoApagaPrioridade() {
        System.runAs(LeadInsightsTestData.carga()) {
            Lead l = LeadInsightsTestData.lead('a', 50);
            insert l;
            l.Score_do_Lead__c = null;
            update l;
            System.assertEquals(null, [SELECT Rating FROM Lead WHERE Id = :l.Id].Rating);
        }
    }

    @IsTest
    static void leadSemScoreNaoGanhaPrioridade() {
        System.runAs(LeadInsightsTestData.carga()) {
            Lead l = LeadInsightsTestData.lead('b', null);
            l.Rating = LeadScoreService.WARM;
            insert l;
            System.assertEquals(LeadScoreService.WARM, [SELECT Rating FROM Lead WHERE Id = :l.Id].Rating);
        }
    }

    @IsTest
    static void cortesGravadosNaOrgSaoOsDoModelo() {
        LeadScoreService.corteQuente = null;
        LeadScoreService.corteMorno = null;
        Corte_de_Score__mdt c = Corte_de_Score__mdt.getInstance(LeadScoreService.CORTE_PADRAO);
        System.assertNotEquals(null, c, 'o registro Modelo_Projeto_14 precisa existir na org');
        System.assertEquals(32, c.Quente_a_partir_de__c);
        System.assertEquals(17, c.Morno_a_partir_de__c);
    }

    // ---------------------------------------------------------------- insights

    @IsTest
    static void insightsDe200LeadsComUmaConsulta() {
        System.runAs(LeadInsightsTestData.carga()) {
            List<Lead> leads = new List<Lead>();
            for (Integer i = 0; i < LOTE; i++) {
                Lead l = LeadInsightsTestData.lead(String.valueOf(i), 40);
                l.Motivos_do_Score__c = '+ pediu demo; + setor Varejo; - porte 1-10';
                leads.add(l);
            }
            insert leads;
            Set<Id> ids = new Map<Id, Lead>(leads).keySet();

            Test.startTest();
            Integer antes = Limits.getQueries();
            Map<Id, LeadScoreService.Insight> r = LeadScoreService.insights(ids);
            Integer consultas = Limits.getQueries() - antes;
            Test.stopTest();

            System.assertEquals(1, consultas, '1 consulta para o lote inteiro');
            System.assertEquals(LOTE, r.size());
            LeadScoreService.Insight i = r.values()[0];
            System.assertEquals(3, i.fatores.size());
            System.assertEquals('pediu demo', i.fatores[0].texto);
            System.assertEquals(true, i.fatores[0].aumenta);
            System.assertEquals(false, i.fatores[2].aumenta);
            System.assertEquals('Quente', i.faixa, 'sem faixa gravada, vem do score');
            System.assertEquals(LeadScoreService.HOT, i.prioridade);
        }
    }

    @IsTest
    static void insightsVazio() {
        System.assertEquals(0, LeadScoreService.insights(new Set<Id>()).size());
        System.assertEquals(0, LeadScoreService.insights(null).size());
    }

    @IsTest
    static void fatoresLimitaATresEAceitaSemSinal() {
        List<LeadScoreService.Fator> f = LeadScoreService.fatores('+ a; - b;  ; c; + d');
        System.assertEquals(3, f.size());
        System.assertEquals(null, f[2].aumenta);
        System.assertEquals('c', f[2].texto);
        System.assertEquals(0, LeadScoreService.fatores(null).size());
    }

    @IsTest
    static void proximoPassoPorSituacao() {
        Lead l = new Lead(Status = 'Novo', Score_do_Lead__c = 60, Pediu_Demonstracao__c = true);
        System.assertEquals('Agendar a demonstração em até 24 h.', LeadScoreService.proximoPasso(l, 'Quente'));
        l.Pediu_Demonstracao__c = false;
        System.assert(LeadScoreService.proximoPasso(l, 'Quente').startsWith('Ligar até amanhã'));
        l.Participou_de_Webinar__c = true;
        System.assert(LeadScoreService.proximoPasso(l, 'Morno').startsWith('Enviar o material do webinar'));
        l.Participou_de_Webinar__c = false;
        System.assert(LeadScoreService.proximoPasso(l, 'Morno').startsWith('E-mail com case'));
        System.assertEquals('Manter na nutrição por e-mail.', LeadScoreService.proximoPasso(l, 'Frio'));
        l.Score_do_Lead__c = null;
        System.assert(LeadScoreService.proximoPasso(l, null).startsWith('Sem score'));
        l.Status = 'Descartado';
        System.assert(LeadScoreService.proximoPasso(l, null).startsWith('Lead descartado'));
    }

    @IsTest
    static void faixaGravadaPrevaleceSobreOScore() {
        System.runAs(LeadInsightsTestData.carga()) {
            Lead l = LeadInsightsTestData.lead('c', 31);
            l.Faixa_do_Score__c = 'Quente'; // fronteira: a probabilidade passou do corte, o inteiro não
            insert l;
            LeadScoreService.Insight i = LeadScoreService.insights(new Set<Id>{ l.Id }).get(l.Id);
            System.assertEquals('Quente', i.faixa);
            System.assertEquals(LeadScoreService.WARM, i.prioridade);
        }
    }

    @IsTest
    static void faixaPeloScoreQuandoNaoGravada() {
        System.runAs(LeadInsightsTestData.carga()) {
            Lead morno = LeadInsightsTestData.lead('d', 20);
            Lead frio = LeadInsightsTestData.lead('e', 5);
            Lead semScore = LeadInsightsTestData.lead('f', null);
            insert new List<Lead>{ morno, frio, semScore };
            Map<Id, LeadScoreService.Insight> r = LeadScoreService.insights(new Set<Id>{ morno.Id, frio.Id, semScore.Id });
            System.assertEquals('Morno', r.get(morno.Id).faixa);
            System.assertEquals('Frio', r.get(frio.Id).faixa);
            System.assertEquals(null, r.get(semScore.Id).faixa);
        }
    }
}
