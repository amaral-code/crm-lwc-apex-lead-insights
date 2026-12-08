/**
 * Prioridade (Rating) acompanha o score. Antes do save: altera o próprio registro, sem SOQL e sem DML,
 * então um lote de 200 leads da Bulk API custa o mesmo que 1. A lógica fica no LeadScoreService.
 */
trigger LeadTrigger on Lead (before insert, before update) {
    LeadScoreService.atualizarPrioridade(Trigger.new, Trigger.isUpdate ? Trigger.oldMap : null);
}
