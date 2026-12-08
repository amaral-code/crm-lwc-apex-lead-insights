import { LightningElement, api, wire } from 'lwc';
import getInsights from '@salesforce/apex/LeadInsightsController.getInsights';

const FAIXA = {
    Quente: { classe: 'slds-badge slds-theme_error', icone: 'utility:up' },
    Morno: { classe: 'slds-badge slds-theme_warning', icone: 'utility:dash' },
    Frio: { classe: 'slds-badge slds-theme_info', icone: 'utility:down' }
};

const PRIORIDADE = { Hot: 'Alta', Warm: 'Média', Cold: 'Baixa' };

export default class LeadInsights extends LightningElement {
    @api recordId;
    @api objectApiName;

    insight;
    erro;
    carregado = false;

    @wire(getInsights, { recordId: '$recordId' })
    receber({ data, error }) {
        if (data !== undefined) {
            this.insight = data;
            this.erro = undefined;
            this.carregado = true;
        } else if (error) {
            this.insight = undefined;
            this.erro = error?.body?.message || 'Não foi possível carregar o score.';
            this.carregado = true;
        }
    }

    get carregando() {
        return !this.carregado;
    }

    get semLead() {
        return this.carregado && !this.erro && !this.insight;
    }

    get mensagemSemLead() {
        return this.objectApiName === 'Opportunity'
            ? 'Esta oportunidade não veio de um lead convertido, então não tem score.'
            : 'Lead não encontrado.';
    }

    get temScore() {
        return this.insight && this.insight.score !== null && this.insight.score !== undefined;
    }

    get semScore() {
        return this.insight && !this.temScore;
    }

    get titulo() {
        return this.objectApiName === 'Opportunity' && this.insight
            ? `Score do lead de origem: ${this.insight.nome}`
            : 'Score do lead';
    }

    get classeFaixa() {
        return (FAIXA[this.insight?.faixa] || {}).classe || 'slds-badge';
    }

    get prioridade() {
        return PRIORIDADE[this.insight?.prioridade] || 'Sem prioridade';
    }

    get fatores() {
        return (this.insight?.fatores || []).map((f, i) => ({
            chave: `${i}-${f.texto}`,
            texto: f.texto,
            icone: f.aumenta === true ? 'utility:arrowup' : f.aumenta === false ? 'utility:arrowdown' : 'utility:info',
            variante: f.aumenta === true ? 'success' : f.aumenta === false ? 'error' : '',
            sentido: f.aumenta === true ? 'aumenta a chance' : f.aumenta === false ? 'diminui a chance' : 'pesa no score'
        }));
    }

    get temFatores() {
        return this.fatores.length > 0;
    }

    get calculadoEm() {
        const d = this.insight?.calculadoEm;
        if (!d) {
            return null;
        }
        const [a, m, dia] = d.split('-');
        return `${dia}/${m}/${a}`;
    }
}
