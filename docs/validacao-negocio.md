# Comply — Validação e Estruturação do Negócio

Agente de IA para automatizar burocracia recorrente de PMEs brasileiras (obrigações fiscais, alvarás, licenças, prazos do Simples Nacional). Estágio: pré-seed, sem produto.

## 1. Problema e mercado (TAM/SAM/SOM)

**Problema.** Uma PME do Simples lida com DAS mensal, DEFIS anual, alvará de funcionamento, licença sanitária/bombeiros, certidões negativas e obrigações municipais — espalhados por Receita, prefeitura (5.570 municípios, quase nenhum com API) e órgãos estaduais. Multas por atraso de DAS: 0,33%/dia até 20%; alvará vencido pode gerar interdição. O contador cobre o fiscal federal, mas alvarás e licenças municipais ficam em terra de ninguém — é aí que a dor é órfã.

**TAM** — ME/EPP ativas não-MEI no Brasil: ~6,4 mi (base Receita/Sebrae). Ticket médio anual estimado: R$ 1.800 (R$ 150/mês).
`6,4 mi × R$ 1.800 ≈ R$ 11,5 bi/ano`

**SAM** — recorte: 1–50 funcionários, digitalizadas (usam Pix/apps de gestão), setores com carga regulatória alta (alimentação, saúde, beleza, comércio, serviços licenciados) — ~25% do TAM:
`1,6 mi × R$ 1.800 ≈ R$ 2,9 bi/ano`

**SOM (36 meses)** — 0,5% do SAM via canal contábil + 2 regiões metropolitanas:
`8.000 clientes × R$ 1.800 ≈ R$ 14,4 mi ARR`

## 2. Proposta de valor (uma frase)

"A Comply garante que sua empresa nunca perca um prazo fiscal, alvará ou licença: um agente de IA que monitora, avisa e resolve a burocracia recorrente por menos que uma hora de contador por mês."

## 3. MVP: 3 funcionalidades essenciais

1. **Radar de obrigações + alertas no WhatsApp.** Cadastro por CNPJ → o agente monta automaticamente o calendário (DAS, DEFIS, vencimento de alvará/licenças do município) e avisa com antecedência escalonada (30/7/1 dias). WhatsApp, não app próprio — é onde o dono da PME vive.
2. **Monitor de saúde cadastral.** Consulta recorrente de situação do CNPJ, CND federal, pendências no Simples e débitos; alerta quando algo muda ("sua CND vai ser negada por X").
3. **Execução assistida do DAS.** Gera a guia, envia com link de pagamento e confirma quitação. É o loop mensal que cria hábito e prova valor.

**Fora do MVP:** emissão de NF-e, folha/eSocial, contabilidade completa, integração com todas as prefeituras (comece com 2 capitais e faça o resto via concierge humano), reforma tributária (CBS/IBS), app mobile.

## 4. Modelo de receita e preços

Assinatura mensal por CNPJ, sem fidelidade:

| Plano | Preço | Inclui |
|---|---|---|
| Essencial | R$ 79/mês | Radar + alertas + monitor cadastral |
| Completo | R$ 149/mês | + DAS executado + renovação guiada de alvarás |
| Contador (B2B2B) | R$ 39/CNPJ/mês (mín. 10) | White-label para escritórios contábeis |

Âncora de valor: uma multa evitada (≥ R$ 300) paga 2–4 meses. O plano Contador é o motor de distribuição: um escritório médio traz 30–200 CNPJs de uma vez, com CAC próximo de zero.

## 5. Três maiores riscos e mitigação

**Regulatório.** Atuar por procuração digital (e-CAC/gov.br) tem limites, e executar atos privativos de contador (Res. CFC) pode gerar conflito com a classe contábil — seu melhor canal. *Mitigação:* posicionar como ferramenta *do* contador e da empresa, não substituto; parecer jurídico sobre procuração eletrônica antes de automatizar execução; começar com "avisar e preparar", não "assinar e transmitir". Bônus: reforma tributária (transição CBS/IBS a partir de 2026) muda regras — trate como oportunidade de recompra, mas congele escopo do MVP no regime atual.

**Técnico.** Prefeituras sem API, portais com captcha, dados não estruturados. Automação frágil = perder prazo do cliente = dano máximo de confiança. *Mitigação:* arquitetura "IA + humano no loop" — o agente monitora e prepara, um operador valida os casos de baixa confiança; SLA interno de dupla checagem para qualquer prazo crítico; cobertura município a município, nunca prometer "todo o Brasil".

**Comercial.** PME não paga por prevenção (dor latente, não aguda) e CAC direto para tíquete de R$ 79–149 não fecha conta. *Mitigação:* vender no momento da dor (empresa com pendência/multa recente — dá para identificar por dados públicos de CND); canal contador como distribuição primária; garantia agressiva ("se você for multado por prazo que monitorávamos, cobrimos a multa até R$ X") — vira prova de confiança e força disciplina operacional.

## 6. Plano de validação — 30 dias

- **Semana 1–2:** 30 entrevistas com donos de PME (15 via contadores parceiros, 15 frios) + 10 com contadores. Meta: mapear a última multa/prazo perdido e quanto custou. *Sucesso:* ≥ 60% relatam prejuízo por burocracia nos últimos 24 meses.
- **Semana 2:** landing page com preço visível + tráfego pago (R$ 2 mil). *Sucesso:* conversão para lista de espera ≥ 5%.
- **Semana 3–4:** MVP concierge — operar manualmente (planilha + WhatsApp) o radar de obrigações para 10 empresas pagantes em plano fundador (R$ 49/mês). *Sucesso:* 8/10 pagam, ≥ 3 contadores assinam carta de intenção para o plano B2B2B.
- **Métrica-mestre:** ao fim de 30 dias, ≥ 10 CNPJs pagando qualquer valor. Sem pagamento não há validação — elogio não conta.

**Execução automatizada:** roteiros em `docs/entrevistas/roteiro.md`; funil completo (leads → convite WhatsApp → entrevista → pagamento/LOI → relatório go/no-go) no CLI `automation/validacao.py` — ver `automation/README.md`.

## Próximo passo imediato

Agendar esta semana as 10 primeiras entrevistas com donos de PME via 2 ou 3 contadores da sua rede, com roteiro focado em "qual foi o último prazo que você perdeu e quanto custou".
