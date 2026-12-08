/**
 * Dados de teste. A org aplica permissão de campo também no DML, então quem grava o score nos testes
 * é um usuário com NovaTech_Score_Carga (projeto 14) e NovaTech_Vendas (projeto 02), como a carga de verdade.
 */
@IsTest
public class LeadInsightsTestData {
    public static User usuario(String perfil, List<String> conjuntos) {
        Profile p = [SELECT Id FROM Profile WHERE Name = :perfil LIMIT 1];
        String u = 'insights' + Crypto.getRandomInteger() + '@novatech.teste';
        User usr = new User(Username = u, Email = u, LastName = 'Insights', Alias = 'insig',
            ProfileId = p.Id, TimeZoneSidKey = 'America/Sao_Paulo', LocaleSidKey = 'pt_BR',
            EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'pt_BR');
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert usr;
            List<PermissionSetAssignment> psa = new List<PermissionSetAssignment>();
            for (PermissionSet ps : [SELECT Id FROM PermissionSet WHERE Name IN :conjuntos]) {
                psa.add(new PermissionSetAssignment(AssigneeId = usr.Id, PermissionSetId = ps.Id));
            }
            insert psa;
        }
        return usr;
    }

    /** Administrador com permissão de gravar o score: o papel da carga do projeto 14. */
    public static User carga() {
        return usuario('Administrador do sistema', new List<String>{ 'NovaTech_Score_Carga', 'NovaTech_Vendas' });
    }

    /** Vendedor com acesso mínimo, com ou sem o conjunto deste projeto. */
    public static User vendedor(Boolean comPermissao) {
        return usuario('Minimum Access - Salesforce',
            comPermissao ? new List<String>{ 'NovaTech_Lead_Insights' } : new List<String>());
    }

    /** Lead válido na org: a regra do projeto 02 pede e-mail ou telefone. */
    public static Lead lead(String sufixo, Decimal score) {
        return new Lead(LastName = 'Teste ' + sufixo, Company = 'NovaTech Teste ' + sufixo,
            Email = 'lead' + sufixo + '@novatech.teste', Score_do_Lead__c = score);
    }
}
