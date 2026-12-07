--!strict
-- MapaView: desenha um mapa (tiles + trilhos + estações) dentro de um Frame e cuida de
-- arrastar (mouse/toque) e zoom (roda do mouse/pinça).
--
-- Tudo é guardado em coordenadas do mapa completo (pixels do mapa, ex.: 2048x2048).
-- Ao mudar o zoom, reposicionamos os elementos (são poucos); ao arrastar, só movemos o conteúdo.

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Emojis = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Emojis"))
local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Assets"))
local Monumentos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Monumentos"))
local Idioma = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Idioma"))
local Tracado = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tracado"))

-- placa (cartucho) atrás do nome das capitais e metrópoles
local PLACA_ALTURA, PLACA_FOLGA = 26, 15

local MapaView = {}
MapaView.__index = MapaView

export type EstadoTrecho = "construido" | "disponivel" | "bloqueado" | "projeto"

type Segmento = {
	id: string,
	cor: Color3,
	a: Vector2,
	b: Vector2,
	casing: Frame,
	linha: Frame,
	estado: EstadoTrecho,
	de: string,
	para: string,
	tracos: { Frame }, -- tracejado das linhas que ainda são só projeto (vazio nas outras)
	emenda: boolean, -- pedaço de um trecho com desvio (via): estica um pouco para não abrir fresta na curva
	linhaId: string,
	ordem: number, -- ordem da linha nos dados (define qual faixa cada linha ocupa num corredor)
	-- Corredor compartilhado: linhas que passam pelo mesmo caminho são desenhadas lado a lado.
	-- faixa = deslocamento em "larguras de linha" (0 = no centro); normal = direção do deslocamento.
	faixa: number,
	normal: Vector2, -- sempre à esquerda do sentido de..para (igual em todos os pedaços do trecho)
	-- direção do deslocamento em cada ponta: na emenda entre dois pedaços é a "mitra" (média das
	-- normais), para os pedaços deslocados continuarem se encontrando na curva
	mA: Vector2,
	mB: Vector2,
	junta: { linha: Frame, casing: Frame }?, -- bolinha na dobra para o próximo pedaço (curva redonda)
}

type Estacao = {
	id: string,
	pos: Vector2,
	porte: number,
	ponto: Frame,
	traco: UIStroke,
	tamanho: number,
	nivel: number,
	rotulo: TextLabel,
	selo: GuiObject?, -- ícone da mercadoria das cidades produtoras (ImageLabel; TextLabel com emoji se faltar o ícone)
	seloConectado: boolean?, -- a produtora tem caminho até um porto (selo forte)
	seloAte: number?, -- selo escondido até este instante (a carga acabou de embarcar num trem)
	placa: ImageLabel?, -- cartucho atrás do nome (capitais e metrópoles, com o kit da era)
	folgaPlaca: number, -- distância do começo da placa até o nome
	apagada: boolean, -- cidade que só aparece em projetos ainda não estudados
	terminal: boolean, -- ponta de alguma linha: aparece mesmo no zoom mais longe
}

-- Trens animados: cada linha tem uma trilha (os pontos dos trechos construídos) e alguns trens indo e voltando.
-- ids: estação de cada ponto (para saber por onde o trem passou)
export type LinhaTrens = { id: string, pontos: { Vector2 }, ids: { string }?, n: number, situacao: string } -- "normal" | "lotado" | "vazio"
-- antes/depois: índice da estação mais perto antes/depois de cada ponto (os desvios do traçado não são estações)
type Trilha = { pontos: { Vector2 }, ids: { string }, acumulado: { number }, total: number, duracao: number, segs: { [number]: any }, antes: { number }, depois: { number }, linha: string?, nVis: number? }
-- Meta no mapa: etiqueta com preço que enche com o dinheiro (próximo trecho, trem, melhoria de estação).
-- pos em pixels do mapa; mao: mãozinha apontando (passo do tutorial).
export type Meta = { id: string, pos: Vector2, custo: number, texto: string, mao: boolean? }
-- Frete para o mapa animar: cada trem, voltando para a cidade onde a linha começa, pega a carga das
-- produtoras por onde passa e entrega lá. coletas: carga de cada produtora e quanto rende num aviso;
-- emojis: emoji de cada carga; formatar: dinheiro no formato do jogo.
export type Frete = {
	emojis: { [string]: string },
	coletas: { [string]: { carga: string, valor: number } },
	formatar: (number) -> string,
}
-- Um trem desenhado (carros: a locomotiva e os vagões, se houver, que seguem a curva da trilha).
-- aresta: trecho (entre estações) em que a locomotiva está, no sentido em que anda; carga: o que o trem leva nele,
-- mostrado como emoji em cima do trem.
-- vagoes: vagões de carga (escondidos até o trem pegar carga), nVagoes: quantos estão engatados agora;
-- era: era do desenho (fumaça, faíscas); proximoEfeito: quando solta o próximo efeito.
type Trem = {
	carros: { GuiObject },
	vagoes: { ImageLabel },
	nVagoes: number,
	transp: number,
	era: string,
	proximoEfeito: number,
	emoji: Frame, -- ícones da carga em cima da locomotiva
	textoCarga: string?, -- a mesma carga em emojis (para o aviso de frete)
	tamIcone: number?,
	trilha: Trilha,
	fase: number,
	aresta: string?,
	carga: { string }?,
	valor: number?,
}

type RotuloMapa = {
	pos: Vector2,
	zoomMin: number,
	zoomMax: number,
	label: TextLabel,
}

type Tile = {
	x: number,
	y: number,
	w: number,
	h: number,
	imagem: ImageLabel,
	detalhe: boolean,
	id: string?, -- imagem do bloco de detalhe; só fica carregada enquanto o bloco está na tela
}

export type MapaView = typeof(setmetatable(
	{} :: {
		raiz: Frame,
		conteudo: Frame,
		largura: number,
		altura: number,
		zoom: number,
		zoomMin: number,
		zoomMax: number,
		pan: Vector2,
		era: any,
		tiles: { Tile },
		segmentos: { Segmento },
		segPorPontos: { [string]: Segmento },
		bloqueado: boolean, -- menu inicial aberto: o mapa ignora mouse e toque
		segsDoTrecho: { [string]: { Segmento } },
		estacoes: { Estacao },
		rotulosMapa: { RotuloMapa },
		mostrarNomes: boolean,
		mostrarRotulos: boolean,
		mostrarTrens: boolean,
		trens: { Trem },
		assinaturaTrens: string,
		conexoes: { RBXScriptConnection },
		aoMudarCamera: BindableEvent,
		aoTocar: BindableEvent,
		aoMeta: BindableEvent,
		aoIncidente: BindableEvent,
		metas: { [string]: any },
		rendaLinha: { [string]: number },
		moedas: boolean,
		selecionado: string?,
		foco: { min: Vector2, max: Vector2, margem: number }?,
		interagiu: boolean,
		frete: Frete,
		pinturas: boolean?, -- passe Pinturas Especiais: locomotivas douradas
		ultimoAviso: { [string]: number },
	},
	MapaView
))

-- Zoom mínimo para mostrar a bolinha da estação, por porte: no Brasil inteiro só as cidades grandes e as
-- pontas de linha aparecem (as outras poluíam o mapa). A linha continua inteira.
local ZOOM_PONTO = { [5] = 0, [4] = 0, [3] = 0.5, [2] = 0.8, [1] = 1.1 }
-- Avisos de frete (porto e produtora): só com o mapa perto o bastante, e no máximo um a cada tantos segundos por cidade.
local ZOOM_AVISO = 0.9
-- Emoji da carga em cima dos trens: só com o mapa perto o bastante (no país inteiro vira poluição).
local ZOOM_EMOJI = 0.7
local INTERVALO_AVISO = 4 -- segundos (o valor do aviso é o frete desse intervalo)
-- Zoom mínimo para mostrar o nome da estação, por porte (5 = metrópole, 1 = vila).
local ZOOM_ROTULO = { [5] = 0, [4] = 0.8, [3] = 1.6, [2] = 2.6, [1] = 4 }
local ZOOM_MAX = 8
-- A partir deste zoom, as regiões de detalhe (alta resolução) aparecem por cima do mapa base.
local ZOOM_DETALHE = 1.8
-- A partir deste zoom aparecem os nomes de regiões e rios.
local ZOOM_ROTULO_DETALHE = 1.6

-- Ordem das camadas (ZIndex).
local Z = {
	terra = 1,
	rios = 2,
	costa = 3,
	detalheFundo = 4,
	detalheTerra = 5,
	detalheRios = 6,
	detalheCosta = 7,
	rotuloMapa = 8, -- estados, regiões, rios, oceano (abaixo dos trilhos)
	contorno = 9,
	linha = 10,
	trem = 11,
	estacao = 12,
	rotulo = 13,
}
-- No máximo este tanto de trens desenhados por linha (a frota pode ser maior).
local MAX_TRENS_VISIVEIS = 8
-- Vagões atrás de cada locomotiva (0: só a locomotiva; a carga aparece como emoji em cima do trem).
local VAGOES = 0
-- Locomotiva com o passe Pinturas Especiais.
local COR_DOURADA = Color3.fromRGB(214, 168, 52)
-- Por quanto tempo o selo da produtora some quando a carga embarca num trem.
local SELO_SUMIDO = 3
-- Vagões de carga engatados no máximo (cada produtora da volta engata um).
local MAX_VAGOES = 3
-- O vagão de carga de lado tem a proporção da imagem (192 x 112).
local PROPORCAO_VAGAO = 192 / 112
-- Efeitos dos trens (fumaça, faíscas): só com o mapa perto e no máximo este tanto ao mesmo tempo.
local ZOOM_EFEITOS = 0.9
local MAX_EFEITOS = 70

-- Cor e camada de cada tipo de tile.
local function estiloTile(camada: string, cores: any, detalhe: boolean): (Color3, number)
	if camada == "terra" then
		return cores.land, if detalhe then Z.detalheTerra else Z.terra
	elseif camada == "rios" then
		return cores.rio, if detalhe then Z.detalheRios else Z.rios
	end
	return cores.coast, if detalhe then Z.detalheCosta else Z.costa
end

local function novo(classe: string, props: { [string]: any }, pai: Instance?): Instance
	local inst = Instance.new(classe)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if pai then
		inst.Parent = pai
	end
	return inst
end

function MapaView.new(pai: Instance, mapa: any, dados: any, era: any): MapaView
	local cores = era.cores

	local raiz = novo("Frame", {
		Name = "Mapa",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = cores.sea,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = false, -- deixa os gestos passarem; botões da interface (Active = true) bloqueiam o mapa
	}, pai) :: Frame

	if era.marPadrao and era.marTextura then
		novo("ImageLabel", {
			Name = "TexturaMar",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = era.marTextura,
			ImageColor3 = cores.seaPattern,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(128, 128),
			ZIndex = 0,
		}, raiz)
	end

	local conteudo = novo("Frame", {
		Name = "Conteudo",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 0),
	}, raiz) :: Frame

	local self = setmetatable({
		raiz = raiz,
		conteudo = conteudo,
		largura = mapa.largura,
		altura = mapa.altura,
		zoom = 1,
		zoomMin = 0.1,
		zoomMax = ZOOM_MAX,
		pan = Vector2.zero,
		era = era,
		tiles = {},
		segmentos = {},
		segPorPontos = {},
		bloqueado = false,
		segsDoTrecho = {},
		estacoes = {},
		rotulosMapa = {},
		mostrarNomes = true,
		mostrarRotulos = true,
		mostrarTrens = true,
		trens = {},
		assinaturaTrens = "",
		conexoes = {},
		aoMudarCamera = Instance.new("BindableEvent"),
		aoTocar = Instance.new("BindableEvent"),
		aoMeta = Instance.new("BindableEvent"), -- (id da meta) tocou numa etiqueta de meta
		aoIncidente = Instance.new("BindableEvent"), -- tocou no acontecimento desenhado no mapa
		metas = {},
		rendaLinha = {},
		moedas = false,
		selecionado = nil,
		foco = nil,
		interagiu = false,
		frete = { emojis = {}, coletas = {}, formatar = tostring },
		ultimoAviso = {},
	}, MapaView)
	local selfAny = self :: any
	selfAny.faixasSeparadas = dados.id == "europa" -- linhas lado a lado só na Europa; no Brasil e nos EUA as cores ficam coladas (ver 341cb9c)
	selfAny.dados = dados -- linhas e cores, para pintar os trens

	self:_criarTiles(mapa)
	self:_criarRotulosMapa(dados)
	self:_criarLinhas(dados)
	self:_calcularCorredores()
	self:_criarEstacoes(dados)
	self:_conectarEntrada()
	table.insert(
		self.conexoes,
		RunService.RenderStepped:Connect(function()
			self:_moverTrens()
		end)
	)

	table.insert(
		self.conexoes,
		raiz:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:_atualizarZoomMin()
			-- enquanto o jogador não mexeu no mapa, mantém o enquadramento inicial
			local foco = self.foco
			if foco and not self.interagiu then
				self:focar(foco.min, foco.max, foco.margem)
			else
				self:definirCamera(self.zoom, self.pan)
			end
		end)
	)

	self:_atualizarZoomMin()
	return self
end

-- ---------------------------------------------------------------- criação

function MapaView._criarTiles(self: MapaView, mapa: any)
	local cores = self.era.cores
	for _, t in mapa.tiles do
		if t.id == "rbxassetid://0" then
			continue -- ainda não enviado ao Roblox
		end
		local cor, z = estiloTile(t.camada, cores, false)
		local imagem = novo("ImageLabel", {
			Name = t.arquivo,
			BackgroundTransparency = 1,
			Image = t.id,
			ImageColor3 = cor,
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = z,
		}, self.conteudo) :: ImageLabel
		table.insert(self.tiles, { x = t.x, y = t.y, w = t.w, h = t.h, imagem = imagem, detalhe = false })
	end

	-- Regiões de detalhe: um fundo da cor do mar esconde o contorno grosso do mapa base,
	-- e por cima vêm os blocos de alta resolução (convertidos para coordenadas do mapa base).
	for _, d in mapa.detalhes or {} do
		local enviado = false
		for _, t in d.tiles do
			enviado = enviado or t.id ~= "rbxassetid://0"
		end
		if not enviado then
			continue -- bloco ainda não enviado ao Roblox: fica o mapa base
		end
		local fundo = novo("ImageLabel", {
			Name = "detalhe_" .. d.id,
			BackgroundColor3 = cores.sea,
			BorderSizePixel = 0,
			Image = self.era.marTextura or "",
			ImageColor3 = cores.seaPattern,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(128, 128),
			ZIndex = Z.detalheFundo,
		}, self.conteudo) :: ImageLabel
		table.insert(self.tiles, { x = d.x0, y = d.y0, w = d.largura, h = d.altura, imagem = fundo, detalhe = true })
		for _, t in d.tiles do
			if t.id == "rbxassetid://0" then
				continue -- ainda não enviado ao Roblox
			end
			local cor, z = estiloTile(t.camada, cores, true)
			local imagem = novo("ImageLabel", {
				Name = t.arquivo,
				BackgroundTransparency = 1,
				Image = t.id,
				ImageColor3 = cor,
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = z,
			}, self.conteudo) :: ImageLabel
			imagem.Image = "" -- carrega quando entrar na tela (_recortar)
			table.insert(self.tiles, {
				x = d.x0 + t.x / d.escala,
				y = d.y0 + t.y / d.escala,
				w = t.w / d.escala,
				h = t.h / d.escala,
				imagem = imagem,
				detalhe = true,
				id = t.id,
			})
		end
	end
end

-- Estilo de cada tipo de rótulo do mapa: fonte, tamanho, cor e transparência.
local function estiloRotulo(tipo: string, era: any): (Font, number, Color3, number)
	local c, f = era.cores, era.fontes
	if tipo == "estado" then
		return f.display, 20, c.ink, 0.78
	elseif tipo == "oceano" then
		return f.display, 24, c.ink, 0.5
	elseif tipo == "rio" then
		return f.label, 14, c.rio, 0
	end
	return f.label, 15, c.inkMuted, 0.1 -- regiao
end

function MapaView._criarRotulosMapa(self: MapaView, dados: any)
	for i, r in dados.rotulos or {} do
		local fonte, tamanho, cor, transp = estiloRotulo(r.tipo, self.era)
		local label = novo("TextLabel", {
			Name = "rotulo_" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			Text = Idioma.L(r.texto, r.textoEn or r.texto),
			FontFace = fonte,
			TextSize = tamanho,
			TextColor3 = cor,
			TextTransparency = transp,
			LineHeight = 1.1,
			Rotation = r.angulo or 0,
			ZIndex = Z.rotuloMapa,
		}, self.conteudo) :: TextLabel
		-- nomes de regiões e rios só bem de perto (com o país inteiro na tela, eles se misturam com
		-- as cidades, as cargas e os trens); estados e oceanos seguem o que os dados pedem
		local zoomMin = r.zoomMin or 0
		if r.tipo == "regiao" or r.tipo == "rio" then
			zoomMin = math.max(zoomMin, ZOOM_ROTULO_DETALHE)
		end
		table.insert(self.rotulosMapa, { pos = r.pos, zoomMin = zoomMin, zoomMax = r.zoomMax or 99, label = label })
	end
end

-- Textura leve da linha, para diferenciar linhas da mesma cor: a primeira linha de cada cor é lisa, as
-- seguintes ganham um desenho ao longo dela (o gradiente só escurece, então é tudo em tons mais escuros).
-- Cada desenho é uma lista de faixas {começo, fim, escurecer} na largura da linha (0 = uma borda, 1 = a outra).
local TEXTURAS_LINHA: { { { number } } } = {
	{}, -- lisa
	{ { 0.38, 0.62, 0.62 } }, -- friso escuro no meio
	{ { 0.18, 0.33, 0.6 }, { 0.67, 0.82, 0.6 } }, -- dois frisos, como trilhos
	{ { 0.5, 1, 0.72 } }, -- duas cores: metade de baixo mais escura
}

local function texturaLinha(frame: GuiObject, padrao: number)
	local faixas = TEXTURAS_LINHA[(padrao - 1) % #TEXTURAS_LINHA + 1]
	if #faixas == 0 then
		return
	end
	local pontos = { ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)) }
	for _, f in faixas do
		local escuro = Color3.new(f[3], f[3], f[3])
		table.insert(pontos, ColorSequenceKeypoint.new(math.max(f[1] - 0.001, 0.001), Color3.new(1, 1, 1)))
		table.insert(pontos, ColorSequenceKeypoint.new(f[1], escuro))
		if f[2] < 1 then
			table.insert(pontos, ColorSequenceKeypoint.new(f[2], escuro))
			table.insert(pontos, ColorSequenceKeypoint.new(f[2] + 0.001, Color3.new(1, 1, 1)))
		end
	end
	local ultima = faixas[#faixas]
	table.insert(pontos, ColorSequenceKeypoint.new(1, if ultima[2] >= 1 then Color3.new(ultima[3], ultima[3], ultima[3]) else Color3.new(1, 1, 1)))
	novo("UIGradient", { Color = ColorSequence.new(pontos), Rotation = 90 }, frame)
end

function MapaView._criarLinhas(self: MapaView, dados: any)
	local cores = self.era.cores
	local usosCor: { [any]: number } = {}
	for _, linha in dados.linhas do
		local cor: Color3 = self.era.linhas[linha.cor] or cores.ink
		usosCor[linha.cor] = (usosCor[linha.cor] or 0) + 1
		local padrao = usosCor[linha.cor]
		for it, trecho in linha.trechos do
			-- o trecho vai de estação a estação passando pelos pontos de "via" (desvios para não cortar o
			-- mar); cada pedaço é um segmento com o mesmo id
			local pde: Vector2 = dados.estacoes[trecho.de].pos
			local ppara: Vector2 = dados.estacoes[trecho.para].pos
			local pontos: { Vector2 } = { pde }
			for _, v in Tracado.via(pde, trecho.via, ppara) do -- desvios com as dobras arredondadas
				table.insert(pontos, v)
			end
			table.insert(pontos, ppara)
			local emenda = #pontos > 2
			for p = 1, #pontos - 1 do
				local a: Vector2 = pontos[p]
				local b: Vector2 = pontos[p + 1]
				local casing = novo("Frame", {
					Name = trecho.id .. "_contorno",
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = cores.ink,
					BorderSizePixel = 0,
					ZIndex = Z.contorno,
				}, self.conteudo) :: Frame
				local frame = novo("Frame", {
					Name = trecho.id,
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = cor,
					BorderSizePixel = 0,
					ZIndex = Z.linha,
				}, self.conteudo) :: Frame
				texturaLinha(frame, padrao)
				-- linhas do Gabinete de Projetos ganham um tracejado, mostrado enquanto forem só projeto
				local tracos: { Frame } = {}
				if linha.projeto then
					local n = math.clamp(math.round((b - a).Magnitude / 9), 3, 40)
					for k = 1, n do
						tracos[k] = novo("Frame", {
							Name = `{trecho.id}_traco{k}`,
							AnchorPoint = Vector2.new(0.5, 0.5),
							BackgroundColor3 = cor,
							BorderSizePixel = 0,
							Visible = false,
							ZIndex = Z.linha,
						}, self.conteudo) :: Frame
					end
				end
				-- dobra para o próximo pedaço do mesmo trecho: uma bolinha da cor da linha (e do contorno)
				-- arredonda a curva, sem o "dente" que dois retângulos em ângulo deixam
				local junta: { linha: Frame, casing: Frame }? = nil
				-- nos arcos as dobras entre pedacinhos são suaves: a bolinha só vai onde a dobra é forte
				local dobraForte = false
				-- próximo ponto depois de b: no mesmo trecho ou, na estação do fim, no começo do trecho
				-- seguinte da linha (sem a bolinha, a dobra numa estação abre um "corte" com o zoom longe,
				-- quando a estação fica menor que a espessura da linha)
				local seguinte: Vector2? = nil
				if p < #pontos - 1 then
					seguinte = pontos[p + 2]
				else
					local prox = linha.trechos[it + 1]
					if prox and prox.de == trecho.para then
						local pfim: Vector2 = dados.estacoes[prox.para].pos
						seguinte = Tracado.via(ppara, prox.via, pfim)[1] or pfim
					end
				end
				if seguinte then
					local d1, d2 = b - a, seguinte - b
					dobraForte = d1.Magnitude > 1e-3 and d2.Magnitude > 1e-3 and d1.Unit:Dot(d2.Unit) < math.cos(math.rad(20))
				end
				if dobraForte then
					local jc = novo("Frame", {
						Name = trecho.id .. "_junta_contorno",
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundColor3 = cores.ink,
						BorderSizePixel = 0,
						ZIndex = Z.contorno,
					}, self.conteudo) :: Frame
					novo("UICorner", { CornerRadius = UDim.new(1, 0) }, jc)
					local jl = novo("Frame", {
						Name = trecho.id .. "_junta",
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundColor3 = cor,
						BorderSizePixel = 0,
						ZIndex = Z.linha,
					}, self.conteudo) :: Frame
					novo("UICorner", { CornerRadius = UDim.new(1, 0) }, jl)
					junta = { linha = jl, casing = jc }
				end
				table.insert(self.segmentos, {
					junta = junta,
					id = trecho.id,
					cor = cor,
					a = a,
					b = b,
					casing = casing,
					linha = frame,
					estado = "construido",
					de = trecho.de,
					para = trecho.para,
					tracos = tracos,
					emenda = emenda,
					linhaId = linha.id,
					custo = trecho.custo or 0,
					ordem = linha.ordem or 0,
					faixa = 0,
					normal = if (b - a).Magnitude > 1e-3 then Vector2.new(-(b - a).Unit.Y, (b - a).Unit.X) else Vector2.zero,
					mA = Vector2.zero,
					mB = Vector2.zero,
				})
				self.segsDoTrecho[trecho.id] = self.segsDoTrecho[trecho.id] or {}
				table.insert(self.segsDoTrecho[trecho.id], self.segmentos[#self.segmentos])
			end
		end
	end
end

-- Corredores: segmentos de linhas diferentes quase paralelos e colados (um passando por cima do
-- outro) formam um grupo; cada linha do grupo ganha uma faixa, e o _layout as desenha lado a lado,
-- como num mapa de metrô. Os trens andam na faixa da sua linha.
local TOLERANCIA_CORREDOR = 2.5 -- px do mapa
local COS_CORREDOR = math.cos(math.rad(15))

local function distanciaAoSegmento(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (a + ab * t - p).Magnitude
end

local function fracaoColada(x: Segmento, y: Segmento): number
	local perto = 0
	for k = 0, 10 do
		if distanciaAoSegmento(x.a:Lerp(x.b, k / 10), y.a, y.b) < TOLERANCIA_CORREDOR then
			perto += 1
		end
	end
	return perto / 11
end

local function chaveSegmento(linhaId: string, a: Vector2, b: Vector2): string
	return `{linhaId}|{math.round(a.X * 10)},{math.round(a.Y * 10)}|{math.round(b.X * 10)},{math.round(b.Y * 10)}`
end

-- Vetor da emenda entre dois pedaços deslocados: projeção 1 nas duas normais (as bordas se encontram).
local function mitra(n1: Vector2, n2: Vector2): Vector2
	local d = 1 + n1:Dot(n2)
	if d < 0.3 then -- curva muito fechada: a mitra iria longe demais
		return n2
	end
	return (n1 + n2) / d
end

function MapaView._calcularCorredores(self: MapaView)
	local segs = self.segmentos
	local pai: { number } = {}
	for i = 1, #segs do
		pai[i] = i
	end
	local function raiz(i: number): number
		while pai[i] ~= i do
			pai[i] = pai[pai[i]]
			i = pai[i]
		end
		return i
	end
	for i = 1, #segs do
		local s1 = segs[i]
		for j = i + 1, #segs do
			local s2 = segs[j]
			if s1.linhaId ~= s2.linhaId and s1.normal ~= Vector2.zero and s2.normal ~= Vector2.zero
				and math.abs(s1.normal:Dot(s2.normal)) >= COS_CORREDOR
				and math.max(fracaoColada(s1, s2), fracaoColada(s2, s1)) >= 0.3
			then
				pai[raiz(i)] = raiz(j)
			end
		end
	end
	local grupos: { [number]: { Segmento } } = {}
	for i, s in segs do
		local r = raiz(i)
		grupos[r] = grupos[r] or {}
		table.insert(grupos[r], s)
	end
	for _, grupo in grupos do
		local ordemDe: { [string]: number } = {}
		local linhas: { string } = {}
		for _, s in grupo do
			if not ordemDe[s.linhaId] then
				ordemDe[s.linhaId] = s.ordem
				table.insert(linhas, s.linhaId)
			end
		end
		if #linhas < 2 then
			continue
		end
		table.sort(linhas, function(x, y)
			return ordemDe[x] < ordemDe[y]
		end)
		local faixaDe: { [string]: number } = {}
		for k, id in linhas do
			faixaDe[id] = k - (#linhas + 1) / 2
		end
		-- a faixa é medida numa direção comum do grupo; cada segmento a converte para a sua normal
		-- (linhas em sentidos opostos têm a "esquerda" trocada)
		local referencia = grupo[1].normal
		for _, s in grupo do
			s.faixa = faixaDe[s.linhaId] * (if s.normal:Dot(referencia) < 0 then -1 else 1)
		end
	end
	-- um trecho com desvio fica inteiro na mesma faixa (senão dá degrau nas curvas), e as emendas
	-- entre os pedaços usam a mitra das duas normais
	for _, pedacos in self.segsDoTrecho do
		local f = 0
		for _, s in pedacos do
			if s.faixa ~= 0 then
				f = s.faixa
				break
			end
		end
		for k, s in pedacos do
			s.faixa = f
			local antes, depois = pedacos[k - 1], pedacos[k + 1]
			s.mA = if antes then mitra(antes.normal, s.normal) else s.normal
			s.mB = if depois then mitra(s.normal, depois.normal) else s.normal
		end
	end
	-- para os trens acharem o segmento (e a faixa) de cada pedaço da trilha
	self.segPorPontos = {}
	for _, s in segs do
		self.segPorPontos[chaveSegmento(s.linhaId, s.a, s.b)] = s
		self.segPorPontos[chaveSegmento(s.linhaId, s.b, s.a)] = s
	end
end

-- Distância entre as faixas de um corredor, em pixels de tela.
-- separadas = true (Europa): a largura da linha mais uma folga, com um fio do fundo entre as linhas
-- (os corredores da Inglaterra são muito cheios). Brasil e EUA: as cores ficam coladas.
local function larguraFaixa(zoom: number, separadas: boolean?): number
	local largura = math.clamp(2 + zoom * 0.9, 3, 10)
	return if separadas then largura + 2.5 else largura * 0.6
end

function MapaView._criarEstacoes(self: MapaView, dados: any)
	local cores = self.era.cores
	local fontes = self.era.fontes
	local terminais: { [string]: boolean } = {}
	for _, linha in dados.linhas do
		local n = #linha.trechos
		if n > 0 then
			terminais[linha.trechos[1].de] = true
			terminais[linha.trechos[n].para] = true
		end
	end
	for id, e in dados.estacoes do
		local tamanho = 10 + e.porte * 2
		local ponto = novo("Frame", {
			Name = id,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(tamanho, tamanho),
			BackgroundColor3 = cores.panel,
			ZIndex = Z.estacao,
		}, self.conteudo) :: Frame
		novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ponto)
		local traco = novo("UIStroke", { Color = cores.ink, Thickness = 3 }, ponto) :: UIStroke

		local rotulo = novo("TextLabel", {
			Name = id .. "_nome",
			AnchorPoint = Vector2.new(0, 0.5),
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			Text = e.nome,
			FontFace = fontes.display,
			TextSize = if e.porte >= 4 then 16 else 14,
			TextColor3 = cores.ink,
			ZIndex = Z.rotulo,
		}, self.conteudo) :: TextLabel
		local contorno = novo("UIStroke", {
			Color = cores.panel,
			Thickness = 2,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		}, rotulo) :: UIStroke

		-- capitais e metrópoles: o nome vai numa placa de pergaminho (só com a peça do kit)
		local placa: ImageLabel? = nil
		local folgaPlaca = PLACA_FOLGA
		local kit = (Assets.KitUI :: any)[self.era.kit or ""]
		local pc = kit and kit.placa_cidade
		if e.porte >= 4 and pc and pc.id ~= "rbxassetid://0" then
			placa = novo("ImageLabel", {
				Name = id .. "_placa",
				AnchorPoint = Vector2.new(0, 0.5),
				Size = UDim2.fromOffset(0, PLACA_ALTURA),
				BackgroundTransparency = 1,
				Image = pc.id,
				ScaleType = Enum.ScaleType.Slice,
				SliceCenter = pc.slice,
				SliceScale = PLACA_ALTURA / pc.altura,
				ZIndex = Z.rotulo,
			}, self.conteudo) :: ImageLabel
			rotulo.ZIndex = Z.rotulo + 1
			contorno.Enabled = false
			-- placa com faixa decorada à esquerda (a de estação da Era Elétrica): o nome começa depois dela
			folgaPlaca = math.max(PLACA_FOLGA, math.ceil((pc.margem or 0) * PLACA_ALTURA / pc.altura) + 6)
		end

		local selo: GuiObject? = nil
		local iconeCarga = e.produz and (Assets :: any).Cargas and (Assets :: any).Cargas[e.produz]
		if iconeCarga then
			selo = novo("ImageLabel", {
				Name = id .. "_carga",
				AnchorPoint = Vector2.new(0.5, 1),
				Size = UDim2.fromOffset(26, 26),
				BackgroundTransparency = 1,
				Image = iconeCarga,
				ImageTransparency = 0.7,
				ZIndex = Z.rotulo,
			}, self.conteudo) :: ImageLabel
		elseif e.produz then
			local emoji = (Emojis :: any)["carga_" .. e.produz]
			if emoji then
				selo = novo("TextLabel", {
					Name = id .. "_carga",
					AnchorPoint = Vector2.new(0.5, 1),
					Size = UDim2.fromOffset(22, 22),
					BackgroundTransparency = 1,
					Text = emoji,
					TextSize = 18,
					TextTransparency = 0.7,
					ZIndex = Z.rotulo,
				}, self.conteudo) :: TextLabel
			end
		end

		table.insert(self.estacoes, {
			id = id,
			pos = e.pos,
			porte = e.porte,
			ponto = ponto,
			traco = traco,
			tamanho = tamanho,
			nivel = 0,
			rotulo = rotulo,
			selo = selo,
			placa = placa,
			folgaPlaca = folgaPlaca,
			apagada = false,
			terminal = terminais[id] == true,
		})
	end
end

-- ---------------------------------------------------------------- trechos

-- Aparência de cada situação: construído (cor cheia), disponível (cor clara, pode comprar), bloqueado (apagado).
function MapaView._estilizar(self: MapaView, s: Segmento)
	local cores = self.era.cores
	local sel = self.selecionado == s.id or (self :: any).linhaDestacada == s.linhaId
	for _, t in s.tracos do
		t.Visible = s.estado == "projeto"
	end
	if s.estado == "projeto" then
		s.linha.BackgroundTransparency = 1
		s.casing.BackgroundTransparency = 1
		for _, t in s.tracos do
			t.BackgroundTransparency = 0.25
		end
	elseif s.estado == "construido" then
		s.linha.BackgroundColor3 = s.cor
		s.linha.BackgroundTransparency = 0
		s.casing.BackgroundTransparency = 0
	elseif s.estado == "disponivel" then
		s.linha.BackgroundColor3 = s.cor
		s.linha.BackgroundTransparency = 0.55
		s.casing.BackgroundTransparency = 0.7
	else
		s.linha.BackgroundColor3 = cores.locked
		s.linha.BackgroundTransparency = 0.82
		s.casing.BackgroundTransparency = 1
	end
	s.casing.BackgroundColor3 = if sel then cores.accent else cores.ink
	if sel then
		s.casing.BackgroundTransparency = 0
	end
	local j = s.junta
	if j then
		j.linha.BackgroundColor3 = s.linha.BackgroundColor3
		j.linha.BackgroundTransparency = s.linha.BackgroundTransparency
		j.casing.BackgroundColor3 = s.casing.BackgroundColor3
		j.casing.BackgroundTransparency = s.casing.BackgroundTransparency
	end
end

-- Todo trecho liberado que o jogador já pode pagar pisca (acende e apaga, todos no mesmo ritmo)
-- até ser construído; o que está selecionado fica parado. Desligado no menu inicial (semDicas).
function MapaView._piscar(self: MapaView)
	local eu = self :: any
	if eu.conexaoPiscar then
		return
	end
	eu.piscando = eu.piscando or {}
	eu.conexaoPiscar = RunService.Heartbeat:Connect(function()
		local agora = os.clock()
		local k = (1 - math.cos(agora * math.pi * 2 / 1.2)) / 2 -- 0 → 1 → 0 a cada 1,2 s
		local dinheiro = eu.dinheiroAtual or 0
		for _, s in self.segmentos do
			local pisca = not eu.semDicas and s.estado == "disponivel" and s.custo <= dinheiro and self.selecionado ~= s.id
			if pisca then
				eu.piscando[s.id] = true
				s.linha.BackgroundTransparency = 0.55 * (1 - k)
				s.casing.BackgroundColor3 = self.era.cores.accent
				s.casing.BackgroundTransparency = 0.7 * (1 - k)
			elseif eu.piscando[s.id] then
				eu.piscando[s.id] = nil
				self:_estilizar(s)
			end
		end
	end)
	table.insert(self.conexoes, eu.conexaoPiscar)
end

function MapaView.definirSituacao(self: MapaView, situacoes: { [string]: string })
	local real: { [string]: boolean } = {} -- estações com algum trilho que não é só projeto
	local eu = self :: any
	eu.piscando = eu.piscando or {}
	for _, s in self.segmentos do
		local nova = situacoes[s.id]
		if nova then
			s.estado = nova :: any
		end
		if s.estado ~= "projeto" then
			real[s.de], real[s.para] = true, true
		end
		if not eu.piscando[s.id] then
			self:_estilizar(s)
		end
	end
	-- cidades que só existem em projetos ficam esmaecidas, como um rascunho
	for _, e in self.estacoes do
		local apagada = not real[e.id]
		if apagada ~= e.apagada then
			e.apagada = apagada
			e.ponto.BackgroundTransparency = if apagada then 0.4 else 0
			e.traco.Transparency = if apagada then 0.55 else 0
			e.rotulo.TextTransparency = if apagada then 0.4 else 0
			local contorno = e.rotulo:FindFirstChildOfClass("UIStroke")
			if contorno then
				contorno.Transparency = if apagada then 0.5 else 0
			end
			if e.placa then
				e.placa.ImageTransparency = if apagada then 0.45 else 0
			end
		end
	end
	self:_piscar()
end

-- Propriedade de transparência do selo (ícone ou emoji).
local function propSelo(selo: GuiObject): string
	return if selo:IsA("ImageLabel") then "ImageTransparency" else "TextTransparency"
end

-- Selo de carga: forte quando a produtora tem caminho até um porto, apagado quando não.
function MapaView.definirCargas(self: MapaView, conectadas: { [string]: boolean })
	for _, e in self.estacoes do
		local selo = e.selo
		if selo then
			e.seloConectado = conectadas[e.id] == true
			if not (e.seloAte and os.clock() < e.seloAte) then
				(selo :: any)[propSelo(selo)] = if e.seloConectado then 0 else 0.65
			end
		end
	end
end

-- Seleciona um trecho; com `linhaId`, contorna também a linha inteira (ao escolher a linha na lista).
function MapaView.selecionar(self: MapaView, trechoId: string?, linhaId: string?)
	self.selecionado = trechoId;
	(self :: any).linhaDestacada = linhaId
	for _, s in self.segmentos do
		self:_estilizar(s)
	end
	self:_layout()
end

-- Nível das estações: bolinha maior e contorno mais grosso a cada nível.
function MapaView.definirNiveis(self: MapaView, niveis: { [string]: number })
	for _, e in self.estacoes do
		e.nivel = niveis[e.id] or 0
		self:_tamanhoEstacao(e)
	end
end

-- Tamanho da bolinha da estação: cresce com o nível e encolhe quando o mapa está afastado,
-- para as cidades não se amontoarem com o país inteiro na tela.
function MapaView._tamanhoEstacao(self: MapaView, e: Estacao): number
	local escala = math.clamp(0.35 + 0.45 * self.zoom, 0.45, 1)
	local tam = (e.tamanho + e.nivel * 1.2) * escala
	e.ponto.Size = UDim2.fromOffset(tam, tam)
	e.traco.Thickness = math.max(1.2, (2.5 + e.nivel * 0.4) * escala)
	e.traco.Color = if e.nivel >= 5 then self.era.cores.accent else self.era.cores.ink
	return tam
end

function MapaView.definirAjuste(self: MapaView, chave: string, valor: boolean)
	if chave == "nomesEstacoes" then
		self.mostrarNomes = valor
	elseif chave == "nomesMapa" then
		self.mostrarRotulos = valor
	elseif chave == "trens" then
		self.mostrarTrens = valor
		for _, t in self.trens do
			for _, c in t.carros do
				c.Visible = valor
			end
			for i, v in t.vagoes do
				v.Visible = valor and i <= t.nVagoes
			end
			t.emoji.Visible = false -- volta no próximo quadro, se o trem estiver levando carga
		end
	end
	self:_layout()
end

-- ---------------------------------------------------------------- trens

local function espessuraLinha(zoom: number): number
	return math.clamp(2 + zoom * 0.9, 3, 10)
end

-- Tamanho do trem em pixels de tela: a altura acompanha a espessura da linha.
local function medidasTrem(zoom: number): (number, number, number, number)
	local altura = espessuraLinha(zoom) + (if zoom < 1 then 2 else 3)
	-- só no Studio, para gravar vídeo: o atributo EscalaTrens no Workspace aumenta os trens
	local escalaGravacao = if RunService:IsStudio() then (tonumber(workspace:GetAttribute("EscalaTrens")) or 1) else 1
	altura *= escalaGravacao
	-- a locomotiva de lado precisa de tamanho para ser reconhecida: nunca menor que 26 px de comprimento
	return altura, math.max(altura * 5.2, 26 * escalaGravacao), altura * 1.45, math.max(1.5, altura * 0.3) -- altura, locomotiva, vagão, folga
end
-- A locomotiva de lado tem a proporção da imagem (256 x 112).
local PROPORCAO_TREM = 256 / 112
-- Inclinação máxima do trem de lado nas subidas e descidas do traçado (em graus).
local COR_OURO_FAIXA = Color3.fromRGB(236, 190, 80)

function MapaView._tamanhoTrens(self: MapaView)
	local altura, loco, vagao = medidasTrem(self.zoom)
	for _, t in self.trens do
		for k, c in t.carros do
			c.Size = if k == 1 then UDim2.fromOffset(loco, loco / PROPORCAO_TREM) else UDim2.fromOffset(vagao, altura * 0.85)
		end
		-- vagão de carga com a mesma altura da locomotiva
		local h = loco / PROPORCAO_TREM
		for _, v in t.vagoes do
			v.Size = UDim2.fromOffset(h * PROPORCAO_VAGAO, h)
		end
	end
end

-- Número entre 0 e 1 fixo para cada texto (o mesmo em toda sessão), para variar os trens sem
-- que eles pulem de lugar quando a frota é redesenhada.
local function sorteio(texto: string): number
	local h = 2166136261
	for i = 1, #texto do
		h = bit32.bxor(h, string.byte(texto, i))
		h = (h * 16777619) % 4294967296
	end
	return (h % 100003) / 100003
end

-- Define os trens de cada linha. Só recria os desenhos quando a frota, a trilha ou a lotação mudam.
function MapaView.definirTrens(self: MapaView, lista: { LinhaTrens })
	local partes = {}
	for _, l in lista do
		table.insert(partes, `{l.id}:{#l.pontos}:{l.n}:{l.situacao}`)
	end
	local assinatura = table.concat(partes, "|") .. tostring(self.pinturas)
	if assinatura == self.assinaturaTrens then
		return
	end
	self.assinaturaTrens = assinatura
	for _, t in self.trens do
		for _, c in t.carros do
			c:Destroy()
		end
		for _, v in t.vagoes do
			v:Destroy()
		end
		t.emoji:Destroy()
	end
	table.clear(self.trens)
	local cores = self.era.cores
	local sprites = (Assets :: any).Trens and (Assets :: any).Trens[self.era.id] or nil
	local corLinha: { [string]: Color3 } = {}
	for _, linha in (self.dados :: any).linhas or {} do
		corLinha[linha.id] = self.era.linhas[linha.cor] or cores.ink
	end
	for _, l in lista do
		if #l.pontos < 2 or l.n <= 0 then
			continue
		end
		local acumulado = { 0 }
		for i = 2, #l.pontos do
			acumulado[i] = acumulado[i - 1] + (l.pontos[i] - l.pontos[i - 1]).Magnitude
		end
		-- segmento desenhado de cada pedaço da trilha (para o trem andar na faixa da linha)
		local segsTrilha: { [number]: any } = {}
		for i = 1, #l.pontos - 1 do
			segsTrilha[i] = self.segPorPontos[chaveSegmento(l.id, l.pontos[i], l.pontos[i + 1])]
		end
		local ids = l.ids or {}
		local function ehEstacao(i: number): boolean
			return l.ids == nil or (ids[i] or "") ~= ""
		end
		-- estação mais perto antes e depois de cada ponto
		local antes, depois = {}, {}
		local ultima = 1
		for i = 1, #l.pontos do
			if ehEstacao(i) then
				ultima = i
			end
			antes[i] = ultima
		end
		local proxima = #l.pontos
		for i = #l.pontos, 1, -1 do
			if ehEstacao(i) then
				proxima = i
			end
			depois[i] = proxima
		end
		-- a duração conta só as estações
		local paradas = 0
		for i = 1, #l.pontos do
			if ehEstacao(i) then
				paradas += 1
			end
		end
		local trilha: Trilha = {
			pontos = l.pontos,
			ids = ids,
			acumulado = acumulado,
			total = acumulado[#acumulado],
			segs = segsTrilha,
			antes = antes,
			depois = depois,
			-- segundos de uma ponta à outra; cada linha um pouco mais rápida ou mais lenta (±12%), para
			-- as linhas do mapa não ficarem no mesmo compasso
			duracao = math.clamp(5 * (paradas - 1), 7, 30) * (0.88 + 0.24 * sorteio(l.id .. "/vel")),
			linha = l.id,
		}
		-- ponto de partida próprio da linha e uma folga diferente para cada trem: sem isso todos os
		-- trens do mapa chegavam nas estações no mesmo instante
		local inicioLinha = sorteio(l.id) * 2
		-- trem lotado: locomotiva vermelha; trem rodando vazio (frota demais): o trem todo apagado
		local transp = if l.situacao == "vazio" then 0.55 else 0
		local visiveis = math.min(l.n, MAX_TRENS_VISIVEIS)
		trilha.nVis = visiveis
		for k = 1, visiveis do
			local carros: { GuiObject } = {}
			for c = 1, 1 + VAGOES do
				if c == 1 and sprites then
					-- locomotiva de lado da era, com as partes na cor da linha (ou toda dourada com o passe)
					local carro = novo("ImageLabel", {
						Name = `trem_{l.id}_{k}`,
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						Image = if self.pinturas then sprites.ouro else sprites.base,
						ImageColor3 = if l.situacao == "lotado" then Color3.fromRGB(255, 150, 140) else Color3.new(1, 1, 1),
						ImageTransparency = transp,
						Visible = self.mostrarTrens,
						ZIndex = Z.trem + 1,
					}, self.conteudo) :: ImageLabel
					novo("ImageLabel", {
						Name = "Cor",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Image = sprites.faixa,
						ImageColor3 = if self.pinturas then COR_OURO_FAIXA
							elseif l.situacao == "lotado" then cores.negative
							else (corLinha[l.id] or cores.ink),
						ImageTransparency = transp,
						ZIndex = Z.trem + 2,
					}, carro)
					table.insert(carros, carro)
					continue
				end
				local carro = novo("Frame", {
					Name = `trem_{l.id}_{k}_{c}`,
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = if c == 1 then (if l.situacao == "lotado" then cores.negative elseif self.pinturas then COR_DOURADA else cores.ink) else cores.panel,
					BackgroundTransparency = transp,
					BorderSizePixel = 0,
					Visible = self.mostrarTrens,
					ZIndex = if c == 1 then Z.trem + 1 else Z.trem,
				}, self.conteudo) :: Frame
				novo("UICorner", { CornerRadius = UDim.new(0, if c == 1 then 3 else 2) }, carro)
				novo("UIStroke", { Color = cores.ink, Thickness = if c == 1 then 1.5 else 1.2, Transparency = transp }, carro)
				table.insert(carros, carro)
			end
			local emoji = novo("Frame", {
				Name = `carga_{l.id}_{k}`,
				AnchorPoint = Vector2.new(0.5, 1),
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				Visible = false,
				ZIndex = Z.rotulo,
			}, self.conteudo) :: Frame
			novo("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 0),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}, emoji)
			-- vagões de carga: criados escondidos, aparecem um a um conforme o trem pega carga
			local vagoes: { ImageLabel } = {}
			if sprites and sprites.vagao then
				for v = 1, MAX_VAGOES do
					local vag = novo("ImageLabel", {
						Name = `vagao_{l.id}_{k}_{v}`,
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						Image = if self.pinturas then sprites.vagaoOuro else sprites.vagao,
						ImageTransparency = transp,
						Visible = false,
						ZIndex = Z.trem,
					}, self.conteudo) :: ImageLabel
					novo("ImageLabel", {
						Name = "Cor",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Image = sprites.vagaoFaixa,
						ImageColor3 = if self.pinturas then COR_OURO_FAIXA else (corLinha[l.id] or cores.ink),
						ImageTransparency = transp,
						ZIndex = Z.trem + 1,
					}, vag)
					table.insert(vagoes, vag)
				end
			end
			local espaco = 2 / visiveis
			local fase = inicioLinha + (k - 1) * espaco + (sorteio(l.id .. "/" .. k) - 0.5) * espaco * 0.5
			table.insert(self.trens, {
				carros = carros,
				vagoes = vagoes,
				nVagoes = 0,
				transp = transp,
				era = self.era.id,
				proximoEfeito = 0,
				emoji = emoji,
				trilha = trilha,
				fase = fase,
			})
		end
	end
	self:_tamanhoTrens()
	self:_moverTrens()
end

-- Ponto da trilha a uma distância d do começo, em pixels do conteúdo, já na faixa da linha.
-- Devolve também o índice do pedaço e a direção dele (do começo para o fim da trilha).
local function pontoNaTrilha(tr: Trilha, d: number, z: number, faixa: number): (Vector2, number, Vector2)
	d = math.clamp(d, 0, tr.total)
	local i = 1
	while i < #tr.pontos - 1 and tr.acumulado[i + 1] < d do
		i += 1
	end
	local a, b = tr.pontos[i], tr.pontos[i + 1]
	local comprimento = tr.acumulado[i + 1] - tr.acumulado[i]
	local u = if comprimento > 0 then (d - tr.acumulado[i]) / comprimento else 0
	local p = a:Lerp(b, u) * z
	local seg = tr.segs[i]
	if seg and seg.faixa ~= 0 then
		local us = if (seg.a - a).Magnitude > 0.01 then 1 - u else u -- pedaço desenhado no sentido contrário
		p += seg.mA:Lerp(seg.mB, us) * (seg.faixa * faixa)
	end
	local dir = b - a
	return p, i, if dir.Magnitude > 0 then dir.Unit else Vector2.new(1, 0)
end

-- Chamado a cada quadro: cada trem vai e volta pela trilha da linha, mais devagar perto das pontas.
-- Mão dupla: quem vai anda de um lado da linha e quem volta, do outro, para os trens se cruzarem
-- sem um sumir embaixo do outro. Os vagões seguem a locomotiva pela curva.
function MapaView._moverTrens(self: MapaView)
	if not self.mostrarTrens or #self.trens == 0 then
		return
	end
	local z = self.zoom
	local faixa = larguraFaixa(z, (self :: any).faixasSeparadas)
	local altura, loco, vagao, folga = medidasTrem(z)
	local lado = altura * 0.45
	local tamanhoEmoji = math.clamp(altura * 1.7, 10, 17)
	local agora = os.clock()
	-- parte do mapa que aparece na tela (em unidades do mapa, com folga): trens cuja trilha inteira
	-- fica fora dela não têm o desenho atualizado (é o que mais pesa com o mapa cheio e zoom alto)
	local camera = workspace.CurrentCamera
	local vista = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local origemTela = self.conteudo.AbsolutePosition
	local folgaVista = 80 / z
	local vMin = -origemTela / z - Vector2.new(folgaVista, folgaVista)
	local vMax = (vista - origemTela) / z + Vector2.new(folgaVista, folgaVista)
	for _, t in self.trens do
		local tr = t.trilha
		local tra = tr :: any
		if not tra.bbMin then
			local mn, mx = tr.pontos[1], tr.pontos[1]
			for _, pt in tr.pontos do
				mn, mx = mn:Min(pt), mx:Max(pt)
			end
			tra.bbMin, tra.bbMax = mn, mx
		end
		local foraDaTela = tra.bbMax.X < vMin.X or tra.bbMax.Y < vMin.Y or tra.bbMin.X > vMax.X or tra.bbMin.Y > vMax.Y
		local u = (agora / tr.duracao + t.fase) % 2
		local voltando = u > 1
		if voltando then
			u = 2 - u
		end
		u = u * u * (3 - 2 * u)
		-- o trem ocupa [inicio, inicio + comprimento] da trilha; a locomotiva vai na ponta da frente
		local comprimento = loco / z
		local escala = if comprimento > tr.total * 0.8 then tr.total * 0.8 / comprimento else 1
		comprimento *= escala
		local inicio = u * (tr.total - comprimento)
		local sentido = if voltando then -1 else 1
		local frente = if voltando then inicio else inicio + comprimento
		local ta = t :: any
		if foraDaTela and not ta.foraDaTela then
			-- tira o desenho de vista uma vez: com o zoom mudando, a posição antiga cairia no meio do mapa
			ta.foraDaTela = true
			local longe = UDim2.fromOffset(-100000, -100000)
			for _, c in t.carros do
				c.Position = longe
			end
			for _, v in t.vagoes do
				v.Position = longe
			end
			t.emoji.Position = longe
		elseif not foraDaTela then
			ta.foraDaTela = false
		end
		if foraDaTela then
			-- só acompanha em que trecho o trem está (cargas e o +dinheiro na chegada)
			local _, iF = pontoNaTrilha(tr, frente - sentido * comprimento / 2, z, faixa)
			local de = tr.ids[if voltando then tr.depois[iF + 1] else tr.antes[iF]] or ""
			local para = tr.ids[if voltando then tr.antes[iF] else tr.depois[iF + 1]] or ""
			local aresta = `{de}>{para}`
			if aresta ~= t.aresta then
				self:_trocarAresta(t, aresta, de, voltando, agora)
			end
			continue
		end
		local d = frente
		local iFrente = 1
		-- a locomotiva (e os carros simples, sem desenho) e depois os vagões de carga engatados; o
		-- comprimento acima não conta os vagões: a locomotiva não dá um pulo quando um vagão engata
		local nCarros = #t.carros
		local hLoco = loco / PROPORCAO_TREM
		local pLoco, dirLoco, rotLoco, esqLoco = Vector2.zero, Vector2.new(1, 0), 0, false
		for k = 1, nCarros + t.nVagoes do
			local carro: GuiObject = if k <= nCarros then t.carros[k] else t.vagoes[k - nCarros]
			local ehVagao = k > nCarros
			local tam = (if k == 1 then loco elseif ehVagao then hLoco * PROPORCAO_VAGAO else vagao) / z * escala
			if k > 1 then
				d -= sentido * (folga / z * escala)
			end
			local centro = d - sentido * tam / 2
			local p, i, dir = pontoNaTrilha(tr, centro, z, faixa)
			p += Vector2.new(-dir.Y, dir.X) * (sentido * lado)
			if k == 1 then
				iFrente = i
				-- a carga vai em cima da locomotiva
				local mostrar = (t.textoCarga or "") ~= "" and z >= ZOOM_EMOJI
				t.emoji.Visible = mostrar
				if mostrar then
					t.emoji.Position = UDim2.fromOffset(p.X, p.Y - hLoco * 0.55 - 1)
					local tamIcone = math.round(tamanhoEmoji * 1.25)
					if t.tamIcone ~= tamIcone then
						t.tamIcone = tamIcone
						for _, c in t.emoji:GetChildren() do
							if c:IsA("ImageLabel") then
								c.Size = UDim2.fromOffset(tamIcone, tamIcone)
							elseif c:IsA("TextLabel") then
								c.TextSize = tamanhoEmoji
							end
						end
					end
				end
			end
			carro.Position = UDim2.fromOffset(p.X, p.Y)
			if carro:IsA("ImageLabel") then
				-- de lado: a frente aponta para onde o trem anda; indo para a esquerda a imagem é espelhada
				-- (rodas para baixo) e o carro fica alinhado com o traçado em qualquer inclinação
				local mov = dir * sentido
				local esquerda = mov.X < 0
				local ang = math.deg(math.atan2(mov.Y, math.abs(mov.X)))
				carro.Rotation = if esquerda then -ang else ang
				local largura = if ehVagao then 192 else 256
				local espelho = if esquerda then Vector2.new(largura, 0) else Vector2.zero
				local tamanho = if esquerda then Vector2.new(-largura, 112) else Vector2.new(largura, 112)
				if carro.ImageRectSize ~= tamanho then
					carro.ImageRectOffset = espelho
					carro.ImageRectSize = tamanho
					local camada = carro:FindFirstChild("Cor") :: ImageLabel?
					if camada then
						camada.ImageRectOffset = espelho
						camada.ImageRectSize = tamanho
					end
				end
				if k == 1 then
					pLoco, dirLoco, rotLoco, esqLoco = p, mov, carro.Rotation, esquerda
				end
			else
				carro.Rotation = math.deg(math.atan2(dir.Y, dir.X))
			end
			d -= sentido * tam
		end
		-- fumaça, escapamento e faíscas saem da locomotiva
		if z >= ZOOM_EFEITOS and agora >= t.proximoEfeito and t.transp == 0 and t.carros[1]:IsA("ImageLabel") then
			self:_efeitoTrem(t, pLoco, dirLoco, rotLoco, esqLoco, loco, hLoco, agora)
		end
		-- trecho (entre estações) em que a locomotiva está, no sentido em que anda
		local de = tr.ids[if voltando then tr.depois[iFrente + 1] else tr.antes[iFrente]] or ""
		local para = tr.ids[if voltando then tr.antes[iFrente] else tr.depois[iFrente + 1]] or ""
		local aresta = `{de}>{para}`
		if aresta ~= t.aresta then
			self:_trocarAresta(t, aresta, de, voltando, agora)
		end
	end
end

-- Mostra a carga do trem como emoji em cima dele (vazio: sem emoji). Cada produtora que já embarcou
-- carga soma um emoji: duas cidades de café = ☕☕; de 4 para cima vira ☕×4.
function MapaView._mostrarCarga(self: MapaView, t: Trem)
	local ordem: { string } = {}
	local quantos: { [string]: number } = {}
	for _, c in t.carga or {} do
		if not quantos[c] then
			table.insert(ordem, c)
		end
		quantos[c] = (quantos[c] or 0) + 1
	end
	local partes = {}
	for _, filho in t.emoji:GetChildren() do
		if filho:IsA("GuiObject") then
			filho:Destroy()
		end
	end
	local tam = t.tamIcone or 18
	local ordemIcone = 0
	local function icone(c: string)
		ordemIcone += 1
		local img = (Assets :: any).Cargas and (Assets :: any).Cargas[c]
		if img then
			novo("ImageLabel", {
				LayoutOrder = ordemIcone,
				Size = UDim2.fromOffset(tam, tam),
				BackgroundTransparency = 1,
				Image = img,
				ZIndex = Z.rotulo,
			}, t.emoji)
		else
			novo("TextLabel", {
				LayoutOrder = ordemIcone,
				AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.fromOffset(0, 0),
				BackgroundTransparency = 1,
				Text = (self.frete.emojis :: any)[c] or "",
				TextSize = math.round(tam * 0.8),
				ZIndex = Z.rotulo,
			}, t.emoji)
		end
	end
	for _, c in ordem do
		local emoji = (self.frete.emojis :: any)[c] or ""
		local n = quantos[c]
		table.insert(partes, if n <= 3 then string.rep(emoji, n) else `{emoji}×{n}`)
		-- até 3 ícones iguais lado a lado; de 4 para cima, um ícone e "×4"
		for _ = 1, math.min(n, if n <= 3 then 3 else 1) do
			icone(c)
		end
		if n > 3 then
			ordemIcone += 1
			local lbl = novo("TextLabel", {
				LayoutOrder = ordemIcone,
				AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.fromOffset(0, 0),
				BackgroundTransparency = 1,
				Text = `×{n}`,
				FontFace = self.era.fontes.display,
				TextSize = math.round(tam * 0.75),
				TextColor3 = self.era.cores.ink,
				ZIndex = Z.rotulo,
			}, t.emoji) :: TextLabel
			novo("UIStroke", { Color = self.era.cores.panel, Thickness = 1.5 }, lbl)
		end
	end
	t.textoCarga = table.concat(partes, " ")
end

-- A carga embarcou num trem: o selo da produtora some por uns segundos e volta.
function MapaView._esconderSelo(self: MapaView, id: string, agora: number)
	for _, e in self.estacoes do
		if e.id == id and e.selo then
			e.seloAte = agora + SELO_SUMIDO
			local selo = e.selo :: GuiObject
			(selo :: any)[propSelo(selo)] = 1
			task.delay(SELO_SUMIDO, function()
				if selo.Parent and e.seloAte and os.clock() >= e.seloAte - 0.05 then
					e.seloAte = nil
					TweenService:Create(selo, TweenInfo.new(0.4), { [propSelo(selo)] = if e.seloConectado then 0 else 0.65 }):Play()
				end
			end)
			return
		end
	end
end

-- A locomotiva entrou num trecho novo, saindo da estação "de". Voltando para o começo da linha, o trem
-- pega a carga de cada produtora por onde passa (o selo dela some e o emoji vai para cima do trem, somando
-- com o que já leva); ao dar meia-volta na cidade onde a linha começa, entrega tudo e sobe o frete.
function MapaView._trocarAresta(self: MapaView, t: Trem, aresta: string, de: string, voltando: boolean, agora: number)
	local anterior = t.aresta
	t.aresta = aresta
	if not anterior then
		return -- primeiro quadro do trem: começa vazio
	end
	if voltando then
		local coleta = self.frete.coletas[de]
		if coleta then
			t.carga = t.carga or {}
			table.insert(t.carga :: { string }, coleta.carga)
			t.valor = (t.valor or 0) + coleta.valor
			self:_esconderSelo(de, agora)
			self:_mostrarCarga(t)
			self:_engatarVagoes(t)
			if t.emoji.Visible then
				-- a carga "pula" para cima do trem
				for _, c in t.emoji:GetChildren() do
					if c:IsA("ImageLabel") then
						c.ImageTransparency = 1
						TweenService:Create(c, TweenInfo.new(0.35), { ImageTransparency = 0 }):Play()
					end
				end
			end
		end
	elseif t.carga and #t.carga > 0 then
		if de == t.trilha.ids[1] then
			self:_avisoMapa(de, `{t.textoCarga or ""} +{self.frete.formatar(t.valor or 0)}`, self.era.cores.positive, 19, agora)
		end
		t.carga, t.valor = nil, nil
		self:_mostrarCarga(t)
		self:_engatarVagoes(t)
		return
	end
	-- começo de jogo: o trem que chega numa ponta da linha "traz" o dinheiro da viagem (o que a linha
	-- rende no tempo de uma viagem, dividido pelos trens): o jogador vê que trem chegando é dinheiro
	local ids = t.trilha.ids
	if self.moedas and (de == ids[1] or de == ids[#ids]) then
		local renda = self.rendaLinha[t.trilha.linha or ""] or 0
		local valor = renda * t.trilha.duracao / math.max(t.trilha.nVis or 1, 1)
		if valor > 0 then
			self:_avisoMapa(de, `+{self.frete.formatar(valor)}`, self.era.cores.positive, 18, agora)
		end
	end
end

-- Quanto cada linha rende por segundo (para o dinheiro que sobe quando o trem chega) e se mostra.
function MapaView.definirRendas(self: MapaView, rendas: { [string]: number }, ligado: boolean)
	self.rendaLinha = rendas
	self.moedas = ligado
end

-- Etiquetas de meta no mapa: preço que enche conforme o dinheiro entra; cheia, fica verde e pulsa.
-- Tocar numa etiqueta dispara aoMeta(id). Reaproveita as etiquetas que continuam (as animações seguem).
function MapaView.definirMetas(self: MapaView, lista: { Meta }, dinheiro: number)
	(self :: any).dinheiroAtual = dinheiro
	local cores = self.era.cores
	local fontes = self.era.fontes
	local vivas: { [string]: boolean } = {}
	for _, m in lista do
		vivas[m.id] = true
		local item = self.metas[m.id]
		if not item then
			local botao = novo("TextButton", {
				Name = "meta_" .. m.id,
				AnchorPoint = Vector2.new(0.5, 1),
				BackgroundColor3 = cores.panel,
				AutoButtonColor = false,
				Text = "",
				ZIndex = Z.rotulo + 3,
			}, self.conteudo) :: TextButton
			novo("UICorner", { CornerRadius = UDim.new(0, 8) }, botao)
			local borda = novo("UIStroke", { Color = cores.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, botao) :: UIStroke
			local encher = novo("Frame", {
				Name = "Encher",
				Size = UDim2.fromScale(0, 1),
				BackgroundColor3 = cores.accent,
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
				ZIndex = Z.rotulo + 4,
			}, botao) :: Frame
			novo("UICorner", { CornerRadius = UDim.new(0, 8) }, encher)
			local texto = novo("TextLabel", {
				Name = "Texto",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				FontFace = fontes.display,
				TextSize = 15,
				TextColor3 = cores.ink,
				ZIndex = Z.rotulo + 5,
			}, botao) :: TextLabel
			local escala = novo("UIScale", {}, botao) :: UIScale
			local mao = novo("TextLabel", {
				Name = "Mao",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 1, 2),
				Size = UDim2.fromOffset(36, 36),
				BackgroundTransparency = 1,
				Text = "👆",
				TextSize = 30,
				ZIndex = Z.rotulo + 6,
				Visible = false,
			}, botao) :: TextLabel
			TweenService:Create(mao, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.new(0.5, 0, 1, 12) }):Play()
			local id = m.id
			botao.Activated:Connect(function()
				self.aoMeta:Fire(id)
			end)
			item = { botao = botao, borda = borda, encher = encher, texto = texto, escala = escala, mao = mao, pulso = nil :: Tween?, meta = m }
			self.metas[m.id] = item
		end
		item.meta = m
		item.texto.Text = m.texto
		local largura = math.max(if (utf8.len(m.texto) or #m.texto) <= 3 then 48 else 70, (utf8.len(m.texto) or #m.texto) * 9 + 22)
		item.botao.Size = UDim2.fromOffset(largura, 28)
		local frac = if m.custo > 0 then math.clamp(dinheiro / m.custo, 0, 1) else 1
		item.encher.Size = UDim2.fromScale(frac, 1)
		local pode = frac >= 1
		item.botao.BackgroundColor3 = if pode then cores.positive else cores.panel
		item.texto.TextColor3 = if pode then Color3.new(1, 1, 1) else cores.ink
		item.encher.Visible = not pode
		item.borda.Color = if pode then cores.positive else cores.ink
		if pode and not item.pulso then
			item.pulso = TweenService:Create(item.escala, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.15 })
			item.pulso:Play()
		elseif not pode and item.pulso then
			item.pulso:Cancel()
			item.pulso = nil
			item.escala.Scale = 1
		end
		item.mao.Visible = m.mao == true
	end
	for id, item in self.metas do
		if not vivas[id] then
			item.botao:Destroy()
			self.metas[id] = nil
		end
	end
	self:_layoutMetas()
end

-- Cidade em destaque: a bolinha cresce e diminui (hora de melhorar a estação). nil = nenhuma.
function MapaView.pulsarEstacao(self: MapaView, id: string?)
	local eu = self :: any
	if eu.estacaoPulsando == id then
		return
	end
	if eu.pulsoEstacao then
		eu.pulsoEstacao.tween:Cancel()
		eu.pulsoEstacao.escala:Destroy()
		eu.pulsoEstacao = nil
	end
	eu.estacaoPulsando = id
	if not id then
		return
	end
	for _, e in self.estacoes do
		if e.id == id then
			local escala = novo("UIScale", { Name = "Pulso" }, e.ponto) :: UIScale
			local tween = TweenService:Create(escala, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.9 })
			tween:Play()
			eu.pulsoEstacao = { escala = escala, tween = tween }
			return
		end
	end
end

function MapaView._layoutMetas(self: MapaView)
	local z = self.zoom
	for _, item in self.metas do
		local p = item.meta.pos * z
		item.botao.Position = UDim2.fromOffset(math.round(p.X), math.round(p.Y - 8))
	end
end

-- Um vagão de carga para cada produtora que já embarcou carga (até MAX_VAGOES); o vagão novo aparece
-- aos poucos, como se engatasse. Sem carga (entregou), o trem volta a ser só a locomotiva.
function MapaView._engatarVagoes(self: MapaView, t: Trem)
	local n = math.min(if t.carga then #t.carga else 0, #t.vagoes)
	local antes = t.nVagoes
	t.nVagoes = n
	for i, v in t.vagoes do
		local mostrar = self.mostrarTrens and i <= n
		v.Visible = mostrar
		if mostrar and i > antes then
			local camada = v:FindFirstChild("Cor") :: ImageLabel?
			v.ImageTransparency = 1
			TweenService:Create(v, TweenInfo.new(0.4), { ImageTransparency = t.transp }):Play()
			if camada then
				camada.ImageTransparency = 1
				TweenService:Create(camada, TweenInfo.new(0.4), { ImageTransparency = t.transp }):Play()
			end
		end
	end
end

-- Pontos de onde saem os efeitos, na imagem da locomotiva (0 a 1, frente para a direita), e de quanto
-- em quanto tempo (segundos, mínimo e máximo).
local EFEITO_ERA = {
	vapor = { x = 174 / 256, y = 12 / 112, cada = { 0.16, 0.26 } }, -- fumaça da chaminé
	diesel = { x = 100 / 256, y = 18 / 112, cada = { 0.45, 0.7 } }, -- escapamento no teto
	eletrico = { x = 128 / 256, y = 10 / 112, cada = { 0.5, 1.6 } }, -- faísca no pantógrafo
	alta = { x = 0.02, y = 66 / 112, cada = { 0.12, 0.2 } }, -- rastro de velocidade atrás
}

-- Solta um efeito da locomotiva: p (centro), mov (para onde anda), rot (graus), h (altura na tela).
function MapaView._efeitoTrem(self: MapaView, t: Trem, p: Vector2, mov: Vector2, rot: number, esquerda: boolean, comp: number, h: number, agora: number)
	local cfg = EFEITO_ERA[t.era]
	if not cfg then
		t.proximoEfeito = math.huge
		return
	end
	t.proximoEfeito = agora + cfg.cada[1] + math.random() * (cfg.cada[2] - cfg.cada[1])
	local eu = self :: any
	if (eu.nEfeitos or 0) >= MAX_EFEITOS or os.clock() - (eu._zoomMudouEm or 0) < 0.3 then
		return
	end
	-- ponto do desenho na tela (espelhado indo para a esquerda, girado com o trem)
	local ox, oy = (cfg.x - 0.5) * comp, (cfg.y - 0.5) * h
	if esquerda then
		ox = -ox
	end
	local r = math.rad(rot)
	local origem = p + Vector2.new(ox * math.cos(r) - oy * math.sin(r), ox * math.sin(r) + oy * math.cos(r))
	-- só os trens que aparecem na tela: os de fora gastariam o limite de efeitos à toa
	local naTela = self.conteudo.AbsolutePosition + origem
	local camera = workspace.CurrentCamera
	local vista = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	if naTela.X < -40 or naTela.Y < -40 or naTela.X > vista.X + 40 or naTela.Y > vista.Y + 40 then
		return
	end
	local atras = -mov
	local function particula(props: { [string]: any }, alvo: { [string]: any }, duracao: number, estilo: Enum.EasingStyle?)
		eu.nEfeitos = (eu.nEfeitos or 0) + 1
		local f = novo("Frame", props, self.conteudo) :: Frame
		eu._temporarios = eu._temporarios or {}
		eu._temporarios[f] = true
		local tw = TweenService:Create(f, TweenInfo.new(duracao, estilo or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), alvo)
		tw.Completed:Once(function()
			if eu._temporarios[f] then
				eu._temporarios[f] = nil
				eu.nEfeitos -= 1
			end
			f:Destroy()
		end)
		tw:Play()
		return f
	end
	if t.era == "vapor" or t.era == "diesel" then
		local vapor = t.era == "vapor"
		local t0 = h * (if vapor then 0.32 else 0.3)
		local t1 = h * (if vapor then 1.15 else 0.85)
		local subida = h * (if vapor then 1.7 else 0.9)
		local fim = origem + atras * h * (if vapor then 1.3 else 0.7) + Vector2.new((math.random() - 0.5) * h * 0.4, -subida)
		-- cinza claro com contorno suave: branco puro sumia no mapa de papel da era do vapor
		local cinza = if vapor then 190 + math.random(0, 30) else 70 + math.random(0, 25)
		local f = particula({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(origem.X, origem.Y),
			Size = UDim2.fromOffset(t0, t0),
			BackgroundColor3 = Color3.fromRGB(cinza, cinza, cinza + (if vapor then 0 else 4)),
			BackgroundTransparency = if vapor then 0.15 else 0.2,
			BorderSizePixel = 0,
			ZIndex = Z.trem + 3,
		}, {
			Position = UDim2.fromOffset(fim.X, fim.Y),
			Size = UDim2.fromOffset(t1, t1),
			BackgroundTransparency = 1,
		}, if vapor then 1.1 else 0.8)
		novo("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
		if vapor then
			local borda = novo("UIStroke", { Color = Color3.fromRGB(110, 100, 90), Thickness = 1, Transparency = 0.45 }, f)
			TweenService:Create(borda, TweenInfo.new(1.1), { Transparency = 1 }):Play()
		end
	elseif t.era == "eletrico" then
		-- faísca: um ponto claro que pisca e duas fagulhas que saltam
		local tam = math.max(2, h * 0.28)
		local f = particula({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(origem.X, origem.Y),
			Size = UDim2.fromOffset(tam, tam),
			BackgroundColor3 = Color3.fromRGB(255, 250, 200),
			BorderSizePixel = 0,
			ZIndex = Z.trem + 3,
		}, { Size = UDim2.fromOffset(tam * 2.2, tam * 2.2), BackgroundTransparency = 1 }, 0.18)
		novo("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
		novo("UIStroke", { Color = Color3.fromRGB(140, 210, 255), Thickness = 1 }, f)
		for _ = 1, 2 do
			local alvo = origem + Vector2.new((math.random() - 0.5) * h * 1.6, -math.random() * h * 0.9)
			local g = particula({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(origem.X, origem.Y),
				Size = UDim2.fromOffset(math.max(1.5, h * 0.12), math.max(1.5, h * 0.12)),
				BackgroundColor3 = Color3.fromRGB(255, 220, 120),
				BorderSizePixel = 0,
				ZIndex = Z.trem + 3,
			}, { Position = UDim2.fromOffset(alvo.X, alvo.Y), BackgroundTransparency = 1 }, 0.3)
			novo("UICorner", { CornerRadius = UDim.new(1, 0) }, g)
		end
	else
		-- alta velocidade: um risco claro que fica para trás e some
		local largura = h * (1.2 + math.random() * 0.8)
		local desvio = (math.random() - 0.5) * h * 0.6
		local lateral = Vector2.new(-mov.Y, mov.X) * desvio
		local inicio = origem + lateral + atras * largura * 0.5
		local fim = inicio + atras * h * 2.2
		local ang = math.deg(math.atan2(mov.Y, mov.X))
		particula({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(inicio.X, inicio.Y),
			Size = UDim2.fromOffset(largura, math.max(1, h * 0.08)),
			Rotation = ang,
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			ZIndex = Z.trem,
		}, { Position = UDim2.fromOffset(fim.X, fim.Y), BackgroundTransparency = 1 }, 0.4, Enum.EasingStyle.Linear)
	end
end

-- Frete atual (ver o tipo Frete). A carga que já está nos trens segue até o destino.
function MapaView.definirFrete(self: MapaView, frete: Frete)
	self.frete = frete
end

-- Aviso que sobe de uma estação e some (frete pago no porto, carga embarcada na produtora).
-- Só com o mapa perto o bastante, com a estação na tela, e no máximo um a cada tantos segundos por estação.
function MapaView._avisoMapa(self: MapaView, id: string, texto: string, cor: Color3, tamanho: number, agora: number)
	if not self.mostrarTrens or self.zoom < ZOOM_AVISO then
		return
	end
	if agora - (self.ultimoAviso[id] or -math.huge) < INTERVALO_AVISO then
		return
	end
	local pos: Vector2? = nil
	for _, e in self.estacoes do
		if e.id == id then
			pos = e.pos
			break
		end
	end
	if not pos then
		return
	end
	local p = pos * self.zoom
	local naTela = p + self.pan
	local tela = self.raiz.AbsoluteSize
	if naTela.X < -40 or naTela.Y < -40 or naTela.X > tela.X + 40 or naTela.Y > tela.Y + 40 then
		return
	end
	-- o aviso sobe de p.Y - 14 até p.Y - 56: procura uma coluna (acima, um pouco à esquerda ou à
	-- direita) cujo caminho todo não passe por cima de nome de cidade nem de outro aviso; sem lugar, não aparece
	local eu = self :: any
	local w = (utf8.len(texto) or #texto) * tamanho * 0.55 + 6
	local h = tamanho + 4
	local ocupados = if eu.ocupadosZoom == self.zoom then eu.ocupados or {} else {}
	eu.avisosAtivos = eu.avisosAtivos or {}
	local function livre(r: { number }): boolean
		for _, lista in { ocupados, eu.avisosAtivos } do
			for _, o in lista do
				if r[1] < o[3] and r[3] > o[1] and r[2] < o[4] and r[4] > o[2] then
					return false
				end
			end
		end
		return true
	end
	local cx: number? = nil
	local rect: { number }? = nil
	for _, dx in { 0, -w * 0.45, w * 0.45 } do
		local r = { p.X + dx - w / 2, p.Y - 56 - h, p.X + dx + w / 2, p.Y - 14 }
		if livre(r) then
			cx, rect = p.X + dx, r
			break
		end
	end
	if not cx or not rect then
		return
	end
	table.insert(eu.avisosAtivos, rect)
	task.delay(2.1, function()
		local i = table.find(eu.avisosAtivos, rect)
		if i then
			table.remove(eu.avisosAtivos, i)
		end
	end)
	self.ultimoAviso[id] = agora
	local cores = self.era.cores
	local lbl = novo("TextLabel", {
		Name = "aviso_" .. id,
		AnchorPoint = Vector2.new(0.5, 1),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Position = UDim2.fromOffset(cx, p.Y - 14),
		BackgroundTransparency = 1,
		Text = texto,
		FontFace = self.era.fontes.display,
		TextSize = tamanho,
		TextColor3 = cor,
		ZIndex = Z.rotulo + 1,
	}, self.conteudo) :: TextLabel
	eu._temporarios = eu._temporarios or {}
	eu._temporarios[lbl] = true
	local contorno = novo("UIStroke", { Color = cores.panel, Thickness = 2.5 }, lbl) :: UIStroke
	-- sobe o tempo todo; fica nítido na primeira metade e some na segunda
	TweenService:Create(lbl, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(cx, p.Y - 56) }):Play()
	local sumir = TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1)
	TweenService:Create(lbl, sumir, { TextTransparency = 1 }):Play()
	TweenService:Create(contorno, sumir, { Transparency = 1 }):Play()
	task.delay(2.1, function()
		eu._temporarios[lbl] = nil
		lbl:Destroy()
	end)
end

-- Estação mais perto de um ponto do mapa, dentro de um raio em pixels de TELA.
function MapaView.estacaoProxima(self: MapaView, ponto: Vector2, raioTela: number): string?
	local melhor, melhorDist = nil, raioTela / self.zoom
	for _, e in self.estacoes do
		if not e.ponto.Visible then
			continue -- escondida no zoom longe
		end
		local d = (e.pos - ponto).Magnitude
		if d < melhorDist then
			melhor, melhorDist = e.id, d
		end
	end
	return melhor
end

-- Trecho mais perto de um ponto do mapa, dentro de um raio em pixels de TELA.
function MapaView.trechoProximo(self: MapaView, ponto: Vector2, raioTela: number): string?
	local melhor, melhorDist = nil, raioTela / self.zoom
	for _, s in self.segmentos do
		local ab = s.b - s.a
		local t = math.clamp((ponto - s.a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local d = (s.a + ab * t - ponto).Magnitude
		if d < melhorDist then
			melhor, melhorDist = s.id, d
		end
	end
	return melhor
end

function MapaView.telaParaMapa(self: MapaView, pontoTela: Vector2): Vector2
	return (pontoTela - self.raiz.AbsolutePosition - self.pan) / self.zoom
end

-- ---------------------------------------------------------------- câmera

function MapaView._atualizarZoomMin(self: MapaView)
	local tela = self.raiz.AbsoluteSize
	if tela.X <= 0 or tela.Y <= 0 then
		return
	end
	self.zoomMin = math.min(tela.X / self.largura, tela.Y / self.altura)
end

-- folgaIni/folgaFim: faixas da tela cobertas pela interface (barra de cima, barra de baixo). A câmera
-- pode passar da borda do mapa por essas faixas, senão as cidades da borda ficavam presas debaixo delas.
local function limitarEixo(pan: number, tamanhoMapa: number, tela: number, folgaIni: number?, folgaFim: number?): number
	local a, f = folgaIni or 0, folgaFim or 0
	if tamanhoMapa <= tela - a - f then
		return a + (tela - a - f - tamanhoMapa) / 2
	end
	return math.clamp(pan, tela - tamanhoMapa - f, a)
end

-- Altura (em pixels da tela do mapa) das barras de cima e de baixo; reaplica a câmera.
function MapaView.definirFolgas(self: MapaView, topo: number, base: number)
	local eu = self :: any
	eu.folgaTopo, eu.folgaBase = math.max(0, topo), math.max(0, base)
	if self.zoom > 0 then
		self:definirCamera(self.zoom, self.pan)
	end
end

function MapaView.definirCamera(self: MapaView, zoom: number, pan: Vector2)
	local tela = self.raiz.AbsoluteSize
	zoom = math.clamp(zoom, self.zoomMin, self.zoomMax)
	local mudouZoom = zoom ~= self.zoom
	self.zoom = zoom
	self.pan = Vector2.new(
		limitarEixo(pan.X, self.largura * zoom, tela.X),
		limitarEixo(pan.Y, self.altura * zoom, tela.Y, (self :: any).folgaTopo, (self :: any).folgaBase)
	)
	self.conteudo.Position = UDim2.fromOffset(math.round(self.pan.X), math.round(self.pan.Y))
	if mudouZoom then
		-- fumaça, faíscas, rastros e avisos "+$" ficam em pixels do zoom antigo: fora do lugar no
		-- zoom novo (riscos soltos pelo mapa). Some com eles e segura os novos até o zoom parar.
		local eu = self :: any
		eu._zoomMudouEm = os.clock()
		if eu._temporarios then
			for f in eu._temporarios do
				f:Destroy()
			end
			table.clear(eu._temporarios)
		end
		eu.nEfeitos = 0
		if eu.avisosAtivos then
			table.clear(eu.avisosAtivos)
		end
		self:_layout()
		self:_layoutMetas()
		-- os trens se reposicionam junto com as linhas; esperar o próximo quadro deixava os trens
		-- um quadro na escala antiga, fora dos trilhos, a cada passo de zoom
		self:_moverTrens()
	end
	self:_recortar()
	self.aoMudarCamera:Fire(self.zoom)
end

-- Aplica um fator de zoom mantendo fixo o ponto da tela informado (cursor ou centro da pinça).
-- Vários passos de zoom no mesmo quadro (rodinha rápida, touchpad, pinça) viram um só: o mapa é
-- redesenhado uma vez por quadro, no zoom final.
function MapaView.zoomEm(self: MapaView, novoZoom: number, pontoTela: Vector2)
	local eu = self :: any
	eu._zoomAlvo = math.clamp(novoZoom, self.zoomMin, self.zoomMax)
	eu._zoomPonto = pontoTela
	if eu._zoomAgendado then
		return
	end
	eu._zoomAgendado = true
	RunService.RenderStepped:Once(function()
		eu._zoomAgendado = false
		local alvo, ponto = eu._zoomAlvo, eu._zoomPonto
		eu._zoomAlvo = nil
		if not alvo or self.raiz.Parent == nil then
			return
		end
		local local_ = ponto - self.raiz.AbsolutePosition
		local noMapa = (local_ - self.pan) / self.zoom
		self:definirCamera(alvo, local_ - noMapa * alvo)
	end)
end

-- Enquadra uma caixa do mapa (em pixels do mapa) com uma margem.
function MapaView.focar(self: MapaView, min: Vector2, max: Vector2, margem: number?)
	local m = margem or 60
	self.foco = { min = min, max = max, margem = m }
	local tela = self.raiz.AbsoluteSize
	local tam = max - min
	local zoom = math.min((tela.X - m * 2) / math.max(tam.X, 1), (tela.Y - m * 2) / math.max(tam.Y, 1))
	zoom = math.clamp(zoom, self.zoomMin, self.zoomMax)
	local centro = (min + max) / 2
	self.zoom = -1 -- força relayout
	self:definirCamera(zoom, tela / 2 - centro * zoom)
end

-- Igual ao focar, mas a câmera vai até lá devagar (zoom em progressão geométrica, centro em linha
-- reta). Usado na abertura do mapa do jogador novo: do primeiro trilho, bem de perto, até a região.
function MapaView.animarPara(self: MapaView, min: Vector2, max: Vector2, margem: number?, duracao: number?)
	local m = margem or 60
	local tela = self.raiz.AbsoluteSize
	local tam = max - min
	local zAlvo = math.clamp(math.min((tela.X - m * 2) / math.max(tam.X, 1), (tela.Y - m * 2) / math.max(tam.Y, 1)), self.zoomMin, self.zoomMax)
	local cAlvo = (min + max) / 2
	local z0 = self.zoom
	local c0 = (tela / 2 - self.pan) / z0
	local dur = duracao or 3
	local marca = os.clock()
	local eu = self :: any
	eu._animacao = marca
	self.foco = { min = min, max = max, margem = m }
	task.spawn(function()
		local t0 = os.clock()
		while true do
			if eu._animacao ~= marca or self.raiz.Parent == nil then
				return -- outra animação (ou o mapa foi destruído)
			end
			local u = math.clamp((os.clock() - t0) / dur, 0, 1)
			local k = u * u * (3 - 2 * u)
			local z = z0 * (zAlvo / z0) ^ k
			local c = c0:Lerp(cAlvo, k)
			self:definirCamera(z, tela / 2 - c * z)
			if u >= 1 then
				return
			end
			task.wait(1 / 24)
		end
	end)
end

-- Blocos de detalhe só existem de verdade quando estão na tela (com uma folga): fora dela,
-- somem e soltam a imagem, para o celular não guardar o Brasil inteiro em alta resolução.
function MapaView._recortar(self: MapaView)
	local z = self.zoom
	local mostrar = z >= ZOOM_DETALHE
	local tela = self.raiz.AbsoluteSize
	local folga = 128 / z
	local x0, y0 = -self.pan.X / z - folga, -self.pan.Y / z - folga
	local x1, y1 = (tela.X - self.pan.X) / z + folga, (tela.Y - self.pan.Y) / z + folga
	for _, t in self.tiles do
		if not t.detalhe then
			continue
		end
		local ver = mostrar and t.x < x1 and t.x + t.w > x0 and t.y < y1 and t.y + t.h > y0
		t.imagem.Visible = ver
		if t.id then
			local img = if ver then t.id else ""
			if t.imagem.Image ~= img then
				t.imagem.Image = img
			end
		end
	end
end

function MapaView._layout(self: MapaView)
	local z = self.zoom
	self.conteudo.Size = UDim2.fromOffset(self.largura * z, self.altura * z)

	local mostrarDetalhe = z >= ZOOM_DETALHE
	for _, t in self.tiles do
		if t.detalhe and not mostrarDetalhe then
			continue -- a visibilidade dos blocos de detalhe fica com _recortar
		end
		-- +1 px evita frestas finas entre os blocos
		t.imagem.Position = UDim2.fromOffset(math.floor(t.x * z), math.floor(t.y * z))
		t.imagem.Size = UDim2.fromOffset(math.ceil(t.w * z) + 1, math.ceil(t.h * z) + 1)
	end

	local espessura = espessuraLinha(z)
	self:_tamanhoTrens()
	local faixa = larguraFaixa(z, (self :: any).faixasSeparadas)
	for _, s in self.segmentos do
		local a = s.a * z + s.mA * (s.faixa * faixa)
		local b = s.b * z + s.mB * (s.faixa * faixa)
		local d = b - a
		local meio = (a + b) / 2
		local angulo = math.deg(math.atan2(d.Y, d.X))
		local comprimento = d.Magnitude
		s.linha.Position = UDim2.fromOffset(meio.X, meio.Y)
		s.linha.Size = UDim2.fromOffset(comprimento, espessura)
		s.linha.Rotation = angulo
		local extra = if self.selecionado == s.id or (self :: any).linhaDestacada == s.linhaId then 8 else 4
		s.casing.Position = s.linha.Position
		s.casing.Size = UDim2.fromOffset(comprimento + 2, espessura + extra)
		s.casing.Rotation = angulo
		local j = s.junta
		if j then
			j.linha.Position = UDim2.fromOffset(b.X, b.Y)
			j.linha.Size = UDim2.fromOffset(espessura, espessura)
			j.casing.Position = j.linha.Position
			j.casing.Size = UDim2.fromOffset(espessura + extra, espessura + extra)
		end
		local n = #s.tracos
		if n > 0 and s.estado == "projeto" then
			local tam = comprimento / n
			for k, t in s.tracos do
				local p = a + d * ((k - 0.5) / n)
				t.Position = UDim2.fromOffset(p.X, p.Y)
				t.Size = UDim2.fromOffset(tam * 0.55, math.max(3, espessura * 0.6))
				t.Rotation = angulo
			end
		end
	end

	for _, r in self.rotulosMapa do
		local visivel = self.mostrarRotulos and z >= r.zoomMin and z < r.zoomMax
		r.label.Visible = visivel
		if visivel then
			local p = r.pos * z
			r.label.Position = UDim2.fromOffset(p.X, p.Y)
		end
	end

	-- estações: primeiro as bolinhas; depois os nomes, das cidades maiores para as menores, cada um à
	-- direita da bolinha ou, se ali bater em outro nome ou cidade, à esquerda; sem lugar, o nome some
	local ocupados: { { number } } = {} -- retângulos {x0, y0, x1, y1} já usados na tela
	local function livre(r: { number }): boolean
		for _, o in ocupados do
			if r[1] < o[3] and r[3] > o[1] and r[2] < o[4] and r[4] > o[2] then
				return false
			end
		end
		return true
	end
	local tams: { [Estacao]: number } = {}
	for _, e in self.estacoes do
		local p = e.pos * z
		local tam = self:_tamanhoEstacao(e)
		tams[e] = tam
		local mostrarPonto = e.terminal or z >= (ZOOM_PONTO[e.porte] or 0)
		e.ponto.Visible = mostrarPonto
		e.ponto.Position = UDim2.fromOffset(p.X, p.Y)
		if mostrarPonto then
			table.insert(ocupados, { p.X - tam / 2, p.Y - tam / 2, p.X + tam / 2, p.Y + tam / 2 })
		end
		if e.selo then
			e.selo.Position = UDim2.fromOffset(p.X, p.Y - 8)
			e.selo.Visible = z >= 1.2
		end
	end
	local eu = self :: any
	local ordem = eu.ordemRotulos
	if not ordem then
		ordem = table.clone(self.estacoes)
		table.sort(ordem, function(x: Estacao, y: Estacao)
			if x.porte ~= y.porte then
				return x.porte > y.porte
			end
			return x.id < y.id
		end)
		eu.ordemRotulos = ordem
	end
	for _, e in ordem do
		local p = e.pos * z
		local tam = tams[e]
		local quer = e.ponto.Visible and self.mostrarNomes and z >= (ZOOM_ROTULO[e.porte] or 0)
		local placa = e.placa
		-- medir o texto é caro: guarda a medida até o texto mudar (idioma, nome)
		local ea = e :: any
		if ea._textoMedido ~= e.rotulo.Text or ea._tamTexto == Vector2.zero then
			ea._textoMedido = e.rotulo.Text
			ea._tamTexto = e.rotulo.TextBounds
		end
		local tb: Vector2 = ea._tamTexto
		local largura = if placa then tb.X + e.folgaPlaca + PLACA_FOLGA else tb.X
		local altura = if placa then PLACA_ALTURA else math.max(14, tb.Y)
		local folga = if placa then 3 else 5
		local x0: number? = nil
		if quer then
			local dir = { p.X + tam / 2 + folga, p.Y - altura / 2, p.X + tam / 2 + folga + largura, p.Y + altura / 2 }
			local esq = { p.X - tam / 2 - folga - largura, p.Y - altura / 2, p.X - tam / 2 - folga, p.Y + altura / 2 }
			if livre(dir) then
				x0 = dir[1]
				table.insert(ocupados, dir)
			elseif livre(esq) then
				x0 = esq[1]
				table.insert(ocupados, esq)
			end
		end
		local visivel = x0 ~= nil
		e.rotulo.Visible = visivel
		if placa then
			placa.Visible = visivel
		end
		if x0 then
			if placa then
				-- a placa começa no x0 e o nome vai por dentro dela
				placa.Position = UDim2.fromOffset(x0, p.Y)
				placa.Size = UDim2.fromOffset(largura, PLACA_ALTURA)
				e.rotulo.Position = UDim2.fromOffset(x0 + e.folgaPlaca, p.Y)
			else
				e.rotulo.Position = UDim2.fromOffset(x0, p.Y)
			end
		end
	end
	eu.ocupados = ocupados -- os avisos que sobem das estações desviam destes retângulos
	eu.ocupadosZoom = z
	self:_layoutMonumentos()
end

-- ---------------------------------------------------------------- monumentos

-- Tamanho do ícone do monumento na tela, pelo zoom.
local function tamanhoMonumento(z: number): number
	return math.clamp(26 + z * 9, 32, 72)
end

-- Situação de cada monumento do mapa: { [id] = "construido" | "disponivel" | "bloqueado" }.
-- Os ícones são criados na primeira chamada; depois só muda a aparência.
function MapaView.definirMonumentos(self: MapaView, situacoes: { [string]: string })
	local eu = self :: any
	if not eu.monumentos then
		eu.monumentos = {}
		for _, m in Monumentos.doMapa(eu.dados.id) do
			local cidade = eu.dados.estacoes[m.cidade]
			if not cidade then
				continue
			end
			local icone = novo("ImageLabel", {
				Name = "monumento_" .. m.id,
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = m.imagem,
				ZIndex = Z.estacao,
			}, self.conteudo) :: ImageLabel
			local escala = novo("UIScale", {}, icone) :: UIScale
			table.insert(eu.monumentos, { m = m, pos = cidade.pos, icone = icone, escala = escala, situacao = "", pulso = nil })
		end
	end
	for _, item in eu.monumentos do
		local sit = situacoes[item.m.id] or "bloqueado"
		if sit == item.situacao then
			continue
		end
		item.situacao = sit
		if item.pulso then
			item.pulso:Cancel()
			item.pulso = nil
			item.escala.Scale = 1
		end
		local icone: ImageLabel = item.icone
		if sit == "construido" then
			-- pronto: colorido, inteiro
			icone.ImageColor3 = Color3.new(1, 1, 1)
			icone.ImageTransparency = 0
		elseif sit == "disponivel" then
			-- dá para construir: colorido, meio apagado, pulsando
			icone.ImageColor3 = Color3.new(1, 1, 1)
			icone.ImageTransparency = 0.3
			item.pulso = TweenService:Create(item.escala, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.15 })
			item.pulso:Play()
		else
			-- ainda bloqueado: uma sombra
			icone.ImageColor3 = Color3.fromRGB(70, 60, 50)
			icone.ImageTransparency = 0.65
		end
	end
	self:_layoutMonumentos()
end

-- Distância de um ponto ao segmento ab.
local function distSegmento(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local l2 = ab:Dot(ab)
	local t = if l2 > 0 then math.clamp((p - a):Dot(ab) / l2, 0, 1) else 0
	return (p - (a + ab * t)).Magnitude
end

-- Cada ícone vai para o lado da cidade mais livre: testa 8 direções em duas distâncias e fica com a
-- que não cobre nome de cidade, ponto de estação nem trilho (os retângulos ocupados vêm do _layout).
function MapaView._layoutMonumentos(self: MapaView)
	local eu = self :: any
	if not eu.monumentos then
		return
	end
	local z = self.zoom
	local tam = tamanhoMonumento(z)
	local ocupados = if eu.ocupadosZoom == z then eu.ocupados or {} else {}
	local meio = tam * 0.42
	-- a escolha do lado é refeita só quando o zoom muda bastante (ou a situação das linhas muda);
	-- no meio do zoom o ícone só acompanha, com o mesmo lado: sem isso o zoom engasgava
	local refazer = eu.monZoom == nil or math.abs(math.log(z / eu.monZoom)) > 0.18 or eu.monChave ~= self.assinaturaTrens
	if not refazer then
		for _, item in eu.monumentos do
			local c = item.pos * z
			local p = c + (item.direcao or Vector2.new(-1, 0)) * (tam * (item.fatorRaio or 0.85))
			item.desvioTela = p - c
			item.icone.Position = UDim2.fromOffset(p.X, p.Y)
			item.icone.Size = UDim2.fromOffset(tam, tam)
		end
		return
	end
	eu.monZoom = z
	eu.monChave = self.assinaturaTrens
	-- os ícones já posicionados também ocupam lugar: dois monumentos de cidades vizinhas não se cobrem
	local jaPostos: { { number } } = {}
	for _, item in eu.monumentos do
		local c = item.pos * z
		-- trilhos perto da cidade, já em pixels do conteúdo
		local perto = {}
		local alcance = tam * 3
		for _, sg in self.segmentos do
			local a, b = sg.a * z, sg.b * z
			if distSegmento(c, a, b) < alcance then
				table.insert(perto, { a, b })
			end
		end
		local melhor, melhorNota = c + Vector2.new(-tam, 0), math.huge
		for _, fator in { 0.85, 1.35 } do
			local raio = tam * fator
			for k = 0, 7 do
				local ang = math.rad(180 + k * 45) -- começa pela esquerda (o nome fica à direita)
				local direcao = Vector2.new(math.cos(ang), math.sin(ang))
				local p = c + direcao * raio
				local nota = raio * 0.05 + k * 0.01
				local r0x, r0y, r1x, r1y = p.X - meio, p.Y - meio, p.X + meio, p.Y + meio
				for _, o in ocupados do
					local w = math.min(r1x, o[3]) - math.max(r0x, o[1])
					local h = math.min(r1y, o[4]) - math.max(r0y, o[2])
					if w > 0 and h > 0 then
						nota += w * h * 0.5
					end
				end
				for _, o in jaPostos do
					local w = math.min(r1x, o[3]) - math.max(r0x, o[1])
					local h = math.min(r1y, o[4]) - math.max(r0y, o[2])
					if w > 0 and h > 0 then
						nota += w * h * 4
					end
				end
				for _, sg in perto do
					local d = distSegmento(p, sg[1], sg[2])
					if d < meio + 6 then
						nota += (meio + 6 - d) * 25
					end
				end
				if nota < melhorNota then
					melhor, melhorNota = p, nota
					item.direcao, item.fatorRaio = direcao, fator
				end
			end
		end
		item.desvioTela = melhor - c
		table.insert(jaPostos, { melhor.X - meio, melhor.Y - meio, melhor.X + meio, melhor.Y + meio })
		item.icone.Position = UDim2.fromOffset(melhor.X, melhor.Y)
		item.icone.Size = UDim2.fromOffset(tam, tam)
	end
end

-- Cidade do monumento cujo ícone está sob um ponto do mapa (raio em pixels de TELA), ou nil.
function MapaView.monumentoProximo(self: MapaView, ponto: Vector2, raioTela: number): string?
	local eu = self :: any
	if not eu.monumentos then
		return nil
	end
	local z = self.zoom
	local tam = tamanhoMonumento(z)
	local melhor, melhorDist = nil, (raioTela + tam * 0.4) / z
	for _, item in eu.monumentos do
		local centro = item.pos + (item.desvioTela or Vector2.zero) / z
		local d = (centro - ponto).Magnitude
		if d < melhorDist then
			melhor, melhorDist = item.m.cidade, d
		end
	end
	return melhor
end

-- ---------------------------------------------------------------- entrada

function MapaView._conectarEntrada(self: MapaView)
	local arrastando = false
	local ultimo = Vector2.zero
	local inicioClique: Vector2? = nil

	local function dentro(pos: Vector2): boolean
		local p, t = self.raiz.AbsolutePosition, self.raiz.AbsoluteSize
		return pos.X >= p.X and pos.Y >= p.Y and pos.X <= p.X + t.X and pos.Y <= p.Y + t.Y
	end

	-- Mouse: arrastar com o botão esquerdo, zoom com a roda.
	table.insert(
		self.conexoes,
		UserInputService.InputBegan:Connect(function(input: InputObject, processado: boolean)
			if processado or self.bloqueado then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				if dentro(pos) then
					arrastando = true
					ultimo = pos
					inicioClique = pos
					self.interagiu = true
				end
			end
		end)
	)
	table.insert(
		self.conexoes,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				arrastando = false
				local inicio = inicioClique
				inicioClique = nil
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				if inicio and (pos - inicio).Magnitude < 6 then
					self.aoTocar:Fire(self:telaParaMapa(pos))
				end
			end
		end)
	)
	table.insert(
		self.conexoes,
		UserInputService.InputChanged:Connect(function(input: InputObject, processado: boolean)
			if input.UserInputType == Enum.UserInputType.MouseMovement and arrastando then
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				self:definirCamera(self.zoom, self.pan + (pos - ultimo))
				ultimo = pos
			elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processado and not self.bloqueado then
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				if dentro(pos) then
					self.interagiu = true
					local fator = if input.Position.Z > 0 then 1.15 else 1 / 1.15
					self:zoomEm(((self :: any)._zoomAlvo or self.zoom) * fator, pos)
				end
			end
		end)
	)

	-- Toque: tocar seleciona, arrastar com um dedo, pinça com dois.
	table.insert(
		self.conexoes,
		UserInputService.TouchTap:Connect(function(toques: { Vector2 }, processado: boolean)
			if not processado and not self.bloqueado and toques[1] and dentro(toques[1]) then
				self.aoTocar:Fire(self:telaParaMapa(toques[1]))
			end
		end)
	)
	local panInicial = Vector2.zero
	table.insert(
		self.conexoes,
		UserInputService.TouchPan:Connect(function(_toques, translacao: Vector2, _vel, estado: Enum.UserInputState, processado: boolean)
			if processado or self.bloqueado then
				return
			end
			if estado == Enum.UserInputState.Begin then
				self.interagiu = true
				panInicial = self.pan
			elseif estado == Enum.UserInputState.Change then
				self:definirCamera(self.zoom, panInicial + translacao)
			end
		end)
	)

	local zoomInicial = 1
	table.insert(
		self.conexoes,
		UserInputService.TouchPinch:Connect(function(toques: { Vector2 }, escala: number, _vel, estado: Enum.UserInputState, processado: boolean)
			if processado or self.bloqueado then
				return
			end
			if estado == Enum.UserInputState.Begin then
				self.interagiu = true
				zoomInicial = self.zoom
			elseif estado == Enum.UserInputState.Change and #toques >= 2 then
				local centro = (toques[1] + toques[2]) / 2
				self:zoomEm(zoomInicial * escala, centro)
			end
		end)
	)
end

-- Fotos dos outros jogadores do servidor que estão olhando este mesmo mapa: cada uma desliza até o
-- ponto do centro da tela do jogador (em pixels do mapa). lista = { { u = userId, n = nome, x, y, foto } }.
function MapaView.definirPresencas(self: MapaView, lista: { any })
	local eu = self :: any
	eu.presencas = eu.presencas or {}
	local vistos = {}
	local c = self.era.cores
	for _, p in lista do
		vistos[p.u] = true
		local m = eu.presencas[p.u]
		local alvo = Vector2.new(p.x, p.y)
		if not m then
			local bola = novo("ImageLabel", {
				Name = "Presenca_" .. p.u,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(38, 38),
				BackgroundColor3 = c.panel,
				Image = p.foto or "",
				ZIndex = Z.rotulo + 3,
				Interactable = false,
			}, self.conteudo)
			novo("UICorner", { CornerRadius = UDim.new(1, 0) }, bola)
			novo("UIStroke", { Color = c.accent, Thickness = 3 }, bola)
			local nome = novo("TextLabel", {
				Name = "Nome",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 1, 3),
				Size = UDim2.fromOffset(120, 16),
				BackgroundTransparency = 1,
				Text = p.n or "",
				FontFace = self.era.fontes.body,
				TextSize = 13,
				TextColor3 = c.ink,
				ZIndex = Z.rotulo + 3,
			}, bola)
			novo("UIStroke", { Color = c.panel, Thickness = 2 }, nome)
			-- sem foto (ainda carregando, ou jogador de teste do Studio): a inicial do nome
			novo("TextLabel", {
				Name = "Inicial",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = string.upper(string.sub(p.n or "?", 1, 1)),
				FontFace = self.era.fontes.display,
				TextSize = 20,
				TextColor3 = c.accent,
				ZIndex = Z.rotulo + 3,
				Visible = (p.foto or "") == "",
			}, bola)
			m = { bola = bola, atual = alvo, alvo = alvo }
			eu.presencas[p.u] = m
		end
		m.alvo = alvo
		if p.foto and m.bola.Image ~= p.foto then
			m.bola.Image = p.foto
			local ini = m.bola:FindFirstChild("Inicial")
			if ini then
				(ini :: TextLabel).Visible = false
			end
		end
	end
	for u, m in eu.presencas do
		if not vistos[u] then
			m.bola:Destroy()
			eu.presencas[u] = nil
		end
	end
	if not eu.conexaoPresenca then
		eu.conexaoPresenca = RunService.RenderStepped:Connect(function(dt: number)
			local z = self.zoom
			for _, m in eu.presencas do
				m.atual = m.atual:Lerp(m.alvo, math.min(1, dt * 2.5))
				local q = m.atual * z
				m.bola.Position = UDim2.fromOffset(math.round(q.X), math.round(q.Y))
			end
		end)
		table.insert(self.conexoes, eu.conexaoPresenca)
	end
end

-- ---------------------------------------------------------------- eventos no mapa (0.1.6)

-- Desenha o acontecimento em cima da cidade ou da linha: cartazes balançando em mãozinhas (protesto,
-- greve), fumaça e chave inglesa (locomotiva quebrada), cartola com brilhos (passageiro ilustre) ou
-- balões (festa). Tamanho fixo na tela, como as fotos de presença. Tocar dispara aoIncidente.
-- info: { chave, visual, pos (coordenadas do mapa), placas = { texto } } ou nil para apagar.
function MapaView.definirIncidente(self: MapaView, info: any)
	local eu = self :: any
	if info and eu.incidente and eu.incidente.chave == info.chave then
		return
	end
	if eu.incidente then
		-- sai rápido: fica transparente, encolhe um pouco e o som abaixa junto
		local velho = eu.incidente
		eu.incidente = nil
		velho.saindo = true
		local tempo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(velho.escala, tempo, { Scale = 0.6 }):Play()
		for _, d in velho.raiz:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, tempo, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
			elseif d:IsA("Frame") then
				TweenService:Create(d, tempo, { BackgroundTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, tempo, { Transparency = 1 }):Play()
			end
		end
		task.delay(0.32, function()
			velho.raiz:Destroy()
		end)
	end
	if not info or not info.pos then
		return
	end
	local c = self.era.cores
	local zBase = Z.rotulo + 6
	local raiz = novo("TextButton", {
		Name = "Incidente",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(170, 110),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = zBase,
	}, self.conteudo) :: TextButton
	local escala = novo("UIScale", { Scale = 0.2 }, raiz) :: UIScale
	TweenService:Create(escala, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	-- partes animadas: { obj, base (UDim2), fase, tipo }
	local partes: { any } = {}
	local function emoji(txt: string, x: number, y: number, tam: number, anim: string, fase: number, z: number?): TextLabel
		local l = novo("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, x, 1, y),
			Size = UDim2.fromOffset(tam + 6, tam + 6),
			BackgroundTransparency = 1,
			Text = txt,
			TextSize = tam,
			ZIndex = zBase + (z or 2),
		}, raiz) :: TextLabel
		table.insert(partes, { obj = l, x = x, y = y, fase = fase, anim = anim })
		return l
	end
	local function placa(texto: string, x: number, y: number, fase: number, cor: Color3, z: number)
		-- cabo + cartaz + mão: tudo num quadro que balança junto
		local q = novo("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, x, 1, y),
			Size = UDim2.fromOffset(74, 70),
			BackgroundTransparency = 1,
			ZIndex = zBase + z,
		}, raiz) :: Frame
		novo("Frame", {
			Name = "Cabo",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 0),
			Size = UDim2.fromOffset(4, 44),
			BackgroundColor3 = Color3.fromRGB(122, 84, 48),
			BorderSizePixel = 0,
			ZIndex = zBase + z * 3 + 1,
		}, q)
		local cartaz = novo("TextLabel", {
			Name = "Cartaz",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(74, 32),
			BackgroundColor3 = cor,
			Text = texto,
			TextWrapped = true,
			TextScaled = true,
			FontFace = Font.new("rbxasset://fonts/families/Bangers.json"),
			TextColor3 = Color3.fromRGB(30, 22, 18),
			ZIndex = zBase + z * 3 + 2,
		}, q) :: TextLabel
		novo("UICorner", { CornerRadius = UDim.new(0, 4) }, cartaz)
		novo("UIStroke", { Color = Color3.fromRGB(40, 28, 20), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cartaz)
		novo("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2) }, cartaz)
		table.insert(partes, { obj = q, x = x, y = y, fase = fase, anim = "placa" })
	end
	local v = info.visual
	if v == "protesto" or v == "greve" then
		local cores = if v == "greve"
			then { Color3.fromRGB(235, 90, 70), Color3.fromRGB(250, 235, 200), Color3.fromRGB(235, 90, 70) }
			else { Color3.fromRGB(250, 235, 200), Color3.fromRGB(255, 214, 90), Color3.fromRGB(250, 235, 200) }
		local placas = info.placas or {}
		local n = math.max(1, #placas)
		-- bem juntas, como um grupo: a do meio um pouco mais alta e na frente
		local posicoes = { { -36, 4, 1 }, { 36, 6, 2 }, { 0, -8, 3 } }
		for i, p in posicoes do
			placa(placas[(i - 1) % n + 1] or "!", p[1], p[2], i * 1.7, cores[i], p[3])
		end
	elseif v == "quebra" then
		emoji("🚂", 0, -22, 34, "tremer", 0, 2)
		for i = 1, 3 do
			emoji("💨", -6 + i * 6, -40, 22, "fumaca", i * 0.9, 1)
		end
		emoji("🔧", 30, -48, 22, "pular", 0.5, 3)
	elseif v == "vip" then
		emoji("🎩", 0, -30, 40, "flutuar", 0, 2)
		for i, p in { Vector2.new(-34, -54), Vector2.new(32, -60), Vector2.new(-22, -12), Vector2.new(30, -18) } do
			emoji("✨", p.X, p.Y, 18, "brilho", i * 0.8, 3)
		end
	elseif v == "festa" then
		emoji("🎉", 0, -24, 34, "flutuar", 0, 3)
		for i, x in { -40, -14, 16, 42 } do
			emoji("🎈", x, -62 + (i % 2) * 10, 24, "balao", i * 1.1, 2)
		end
	end
	-- "!" em cima, grande, branco com contorno escuro, pulsando: dá para tocar
	local selo = novo("TextLabel", {
		Name = "Selo",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, -6),
		Size = UDim2.fromOffset(40, 50),
		BackgroundTransparency = 1,
		Text = "!",
		FontFace = Font.new("rbxasset://fonts/families/Bangers.json"),
		TextSize = 52,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = zBase + 12,
	}, raiz) :: TextLabel
	novo("UIStroke", { Color = Color3.fromRGB(25, 18, 14), Thickness = 3.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, selo)
	local pulso = novo("UIScale", {}, selo) :: UIScale
	TweenService:Create(pulso, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.2 }):Play()
	raiz.Activated:Connect(function()
		self.aoIncidente:Fire()
	end)
	local inicio = os.clock()
	-- som de ambiente (muvuca, festa): só se ouve de perto, com zoom e o desenho perto do meio da tela
	local som: Sound? = if info.criarSom then info.criarSom() else nil
	local estado = { saindo = false }
	local volumeSom = 0
	local conexao = RunService.RenderStepped:Connect(function(dt: number)
		local z = self.zoom
		local p = info.pos * z
		raiz.Position = UDim2.fromOffset(math.round(p.X), math.round(p.Y - 6))
		if som and estado.saindo then
			-- saindo: o som cai até zero em ~0,3 s
			som.Volume = math.max(0, som.Volume - (info.volume or 1) * dt / 0.3)
			if info.aoVolume then
				info.aoVolume(som.Volume / math.max(info.volume or 1, 0.01))
			end
		elseif som then
			local tela = self.raiz.AbsoluteSize
			local centro = self.raiz.AbsolutePosition + tela / 2
			local aqui = raiz.AbsolutePosition + raiz.AbsoluteSize / 2
			local perto = math.clamp(1 - (aqui - centro).Magnitude / (0.8 * math.max(tela.X, tela.Y, 1)), 0, 1)
			local zoomRel = z / math.max(self.zoomMin, 0.01)
			local aproximou = math.clamp((zoomRel - 1.5) / 1.5, 0, 1)
			local alvo = (info.volume or 0.6) * perto * aproximou
			volumeSom += (alvo - volumeSom) * math.min(1, dt * 3)
			som.Volume = volumeSom
			if info.aoVolume then
				-- quanto mais perto, mais baixa fica a trilha (a muvuca aparece)
				info.aoVolume(volumeSom / math.max(info.volume or 1, 0.01))
			end
		end
		local t = os.clock() - inicio
		for _, pt in partes do
			local a, f = pt.anim, t * 2 + pt.fase
			local obj = pt.obj
			if a == "placa" then
				-- sobe e desce e inclina, cada cartaz no seu ritmo
				obj.Position = UDim2.new(0.5, pt.x, 1, pt.y - math.abs(math.sin(f * 1.6)) * 10)
				obj.Rotation = math.sin(f * 1.3) * 9
			elseif a == "tremer" then
				obj.Position = UDim2.new(0.5, pt.x + math.sin(t * 40) * 1.5, 1, pt.y)
			elseif a == "fumaca" then
				local u = (t * 0.6 + pt.fase) % 1
				obj.Position = UDim2.new(0.5, pt.x + math.sin(u * 6) * 6, 1, pt.y - u * 40)
				obj.TextTransparency = u
				obj.Rotation = u * 40
			elseif a == "pular" then
				obj.Position = UDim2.new(0.5, pt.x, 1, pt.y - math.abs(math.sin(f * 1.4)) * 8)
				obj.Rotation = math.sin(f * 2.8) * 25
			elseif a == "flutuar" then
				obj.Position = UDim2.new(0.5, pt.x, 1, pt.y + math.sin(f) * 4)
			elseif a == "brilho" then
				obj.TextTransparency = 0.5 + 0.5 * math.sin(f * 2.2)
				obj.Rotation = t * 60
			elseif a == "balao" then
				obj.Position = UDim2.new(0.5, pt.x + math.sin(f * 0.8) * 4, 1, pt.y + math.sin(f) * 6)
				obj.Rotation = math.sin(f * 0.8) * 10
			end
		end
	end)
	table.insert(self.conexoes, conexao)
	eu.incidente = setmetatable({ chave = info.chave, raiz = raiz, conexao = conexao, escala = escala }, {
		__newindex = function(t, k, v)
			if k == "saindo" then
				estado.saindo = v
			end
			rawset(t, k, v)
		end,
	})
	local original = raiz.Destroying:Connect(function()
		conexao:Disconnect()
		if som then
			som:Destroy()
		end
		if info.aoVolume then
			info.aoVolume(0)
		end
	end)
	local _ = original
end

function MapaView.destruir(self: MapaView)
	for _, c in self.conexoes do
		c:Disconnect()
	end
	self.aoMudarCamera:Destroy()
	self.aoTocar:Destroy()
	self.aoMeta:Destroy()
	self.aoIncidente:Destroy()
	self.raiz:Destroy()
end

return MapaView
