--!strict
-- Eventos no mapa (0.1.6): de tempos em tempos aparece um acontecimento desenhado no mapa, numa cidade
-- ou numa linha (protesto com cartazes, greve, locomotiva quebrada, passageiro ilustre, festa).
-- O jogador toca nele e escolhe uma opção; se ninguém tocar, ele some sozinho, sem efeito.
-- As opções usam os mesmos efeitos das Decisões (dinheiro em minutos de lucro, modificador temporário,
-- XP, sorte), então o texto dos botões e a aplicação dos efeitos são os mesmos.

local Economia = require(script.Parent:WaitForChild("Economia"))
local Decisoes = require(script.Parent:WaitForChild("Decisoes"))

type EstadoMapa = Economia.EstadoMapa
type Texto = { pt: string, en: string }

local Incidentes = {}

Incidentes.PRIMEIRO = 3 * 60 -- segundos depois do tutorial até o primeiro
Incidentes.INTERVALO_MIN = 4 * 60
Incidentes.INTERVALO_MAX = 7 * 60
Incidentes.DURACAO = 3 * 60 -- quanto tempo fica no mapa esperando o toque
Incidentes.TRECHOS_MINIMOS = 3

local function D(min: number): Decisoes.Efeito
	return { dinheiro = min }
end
local function M(tipo: string, mult: number, min: number): Decisoes.Efeito
	return { mod = { tipo = tipo, mult = mult, min = min } }
end
local function XP(n: number): Decisoes.Efeito
	return { xp = n }
end
local function SORTE(chance: number, sucesso: { Decisoes.Efeito }, falha: { Decisoes.Efeito }): Decisoes.Efeito
	return { sorte = { chance = chance, sucesso = sucesso, falha = falha } }
end

-- visual: como o MapaView desenha (protesto, greve, quebra, vip, festa)
-- placas: frases dos cartazes (protesto e greve)
export type Definicao = {
	id: string,
	alvo: string, -- "cidade" ou "linha"
	visual: string,
	emoji: string, -- o próprio emoji (não é chave de Emojis)
	peso: number,
	titulo: Texto,
	texto: Texto,
	placas: { Texto }?,
	opcoes: { Decisoes.Opcao },
}

local CATALOGO: { Definicao } = {
	{
		id = "inc_protesto", alvo = "cidade", visual = "protesto", emoji = "✊", peso = 3,
		titulo = { pt = "Protesto em %s", en = "Protest in %s" },
		texto = { pt = "Os moradores de %s estão na porta da estação com cartazes: querem mais trens e passagens justas.", en = "The people of %s are outside the station with signs: they want more trains and fair fares." },
		placas = {
			{ pt = "MAIS TRENS!", en = "MORE TRAINS!" },
			{ pt = "TARIFA JUSTA!", en = "FAIR FARES!" },
			{ pt = "QUEREMOS TREM!", en = "WE WANT TRAINS!" },
		},
		opcoes = {
			{ pt = "Reforçar o serviço na cidade", en = "Add more service to the city", ef = { D(-2), M("cidade", 1.3, 10), XP(15) } },
			{ pt = "Conversar com os líderes", en = "Talk to the leaders", ef = { SORTE(0.6, { M("cidade", 1.15, 10), XP(20) }, { M("cidade", 0.75, 6) }) } },
			{ pt = "Ignorar", en = "Ignore them", ef = { M("cidade", 0.75, 6) } },
		},
	},
	{
		id = "inc_greve", alvo = "linha", visual = "greve", emoji = "📢", peso = 2,
		titulo = { pt = "Greve na linha %s", en = "Strike on the %s line" },
		texto = { pt = "Os ferroviários da linha %s cruzaram os braços e pedem um salário melhor.", en = "The railway workers of the %s line have downed tools and want better pay." },
		placas = {
			{ pt = "GREVE!", en = "STRIKE!" },
			{ pt = "SALÁRIO JÁ!", en = "FAIR PAY!" },
		},
		opcoes = {
			{ pt = "Dar o aumento", en = "Give them the raise", ef = { D(-2), XP(15) } },
			{ pt = "Negociar", en = "Negotiate", ef = { SORTE(0.6, { XP(25) }, { M("linha", 0.5, 6) }) } },
			{ pt = "Esperar acabar", en = "Wait it out", ef = { M("linha", 0.5, 6) } },
		},
	},
	{
		id = "inc_quebra", alvo = "linha", visual = "quebra", emoji = "🔧", peso = 3,
		titulo = { pt = "Locomotiva quebrada na linha %s", en = "Broken locomotive on the %s line" },
		texto = { pt = "Uma locomotiva parou no meio da linha %s, soltando fumaça. Os trens de trás estão esperando.", en = "A locomotive has stopped in the middle of the %s line, pouring out smoke. The trains behind are waiting." },
		opcoes = {
			{ pt = "Mandar a oficina agora", en = "Send the workshop now", ef = { D(-1), XP(10) } },
			{ pt = "Consertar com calma", en = "Repair it slowly", ef = { M("linha", 0.6, 6) } },
		},
	},
	{
		id = "inc_vip", alvo = "cidade", visual = "vip", emoji = "🎩", peso = 2,
		titulo = { pt = "Passageiro ilustre em %s", en = "Distinguished passenger in %s" },
		texto = { pt = "Um milionário chegou a %s e quer um trem só para ele. Ele paga muito bem.", en = "A millionaire has arrived in %s and wants a train all to himself. He pays very well." },
		opcoes = {
			{ pt = "Preparar o trem especial", en = "Prepare the special train", ef = { D(3), XP(20) } },
			{ pt = "Hoje não dá", en = "Not today", ef = {} },
		},
	},
	{
		id = "inc_festa", alvo = "cidade", visual = "festa", emoji = "🎉", peso = 2,
		titulo = { pt = "Festa em %s!", en = "Festival in %s!" },
		texto = { pt = "%s está em festa e todo mundo quer viajar para lá.", en = "%s is celebrating and everyone wants to travel there." },
		opcoes = {
			{ pt = "Colocar trens extras", en = "Run extra trains", ef = { D(-1), M("cidade", 1.6, 10) } },
			{ pt = "Deixar como está", en = "Leave it as it is", ef = { M("cidade", 1.2, 10) } },
		},
	},
}

function Incidentes.achar(id: string): Definicao?
	for _, d in CATALOGO do
		if d.id == id then
			return d
		end
	end
	return nil
end

-- Título e texto já com o nome do alvo.
function Incidentes.textos(def: Definicao, alvo: string, dados: any, idioma: string?): (string, string)
	local lingua = idioma or "pt"
	local nome = Decisoes.nomeAlvo(def.alvo, alvo, dados, lingua)
	local function trocar(t: Texto): string
		return (((t :: any)[lingua] or t.pt):gsub("%%s", function()
			return nome
		end))
	end
	return trocar(def.titulo), trocar(def.texto)
end

-- Sorteia um acontecimento e o alvo dele (cidade na rede ou linha com trens). nil = nada cabe agora.
function Incidentes.sortear(estado: EstadoMapa, dados: any, rng: Random): (Definicao?, string?)
	local cidades: { string } = {}
	for id, e in dados.estacoes do
		if e.porte >= 2 and Economia.estacaoNaRede(estado, dados, id) then
			table.insert(cidades, id)
		end
	end
	table.sort(cidades)
	local linhas: { string } = {}
	for _, linha in dados.linhas do
		if Economia.trechosConstruidos(estado, linha) > 0 and (estado.trens[linha.id] or 0) > 0 then
			table.insert(linhas, linha.id)
		end
	end
	local total = 0
	local validos: { Definicao } = {}
	for _, d in CATALOGO do
		if (d.alvo == "cidade" and #cidades > 0) or (d.alvo == "linha" and #linhas > 0) then
			table.insert(validos, d)
			total += d.peso
		end
	end
	if total == 0 then
		return nil, nil
	end
	local r = rng:NextNumber() * total
	local escolhido = validos[#validos]
	for _, d in validos do
		r -= d.peso
		if r <= 0 then
			escolhido = d
			break
		end
	end
	local lista = if escolhido.alvo == "cidade" then cidades else linhas
	return escolhido, lista[rng:NextInteger(1, #lista)]
end

-- Onde desenhar no mapa (coordenadas do mapa): a cidade, ou o meio do trecho construído do meio da linha.
function Incidentes.posicao(def: Definicao, alvo: string, estado: any, dados: any): Vector2?
	if def.alvo == "cidade" then
		local e = dados.estacoes[alvo]
		return e and e.pos
	end
	for _, linha in dados.linhas do
		if linha.id == alvo then
			local feitos = {}
			for _, t in linha.trechos do
				if estado.trechos[t.id] then
					table.insert(feitos, t)
				end
			end
			local t = feitos[math.max(1, math.ceil(#feitos / 2))]
			if t then
				local a, b = dados.estacoes[t.de], dados.estacoes[t.para]
				if a and b then
					return (a.pos + b.pos) / 2
				end
			end
		end
	end
	return nil
end

return Incidentes
