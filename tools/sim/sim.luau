-- Simulador da economia: um jogador "eficiente", sem passes, que joga sem parar.
-- Usa o código real de src/shared (juntado por bundle.py). Saída: marcos de tempo por mapa.
local Economia = __req("Economia")
local Monumentos = __req("Monumentos")
local MAPAS = { brasil = __req("Brasil"), eua = __req("EUA"), europa = __req("Europa") }
local XP = { trecho = 10, linha = 40, trem = 3, estacao = 5, projeto = 60, era = 150 }

local relogio = 1800000000
Economia.relogio = function()
	return relogio
end

local ARGS = { ... }
local MAPA = ARGS[1] or "brasil"
local HORAS = tonumber(ARGS[2]) or 60
local ESTILO = ARGS[3] or "ativo" -- "ativo": decide a cada 10 s; "casual": a cada 5 min

local dados = MAPAS[MAPA]

-- Ajustes de teste: argumentos CHAVE=valor depois dos três primeiros.
--   Constantes da Economia (PAYBACK_SEGUNDOS=40), custo de era (custo_eletrico=9000000),
--   linhas de mentira por era (extras_diesel=4, trechos=3, degrau_diesel=8, km=150)
local cfg = {}
for i = 4, #ARGS do
	local k, v = string.match(ARGS[i], "^([%w_]+)=(.+)$")
	if k then
		cfg[k] = tonumber(v) or v
	end
end
for k, v in cfg do
	if type((Economia :: any)[k]) == "number" then
		(Economia :: any)[k] = v
	end
end
for _, era in Economia.ERAS do
	if cfg["custo_" .. era.id] then
		era.custo = cfg["custo_" .. era.id]
	end
end
local fe = cfg["fatorEra_" .. MAPA]
if fe then
	for _, era in Economia.ERAS do
		era.custo *= fe
	end
end
for _, p in dados.projetos or {} do
	p.segundos = math.round(p.segundos * (cfg.fatorEstudo or 1))
	if cfg.estudoCedo and p.requer and p.requer.era then
		-- pesquisa abre uma era antes
		local ordem = { diesel = "vapor", eletrico = "diesel", alta = "eletrico" }
		p.requer.era = if ordem[p.requer.era] == "vapor" then nil else ordem[p.requer.era]
	end
end
if cfg["fem_" .. MAPA] then
	Economia.FATOR_ERA_MAPA[MAPA] = cfg["fem_" .. MAPA]
end
-- muda o degrau das linhas de era já nos dados (preço acompanha: 2,4x por degrau)
for _, l in dados.linhas do
	local novo = l.era and cfg["degrauEra_" .. l.era]
	if novo then
		for _, t in l.trechos do
			t.custo = math.round(t.custo * 2.4 ^ (novo - t.degrau))
			t.degrau = novo
		end
		l.degrau = novo
	end
end
if cfg.metas then
	-- metas=9/13/16 (linhas completas pedidas para diesel/elétrica/alta)
	local a, b, c = string.match(cfg.metas, "(%d+)/(%d+)/(%d+)")
	dados.metasEra = { diesel = tonumber(a), eletrico = tonumber(b), alta = tonumber(c) }
end

-- linhas de mentira entre as cidades maiores do mapa, só abertas na era delas
local grandes = {}
for id, est in dados.estacoes do
	if est.porte >= 3 then
		table.insert(grandes, id)
	end
end
table.sort(grandes)
local maxDegrau = 0
for _, l in dados.linhas do
	if not l.projeto then
		maxDegrau = math.max(maxDegrau, l.degrau or 0)
	end
end
local n = 0
for k, eraId in { "diesel", "eletrico", "alta" } do
	local qtd = cfg["extras_" .. eraId] or 0
	local degrau = cfg["degrau_" .. eraId] or (maxDegrau + (cfg["dd_" .. eraId] or k))
	for i = 1, qtd do
		local linha = { id = `x_{eraId}_{i}`, nome = `Extra {eraId} {i}`, degrau = degrau, era = eraId, trechos = {} }
		for j = 1, (cfg.trechos or 3) do
			n += 1
			local a = grandes[(n * 7) % #grandes + 1]
			local b = grandes[(n * 13 + 5) % #grandes + 1]
			if a == b then
				b = grandes[(n * 13 + 6) % #grandes + 1]
			end
			local km = cfg.km or 150
			table.insert(linha.trechos, { id = `{linha.id}_{j}`, de = a, para = b, km = km, degrau = degrau,
				custo = math.round(6 * 2.4 ^ degrau * km * 1.2) })
		end
		table.insert(dados.linhas, linha)
	end
end
local e: any = Economia.estadoNovo()
e.tutorial = true
local DT = 5
local DECIDE = if ESTILO == "casual" then 300 else 10

local function construirTudo()
	for _ = 1, 200 do
		local melhor, mc = nil, math.huge
		for i, linha in dados.linhas do
			for j, t in linha.trechos do
				if Economia.situacaoTrecho(e, dados, i, j) == "disponivel" then
					local c = Economia.opcaoTrecho(t, nil).custo
					if c < mc then
						melhor, mc = { t, linha }, c
					end
				end
			end
		end
		if not melhor or mc > e.dinheiro then
			return
		end
		local t, linha = melhor[1], melhor[2]
		e.dinheiro -= mc
		e.trechos[t.id] = "padrao"
		if (e.trens[linha.id] or 0) == 0 then
			e.trens[linha.id] = 1
		end
		e.xp += XP.trecho
		if Economia.linhaCompleta(e, linha) then
			e.xp += XP.linha
		end
	end
end

local function frotas()
	for _, linha in dados.linhas do
		local sobra = math.min(Economia.trensSobrando(e, dados, linha), math.max(0, (e.trens[linha.id] or 0) - 1))
		if sobra > 0 then
			e.trens[linha.id] -= sobra
			e.dinheiro += Economia.valorVendaTrem(e, linha) * sobra
		end
	end
	for _, linha in dados.linhas do
		while Economia.podeComprarTrem(e, dados, linha) and e.dinheiro >= Economia.custoTrem(e, linha) do
			e.dinheiro -= Economia.custoTrem(e, linha)
			e.trens[linha.id] = (e.trens[linha.id] or 0) + 1
			e.xp += XP.trem
		end
	end
end

local function estacoes()
	-- melhora a mais barata enquanto custar até 30% do caixa
	for _ = 1, 50 do
		local melhor, mc = nil, math.huge
		for id in dados.estacoes do
			if Economia.estacaoNaRede(e, dados, id) then
				local c = Economia.custoMelhoria(e, dados, id)
				if c and c < mc then
					melhor, mc = id, c
				end
			end
		end
		if not melhor or mc > e.dinheiro * 0.3 then
			return
		end
		e.dinheiro -= mc
		e.estacoes[melhor] = Economia.nivelEstacao(e, melhor) + 1
		e.xp += XP.estacao
	end
end

local t = 0
local marcos = {}
local function projetos()
	local atual, falta = Economia.pesquisaAtual(e)
	if atual then
		return
	end
	local melhor = nil
	for _, p in dados.projetos or {} do
		if Economia.situacaoProjeto(e, dados, p) == "disponivel" and p.custo <= e.dinheiro and (not melhor or p.custo < melhor.custo) then
			melhor = p
		end
	end
	if melhor then
		e.dinheiro -= melhor.custo
		e.projetos[melhor.id] = relogio + Economia.duracaoProjeto(e, melhor)
		table.insert(marcos, `{string.format("%5.1fh", t / 3600)}  estudo {melhor.id} ({math.round(Economia.duracaoProjeto(e, melhor) / 3600 * 10) / 10} h, custo {melhor.custo})`)
		e.xp += XP.projeto
	end
end

local function monumentos()
	for _, m in Monumentos.doMapa(MAPA) do
		if not Monumentos.construido(e, m.id) then
			local _, ok = Monumentos.requisitos(e, dados, m)
			if ok and Monumentos.custo(e, dados, m) <= e.dinheiro * 0.5 then
				e.dinheiro -= Monumentos.custo(e, dados, m)
				e.monumentos = e.monumentos or {}
				e.monumentos[m.id] = relogio
			end
		end
	end
end

local function era(): string?
	local prox, lib = Economia.proximaEra(e, dados)
	if prox and lib and e.dinheiro >= Economia.custoEra(prox, dados) then
		e.dinheiro -= Economia.custoEra(prox, dados)
		e.era = prox.id
		e.xp += XP.era
		frotas()
		return prox.id
	end
	return nil
end

local totalTrechos = 0
for _, linha in dados.linhas do
	totalTrechos += #linha.trechos
end

local function construidos(): number
	local n = 0
	for _ in e.trechos do
		n += 1
	end
	return n
end

local function h(t: number): string
	return string.format("%5.1fh", t / 3600)
end

t = 0
local proximaDecisao = 0
local proximoRelatorio = 0
local porHora = {}
local MINUTOS = { [120] = true, [300] = true, [600] = true, [900] = true, [1200] = true, [1800] = true, [2700] = true, [3600] = true }
local inicio = {}
local fim = HORAS * 3600
while t < fim do
	if t >= proximaDecisao then
		proximaDecisao = t + DECIDE
		local nova = era()
		if nova then
			table.insert(marcos, `{h(t)}  era {nova}`)
		end
		projetos()
		construirTudo()
		frotas()
		-- jogador eficiente: com a próxima era liberada, guarda dinheiro para ela
		local prox, lib = Economia.proximaEra(e, dados)
		if not (prox and lib) then
			monumentos()
			estacoes()
		end
	end
	local b = Economia.balanco(e, dados)
	e.dinheiro = math.max(0, e.dinheiro + b.lucro * DT)
	t += DT
	relogio += DT
	if MINUTOS[t] then
		table.insert(inicio, `{t // 60}min:{construidos()}t/{Economia.linhasCompletas(e, dados)}L/n{(Economia.nivel(e))}`)
	end
	if t >= proximoRelatorio then
		proximoRelatorio = t + 3600
		table.insert(porHora, construidos())
		if cfg.verboso then print(string.format("%s  era=%-8s linhas=%2d/%2d trechos=%3d/%3d nivel=%2d lucro/s=%12.0f caixa=%14.0f",
			h(t), e.era, Economia.linhasCompletas(e, dados), #dados.linhas, construidos(), totalTrechos,
			(Economia.nivel(e)), b.lucro, e.dinheiro)) end
	end
	if construidos() >= totalTrechos and Economia.indiceEra(e) >= #Economia.ERAS then
		table.insert(marcos, `{h(t)}  MAPA COMPLETO`)
		break
	end
end
local pct, novos = {}, {}
for i, c in porHora do
	table.insert(pct, tostring(math.round(c / totalTrechos * 100)))
	if i > 1 then
		table.insert(novos, tostring(c - porHora[i - 1]))
	end
end
print(`{MAPA} | começo: {table.concat(inicio, "  ")}`)
print(`{MAPA} | % por hora: {table.concat(pct, " ")}`)
print(`{MAPA} | trechos novos por hora: {table.concat(novos, " ")}`)
for _, m in marcos do
	print(`{MAPA} | {m}`)
end
