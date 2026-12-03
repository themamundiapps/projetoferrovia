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

local function projetos()
	if Economia.pesquisaAtual(e) then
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
	if prox and lib and e.dinheiro >= prox.custo then
		e.dinheiro -= prox.custo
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

local t = 0
local proximaDecisao = 0
local proximoRelatorio = 0
local marcos = {}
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
	if t >= proximoRelatorio then
		proximoRelatorio = t + 3600
		print(string.format("%s  era=%-8s linhas=%2d/%2d trechos=%3d/%3d nivel=%2d lucro/s=%12.0f caixa=%14.0f",
			h(t), e.era, Economia.linhasCompletas(e, dados), #dados.linhas, construidos(), totalTrechos,
			(Economia.nivel(e)), b.lucro, e.dinheiro))
	end
	if construidos() >= totalTrechos and Economia.indiceEra(e) >= #Economia.ERAS then
		table.insert(marcos, `{h(t)}  MAPA COMPLETO`)
		break
	end
end
print("--- marcos")
for _, m in marcos do
	print(m)
end
