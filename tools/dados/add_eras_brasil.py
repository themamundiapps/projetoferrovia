# Acrescenta ao brasil.json as estações e as linhas de cada era (idempotente: pode rodar de novo).
# Uso: python tools/dados/add_eras_brasil.py && node tools/dados/gerar.mjs
import json, os

AQUI = os.path.dirname(os.path.abspath(__file__))
ARQ = os.path.join(AQUI, "brasil.json")
d = json.load(open(ARQ, encoding="utf-8"))


def T(pt, en):
    return {"pt": pt, "en": en}


def tr(de, para, ano, terreno):
    return {"de": de, "para": para, "ano": ano, "terreno": terreno}


ESTADOS = {
    "MA": ["Maranhão", "ne"],
    "TO": ["Tocantins", "n"],
}
ESTACOES = [
    {"id": "montes_claros", "nome": "Montes Claros", "lon": -43.86, "lat": -16.73, "porte": 3, "produz": "gado", "uf": "MG",
     "historia": T("Capital do Norte de Minas; o trem chegou em 1926 e abriu o caminho para a Bahia.",
                   "Capital of northern Minas; the train arrived in 1926 and opened the way to Bahia.")},
    {"id": "araguari", "nome": "Araguari", "lon": -48.19, "lat": -18.65, "porte": 2, "produz": "cafe", "paisagem": "cerrado", "uf": "MG",
     "historia": T("Ponta dos trilhos da Mogiana no Triângulo e ponto de partida da Estrada de Ferro Goiás.",
                   "End of the Mogiana line in the Triângulo and starting point of the Goiás Railway.")},
    {"id": "anapolis", "nome": "Anápolis", "lon": -48.95, "lat": -16.33, "porte": 3, "produz": "graos", "uf": "GO",
     "historia": T("Cresceu como ponta dos trilhos da E.F. Goiás em 1935; hoje é o fim da Norte–Sul.",
                   "It grew as the end of the Goiás Railway in 1935; today it is the end of the North–South line.")},
    {"id": "goiania", "nome": "Goiânia", "lon": -49.25, "lat": -16.68, "porte": 4, "uf": "GO",
     "historia": T("Capital planejada em art déco, fundada em 1933; o trem chegou em 1950.",
                   "An art deco planned capital founded in 1933; the train arrived in 1950.")},
    {"id": "carajas", "nome": "Carajás", "lon": -50.08, "lat": -6.06, "porte": 2, "produz": "minerio", "paisagem": "amazonia", "uf": "PA",
     "historia": T("A maior mina de ferro a céu aberto do mundo, no meio da floresta.",
                   "The largest open-pit iron mine in the world, in the middle of the forest.")},
    {"id": "sao_luis", "nome": "São Luís", "lon": -44.3, "lat": -2.53, "porte": 4, "porto": True, "uf": "MA",
     "historia": T("Capital de azulejos portugueses; o porto da Ponta da Madeira embarca o minério de Carajás.",
                   "A capital of Portuguese tiles; the Ponta da Madeira port ships the Carajás ore.")},
    {"id": "acailandia", "nome": "Açailândia", "lon": -47.5, "lat": -4.95, "porte": 2, "produz": "madeira", "paisagem": "amazonia", "uf": "MA",
     "historia": T("Onde a Norte–Sul encontra a Estrada de Ferro Carajás.",
                   "Where the North–South line meets the Carajás Railway.")},
    {"id": "palmas", "nome": "Palmas", "lon": -48.33, "lat": -10.18, "porte": 3, "produz": "graos", "uf": "TO",
     "historia": T("A capital mais jovem do Brasil, fundada em 1989 às margens do Tocantins.",
                   "Brazil's youngest state capital, founded in 1989 on the banks of the Tocantins.")},
    {"id": "guarapuava", "nome": "Guarapuava", "lon": -51.46, "lat": -25.39, "porte": 2, "produz": "madeira", "paisagem": "sul", "uf": "PR",
     "historia": T("Nos campos do centro do Paraná, ponto de partida da Ferroeste.",
                   "In the fields of central Paraná, the starting point of the Ferroeste.")},
    {"id": "cascavel", "nome": "Cascavel", "lon": -53.46, "lat": -24.95, "porte": 3, "produz": "graos", "uf": "PR",
     "historia": T("Capital do agronegócio do oeste do Paraná; a Ferroeste chegou em 1996.",
                   "Agribusiness capital of western Paraná; the Ferroeste arrived in 1996.")},
    {"id": "rondonopolis", "nome": "Rondonópolis", "lon": -54.64, "lat": -16.47, "porte": 3, "produz": "graos", "uf": "MT",
     "historia": T("Maior terminal ferroviário de grãos da América Latina, ponta da Ferronorte.",
                   "Latin America's largest rail grain terminal, at the end of the Ferronorte.")},
]
# (id, nome, nomeEn, ano, cor, era, trechos, nota)
ERA_LINHAS = [
    # Diesel
    ("ligacao_bahia", "Ligação Minas–Bahia", "Minas–Bahia Link", 1950, 3, "diesel", [
        tr("bh", "montes_claros", 1926, "planalto"), tr("montes_claros", "salvador", 1950, "planalto"),
    ], T("Em 1950, a Central do Brasil e a Leste Brasileiro se encontraram: dava para ir de trem do Rio a Salvador.",
         "In 1950 the Central do Brasil and the Leste Brasileiro met: you could go by train from Rio to Salvador.")),
    ("ef_goias", "E.F. Goiás", "Goiás Railway", 1950, 6, "diesel", [
        tr("araguari", "anapolis", 1935, "planalto"), tr("anapolis", "goiania", 1950, "planalto"),
    ], T("Levou os trilhos do Triângulo Mineiro ao coração de Goiás, até a nova capital.",
         "It carried the rails from the Triângulo Mineiro to the heart of Goiás, to the new capital.")),
    ("mairinque_santos", "Mairinque–Santos", "Mairinque–Santos", 1938, 5, "diesel", [
        tr("sorocaba", "santos", 1938, "serra"),
    ], T("A Sorocabana desceu a serra com a sua própria linha até o porto, para não depender da Santos–Jundiaí.",
         "The Sorocabana built its own line down the escarpment to the port, so as not to depend on the Santos–Jundiaí.")),
    # Elétrica
    ("carajas", "E.F. Carajás", "Carajás Railway", 1985, 1, "eletrico", [
        tr("carajas", "acailandia", 1985, "floresta"), tr("acailandia", "sao_luis", 1985, "baixada"),
    ], T("Trens de mais de 3 km levam o minério da floresta ao mar; também tem trem de passageiros.",
         "Trains over 3 km long carry ore from the forest to the sea; there is also a passenger train.")),
    ("ferrovia_aco", "Ferrovia do Aço", "Steel Railway", 1989, 8, "eletrico", [
        tr("bh", "barra_pirai", 1989, "serra_leve"),
    ], T("Planejada para trens elétricos de minério; levou 15 anos para ficar pronta.",
         "Planned for electric ore trains, it took 15 years to finish.")),
    ("ferroeste", "Ferroeste", "Ferroeste", 1996, 4, "eletrico", [
        tr("ponta_grossa", "guarapuava", 1996, "planalto"), tr("guarapuava", "cascavel", 1996, "planalto"),
    ], T("A ferrovia do governo do Paraná para levar a soja do oeste até Paranaguá.",
         "The Paraná state railway to carry soy from the west to Paranaguá.")),
    # Alta velocidade
    ("norte_sul", "Ferrovia Norte–Sul", "North–South Railway", 2023, 2, "alta", [
        tr("acailandia", "palmas", 2007, "planalto"), tr("palmas", "anapolis", 2014, "planalto"),
    ], T("A espinha dorsal do Brasil: começou em 1987 e só ficou completa até Goiás em 2023.",
         "Brazil's backbone: started in 1987 and only completed to Goiás in 2023.")),
    ("ferronorte", "Ferronorte", "Ferronorte", 2013, 7, "alta", [
        tr("tres_lagoas", "rondonopolis", 2013, "planalto"),
    ], T("Atravessou o Mato Grosso do Sul até Rondonópolis, para a soja do Mato Grosso chegar a Santos.",
         "It crossed Mato Grosso do Sul to Rondonópolis, so Mato Grosso's soy could reach Santos.")),
    ("trem_intercidades", "Trem Intercidades", "Intercity Train", 2031, 6, "alta", [
        tr("sao_paulo", "campinas", 2031, "vale"),
    ], T("São Paulo–Campinas em 64 minutos, a 140 km/h. Em obras: no jogo, você entrega antes.",
         "São Paulo–Campinas in 64 minutes at 140 km/h. Under construction: in the game, you finish it first.")),
]
DEGRAU_ERA = {"diesel": 2, "eletrico": 3, "alta": 6}

for uf, v in ESTADOS.items():
    d["estados"][uf] = v
ids = {e["id"] for e in d["estacoes"]}
for e in ESTACOES:
    if e["id"] not in ids:
        d["estacoes"].append(e)
ids = {e["id"] for e in d["estacoes"]}
d["linhas"] = [l for l in d["linhas"] if not l.get("era")]
maxd = max(l["degrau"] for l in d["linhas"] if not l.get("projeto"))
for lid, nome, nomeEn, ano, cor, era, trechos, nota in ERA_LINHAS:
    for t in trechos:
        assert t["de"] in ids and t["para"] in ids and t["terreno"] in d["terrenos"], (lid, t)
    d["linhas"].append({"id": lid, "nome": nome, "nomeEn": nomeEn, "ano": ano, "cor": cor, "degrau": maxd + DEGRAU_ERA[era],
                        "nota": nota, "era": era, "trechos": trechos})
if not d.get("_estudos014"):
    antes = {"diesel": None, "eletrico": "diesel", "alta": "eletrico"}
    for p in d["projetos"]:
        r = p.get("requer") or {}
        if r.get("era"):
            r["era"] = antes[r["era"]]
        p["minutos"] = round(p["minutos"] * 0.5)
    d["_estudos014"] = True
d["metasEra"] = {"diesel": 9, "eletrico": 16, "alta": 22}
json.dump(d, open(ARQ, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print(f"brasil.json: {len(d['estacoes'])} estações, {len(d['linhas'])} linhas")
