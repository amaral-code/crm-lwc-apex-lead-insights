import { createElement } from 'lwc';
import LeadInsights from 'c/leadInsights';
import getInsights from '@salesforce/apex/LeadInsightsController.getInsights';

jest.mock(
    '@salesforce/apex/LeadInsightsController.getInsights',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

// um lead real da carga do projeto 14 (LEA-007781), com os campos como o Apex devolve
const QUENTE = {
    leadId: '00Q000000000001AAA',
    nome: 'Lead Teste',
    score: 68,
    faixa: 'Quente',
    prioridade: 'Hot',
    calculadoEm: '2026-12-02',
    fatores: [
        { texto: 'pediu demo', aumenta: true },
        { texto: 'setor Serviços Financeiros', aumenta: true },
        { texto: 'porte 51-200', aumenta: true }
    ],
    proximoPasso: 'Agendar a demonstração em até 24 h.'
};

function montar(objeto = 'Lead') {
    const el = createElement('c-lead-insights', { is: LeadInsights });
    el.recordId = '00Q000000000001AAA';
    el.objectApiName = objeto;
    document.body.appendChild(el);
    return el;
}

const $ = (el, sel) => el.shadowRoot.querySelector(sel);
const $$ = (el, sel) => el.shadowRoot.querySelectorAll(sel);
const flush = () => Promise.resolve();

describe('c-lead-insights', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('mostra o spinner até o Apex responder', () => {
        const el = montar();
        expect($(el, 'lightning-spinner')).not.toBeNull();
    });

    it('mostra score, faixa, prioridade, 3 fatores e o próximo passo', async () => {
        const el = montar();
        getInsights.emit(QUENTE);
        await flush();

        expect($(el, 'lightning-spinner')).toBeNull();
        expect($(el, '.score').textContent).toBe('68%');
        expect($(el, '.faixa').textContent).toBe('Quente');
        expect($(el, '.prioridade').textContent).toBe('Prioridade: Alta');
        const fatores = $$(el, '.fator');
        expect(fatores).toHaveLength(3);
        expect(fatores[0].textContent).toContain('pediu demo');
        expect($(el, '.passo').textContent).toContain('Agendar a demonstração em até 24 h.');
        expect($(el, '.calculado').textContent).toContain('02/12/2026');
    });

    it('seta para cima no fator que aumenta e para baixo no que diminui', async () => {
        const el = montar();
        getInsights.emit({
            ...QUENTE,
            score: 3,
            faixa: 'Frio',
            prioridade: 'Cold',
            fatores: [
                { texto: 'porte 1-10', aumenta: false },
                { texto: 'canal indicação', aumenta: true },
                { texto: 'sem sinal', aumenta: null }
            ]
        });
        await flush();

        const icones = [...$$(el, 'lightning-icon')].map((i) => i.iconName);
        expect(icones).toEqual(['utility:arrowdown', 'utility:arrowup', 'utility:info']);
        expect($(el, '.prioridade').textContent).toBe('Prioridade: Baixa');
    });

    it('lead sem score diz isso e ainda mostra o próximo passo', async () => {
        const el = montar();
        getInsights.emit({ ...QUENTE, score: null, faixa: null, fatores: [], proximoPasso: 'Sem score: aguardar a próxima carga do modelo.' });
        await flush();

        expect($(el, '.sem-score')).not.toBeNull();
        expect($(el, '.score')).toBeNull();
        expect($(el, '.passo').textContent).toContain('Sem score');
    });

    it('oportunidade sem lead de origem não inventa score', async () => {
        const el = montar('Opportunity');
        getInsights.emit(null);
        await flush();

        expect($(el, '.sem-lead').textContent).toContain('não veio de um lead convertido');
        expect($(el, '.score')).toBeNull();
    });

    it('oportunidade com lead de origem mostra o nome do lead no título', async () => {
        const el = montar('Opportunity');
        getInsights.emit(QUENTE);
        await flush();

        expect($(el, 'lightning-card').title).toBe('Score do lead de origem: Lead Teste');
    });

    it('sem permissão mostra a mensagem do Apex', async () => {
        const el = montar();
        getInsights.error({ message: 'Sem acesso ao score do lead. Peça o conjunto de permissões NovaTech_Lead_Insights.' });
        await flush();

        expect($(el, '.erro').textContent).toContain('NovaTech_Lead_Insights');
        expect($(el, '.score')).toBeNull();
    });

    it('erro sem mensagem cai num texto padrão', async () => {
        const el = montar();
        getInsights.error({});
        await flush();

        expect($(el, '.erro').textContent).toBe('Não foi possível carregar o score.');
    });
});
