--!strict
-- Monumentos: sete por mapa, construídos em ordem. Cada um pede um marco (cidade ligada, era, mapa
-- completo), custa alguns minutos da renda do momento (com um mínimo) e, pronto, dá +5% na renda do
-- mapa inteiro; os das fases 6 e 7 dão +10% (Economia.fatorMonumentos).
-- Fases: 1 começo, 2 Diesel, 3 Elétrica, 4 Alta Velocidade, 5 mapa completo, 6 e 7 depois disso. Aparece no mapa ao lado da cidade e na ficha dela.
-- Nomes e desenhos genéricos: inspirados na região, sem nome de lugar real.

local Economia = require(script.Parent:WaitForChild("Economia"))

local Monumentos = {}

export type Monumento = {
	id: string,
	cidade: string, -- estação onde fica (e cuja ficha mostra o monumento)
	fase: number, -- 1 a 7: ordem de construção
	nome: { pt: string, en: string },
	imagem: string,
}

-- Minutos de renda que cada fase custa e o preço mínimo.
local CUSTO_FASE = {
	{ minutos = 10, minimo = 15000 },
	{ minutos = 20, minimo = 1500000 },
	{ minutos = 30, minimo = 20000000 },
	{ minutos = 45, minimo = 80000000 },
	{ minutos = 60, minimo = 100000000 },
	{ minutos = 120, minimo = 300000000 },
	{ minutos = 240, minimo = 1000000000 },
}

Monumentos.lista = {
	brasil = {
		{ id = "br_estacao", cidade = "sao_paulo", fase = 1, nome = { pt = "Grande Estação", en = "Grand Station" }, imagem = "rbxassetid://98634711037859" },
		{ id = "br_viaduto", cidade = "paranapiacaba", fase = 2, nome = { pt = "Viaduto da Serra", en = "Mountain Viaduct" }, imagem = "rbxassetid://127053007974781" },
		{ id = "br_floresta", cidade = "porto_velho", fase = 3, nome = { pt = "Ferrovia na Floresta", en = "Rainforest Railway" }, imagem = "rbxassetid://119356445591093" },
		{ id = "br_teatro", cidade = "manaus", fase = 4, nome = { pt = "Teatro da Floresta", en = "Rainforest Theatre" }, imagem = "rbxassetid://137061778743665" },
		{ id = "br_bondinho", cidade = "rio", fase = 5, nome = { pt = "Morros do Bondinho", en = "Cable Car Peaks" }, imagem = "rbxassetid://128074753129047" },
		{ id = "br_estufa", cidade = "curitiba", fase = 6, nome = { pt = "Estufa de Vidro", en = "Glass Greenhouse" }, imagem = "rbxassetid://74101048742936" },
		{ id = "br_palacio", cidade = "brasilia", fase = 7, nome = { pt = "Palácio de Concreto", en = "Concrete Palace" }, imagem = "rbxassetid://102774945272558" },
	},
	eua = {
		{ id = "eua_terminal", cidade = "new_york", fase = 1, nome = { pt = "Grande Terminal", en = "Grand Terminal" }, imagem = "rbxassetid://112795194830855" },
		{ id = "eua_ponte", cidade = "san_francisco", fase = 2, nome = { pt = "Grande Ponte Pênsil", en = "Great Suspension Bridge" }, imagem = "rbxassetid://136843094481732" },
		{ id = "eua_ponte_arco", cidade = "st_louis", fase = 3, nome = { pt = "Ponte de Arcos sobre o Grande Rio", en = "Great River Arch Bridge" }, imagem = "rbxassetid://130624808069268" },
		{ id = "eua_represa", cidade = "las_vegas", fase = 4, nome = { pt = "Grande Represa do Desfiladeiro", en = "Great Canyon Dam" }, imagem = "rbxassetid://90732174083398" },
		{ id = "eua_arranhaceu", cidade = "chicago", fase = 5, nome = { pt = "Torre do Céu", en = "Sky Tower" }, imagem = "rbxassetid://131525133793460" },
		{ id = "eua_cremalheira", cidade = "denver", fase = 6, nome = { pt = "Trem de Cremalheira do Pico", en = "Peak Cog Railway" }, imagem = "rbxassetid://120071371685456" },
		{ id = "eua_foguete", cidade = "orlando", fase = 7, nome = { pt = "Base de Foguetes", en = "Rocket Launch Site" }, imagem = "rbxassetid://130950352121810" },
	},
	europa = {
		{ id = "eu_galpao", cidade = "london", fase = 1, nome = { pt = "Estação de Ferro e Vidro", en = "Iron and Glass Station" }, imagem = "rbxassetid://135974516184835" },
		{ id = "eu_viaduto", cidade = "torino", fase = 2, nome = { pt = "Viaduto Alpino", en = "Alpine Viaduct" }, imagem = "rbxassetid://119611295913725" },
		{ id = "eu_fiorde", cidade = "bergen", fase = 3, nome = { pt = "Ferrovia dos Fiordes", en = "Fjord Railway" }, imagem = "rbxassetid://121412990358201" },
		{ id = "eu_castelo", cidade = "koblenz", fase = 4, nome = { pt = "Castelo do Rio", en = "River Castle" }, imagem = "rbxassetid://107366092480490" },
		{ id = "eu_torre", cidade = "paris", fase = 5, nome = { pt = "Torre de Ferro", en = "Iron Tower" }, imagem = "rbxassetid://79026093135712" },
		{ id = "eu_ponte_estreito", cidade = "kobenhavn", fase = 6, nome = { pt = "Ponte do Estreito", en = "Strait Bridge" }, imagem = "rbxassetid://135494528400379" },
		{ id = "eu_tunel", cidade = "lille", fase = 7, nome = { pt = "Túnel sob o Mar", en = "Undersea Tunnel" }, imagem = "rbxassetid://75716113264493" },
	},
} :: { [string]: { Monumento } }

-- Monumentos de um mapa (lista vazia se o mapa não tiver).
function Monumentos.doMapa(mapaId: string): { Monumento }
	return Monumentos.lista[mapaId] or {}
end

-- Monumento de um mapa pelo id.
function Monumentos.achar(mapaId: string, id: string): Monumento?
	for _, m in Monumentos.doMapa(mapaId) do
		if m.id == id then
			return m
		end
	end
	return nil
end

-- Monumento que fica nesta cidade.
function Monumentos.daCidade(mapaId: string, cidade: string): Monumento?
	for _, m in Monumentos.doMapa(mapaId) do
		if m.cidade == cidade then
			return m
		end
	end
	return nil
end

function Monumentos.construido(estado: any, id: string): boolean
	return estado.monumentos ~= nil and estado.monumentos[id] ~= nil
end

-- Requisitos: lista de { texto, ok } (para a ficha) e se todos estão cumpridos.
function Monumentos.requisitos(estado: any, dados: any, m: Monumento): ({ { texto: { pt: string, en: string }, ok: boolean } }, boolean)
	local lista = {}
	local cidade = dados.estacoes[m.cidade]
	local nomeCidade = if cidade then cidade.nome else m.cidade
	if m.fase > 1 then
		local anterior: Monumento? = nil
		for _, outro in Monumentos.doMapa(dados.id) do
			if outro.fase == m.fase - 1 then
				anterior = outro
			end
		end
		if anterior then
			table.insert(lista, {
				texto = { pt = `Construir "{anterior.nome.pt}"`, en = `Build "{anterior.nome.en}"` },
				ok = Monumentos.construido(estado, anterior.id),
			})
		end
	end
	local ERA_FASE = {
		[2] = { 2, "Chegar à Era do Diesel", "Reach the Diesel Era" },
		[3] = { 3, "Chegar à Era Elétrica", "Reach the Electric Era" },
		[4] = { 4, "Chegar à Era da Alta Velocidade", "Reach the High-Speed Era" },
	}
	local era = ERA_FASE[m.fase]
	if era then
		table.insert(lista, { texto = { pt = era[2], en = era[3] }, ok = Economia.indiceEra(estado) >= era[1] })
	end
	if m.fase == 5 then
		local feitas, total = Economia.linhasCompletas(estado, dados), #dados.linhas
		table.insert(lista, {
			texto = { pt = `Completar todas as linhas do mapa ({feitas}/{total})`, en = `Complete every line on the map ({feitas}/{total})` },
			ok = feitas >= total,
		})
	end
	table.insert(lista, {
		texto = { pt = `Ligar {nomeCidade} à rede`, en = `Connect {nomeCidade} to the network` },
		ok = Economia.estacaoNaRede(estado, dados, m.cidade),
	})
	local todos = true
	for _, r in lista do
		todos = todos and r.ok
	end
	return lista, todos
end

-- Preço: minutos da renda do momento (sem os bônus da loja, para quem comprou passe não pagar mais).
function Monumentos.custo(estado: any, dados: any, m: Monumento): number
	local c = CUSTO_FASE[m.fase] or CUSTO_FASE[#CUSTO_FASE]
	local renda = math.max(0, Economia.balanco(estado, dados, true).lucro)
	local valor = math.max(renda * c.minutos * 60, c.minimo)
	-- número redondo: 3 algarismos significativos
	local ordem = 10 ^ math.max(0, math.floor(math.log10(valor)) - 2)
	return math.ceil(valor / ordem) * ordem
end

-- "construido" | "disponivel" | "bloqueado"
function Monumentos.situacao(estado: any, dados: any, m: Monumento): string
	if Monumentos.construido(estado, m.id) then
		return "construido"
	end
	local _, ok = Monumentos.requisitos(estado, dados, m)
	return if ok then "disponivel" else "bloqueado"
end

return Monumentos
