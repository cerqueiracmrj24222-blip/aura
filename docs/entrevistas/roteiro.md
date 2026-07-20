# Comply — Roteiros de entrevista de validação

Regra de ouro: perguntar sobre o **passado** ("o que aconteceu"), nunca sobre o futuro ("você usaria?"). Elogio não conta; dinheiro e fato contam. Máx. 20 minutos por entrevista.

## Roteiro PME (dono ou sócio-administrador)

**Abertura (2 min)**
"Estou pesquisando como empresas como a sua lidam com prazos de impostos, alvarás e licenças. Não estou vendendo nada hoje — quero entender sua rotina."

**Bloco 1 — Rotina atual (5 min)**
1. Quem cuida hoje dos prazos da empresa (DAS, DEFIS, alvará, licenças)? Você, contador, ninguém?
2. Como você fica sabendo que algo vai vencer? (agenda, contador avisa, descobre quando vence)
3. Quando foi a última vez que um prazo ou renovação te pegou de surpresa? O que aconteceu?

**Bloco 2 — Dor quantificada (5 min)**
4. Nos últimos 2 anos, você pagou alguma multa, juros ou teve problema (CND negada, alvará vencido, bloqueio)? Quanto custou, somando tudo?
5. Quantas horas por mês você (ou alguém pago por você) gasta com essa burocracia?
6. De 0 a 10, quanto isso te incomoda hoje?

**Bloco 3 — Teste de valor (5 min)** — só depois dos blocos 1–2
Pitch de 30s: "Um agente no WhatsApp que monta o calendário de todas as suas obrigações pelo CNPJ, avisa antes de vencer, monitora pendências e manda a guia do DAS pronta pra pagar."
7. O que nisso resolveria seu maior problema? O que falta?
8. Isso vale quanto por mês pra você? (deixar responder antes de ancorar) E a R$ 79? E a R$ 149?
9. Fechamento-compromisso: "Vou operar isso manualmente para 10 empresas por R$ 49/mês no plano fundador. Quer uma vaga?" (sim = pedir Pix na hora)

**Registrar no pipeline:** `python3 automation/validacao.py interview <id> --perdeu-prazo s|n --custo <R$> --pagaria s|n --preco-max <R$> --dor <0-10> --obs "..."`

## Roteiro Contador (dono de escritório)

1. Quantos CNPJs ativos o escritório atende? Quantos no Simples?
2. Quem cuida de alvarás e licenças municipais dos seus clientes hoje? (hipótese: ninguém)
3. Com que frequência um cliente seu perde prazo ou toma multa por algo fora do fiscal federal? Último caso?
4. Quanto tempo da sua equipe vai em avisar cliente de vencimento / cobrar documento?
5. Pitch B2B2B: "Painel white-label: radar de obrigações + alertas WhatsApp em nome do seu escritório, R$ 39/CNPJ/mês (mín. 10)." Isso te faz ganhar ou perder cliente? Por quê?
6. Fechamento: "Assina uma carta de intenção para piloto com 10 CNPJs?" (sim = enviar LOI no ato)

**Registrar:** mesmo comando acima; LOI assinada: `python3 automation/validacao.py loi <id>`

## Sinais de invalidação (anotar sempre)

- "Meu contador já resolve tudo isso" dita por >50% → o canal é o contador, não a PME (reforça B2B2B).
- Dor média < 6 e custo relatado < R$ 300 → dor fraca demais para R$ 79/mês.
- Ninguém aceita o plano fundador de R$ 49 → problema real, disposição a pagar irreal.
