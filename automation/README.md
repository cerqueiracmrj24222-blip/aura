# Comply — processo de validação automatizado

Pipeline completo dos 30 dias em um único CLI (`validacao.py`, Python 3 puro, sem dependências). Os dados ficam em `automation/data/validacao.json` (fora do git).

## Fluxo ponta a ponta

```
add ──► invite ──► interview ──► convert (PME paga R$ 49)
 │                     │
 │                     └──► loi (contador assina intenção)
 └── landing (métricas da página) ─────► report (go/no-go)
```

### Semana 1–2 — entrevistas
1. Cadastre cada contato: `python3 automation/validacao.py add --nome "Ana" --empresa "Padaria X" --telefone 11999990000 --tipo pme --origem contador`
2. Gere o convite pronto: `python3 automation/validacao.py invite 1` → abre link `wa.me` com a mensagem já escrita (template por tipo de lead).
3. Conduza com o roteiro em `docs/entrevistas/roteiro.md` e registre em um comando: `... interview 1 --perdeu-prazo s --custo 800 --pagaria s --preco-max 100 --dor 8 --obs "alvará venceu"`

### Semana 2 — landing
Lance a página com preço visível e acumule números a cada campanha: `... landing --visitas 400 --cadastros 25`

### Semana 3–4 — dinheiro na mesa
- PME que topou o plano fundador: `... convert 1 --valor 49`
- Contador que assinou carta de intenção: `... loi 2`

### Toda sexta — relatório
`python3 automation/validacao.py report` imprime o painel com ✅/❌ por meta e o veredito:

| Meta | Alvo |
|---|---|
| Entrevistas PME | ≥ 30 |
| Entrevistas contador | ≥ 10 |
| PMEs com prejuízo relatado | ≥ 60% |
| Conversão da landing | ≥ 5% |
| CNPJs pagantes | ≥ 10 |
| LOIs de contadores | ≥ 3 |

Veredito automático: 🟢 GO (todas as metas) · 🔴 PIVOTAR (amostra completa e dor < 60%) · 🟡 CONTINUAR (metas em aberto).

Dica: agende o relatório semanal com cron — `0 9 * * 5 cd /caminho/aura && python3 automation/validacao.py report`.
