#!/usr/bin/env python3
"""Comply — pipeline de validação de 30 dias.

CLI que automatiza o processo de entrevistas e o funil completo:
leads -> convite (WhatsApp) -> entrevista -> pagamento/LOI -> relatório go/no-go.

Uso:
  python3 automation/validacao.py add --nome "Ana" --empresa "Padaria X" \
      --telefone 11999990000 --tipo pme --origem contador
  python3 automation/validacao.py invite 1
  python3 automation/validacao.py interview 1 --perdeu-prazo s --custo 800 \
      --pagaria s --preco-max 100 --dor 8 --obs "alvará venceu em 2025"
  python3 automation/validacao.py convert 1 --valor 49
  python3 automation/validacao.py loi 2
  python3 automation/validacao.py landing --visitas 400 --cadastros 25
  python3 automation/validacao.py report
"""

import argparse
import json
import sys
import urllib.parse
from datetime import date
from pathlib import Path

DATA_FILE = Path(__file__).parent / "data" / "validacao.json"

METAS = {
    "entrevistas_pme": 30,
    "entrevistas_contador": 10,
    "pct_prejuizo": 60.0,
    "pct_conversao_landing": 5.0,
    "pagantes": 10,
    "lois": 3,
}

TEMPLATES = {
    "pme": (
        "Oi {nome}! Aqui é da Comply. Estou conversando com donos de empresa "
        "sobre como lidam com prazos de impostos, alvarás e licenças — 15 min, "
        "não é venda. Pode ser {dia} às 10h ou às 16h?"
    ),
    "contador": (
        "Oi {nome}! Aqui é da Comply. Estamos criando um radar de obrigações "
        "white-label para escritórios contábeis e quero ouvir quem vive isso na "
        "prática — 15 min. Pode ser {dia}?"
    ),
}


def load():
    if DATA_FILE.exists():
        return json.loads(DATA_FILE.read_text())
    return {"leads": [], "landing": {"visitas": 0, "cadastros": 0}}


def save(db):
    DATA_FILE.parent.mkdir(parents=True, exist_ok=True)
    DATA_FILE.write_text(json.dumps(db, ensure_ascii=False, indent=2))


def find(db, lead_id):
    for lead in db["leads"]:
        if lead["id"] == lead_id:
            return lead
    sys.exit(f"erro: lead {lead_id} não encontrado (use 'list')")


def cmd_add(db, args):
    lead = {
        "id": max((l["id"] for l in db["leads"]), default=0) + 1,
        "nome": args.nome,
        "empresa": args.empresa,
        "telefone": args.telefone,
        "tipo": args.tipo,
        "origem": args.origem,
        "status": "novo",
        "criado_em": date.today().isoformat(),
    }
    db["leads"].append(lead)
    save(db)
    print(f"lead #{lead['id']} adicionado ({lead['tipo']}): {lead['nome']} — {lead['empresa']}")


def cmd_list(db, args):
    if not db["leads"]:
        print("nenhum lead. use 'add' para começar.")
        return
    for l in db["leads"]:
        extra = ""
        if l.get("pagamento"):
            extra += f" | pagante R$ {l['pagamento']['valor']}/mês"
        if l.get("loi"):
            extra += " | LOI assinada"
        print(f"#{l['id']:>3} [{l['status']:<12}] {l['tipo']:<8} {l['nome']} — {l['empresa']}{extra}")


def cmd_invite(db, args):
    lead = find(db, args.id)
    msg = TEMPLATES[lead["tipo"]].format(nome=lead["nome"].split()[0], dia="quinta")
    digits = "".join(c for c in lead["telefone"] if c.isdigit())
    phone = digits if digits.startswith("55") and len(digits) > 11 else "55" + digits
    link = f"https://wa.me/{phone}?text={urllib.parse.quote(msg)}"
    lead["status"] = "convidado"
    save(db)
    print(f"convite para {lead['nome']} (abra o link para enviar):\n{link}")


def cmd_interview(db, args):
    lead = find(db, args.id)
    lead["entrevista"] = {
        "data": date.today().isoformat(),
        "perdeu_prazo": args.perdeu_prazo == "s",
        "custo_prejuizo": args.custo,
        "pagaria": args.pagaria == "s",
        "preco_max": args.preco_max,
        "dor": args.dor,
        "obs": args.obs,
    }
    lead["status"] = "entrevistado"
    save(db)
    print(f"entrevista de {lead['nome']} registrada (dor {args.dor}/10)")


def cmd_convert(db, args):
    lead = find(db, args.id)
    lead["pagamento"] = {"data": date.today().isoformat(), "valor": args.valor, "plano": args.plano}
    lead["status"] = "pagante"
    save(db)
    print(f"{lead['nome']} convertido: {args.plano} R$ {args.valor}/mês 🎉")


def cmd_loi(db, args):
    lead = find(db, args.id)
    lead["loi"] = date.today().isoformat()
    save(db)
    print(f"LOI de {lead['nome']} ({lead['empresa']}) registrada")


def cmd_landing(db, args):
    db["landing"]["visitas"] += args.visitas
    db["landing"]["cadastros"] += args.cadastros
    save(db)
    v, c = db["landing"]["visitas"], db["landing"]["cadastros"]
    pct = 100 * c / v if v else 0
    print(f"landing acumulado: {v} visitas, {c} cadastros ({pct:.1f}%)")


def check(label, valor, meta, fmt="{:.0f}"):
    ok = valor >= meta
    print(f"  {'✅' if ok else '❌'} {label}: {fmt.format(valor)} (meta {fmt.format(meta)})")
    return ok


def cmd_report(db, args):
    pmes = [l for l in db["leads"] if l["tipo"] == "pme" and "entrevista" in l]
    conts = [l for l in db["leads"] if l["tipo"] == "contador" and "entrevista" in l]
    pagantes = [l for l in db["leads"] if l.get("pagamento")]
    lois = [l for l in db["leads"] if l.get("loi")]
    pct_prej = 100 * sum(l["entrevista"]["perdeu_prazo"] for l in pmes) / len(pmes) if pmes else 0
    v, c = db["landing"]["visitas"], db["landing"]["cadastros"]
    pct_landing = 100 * c / v if v else 0
    mrr = sum(l["pagamento"]["valor"] for l in pagantes)

    print(f"== Comply — validação de 30 dias ({date.today().isoformat()}) ==")
    oks = [
        check("Entrevistas PME", len(pmes), METAS["entrevistas_pme"]),
        check("Entrevistas contador", len(conts), METAS["entrevistas_contador"]),
        check("PMEs com prejuízo relatado (%)", pct_prej, METAS["pct_prejuizo"], "{:.1f}"),
        check("Conversão da landing (%)", pct_landing, METAS["pct_conversao_landing"], "{:.1f}"),
        check("CNPJs pagantes", len(pagantes), METAS["pagantes"]),
        check("LOIs de contadores", len(lois), METAS["lois"]),
    ]
    if pmes:
        custos = [l["entrevista"]["custo_prejuizo"] for l in pmes if l["entrevista"]["perdeu_prazo"]]
        dor = sum(l["entrevista"]["dor"] for l in pmes) / len(pmes)
        preco = [l["entrevista"]["preco_max"] for l in pmes if l["entrevista"]["pagaria"]]
        print(f"  ·  dor média {dor:.1f}/10 | prejuízo médio R$ {sum(custos)/len(custos):.0f}"
              if custos else f"  ·  dor média {dor:.1f}/10")
        if preco:
            print(f"  ·  preço máx. médio (quem pagaria): R$ {sum(preco)/len(preco):.0f}/mês")
    print(f"  ·  MRR do plano fundador: R$ {mrr}/mês")

    if all(oks):
        print("VEREDITO: 🟢 GO — validado, começar a construir o MVP.")
    elif len(pmes) >= METAS["entrevistas_pme"] and pct_prej < METAS["pct_prejuizo"]:
        print("VEREDITO: 🔴 PIVOTAR — dor abaixo da meta com amostra completa.")
    else:
        print("VEREDITO: 🟡 CONTINUAR — metas em aberto, seguir executando o funil.")


def main():
    p = argparse.ArgumentParser(description="Pipeline de validação da Comply")
    sub = p.add_subparsers(dest="cmd", required=True)

    a = sub.add_parser("add", help="cadastrar lead")
    a.add_argument("--nome", required=True)
    a.add_argument("--empresa", required=True)
    a.add_argument("--telefone", required=True)
    a.add_argument("--tipo", choices=["pme", "contador"], required=True)
    a.add_argument("--origem", default="frio")

    sub.add_parser("list", help="listar leads")

    i = sub.add_parser("invite", help="gerar convite de WhatsApp")
    i.add_argument("id", type=int)

    e = sub.add_parser("interview", help="registrar entrevista")
    e.add_argument("id", type=int)
    e.add_argument("--perdeu-prazo", choices=["s", "n"], required=True)
    e.add_argument("--custo", type=float, default=0, help="prejuízo em R$ nos últimos 24 meses")
    e.add_argument("--pagaria", choices=["s", "n"], required=True)
    e.add_argument("--preco-max", type=float, default=0)
    e.add_argument("--dor", type=int, choices=range(0, 11), required=True)
    e.add_argument("--obs", default="")

    cv = sub.add_parser("convert", help="registrar pagamento (plano fundador)")
    cv.add_argument("id", type=int)
    cv.add_argument("--valor", type=float, default=49)
    cv.add_argument("--plano", default="fundador")

    lo = sub.add_parser("loi", help="registrar carta de intenção de contador")
    lo.add_argument("id", type=int)

    ld = sub.add_parser("landing", help="acumular métricas da landing page")
    ld.add_argument("--visitas", type=int, required=True)
    ld.add_argument("--cadastros", type=int, required=True)

    sub.add_parser("report", help="painel de metas e veredito go/no-go")

    args = p.parse_args()
    db = load()
    globals()[f"cmd_{args.cmd}"](db, args)


if __name__ == "__main__":
    main()
