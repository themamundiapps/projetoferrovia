--!strict
-- Monumentos: três por mapa, construídos em ordem. Cada um pede um marco (cidade ligada, era, mapa
-- completo), custa alguns minutos da renda do momento (com um mínimo) e, pronto, dá +5% na renda do
-- mapa inteiro (Economia.fatorMonumentos). Aparece no mapa ao lado da cidade e na ficha dela.
-- Nomes e desenhos genéricos: inspirados na região, sem nome de lugar real.

local Economia = require(script.Parent:WaitForChild("Economia"))

local Monumentos = {}

export type Monumento = {
	id: string,
	cidade: string, -- estação onde fica (e cuja ficha mostra o monumento)
	fase: number, -- 1, 2 ou 3: ordem de construção
	nome: { pt: string, en: string },
	imagem: string,
	desvio: Vector2, -- onde o ícone fica em relação à cidade, em pixels de tela
}

-- Minutos de renda que cada fase custa e o preço mínimo.
local CUSTO_FASE = {
	{ minutos = 10, minimo = 15000 },
	{ minutos = 20, minimo = 1500000 },
	{ minutos = 30, minimo = 50000000 },
}

Monumentos.lista = {
	brasil = {
		{ id = "br_estacao", cidade = "sao_paulo", fase = 1, nome = { pt = "Grande Estação", en = "Grand Station" }, imagem = "rbxassetid://98634711037859", desvio = Vector2.new(-30, -26) },
		{ id = "br_viaduto", cidade = "paranapiacaba", fase = 2, nome = { pt = "Viaduto da Serra", en = "Mountain Viaduct" }, imagem = "rbxassetid://140417509409354", desvio = Vector2.new(30, 4) },
		{ id = "br_bondinho", cidade = "rio", fase = 3, nome = { pt = "Morros do Bondinho", en = "Cable Car Peaks" }, imagem = "rbxassetid://128074753129047", desvio = Vector2.new(4, 34) },
	},
	eua = {
		{ id = "eua_terminal", cidade = "new_york", fase = 1, nome = { pt = "Grande Terminal", en = "Grand Terminal" }, imagem = "rbxassetid://112795194830855", desvio = Vector2.new(30, 20) },
		{ id = "eua_ponte", cidade = "san_francisco", fase = 2, nome = { pt = "Grande Ponte Pênsil", en = "Great Suspension Bridge" }, imagem = "rbxassetid://124515429567126", desvio = Vector2.new(-32, 12) },
		{ id = "eua_arranhaceu", cidade = "chicago", fase = 3, nome = { pt = "Torre do Céu", en = "Sky Tower" }, imagem = "rbxassetid://131525133793460", desvio = Vector2.new(-30, -26) },
	},
	europa = {
		{ id = "eu_galpao", cidade = "london", fase = 1, nome = { pt = "Estação de Ferro e Vidro", en = "Iron and Glass Station" }, imagem = "rbxassetid://135974516184835", desvio = Vector2.new(-32, 14) },
		{ id = "eu_viaduto", cidade = "torino", fase = 2, nome = { pt = "Viaduto Alpino", en = "Alpine Viaduct" }, imagem = "rbxassetid://87844464860902", desvio = Vector2.new(-30, -24) },
		{ id = "eu_torre", cidade = "paris", fase = 3, nome = { pt = "Torre de Ferro", en = "Iron Tower" }, imagem = "rbxassetid://79026093135712", desvio = Vector2.new(-30, -28) },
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
	if m.fase == 2 then
		table.insert(lista, { texto = { pt = "Chegar à Era do Diesel", en = "Reach the Diesel Era" }, ok = Economia.indiceEra(estado) >= 2 })
	end
	if m.fase == 3 then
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
