--!strict
-- Economia: regras puras (sem efeitos colaterais), usadas pelo servidor para decidir
-- e pelo cliente para mostrar previsões. Valores provisórios, ajustados nos playtests.

local Tarifas = require(script.Parent:WaitForChild("Tarifas"))
local Loja = require(script.Parent:WaitForChild("Loja"))
local Idioma = require(script.Parent:WaitForChild("Idioma"))
local L = Idioma.L

local Economia = {}

Economia.DINHEIRO_INICIAL = 2500
-- Receita bruta de um trecho entre cidades médias: o custo dele a cada PAYBACK segundos.
-- O prazo cresce a cada "degrau" de linha (as linhas mais novas demoram mais para se pagar),
-- e a era seguinte volta a acelerar tudo.
Economia.PAYBACK_SEGUNDOS = 30
Economia.CRESCIMENTO_PAYBACK = 3.8 -- 2.5 até 22/11; 3.2 até 0.1.3; 3.8 (0.1.4) mantém o começo e espalha o meio do jogo
Economia.FATOR_CUSTO_TREM = 0.4 -- trem custa 40% do custo médio dos trechos da linha
Economia.OFFLINE_MAX_SEGUNDOS = 2 * 60 * 60

-- Demanda: cada cidade "pesa" pelo porte; um trecho gera passageiros pela soma dos pesos das pontas.
Economia.PESO_PORTE = { 1, 2, 3, 5, 8 }
Economia.PESO_REFERENCIA = 6 -- duas cidades de porte 3: receita "normal" do trecho
Economia.PASSAGEIROS_POR_PESO = 60 -- passageiros por hora, por ponto de peso

-- Efeito rede: cada cidade grande (porte 3+) alcançável pelos trilhos, fora da própria linha, dá +3%.
Economia.PORTE_CIDADE_GRANDE = 3
Economia.BONUS_REDE_POR_CIDADE = 0.03
Economia.MAX_CIDADES_REDE = 15

-- Manutenção, por segundo, em fração da receita bruta "normal" do degrau da linha:
-- um trecho custa 10% do que rende; um trem custa 45% do preço dele dividido pelo prazo.
Economia.MANUTENCAO_TRECHO = 0.10
Economia.MANUTENCAO_TREM = 0.45
Economia.REEMBOLSO_TREM = 0.5 -- vender um trem devolve metade do preço
Economia.MAX_TRENS_LINHA = 30

-- Nível da companhia: sobe com experiência (XP) e dá +1% de receita por nível acima do 1.
Economia.NIVEL_MAXIMO = 30
Economia.BONUS_POR_NIVEL_COMPANHIA = 0.01
-- Título do dono da companhia, pelo nível. No Vapor (Império), títulos de nobreza; da República em diante,
-- cargos de empresa. Eras sem lista própria usam a da era anterior.
Economia.TITULOS = {
	vapor = {
		{ nivel = 1, pt = "Negociante", en = "Merchant" },
		{ nivel = 3, pt = "Comendador", en = "Commander" },
		{ nivel = 6, pt = "Barão", en = "Baron" },
		{ nivel = 10, pt = "Visconde", en = "Viscount" },
		{ nivel = 15, pt = "Conde", en = "Count" },
		{ nivel = 20, pt = "Marquês", en = "Marquis" },
		{ nivel = 25, pt = "Duque", en = "Duke" },
	},
	diesel = {
		{ nivel = 1, pt = "Sócio", en = "Partner" },
		{ nivel = 3, pt = "Diretor", en = "Director" },
		{ nivel = 6, pt = "Diretor-presidente", en = "Managing Director" },
		{ nivel = 10, pt = "Industrial", en = "Industrialist" },
		{ nivel = 15, pt = "Magnata", en = "Tycoon" },
		{ nivel = 20, pt = "Rei dos Trilhos", en = "Railway King" },
		{ nivel = 25, pt = "Lenda Ferroviária", en = "Railway Legend" },
	},
	alta = {
		{ nivel = 1, pt = "Empreendedor", en = "Entrepreneur" },
		{ nivel = 3, pt = "Executivo", en = "Executive" },
		{ nivel = 6, pt = "Diretor-executivo", en = "CEO" },
		{ nivel = 10, pt = "Presidente do Conselho", en = "Chairman" },
		{ nivel = 15, pt = "Magnata", en = "Tycoon" },
		{ nivel = 20, pt = "Bilionário dos Trilhos", en = "Rail Billionaire" },
		{ nivel = 25, pt = "Lenda Ferroviária", en = "Railway Legend" },
	},
} :: { [string]: { { nivel: number, pt: string, en: string } } }

-- População das cidades (número do jogo, não censo): pelo porte, vezes 4 a cada era, e cresce com a estação.
Economia.POPULACAO_POR_PORTE = { 4000, 12000, 35000, 90000, 280000 }
Economia.CRESCIMENTO_POPULACAO_ERA = 4

-- Produção das cidades produtoras, por dia de jogo, por ponto de porte.
Economia.PRODUCAO_POR_PORTE = { cafe = 400, minerio = 900, graos = 1200, acucar = 500, madeira = 600, gado = 150, borracha = 80, carvao = 1100, petroleo = 700, aco = 500 }
Economia.HORAS_DE_OPERACAO = 18 -- os trens rodam 18 h por dia

-- Cargas: cada cidade produtora ligada por trilho até um porto dá um bônus na renda da linha dela.
Economia.CARGAS = {
	-- nome/unidade são os do idioma atual (Economia.traduzir troca); nomes/unidades guardam os dois
	cafe = { nome = "Café", emoji = "carga_cafe", bonus = 0.25, unidade = "sacas", nomes = { pt = "Café", en = "Coffee" }, unidades = { pt = "sacas", en = "bags" } },
	minerio = { nome = "Minério", emoji = "carga_minerio", bonus = 0.6, unidade = "t", nomes = { pt = "Minério", en = "Ore" }, unidades = { pt = "t", en = "t" } },
	graos = { nome = "Grãos", emoji = "carga_graos", bonus = 0.4, unidade = "t", nomes = { pt = "Grãos", en = "Grain" }, unidades = { pt = "t", en = "t" } },
	acucar = { nome = "Açúcar", emoji = "carga_acucar", bonus = 0.3, unidade = "sacas", nomes = { pt = "Açúcar", en = "Sugar" }, unidades = { pt = "sacas", en = "bags" } },
	madeira = { nome = "Madeira", emoji = "carga_madeira", bonus = 0.3, unidade = "t", nomes = { pt = "Madeira", en = "Timber" }, unidades = { pt = "t", en = "t" } },
	gado = { nome = "Gado", emoji = "carga_gado", bonus = 0.3, unidade = "cabeças", nomes = { pt = "Gado", en = "Cattle" }, unidades = { pt = "cabeças", en = "head" } },
	borracha = { nome = "Borracha", emoji = "carga_borracha", bonus = 0.6, unidade = "t", nomes = { pt = "Borracha", en = "Rubber" }, unidades = { pt = "t", en = "t" } },
	-- cargas que aparecem nos EUA
	carvao = { nome = "Carvão", emoji = "carga_carvao", bonus = 0.4, unidade = "t", nomes = { pt = "Carvão", en = "Coal" }, unidades = { pt = "t", en = "t" } },
	petroleo = { nome = "Petróleo", emoji = "carga_petroleo", bonus = 0.5, unidade = "barris", nomes = { pt = "Petróleo", en = "Oil" }, unidades = { pt = "barris", en = "barrels" } },
	aco = { nome = "Aço", emoji = "carga_aco", bonus = 0.5, unidade = "t", nomes = { pt = "Aço", en = "Steel" }, unidades = { pt = "t", en = "t" } },
}
-- Ordem em que as cargas aparecem nas listas.
Economia.ORDEM_CARGAS = { "cafe", "acucar", "minerio", "madeira", "gado", "borracha", "graos", "carvao", "petroleo", "aco" }

-- Gabinete de Projetos: uma pesquisa por vez; acelerar custa até 60% do preço do projeto,
-- proporcional ao tempo que ainda falta.
Economia.FATOR_ACELERAR = 0.6

-- Relógio usado nas pesquisas (os.time no servidor). O cliente troca pelo horário do servidor.
Economia.relogio = function(): number
	return os.time()
end

-- Estações: cada nível aumenta a renda dos trechos que chegam nela.
Economia.NIVEIS_ESTACAO = {
	{ nome = "Plataforma coberta", emoji = "estacoes", nomes = { pt = "Plataforma coberta", en = "Covered platform" } },
	{ nome = "Armazém", emoji = "cargas", nomes = { pt = "Armazém", en = "Warehouse" } },
	{ nome = "Restaurante", emoji = "satisfacao", nomes = { pt = "Restaurante", en = "Restaurant" } },
	{ nome = "Hotel", emoji = "companhia", nomes = { pt = "Hotel", en = "Hotel" } },
	{ nome = "Grande estação", emoji = "prestigio", nomes = { pt = "Grande estação", en = "Grand station" } },
}

-- Troca os nomes das cargas e dos níveis de estação para o idioma (o cliente chama ao entrar e ao
-- mudar o idioma em Ajustes).
function Economia.traduzir(idioma: string)
	for _, c in Economia.CARGAS do
		c.nome = (c.nomes :: any)[idioma] or c.nomes.pt
		c.unidade = (c.unidades :: any)[idioma] or c.unidades.pt
	end
	for _, n in Economia.NIVEIS_ESTACAO do
		n.nome = (n.nomes :: any)[idioma] or n.nomes.pt
	end
end
Economia.BONUS_POR_NIVEL = 0.08
Economia.CUSTO_BASE_ESTACAO = 60 -- por porte da cidade, no nível 1 da primeira linha

-- Eras: a próxima libera com N linhas completas e multiplica a renda de tudo.
Economia.ERAS = {
	-- cada era dobra a receita e o tamanho dos trens; o custo e as linhas completas pedidas sobem
	{ id = "vapor", nome = { pt = "Era do Vapor", en = "Steam Era" }, multiplicador = 1, custo = 0, linhasCompletas = 0, capacidade = 350, anoInicio = 1852, anoFim = 1930 },
	{ id = "diesel", nome = { pt = "Era do Diesel", en = "Diesel Era" }, multiplicador = 2, custo = 150000, linhasCompletas = 10, capacidade = 700, anoInicio = 1930, anoFim = 1965 },
	{ id = "eletrico", nome = { pt = "Era Elétrica", en = "Electric Era" }, multiplicador = 4, custo = 18000000, linhasCompletas = 14, capacidade = 1400, anoInicio = 1965, anoFim = 2000 },
	{ id = "alta", nome = { pt = "Era da Alta Velocidade", en = "High-Speed Era" }, multiplicador = 8, custo = 110000000, linhasCompletas = 17, capacidade = 2800, anoInicio = 2000, anoFim = 2030 },
}

-- Estado salvo de um jogador em um mapa.
export type EstadoMapa = {
	dinheiro: number,
	trechos: { [string]: string }, -- id do trecho -> id da alternativa escolhida ("padrao" se não houver)
	trens: { [string]: number }, -- id da linha -> quantidade de trens
	era: string, -- id da era atual
	estacoes: { [string]: number }, -- id da estação -> nível (0 a 5)
	projetos: { [string]: number }, -- id do projeto -> horário (os.time) em que a pesquisa termina
	ultimoTick: number, -- os.time() do último cálculo de renda
	-- metas (ver Metas.luau)
	xp: number, -- experiência da companhia
	medalhas: { [string]: number }, -- id da medalha -> horário em que foi ganha
	contadores: { [string]: number }, -- totais da vida da companhia (trechos, trens, estacoes, contratos, missoes)
	contrato: any?, -- contrato em andamento
	ofertas: { any }, -- contratos oferecidos
	ofertasEm: number, -- horário em que as ofertas foram geradas
	missoes: { dia: number, lista: { any } }, -- missões do dia
	tutorial: boolean, -- tutorial concluído ou pulado
	nomeCompanhia: string?, -- nome escolhido pelo jogador (já passado pelo filtro do Roblox)
	jornal: Jornal, -- eventos do Jornal da Companhia (ver Jornal.luau)
	decisoes: EstadoDecisoes, -- eventos com escolha (ver Decisoes.luau)
	tarifas: Tarifas.EstadoTarifas?, -- preço por classe e serviço de bordo (ver Tarifas.luau)
	monumentos: { [string]: number }?, -- id do monumento -> horário em que foi construído (ver Monumentos.luau)
	-- compras na loja (não vai no save do mapa: o servidor monta a partir dos passes do jogador e do
	-- save da loja, e manda junto com o estado). Ver Loja.luau.
	loja: EstadoLoja?,
}

export type EstadoLoja = {
	dobro: boolean?, -- passe Lucro em Dobro
	impulsoAte: number?, -- os.time() em que o Impulso 2x acaba
	estudos: boolean?, -- passe Estudos Rápidos
	offline: boolean?, -- passe Renda Offline Longa
	gerente: boolean?, -- passe Gerente Automático
	gerenteLigado: boolean?, -- o jogador pode desligar o gerente
	pinturas: boolean?, -- passe Pinturas Especiais
	estudosGuardados: number?, -- "Concluir estudo" comprado sem estudo em andamento: vale no próximo
	grupo: boolean?, -- membro do grupo Hermit Entertainment (bônus de Economia.BONUS_GRUPO)
}

function Economia.estadoNovo(): EstadoMapa
	return {
		dinheiro = Economia.DINHEIRO_INICIAL,
		trechos = {},
		trens = {},
		era = "vapor",
		estacoes = {},
		projetos = {},
		ultimoTick = os.time(),
		xp = 0,
		medalhas = {},
		contadores = {},
		contrato = nil,
		ofertas = {},
		ofertasEm = 0,
		missoes = { dia = 0, lista = {} },
		tutorial = false,
		jornal = { ativos = {}, edicoes = {}, proximo = 0 },
		decisoes = { pendente = nil, efeitos = {}, vistas = {}, historico = {} },
		tarifas = Tarifas.padrao(),
		monumentos = {},
	}
end

-- Custo e alternativa efetivos de um trecho (com a escolha de traçado, se houver).
function Economia.opcaoTrecho(trecho: any, alternativaId: string?): any
	if trecho.alternativas then
		for _, alt in trecho.alternativas do
			if alt.id == alternativaId then
				return alt
			end
		end
		return trecho.alternativas[1]
	end
	return trecho
end

-- Soma dos pesos das duas cidades de um trecho.
function Economia.pesoTrecho(dados: any, trecho: any): number
	local a, b = dados.estacoes[trecho.de], dados.estacoes[trecho.para]
	return Economia.PESO_PORTE[a.porte] + Economia.PESO_PORTE[b.porte]
end

-- Receita bruta de um trecho por segundo (sem estações, rede, trens, cargas, era ou satisfação).
-- Ligar cidades grandes rende mais que ligar vilas, para o mesmo custo.
-- Prazo (segundos) em que um trecho médio deste degrau paga o próprio custo.
function Economia.prazo(degrau: number?): number
	return Economia.PAYBACK_SEGUNDOS * Economia.CRESCIMENTO_PAYBACK ^ (degrau or 0)
end

function Economia.rendaTrecho(dados: any, trecho: any, alternativaId: string?): number
	local opcao = Economia.opcaoTrecho(trecho, alternativaId)
	local demanda = opcao.fatorDemanda or 1
	local tamanho = math.sqrt(Economia.pesoTrecho(dados, trecho) / Economia.PESO_REFERENCIA)
	return opcao.custo / Economia.prazo(trecho.degrau) * demanda * tamanho
end

-- Manutenção de um trecho construído, por segundo.
function Economia.manutencaoTrecho(trecho: any, alternativaId: string?): number
	return Economia.opcaoTrecho(trecho, alternativaId).custo / Economia.prazo(trecho.degrau) * Economia.MANUTENCAO_TRECHO
end

function Economia.trechosConstruidos(estado: EstadoMapa, linha: any): number
	local n = 0
	for _, t in linha.trechos do
		if estado.trechos[t.id] then
			n += 1
		end
	end
	return n
end

function Economia.linhaCompleta(estado: EstadoMapa, linha: any): boolean
	return Economia.trechosConstruidos(estado, linha) == #linha.trechos
end

-- ---------------------------------------------------------------- nível da companhia

-- XP total para chegar a um nível (nível 1 = 0).
function Economia.xpDoNivel(nivel: number): number
	return math.round(50 * (nivel - 1) ^ 1.7)
end

-- Nível atual, XP já ganho dentro do nível e XP que o nível pede (0 no nível máximo).
function Economia.nivel(estado: EstadoMapa): (number, number, number)
	local xp = estado.xp or 0
	local n = 1
	while n < Economia.NIVEL_MAXIMO and xp >= Economia.xpDoNivel(n + 1) do
		n += 1
	end
	if n >= Economia.NIVEL_MAXIMO then
		return n, 0, 0
	end
	local base = Economia.xpDoNivel(n)
	return n, xp - base, Economia.xpDoNivel(n + 1) - base
end

-- Título pelo nível e pela era, no idioma pedido ("pt" ou "en").
function Economia.tituloNivel(nivel: number, eraId: string?, idioma: string?): string
	local lista = Economia.TITULOS.vapor
	for _, era in Economia.ERAS do
		if Economia.TITULOS[era.id] then
			lista = Economia.TITULOS[era.id]
		end
		if era.id == (eraId or "vapor") then
			break
		end
	end
	local t = lista[1]
	for _, item in lista do
		if nivel >= item.nivel then
			t = item
		end
	end
	return if idioma == "en" then t.en else t.pt
end

-- Ano mostrado no caixa: avança com o trecho mais recente construído e com as linhas completas,
-- sempre dentro dos anos da era (o Vapor vai de 1852 a 1930, o Diesel de 1930 a 1965...).
function Economia.anoAtual(estado: EstadoMapa, dados: any): number
	local era = table.clone(Economia.ERAS[Economia.indiceEra(estado)]) :: any
	-- cada país tem os seus anos (nos EUA o Vapor vai de 1830 a 1935)
	local anosMapa = dados.anos and dados.anos[era.id]
	if anosMapa then
		era.anoInicio, era.anoFim = anosMapa[1], anosMapa[2]
	end
	local ano = era.anoInicio
	for _, linha in dados.linhas do
		for _, t in linha.trechos do
			if estado.trechos[t.id] and t.ano > ano then
				ano = t.ano
			end
		end
	end
	local progresso = Economia.linhasCompletas(estado, dados) / math.max(1, #dados.linhas)
	ano = math.max(ano, era.anoInicio + math.floor((era.anoFim - era.anoInicio) * progresso))
	return math.min(ano, era.anoFim)
end

-- Bônus de lucro para quem é membro do grupo Hermit Entertainment.
Economia.BONUS_GRUPO = 0.1
-- Jogar com amigos no mesmo servidor: +5% de lucro por amigo, até 4 amigos (+20%).
Economia.BONUS_AMIGO = 0.05
Economia.MAX_AMIGOS = 4
-- Meta do servidor batida: todo mundo no servidor ganha isso de lucro por um tempo.
Economia.BONUS_EVENTO = 0.25
-- Rebirth: depois de completar os três mapas, o jogador pode recomeçar tudo do zero e ganha +25% de
-- lucro para sempre a cada rebirth (somam: 2 rebirths = +50%).
Economia.BONUS_REBIRTH = 0.25

-- Multiplicador da renda das linhas vindo da loja: Lucro em Dobro e Impulso 2x (somam: até ×4),
-- o bônus do grupo Hermit (+10%), dos amigos no servidor, da meta do servidor batida e dos rebirths.
function Economia.fatorLoja(estado: EstadoMapa): number
	local loja = estado.loja
	if not loja then
		return 1
	end
	local f = 1
	if loja.dobro then
		f *= 2
	end
	if loja.impulsoAte and loja.impulsoAte > Economia.relogio() then
		f *= 2
	end
	if loja.grupo then
		f *= 1 + Economia.BONUS_GRUPO
	end
	if loja.amigos and loja.amigos > 0 then
		f *= 1 + Economia.BONUS_AMIGO * math.min(loja.amigos, Economia.MAX_AMIGOS)
	end
	if loja.servidorAte and loja.servidorAte > Economia.relogio() then
		f *= 1 + Economia.BONUS_EVENTO
	end
	if loja.rebirths and loja.rebirths > 0 then
		f *= 1 + Economia.BONUS_REBIRTH * loja.rebirths
	end
	return f
end

-- Duração de um estudo do Gabinete (metade com o passe Estudos Rápidos).
function Economia.duracaoProjeto(estado: EstadoMapa, p: any): number
	local loja = estado.loja
	return if loja and loja.estudos then math.ceil(p.segundos * Loja.FATOR_ESTUDOS) else p.segundos
end

-- Quanto tempo de renda o jogo acumula com o jogo fechado (24 h com o passe Renda Offline Longa).
function Economia.offlineMaximo(estado: EstadoMapa): number
	local loja = estado.loja
	return if loja and loja.offline then Loja.OFFLINE_LONGO_SEGUNDOS else Economia.OFFLINE_MAX_SEGUNDOS
end

-- Cada monumento construído soma este tanto na renda do mapa inteiro.
Economia.BONUS_MONUMENTO = 0.05
-- As duas últimas obras de cada mapa (fases 6 e 7, depois do mapa completo) dão o dobro.
Economia.BONUS_MONUMENTO_GRANDE = 0.1
Economia.MONUMENTOS_GRANDES = {
	br_estufa = true, br_palacio = true,
	eua_cremalheira = true, eua_foguete = true,
	eu_ponte_estreito = true, eu_tunel = true,
} :: { [string]: boolean }

function Economia.fatorMonumentos(estado: EstadoMapa): number
	local n = 0
	for id in estado.monumentos or {} do
		n += if Economia.MONUMENTOS_GRANDES[id] then Economia.BONUS_MONUMENTO_GRANDE else Economia.BONUS_MONUMENTO
	end
	return 1 + n
end

function Economia.fatorNivel(estado: EstadoMapa): number
	local n = Economia.nivel(estado)
	return 1 + Economia.BONUS_POR_NIVEL_COMPANHIA * (n - 1)
end

-- ---------------------------------------------------------------- Gabinete de Projetos

function Economia.acharProjeto(dados: any, id: string): any?
	for _, p in dados.projetos or {} do
		if p.id == id then
			return p
		end
	end
	return nil
end

function Economia.projetoConcluido(estado: EstadoMapa, id: string): boolean
	local fim = (estado.projetos or {})[id]
	return fim ~= nil and Economia.relogio() >= fim
end

-- Pesquisa em andamento (só uma por vez): id e segundos que faltam.
function Economia.pesquisaAtual(estado: EstadoMapa): (string?, number)
	local agora = Economia.relogio()
	local projetos: { [string]: number } = estado.projetos or {}
	for id, fim in projetos do
		if fim > agora then
			return id, fim - agora
		end
	end
	return nil, 0
end

-- Requisitos de um projeto: se estão cumpridos e, se não, o que falta (texto para o jogador).
function Economia.requisitosProjeto(estado: EstadoMapa, dados: any, p: any): (boolean, string?)
	local r = p.requer or {}
	if r.projeto and not Economia.projetoConcluido(estado, r.projeto) then
		local outro = Economia.acharProjeto(dados, r.projeto)
		return false, L(`Conclua antes o projeto {if outro then outro.nome else r.projeto}.`, `Finish the {if outro then outro.nome else r.projeto} project first.`)
	end
	if r.era then
		local precisa, atual = 0, Economia.indiceEra(estado)
		for i, era in Economia.ERAS do
			if era.id == r.era then
				precisa = i
			end
		end
		if atual < precisa then
			local alvo = Economia.ERAS[precisa]
			return false, L(`Chegue à {if alvo then alvo.nome.pt else r.era}.`, `Reach the {if alvo then alvo.nome.en else r.era}.`)
		end
	end
	if r.linhasCompletas and Economia.linhasCompletas(estado, dados) < r.linhasCompletas then
		return false, L(`Complete {r.linhasCompletas} linhas (hoje: {Economia.linhasCompletas(estado, dados)}).`, `Complete {r.linhasCompletas} lines (now: {Economia.linhasCompletas(estado, dados)}).`)
	end
	return true, nil
end

export type SituacaoProjeto = "concluido" | "pesquisando" | "disponivel" | "ocupado" | "bloqueado"

function Economia.situacaoProjeto(estado: EstadoMapa, dados: any, p: any): SituacaoProjeto
	if Economia.projetoConcluido(estado, p.id) then
		return "concluido"
	end
	local atual = Economia.pesquisaAtual(estado)
	if atual == p.id then
		return "pesquisando"
	end
	if not Economia.requisitosProjeto(estado, dados, p) then
		return "bloqueado"
	end
	if atual then
		return "ocupado"
	end
	return "disponivel"
end

function Economia.custoAcelerar(p: any, restante: number): number
	if restante <= 0 then
		return 0
	end
	return math.max(1, math.ceil(p.custo * Economia.FATOR_ACELERAR * math.min(1, restante / p.segundos)))
end

-- Linhas históricas abrem em ondas (degraus): uma onda libera quando todas as linhas históricas
-- da onda anterior estão completas. Linhas de projeto abrem quando a pesquisa do projeto termina.
-- Devolve os nomes das linhas que ainda faltam completar (vazio = liberada).
function Economia.faltaParaLiberar(estado: EstadoMapa, dados: any, indiceLinha: number): { string }
	local linha = dados.linhas[indiceLinha]
	local falta = {}
	if not linha or linha.projeto or linha.era or (linha.degrau or 0) <= 0 then
		return falta
	end
	for _, outra in dados.linhas do
		-- linha opcional (bônus) não segura a liberação das outras
		if not outra.projeto and not outra.opcional and not outra.era and outra.degrau == linha.degrau - 1 and not Economia.linhaCompleta(estado, outra) then
			table.insert(falta, outra.nome)
		end
	end
	return falta
end

-- Índice (1 = Vapor) da era pedida por uma linha "da era" (linha.era), ou 0 se não pede nenhuma.
function Economia.eraDaLinha(linha: any): number
	if not linha or not linha.era then
		return 0
	end
	for i, era in Economia.ERAS do
		if era.id == linha.era then
			return i
		end
	end
	return 0
end

-- Linha de era ainda fechada: a era que falta (para o texto "Abre na Era ..."), ou nil.
function Economia.eraQueFalta(estado: EstadoMapa, linha: any): any?
	local precisa = Economia.eraDaLinha(linha)
	if precisa > Economia.indiceEra(estado) then
		return Economia.ERAS[precisa]
	end
	return nil
end

function Economia.linhaLiberada(estado: EstadoMapa, dados: any, indiceLinha: number): boolean
	local linha = dados.linhas[indiceLinha]
	-- linhas de uma era (ferrovias construídas de verdade naquela época) só abrem quando a companhia chega nela
	if linha and linha.era and Economia.indiceEra(estado) < Economia.eraDaLinha(linha) then
		return false
	end
	if linha and linha.era and not linha.projeto then
		return true
	end
	if linha and linha.projeto then
		return Economia.projetoConcluido(estado, linha.projeto)
	end
	return #Economia.faltaParaLiberar(estado, dados, indiceLinha) == 0
end

export type SituacaoTrecho = "construido" | "disponivel" | "bloqueado" | "projeto"

-- Dentro da linha, os trechos são construídos em sequência.
function Economia.situacaoTrecho(estado: EstadoMapa, dados: any, indiceLinha: number, indiceTrecho: number): SituacaoTrecho
	local linha = dados.linhas[indiceLinha]
	local trecho = linha.trechos[indiceTrecho]
	if estado.trechos[trecho.id] then
		return "construido"
	end
	if not Economia.linhaLiberada(estado, dados, indiceLinha) then
		return if linha.projeto then "projeto" else "bloqueado"
	end
	if indiceTrecho > 1 and not estado.trechos[linha.trechos[indiceTrecho - 1].id] then
		return "bloqueado"
	end
	return "disponivel"
end

-- ---------------------------------------------------------------- rede

export type Rede = {
	componente: { [string]: number }, -- estação -> pedaço da rede (ilha de trilhos ligados)
	grandes: { [number]: { string } }, -- pedaço -> cidades grandes nele
}

-- Separa a rede em pedaços ligados e lista as cidades grandes de cada um.
function Economia.rede(estado: EstadoMapa, dados: any): Rede
	local vizinhos: { [string]: { string } } = {}
	for _, linha in dados.linhas do
		for _, t in linha.trechos do
			if estado.trechos[t.id] then
				vizinhos[t.de] = vizinhos[t.de] or {}
				vizinhos[t.para] = vizinhos[t.para] or {}
				table.insert(vizinhos[t.de], t.para)
				table.insert(vizinhos[t.para], t.de)
			end
		end
	end
	local componente: { [string]: number } = {}
	local grandes: { [number]: { string } } = {}
	local n = 0
	for inicio in vizinhos do
		if not componente[inicio] then
			n += 1
			grandes[n] = {}
			local fila = { inicio }
			componente[inicio] = n
			local i = 1
			while i <= #fila do
				local id = fila[i]
				if dados.estacoes[id].porte >= Economia.PORTE_CIDADE_GRANDE then
					table.insert(grandes[n], id)
				end
				for _, v in vizinhos[id] do
					if not componente[v] then
						componente[v] = n
						table.insert(fila, v)
					end
				end
				i += 1
			end
		end
	end
	return { componente = componente, grandes = grandes }
end

-- Bônus de rede de uma linha: cidades grandes ligadas a ela por trilho que não estão na própria linha.
function Economia.bonusRede(estado: EstadoMapa, dados: any, linha: any, rede: Rede?): (number, number)
	local r = rede or Economia.rede(estado, dados)
	local proprias: { [string]: boolean } = {}
	local comp: number? = nil
	for _, t in linha.trechos do
		if estado.trechos[t.id] then
			proprias[t.de], proprias[t.para] = true, true
			comp = r.componente[t.de]
		end
	end
	if not comp then
		return 1, 0
	end
	local n = 0
	for _, id in r.grandes[comp] do
		if not proprias[id] then
			n += 1
		end
	end
	n = math.min(n, Economia.MAX_CIDADES_REDE)
	return 1 + n * Economia.BONUS_REDE_POR_CIDADE, n
end

-- ---------------------------------------------------------------- passageiros e trens

local function fatorEstacoesTrecho(estado: EstadoMapa, t: any): number
	return 1 + Economia.BONUS_POR_NIVEL * ((estado.estacoes[t.de] or 0) + (estado.estacoes[t.para] or 0))
end

-- Passageiros por hora que um trecho construído gera (estações e rede aumentam; o traçado pode diminuir).
function Economia.passageirosTrecho(estado: EstadoMapa, dados: any, t: any, fatorRede: number): number
	local opcao = Economia.opcaoTrecho(t, estado.trechos[t.id])
	local era = Economia.indiceEra(estado)
	local fp = Tarifas.fatores(estado.tarifas, Tarifas.misturaTrecho(dados, t, era), era)
	return Economia.PASSAGEIROS_POR_PESO
		* Economia.pesoTrecho(dados, t)
		* fatorEstacoesTrecho(estado, t)
		* (opcao.fatorDemanda or 1)
		* fatorRede
		* fp
end

function Economia.passageirosLinha(estado: EstadoMapa, dados: any, linha: any, rede: Rede?): number
	local fatorRede = Economia.bonusRede(estado, dados, linha, rede)
	local total = 0
	for _, t in linha.trechos do
		if estado.trechos[t.id] then
			total += Economia.passageirosTrecho(estado, dados, t, fatorRede)
		end
	end
	return math.round(total)
end

-- Lugares por hora que cada trem oferece (trens maiores e mais rápidos a cada era).
function Economia.capacidadeTrem(estado: EstadoMapa): number
	return Economia.ERAS[Economia.indiceEra(estado)].capacidade
end

-- Trens para levar todos os passageiros da linha.
function Economia.trensNecessarios(estado: EstadoMapa, dados: any, linha: any, rede: Rede?): number
	if Economia.trechosConstruidos(estado, linha) == 0 then
		return 0
	end
	return math.max(1, math.ceil(Economia.passageirosLinha(estado, dados, linha, rede) / Economia.capacidadeTrem(estado)))
end

-- Fração dos passageiros que a frota consegue levar (0 a 1).
function Economia.servico(estado: EstadoMapa, dados: any, linha: any, rede: Rede?): number
	local passageiros = Economia.passageirosLinha(estado, dados, linha, rede)
	if passageiros <= 0 then
		return 0
	end
	return math.min(1, (estado.trens[linha.id] or 0) * Economia.capacidadeTrem(estado) / passageiros)
end

-- Preço fixo por linha: 40% do custo médio dos trechos dela.
function Economia.custoTrem(_estado: EstadoMapa, linha: any): number
	local soma = 0
	for _, t in linha.trechos do
		soma += t.custo
	end
	return math.round(soma / #linha.trechos * Economia.FATOR_CUSTO_TREM)
end

function Economia.valorVendaTrem(estado: EstadoMapa, linha: any): number
	return math.round(Economia.custoTrem(estado, linha) * Economia.REEMBOLSO_TREM)
end

function Economia.manutencaoTrem(estado: EstadoMapa, linha: any): number
	return Economia.custoTrem(estado, linha) / Economia.prazo(linha.degrau) * Economia.MANUTENCAO_TREM
end

function Economia.trensFaltando(estado: EstadoMapa, dados: any, linha: any, rede: Rede?): number
	return math.max(0, Economia.trensNecessarios(estado, dados, linha, rede) - (estado.trens[linha.id] or 0))
end

-- Trens sem passageiro (depois de mudar de era, por exemplo): só custam manutenção.
function Economia.trensSobrando(estado: EstadoMapa, dados: any, linha: any, rede: Rede?): number
	return math.max(0, (estado.trens[linha.id] or 0) - Economia.trensNecessarios(estado, dados, linha, rede))
end

-- Compra só até levar todo mundo: trem a mais não dá passageiro.
function Economia.podeComprarTrem(estado: EstadoMapa, dados: any, linha: any, rede: Rede?): boolean
	local trens = estado.trens[linha.id] or 0
	return Economia.trechosConstruidos(estado, linha) > 0
		and trens < Economia.MAX_TRENS_LINHA
		and Economia.trensFaltando(estado, dados, linha, rede) > 0
end

-- Toda linha com trecho fica com ao menos 1 trem.
function Economia.podeVenderTrem(estado: EstadoMapa, linha: any): boolean
	return (estado.trens[linha.id] or 0) > 1
end

-- Corrige a frota salva: entre 1 e o máximo, e nenhum trem em linha sem trecho.
function Economia.ajustarFrota(estado: EstadoMapa, dados: any)
	for _, linha in dados.linhas do
		local atual = estado.trens[linha.id] or 0
		if Economia.trechosConstruidos(estado, linha) == 0 then
			estado.trens[linha.id] = nil
		else
			estado.trens[linha.id] = math.clamp(atual, 1, Economia.MAX_TRENS_LINHA)
		end
	end
end

-- ---------------------------------------------------------------- eras

function Economia.indiceEra(estado: EstadoMapa): number
	for i, era in Economia.ERAS do
		if era.id == estado.era then
			return i
		end
	end
	return 1
end

function Economia.multiplicadorEra(estado: EstadoMapa): number
	return Economia.ERAS[Economia.indiceEra(estado)].multiplicador
end

function Economia.linhasCompletas(estado: EstadoMapa, dados: any): number
	local n = 0
	for _, linha in dados.linhas do
		if Economia.linhaCompleta(estado, linha) then
			n += 1
		end
	end
	return n
end

-- Próxima era e se já está liberada (pelas linhas completas). O dinheiro é checado à parte.
-- Preço de uma era neste mapa: os EUA e a Europa rendem mais, então as eras custam mais lá.
Economia.FATOR_ERA_MAPA = { eua = 2, europa = 1.3 } :: { [string]: number }

function Economia.custoEra(era: any, dados: any): number
	return math.round(era.custo * ((dados and Economia.FATOR_ERA_MAPA[dados.id]) or 1))
end

function Economia.proximaEra(estado: EstadoMapa, dados: any): (any?, boolean)
	local proxima = Economia.ERAS[Economia.indiceEra(estado) + 1]
	if not proxima then
		return nil, false
	end
	return proxima, Economia.linhasCompletas(estado, dados) >= Economia.metaEra(proxima, dados)
end

-- Linhas completas para liberar a era neste mapa (cada país pode ter as suas: dados.metasEra).
function Economia.metaEra(era: any, dados: any): number
	return (dados and dados.metasEra and dados.metasEra[era.id]) or era.linhasCompletas
end

-- ---------------------------------------------------------------- estações

function Economia.nivelEstacao(estado: EstadoMapa, id: string): number
	return estado.estacoes[id] or 0
end

-- Estação faz parte da rede se algum trecho construído chega nela.
function Economia.estacaoNaRede(estado: EstadoMapa, dados: any, id: string): boolean
	for _, linha in dados.linhas do
		for _, t in linha.trechos do
			if estado.trechos[t.id] and (t.de == id or t.para == id) then
				return true
			end
		end
	end
	return false
end

-- Ordem (1, 2, 3...) da primeira linha histórica que passa pela estação: cidades de linhas tardias custam mais.
local function ordemEstacao(dados: any, id: string): number
	for i, linha in dados.linhas do
		for _, t in linha.trechos do
			if t.de == id or t.para == id then
				return i
			end
		end
	end
	return 1
end

function Economia.custoMelhoria(estado: EstadoMapa, dados: any, id: string): number?
	local nivel = Economia.nivelEstacao(estado, id)
	if nivel >= #Economia.NIVEIS_ESTACAO then
		return nil
	end
	local e = dados.estacoes[id]
	local base = Economia.CUSTO_BASE_ESTACAO * e.porte * (1.7 ^ (ordemEstacao(dados, id) - 1))
	return math.round(base * (2 ^ nivel))
end

local fatorEstacoes = fatorEstacoesTrecho

-- ---------------------------------------------------------------- efeitos do Jornal

-- Um evento em vigor guarda o próprio efeito, para a economia não depender do catálogo (Jornal.luau).
-- tipo: "geral" (toda a receita), "linha", "carga" (linhas que levam essa carga a um porto),
-- "regiao" (linhas com estação na região), "cidade" (linhas que passam pela cidade) ou "manutencao".
export type EventoAtivo = { id: string, tipo: string, alvo: string?, mult: number, fim: number, inicio: number }
export type Jornal = { ativos: { EventoAtivo }, edicoes: { { id: string, alvo: string?, em: number } }, proximo: number }
-- pendente: decisão esperando escolha (tipo/alvo = alvo resolvido); efeitos: modificadores das escolhas feitas
export type EstadoDecisoes = {
	pendente: { id: string, tipo: string?, alvo: string?, em: number }?,
	efeitos: { EventoAtivo },
	vistas: { [string]: boolean },
	historico: { { id: string, opcao: number, em: number, sorte: boolean? } },
}

-- Efeitos em vigor das escolhas feitas nas decisões (mesmo formato dos eventos do Jornal).
function Economia.efeitosDecisoes(estado: EstadoMapa): { EventoAtivo }
	local agora = Economia.relogio()
	local lista = {}
	for _, ev in ((estado.decisoes or {}) :: any).efeitos or {} do
		if ev.fim > agora then
			table.insert(lista, ev)
		end
	end
	return lista
end

function Economia.eventosAtivos(estado: EstadoMapa): { EventoAtivo }
	local agora = Economia.relogio()
	local lista = {}
	for _, ev in ((estado.jornal or {}) :: any).ativos or {} do
		if ev.fim > agora then
			table.insert(lista, ev)
		end
	end
	return lista
end

-- Carga do dia (0.1.6): a cada 3 horas uma das cargas do mapa fica em alta (+50% nas linhas que a levam
-- a um porto). É igual para todos os jogadores (sai do relógio e do mapa), então não precisa ser salva.
Economia.CARGA_DIA_SEGUNDOS = 3 * 60 * 60
Economia.CARGA_DIA_MULT = 1.5
local cacheCargasMapa: { [string]: { string } } = {}
function Economia.cargaDoDia(dados: any, agora: number?): EventoAtivo?
	if not dados or not dados.estacoes then
		return nil
	end
	local lista = cacheCargasMapa[dados.id or ""]
	if not lista then
		local vistas: { [string]: boolean } = {}
		lista = {}
		for _, e in dados.estacoes do
			if e.produz and Economia.CARGAS[e.produz] and not vistas[e.produz] then
				vistas[e.produz] = true
				table.insert(lista, e.produz)
			end
		end
		table.sort(lista)
		cacheCargasMapa[dados.id or ""] = lista
	end
	if #lista == 0 then
		return nil
	end
	local t = agora or Economia.relogio()
	local bloco = t // Economia.CARGA_DIA_SEGUNDOS
	-- cada mapa começa num ponto diferente da lista; blocos seguidos nunca repetem a carga
	local deslocamento = 0
	for i = 1, #(dados.id or "") do
		deslocamento += string.byte(dados.id, i)
	end
	local carga = lista[(bloco + deslocamento) % #lista + 1]
	local inicio = bloco * Economia.CARGA_DIA_SEGUNDOS
	return { id = "cargaDia", tipo = "carga", alvo = carga, mult = Economia.CARGA_DIA_MULT, inicio = inicio, fim = inicio + Economia.CARGA_DIA_SEGUNDOS }
end

-- Multiplicador de receita que os eventos em vigor dão a uma linha.
function Economia.fatorEventosLinha(estado: EstadoMapa, dados: any, linha: any, cargas: { InfoCarga }?, eventos: { EventoAtivo }?): number
	local fator = 1
	for _, ev in eventos or Economia.eventosAtivos(estado) do
		local vale = false
		if ev.tipo == "geral" then
			vale = true
		elseif ev.tipo == "linha" then
			vale = ev.alvo == linha.id
		elseif ev.tipo == "carga" then
			local lista: { InfoCarga } = cargas or {}
			for _, info in lista do
				vale = vale or (info.carga == ev.alvo and info.conectada)
			end
		elseif ev.tipo == "regiao" or ev.tipo == "cidade" then
			for _, t in linha.trechos do
				if estado.trechos[t.id] then
					for _, id in { t.de, t.para } do
						if ev.tipo == "cidade" then
							vale = vale or id == ev.alvo
						else
							vale = vale or dados.estacoes[id].regiao == ev.alvo
						end
					end
				end
			end
		end
		if vale then
			fator *= ev.mult
		end
	end
	return fator
end

function Economia.fatorEventosManutencao(estado: EstadoMapa, eventos: { EventoAtivo }?): number
	local fator = 1
	for _, ev in eventos or Economia.eventosAtivos(estado) do
		if ev.tipo == "manutencao" then
			fator *= ev.mult
		end
	end
	return fator
end

-- ---------------------------------------------------------------- ficha da cidade

function Economia.populacao(estado: EstadoMapa, dados: any, id: string): number
	local e = dados.estacoes[id]
	local base = Economia.POPULACAO_POR_PORTE[e.porte] * Economia.CRESCIMENTO_POPULACAO_ERA ^ (Economia.indiceEra(estado) - 1)
	return base * (1 + Economia.BONUS_POR_NIVEL * Economia.nivelEstacao(estado, id))
end

export type MovimentoEstacao = {
	passageiros: number, -- passageiros por hora que a cidade gera nos trechos construídos
	servico: number, -- pior serviço entre as linhas que passam aqui (1 = todos embarcam)
	linhaLotada: any?, -- a linha mais lotada que passa aqui, se houver
	trensFaltando: number,
	cidadesLigadas: number, -- cidades grandes ao alcance dos trilhos (sem contar esta)
}

-- O movimento de uma cidade: quanto ela gera de passageiros, se eles embarcam e a quem está ligada.
function Economia.movimentoEstacao(estado: EstadoMapa, dados: any, id: string, rede: Rede?): MovimentoEstacao
	local r = rede or Economia.rede(estado, dados)
	local e = dados.estacoes[id]
	local m: MovimentoEstacao = { passageiros = 0, servico = 1, linhaLotada = nil, trensFaltando = 0, cidadesLigadas = 0 }
	for _, linha in dados.linhas do
		local passa = false
		local fatorRede = Economia.bonusRede(estado, dados, linha, r)
		for _, t in linha.trechos do
			if estado.trechos[t.id] and (t.de == id or t.para == id) then
				passa = true
				local parte = Economia.PESO_PORTE[e.porte] / Economia.pesoTrecho(dados, t)
				m.passageiros += Economia.passageirosTrecho(estado, dados, t, fatorRede) * parte
			end
		end
		if passa then
			local servico = Economia.servico(estado, dados, linha, r)
			if servico < m.servico then
				m.servico = servico
				m.linhaLotada = linha
				m.trensFaltando = Economia.trensFaltando(estado, dados, linha, r)
			end
		end
	end
	local comp = r.componente[id]
	if comp then
		for _, outra in r.grandes[comp] do
			if outra ~= id then
				m.cidadesLigadas += 1
			end
		end
	end
	return m
end

-- ---------------------------------------------------------------- passagens

-- Mistura de classes da rede: média das cidades com trilho, pesada pelo porte.
function Economia.misturaRede(estado: EstadoMapa, dados: any): { number }
	local era = Economia.indiceEra(estado)
	local soma, peso = { 0, 0, 0 }, 0
	local vista: { [string]: boolean } = {}
	for _, linha in dados.linhas do
		for _, t in linha.trechos do
			if estado.trechos[t.id] then
				for _, id in { t.de, t.para } do
					if not vista[id] then
						vista[id] = true
						local e = dados.estacoes[id]
						local m = Tarifas.mistura(e, era)
						local w = Economia.PESO_PORTE[e.porte] or 1
						for c = 1, 3 do
							soma[c] += m[c] * w
						end
						peso += w
					end
				end
			end
		end
	end
	if peso == 0 then
		return Tarifas.mistura({ porte = 2 }, era)
	end
	return { soma[1] / peso, soma[2] / peso, soma[3] / peso }
end

-- ---------------------------------------------------------------- satisfação

-- 70% vem do serviço das linhas (trens), 30% do nível médio das estações da rede. Vai de 0 a 1.
function Economia.satisfacao(estado: EstadoMapa, dados: any, rede: Rede?): number
	rede = rede or Economia.rede(estado, dados)
	local servicoPeso, peso = 0, 0
	local niveis, nEst = 0, 0
	local contada: { [string]: boolean } = {}
	for _, linha in dados.linhas do
		local n = if Economia.trechosConstruidos(estado, linha) > 0 then Economia.passageirosLinha(estado, dados, linha, rede) else 0
		if n > 0 then
			servicoPeso += Economia.servico(estado, dados, linha, rede) * n
			peso += n
			for _, t in linha.trechos do
				if estado.trechos[t.id] then
					for _, id in { t.de, t.para } do
						if not contada[id] then
							contada[id] = true
							niveis += Economia.nivelEstacao(estado, id)
							nEst += 1
						end
					end
				end
			end
		end
	end
	if peso == 0 then
		return 0.5
	end
	local servico = servicoPeso / peso
	local nivelMedio = if nEst > 0 then niveis / nEst / #Economia.NIVEIS_ESTACAO else 0
	local tarifas = Tarifas.ajusteSatisfacao(estado.tarifas, Economia.misturaRede(estado, dados), Economia.indiceEra(estado))
	return math.clamp(0.7 * servico + 0.3 * nivelMedio + tarifas, 0, 1)
end

-- Satisfação mexe na renda de tudo: de -15% (0%) a +15% (100%).
function Economia.fatorSatisfacao(estado: EstadoMapa, dados: any, rede: Rede?): number
	return 0.85 + 0.3 * Economia.satisfacao(estado, dados, rede)
end

-- ---------------------------------------------------------------- cargas

-- Estações ligadas a algum porto por trilho construído (busca em largura a partir dos portos).
function Economia.conectadasAoPorto(estado: EstadoMapa, dados: any): { [string]: boolean }
	local vizinhos: { [string]: { string } } = {}
	for _, linha in dados.linhas do
		for _, t in linha.trechos do
			if estado.trechos[t.id] then
				vizinhos[t.de] = vizinhos[t.de] or {}
				vizinhos[t.para] = vizinhos[t.para] or {}
				table.insert(vizinhos[t.de], t.para)
				table.insert(vizinhos[t.para], t.de)
			end
		end
	end
	local visitado: { [string]: boolean } = {}
	local fila: { string } = {}
	for id, e in dados.estacoes do
		if e.porto and vizinhos[id] then
			visitado[id] = true
			table.insert(fila, id)
		end
	end
	local i = 1
	while i <= #fila do
		for _, v in vizinhos[fila[i]] do
			if not visitado[v] then
				visitado[v] = true
				table.insert(fila, v)
			end
		end
		i += 1
	end
	return visitado
end

export type InfoCarga = { estacao: string, carga: string, conectada: boolean }

-- Produtoras de cada linha (cada estação conta só na primeira linha, em ordem histórica, que a alcança).
function Economia.cargasPorLinha(estado: EstadoMapa, dados: any): { [string]: { InfoCarga } }
	local conectadas = Economia.conectadasAoPorto(estado, dados)
	local jaContada: { [string]: boolean } = {}
	local r: { [string]: { InfoCarga } } = {}
	for _, linha in dados.linhas do
		local lista: { InfoCarga } = {}
		for _, t in linha.trechos do
			if estado.trechos[t.id] then
				for _, id in { t.de, t.para } do
					local e = dados.estacoes[id]
					if e.produz and Economia.CARGAS[e.produz] and not jaContada[id] then
						jaContada[id] = true
						table.insert(lista, { estacao = id, carga = e.produz, conectada = conectadas[id] == true })
					end
				end
			end
		end
		r[linha.id] = lista
	end
	return r
end

function Economia.bonusCarga(lista: { InfoCarga }): number
	local b = 0
	for _, info in lista do
		if info.conectada then
			b += Economia.CARGAS[info.carga].bonus
		end
	end
	return b
end

-- ---------------------------------------------------------------- renda

export type BalancoLinha = {
	receita: number, -- já com satisfação e nível da companhia
	manutencao: number,
	lucro: number,
	passageiros: number,
	capacidade: number,
	servico: number,
	rede: number, -- cidades grandes ligadas (efeito rede)
	fatorRede: number,
}

export type Balanco = {
	receita: number,
	manutencao: number,
	lucro: number,
	satisfacao: number,
	linhas: { [string]: BalancoLinha },
}

-- Receita bruta da linha (antes da satisfação e do nível da companhia): trechos × estações × rede × serviço × cargas × era.
function Economia.receitaLinha(estado: EstadoMapa, dados: any, linha: any, cargas: { InfoCarga }?, rede: Rede?): number
	local fatorRede = Economia.bonusRede(estado, dados, linha, rede)
	local era = Economia.indiceEra(estado)
	local tol = Tarifas.tolerancia(estado.tarifas, era)
	-- a parte dos passageiros segue as tarifas; o bônus de carga é sobre a renda do trecho, sem elas
	local bruta, brutaPassagens = 0, 0
	for _, t in linha.trechos do
		local alt = estado.trechos[t.id]
		if alt then
			local r = Economia.rendaTrecho(dados, t, alt) * fatorEstacoes(estado, t)
			local _, fr = Tarifas.fatores(estado.tarifas, Tarifas.misturaTrecho(dados, t, era), era, tol)
			bruta += r
			brutaPassagens += r * fr
		end
	end
	local bonus = if cargas then Economia.bonusCarga(cargas) else 0
	return (brutaPassagens + bruta * bonus) * fatorRede * Economia.servico(estado, dados, linha, rede) * Economia.multiplicadorEra(estado)
end

function Economia.manutencaoLinha(estado: EstadoMapa, linha: any): number
	local total = 0
	for _, t in linha.trechos do
		local alt = estado.trechos[t.id]
		if alt then
			total += Economia.manutencaoTrecho(t, alt)
		end
	end
	local servicos = 1 + Tarifas.custoServicos(estado.tarifas, Economia.indiceEra(estado))
	return total + (estado.trens[linha.id] or 0) * Economia.manutencaoTrem(estado, linha) * servicos
end

-- Manutenção só dos trens (sem serviço de bordo), por segundo: base do custo dos serviços.
function Economia.manutencaoTrens(estado: EstadoMapa, dados: any): number
	local total = 0
	for _, linha in dados.linhas do
		local n = estado.trens[linha.id] or 0
		if n > 0 then
			total += n * Economia.manutencaoTrem(estado, linha)
		end
	end
	return total
end

-- Contas da companhia: receita (com satisfação), manutenção e lucro, no total e por linha.
-- semLoja: sem Lucro em Dobro nem impulso (base dos pacotes de dinheiro da loja).
function Economia.balanco(estado: EstadoMapa, dados: any, semLoja: boolean?): Balanco
	local rede = Economia.rede(estado, dados)
	local cargas = Economia.cargasPorLinha(estado, dados)
	local satisfacao = Economia.satisfacao(estado, dados, rede)
	local fatorSat = (0.85 + 0.3 * satisfacao) * Economia.fatorNivel(estado) * Economia.fatorMonumentos(estado)
		* (if semLoja then 1 else Economia.fatorLoja(estado))
	local eventos = Economia.eventosAtivos(estado)
	for _, ev in Economia.efeitosDecisoes(estado) do
		table.insert(eventos, ev)
	end
	local cargaDia = Economia.cargaDoDia(dados)
	if cargaDia then
		table.insert(eventos, cargaDia)
	end
	local fatorManut = Economia.fatorEventosManutencao(estado, eventos)
	local b: Balanco = { receita = 0, manutencao = 0, lucro = 0, satisfacao = satisfacao, linhas = {} }
	for _, linha in dados.linhas do
		if Economia.trechosConstruidos(estado, linha) > 0 then
			local fatorRede, nRede = Economia.bonusRede(estado, dados, linha, rede)
			local receita = Economia.receitaLinha(estado, dados, linha, cargas[linha.id], rede)
				* fatorSat
				* Economia.fatorEventosLinha(estado, dados, linha, cargas[linha.id], eventos)
			local manutencao = Economia.manutencaoLinha(estado, linha) * fatorManut
			b.linhas[linha.id] = {
				receita = receita,
				manutencao = manutencao,
				lucro = receita - manutencao,
				passageiros = Economia.passageirosLinha(estado, dados, linha, rede),
				capacidade = (estado.trens[linha.id] or 0) * Economia.capacidadeTrem(estado),
				servico = Economia.servico(estado, dados, linha, rede),
				rede = nRede,
				fatorRede = fatorRede,
			}
			b.receita += receita
			b.manutencao += manutencao
		end
	end
	b.lucro = b.receita - b.manutencao
	return b
end

-- Passageiros levados por dia de jogo (a demanda é por hora; quem não cabe no trem fica de fora).
function Economia.passageirosPorDia(balanco: Balanco): number
	local total = 0
	for _, bl in balanco.linhas do
		total += math.min(bl.passageiros, bl.capacidade) * Economia.HORAS_DE_OPERACAO
	end
	return total
end

-- Carga entregue no porto por dia de jogo, por tipo. Depende do porte e do nível da estação
-- produtora e de quantos trens a linha dela tem (serviço).
function Economia.cargaPorDia(estado: EstadoMapa, dados: any, balanco: Balanco?): { [string]: number }
	local b = balanco or Economia.balanco(estado, dados)
	local r: { [string]: number } = {}
	for carga in Economia.PRODUCAO_POR_PORTE :: { [string]: number } do
		r[carga] = 0
	end
	for linhaId, lista in Economia.cargasPorLinha(estado, dados) do
		local bl = b.linhas[linhaId]
		for _, info in lista do
			local base = (Economia.PRODUCAO_POR_PORTE :: any)[info.carga]
			if info.conectada and bl and base then
				local e = dados.estacoes[info.estacao]
				local nivel = 1 + Economia.BONUS_POR_NIVEL * Economia.nivelEstacao(estado, info.estacao)
				r[info.carga] += e.porte * base * nivel * bl.servico
			end
		end
	end
	return r
end

-- Quanto cada carga rende. O bônus de carga é uma parte da receita da linha; aqui essa parte vira
-- dinheiro por dia e preço por unidade (frete pago no porto), por estação produtora e por tipo.
-- Estações sem trilho até um porto também aparecem (conectada = false), com o valor que renderiam.
export type ValorCarga = { carga: string, unidadesDia: number, reaisDia: number, preco: number, conectada: boolean, linha: string }
local SEGUNDOS_DIA = 60 -- 1 minuto de verdade = 1 dia (igual a Metas.SEGUNDOS_POR_DIA)
function Economia.valorCargas(estado: EstadoMapa, dados: any, balanco: Balanco?): ({ [string]: ValorCarga }, { [string]: ValorCarga })
	local b = balanco or Economia.balanco(estado, dados)
	local porEstacao: { [string]: ValorCarga } = {}
	local porCarga: { [string]: ValorCarga } = {}
	for linhaId, lista in Economia.cargasPorLinha(estado, dados) do
		local bl = b.linhas[linhaId]
		if bl then
			local base = bl.receita / (1 + Economia.bonusCarga(lista)) -- receita da linha sem as cargas
			for _, info in lista do
				local def = Economia.CARGAS[info.carga]
				local e = dados.estacoes[info.estacao]
				local nivel = 1 + Economia.BONUS_POR_NIVEL * Economia.nivelEstacao(estado, info.estacao)
				local unidades = e.porte * ((Economia.PRODUCAO_POR_PORTE :: any)[info.carga] or 0) * nivel * bl.servico
				local reais = base * def.bonus * SEGUNDOS_DIA
				porEstacao[info.estacao] = {
					carga = info.carga,
					unidadesDia = unidades,
					reaisDia = reais,
					preco = if unidades > 0 then reais / unidades else 0,
					conectada = info.conectada,
					linha = linhaId,
				}
				if info.conectada then
					local t: ValorCarga = porCarga[info.carga] or { carga = info.carga, unidadesDia = 0, reaisDia = 0, preco = 0, conectada = true, linha = linhaId } :: ValorCarga
					t.unidadesDia += unidades
					t.reaisDia += reais
					t.preco = if t.unidadesDia > 0 then t.reaisDia / t.unidadesDia else 0
					porCarga[info.carga] = t
				end
			end
		end
	end
	return porEstacao, porCarga
end

-- Quanto o caixa muda por segundo (pode ser negativo).
function Economia.rendaTotal(estado: EstadoMapa, dados: any): number
	return Economia.balanco(estado, dados).lucro
end

-- ---------------------------------------------------------------- estatísticas (para o painel da companhia)

function Economia.estatisticas(estado: EstadoMapa, dados: any): any
	local balanco = Economia.balanco(estado, dados)
	local trechos, total = 0, 0
	local passageiros, trens = Economia.passageirosPorDia(balanco), 0
	for _, linha in dados.linhas do
		for _, t in linha.trechos do
			total += 1
			if estado.trechos[t.id] then
				trechos += 1
			end
		end
		if balanco.linhas[linha.id] then
			trens += estado.trens[linha.id] or 0
		end
	end
	local carga = Economia.cargaPorDia(estado, dados, balanco)
	local estacoes = 0
	for id in dados.estacoes do
		if Economia.estacaoNaRede(estado, dados, id) then
			estacoes += 1
		end
	end
	return {
		renda = balanco.lucro,
		receita = balanco.receita,
		manutencao = balanco.manutencao,
		trens = trens,
		trechos = trechos,
		trechosTotal = total,
		linhasCompletas = Economia.linhasCompletas(estado, dados),
		linhasTotal = #dados.linhas,
		estacoes = estacoes,
		passageirosDia = math.round(passageiros),
		cargaDia = carga, -- por tipo de carga
		cargaValor = select(2, Economia.valorCargas(estado, dados, balanco)), -- R$ por dia e preço, por tipo
		satisfacao = balanco.satisfacao,
	}
end

-- Localiza um trecho pelo id: retorna linha, índice da linha, trecho, índice do trecho.
function Economia.acharTrecho(dados: any, trechoId: string): (any, number, any, number)
	for i, linha in dados.linhas do
		for j, t in linha.trechos do
			if t.id == trechoId then
				return linha, i, t, j
			end
		end
	end
	return nil, 0, nil, 0
end

-- Formata dinheiro no padrão brasileiro: R$ 7.195 / R$ 9,22 / R$ 1,2 mi
-- Símbolo da moeda do mapa (sempre no formato atual, para qualquer jogador entender: R$ 12.500).
function Economia.moedaDe(dados: any, _estado: EstadoMapa): string
	return dados.simbolo or "R$"
end

function Economia.formatar(valor: number, simbolo: string?, decimais: boolean?): string
	-- português: 1.234 e 2,5 mi · inglês: 1,234 e 2.5 M (o símbolo da moeda fica o do mapa)
	local en = Idioma.atual == "en"
	local virgula = if en then "." else ","
	local milhar = if en then "," else "."
	local s = simbolo or "R$"
	local abs = math.abs(valor)
	local sinal = if valor < 0 then "-" else ""
	local limites = { 1e12, 1e9, 1e6 }
	local nomes = if en then { "T", "B", "M" } else { "tri", "bi", "mi" }
	for i, limite in limites do
		if abs >= limite then
			local txt = string.format("%.1f", abs / limite):gsub("%.", virgula)
			return `{sinal}{s} {txt} {nomes[i]}`
		end
	end
	if decimais and abs < 1000 then
		local txt = string.format("%.2f", abs):gsub("%.", virgula)
		return `{sinal}{s} {txt}`
	end
	local inteiro = tostring(math.floor(abs + 0.5))
	local comPontos = inteiro:reverse():gsub("(%d%d%d)", "%1" .. milhar):reverse():gsub("^%" .. milhar, "")
	return `{sinal}{s} {comPontos}`
end

-- Número sem símbolo de moeda (1.234 · 2,5 mi).
function Economia.numero(valor: number): string
	return (Economia.formatar(valor, "", false):gsub("^%s+", ""):gsub("^%-%s+", "-"))
end

return Economia
