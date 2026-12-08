/**
 * Score do lead (projeto 14) traduzido para a rotina do vendedor: prioridade, 3 fatores e próximo passo.
 * Tudo em lote: a prioridade não consulta nada, e os insights fazem 1 consulta para qualquer número de leads.
 */
public with sharing class LeadScoreService {
    public static final String HOT = 'Hot';
    public static final String WARM = 'Warm';
    public static final String COLD = 'Cold';

    @TestVisible
    private static final String CORTE_PADRAO = 'Modelo_Projeto_14';

    @TestVisible
    private static Integer corteQuente;
    @TestVisible
    private static Integer corteMorno;

    // ---------------------------------------------------------------- prioridade (trigger)

    /** Cortes do Custom Metadata; getInstance não conta como consulta SOQL. */
    private static void carregarCortes() {
        if (corteQuente != null && corteMorno != null) {
            return;
        }
        Corte_de_Score__mdt c = Corte_de_Score__mdt.getInstance(CORTE_PADRAO);
        if (c == null) {
            throw new LeadScoreException('Corte de score ' + CORTE_PADRAO + ' não encontrado no Custom Metadata.');
        }
        corteQuente = Integer.valueOf(c.Quente_a_partir_de__c);
        corteMorno = Integer.valueOf(c.Morno_a_partir_de__c);
    }

    /** Hot, Warm ou Cold pelo score inteiro; sem score, sem prioridade. */
    public static String prioridade(Decimal score) {
        if (score == null) {
            return null;
        }
        carregarCortes();
        if (score >= corteQuente) {
            return HOT;
        }
        return score >= corteMorno ? WARM : COLD;
    }

    /**
     * Before insert/update: a Rating acompanha o score só quando o score muda.
     * Editar outro campo não sobrescreve a prioridade escolhida pelo vendedor.
     */
    public static void atualizarPrioridade(List<Lead> novos, Map<Id, Lead> antigos) {
        for (Lead l : novos) {
            Lead antes = antigos == null ? null : antigos.get(l.Id);
            Boolean mudou = antes == null ? l.Score_do_Lead__c != null : l.Score_do_Lead__c != antes.Score_do_Lead__c;
            if (mudou) {
                l.Rating = prioridade(l.Score_do_Lead__c);
            }
        }
    }

    // ---------------------------------------------------------------- insights (componente)

    public class Fator {
        @AuraEnabled public String texto;
        @AuraEnabled public Boolean aumenta;
        public Fator(String texto, Boolean aumenta) {
            this.texto = texto;
            this.aumenta = aumenta;
        }
    }

    public class Insight {
        @AuraEnabled public Id leadId;
        @AuraEnabled public String nome;
        @AuraEnabled public Decimal score;
        @AuraEnabled public String faixa;
        @AuraEnabled public String prioridade;
        @AuraEnabled public Date calculadoEm;
        @AuraEnabled public List<Fator> fatores = new List<Fator>();
        @AuraEnabled public String proximoPasso;
    }

    /** Uma consulta, no modo do usuário: sem leitura do score, erro em vez do dado. */
    public static Map<Id, Insight> insights(Set<Id> leadIds) {
        Map<Id, Insight> out = new Map<Id, Insight>();
        if (leadIds == null || leadIds.isEmpty()) {
            return out;
        }
        // a lista antes do laço: com WITH USER_MODE, o for direto sobre a consulta perde o bind (tmpVar1)
        Set<Id> ids = leadIds;
        List<Lead> leads = [
            SELECT Id, Name, Status, IsConverted, Rating, Score_do_Lead__c, Faixa_do_Score__c,
                   Motivos_do_Score__c, Score_Calculado_em__c, Pediu_Demonstracao__c, Participou_de_Webinar__c
            FROM Lead
            WHERE Id IN :ids
            WITH USER_MODE
        ];
        for (Lead l : leads) {
            out.put(l.Id, montar(l));
        }
        return out;
    }

    @TestVisible
    private static Insight montar(Lead l) {
        Insight i = new Insight();
        i.leadId = l.Id;
        i.nome = l.Name;
        i.score = l.Score_do_Lead__c;
        i.faixa = String.isNotBlank(l.Faixa_do_Score__c) ? l.Faixa_do_Score__c : faixaPelaPrioridade(prioridade(l.Score_do_Lead__c));
        i.prioridade = l.Rating;
        i.calculadoEm = l.Score_Calculado_em__c;
        i.fatores = fatores(l.Motivos_do_Score__c);
        i.proximoPasso = proximoPasso(l, i.faixa);
        return i;
    }

    private static String faixaPelaPrioridade(String p) {
        if (p == HOT) {
            return 'Quente';
        }
        if (p == WARM) {
            return 'Morno';
        }
        return p == COLD ? 'Frio' : null;
    }

    /** "+ pediu demo; - porte 1-10; + canal indicação" vira até 3 fatores com o sentido. */
    @TestVisible
    private static List<Fator> fatores(String motivos) {
        List<Fator> out = new List<Fator>();
        if (String.isBlank(motivos)) {
            return out;
        }
        for (String parte : motivos.split(';')) {
            String t = parte.trim();
            if (String.isBlank(t)) {
                continue;
            }
            Boolean sinal = t.startsWith('+') || t.startsWith('-');
            Boolean aumenta = sinal ? t.startsWith('+') : null;
            out.add(new Fator(sinal ? t.substring(1).trim() : t, aumenta));
            if (out.size() == 3) {
                break;
            }
        }
        return out;
    }

    @TestVisible
    private static String proximoPasso(Lead l, String faixa) {
        if (l.IsConverted) {
            return 'Lead convertido: acompanhar a oportunidade.';
        }
        if (l.Status == 'Descartado') {
            return 'Lead descartado: nenhuma ação.';
        }
        if (l.Score_do_Lead__c == null) {
            return 'Sem score: aguardar a próxima carga do modelo.';
        }
        if (faixa == 'Quente') {
            return l.Pediu_Demonstracao__c
                ? 'Agendar a demonstração em até 24 h.'
                : 'Ligar até amanhã (a tarefa já foi criada pelo Flow).';
        }
        if (faixa == 'Morno') {
            return l.Participou_de_Webinar__c
                ? 'Enviar o material do webinar e propor uma conversa.'
                : 'E-mail com case do setor e ligação em 3 dias.';
        }
        return 'Manter na nutrição por e-mail.';
    }

    public class LeadScoreException extends Exception {}
}
