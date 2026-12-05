--!strict
-- Menu inicial: boas-vindas, escolha do mapa (Brasil, EUA e Europa), novidades e ranking global.
-- Fica por cima de tudo; o mapa da companhia passa devagar no fundo (o init.client cuida do passeio).
-- Uso: Inicio.new(playerGui) mostra "Carregando…"; :montar(estado, era, dados) monta o menu;
-- aoJogar dispara com o id do mapa escolhido; :fechar() some com fade; :destruir().

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economia = require(Shared:WaitForChild("Economia"))
local Equipe = require(Shared:WaitForChild("Equipe"))
local Idioma = require(Shared:WaitForChild("Idioma"))
local Novidades = require(Shared:WaitForChild("Novidades"))
local DadosBrasil = require(Shared:WaitForChild("Dados"):WaitForChild("Brasil"))
local DadosEUA = require(Shared:WaitForChild("Dados"):WaitForChild("EUA"))
local DadosEuropa = require(Shared:WaitForChild("Dados"):WaitForChild("Europa"))
local Emojis = require(Shared:WaitForChild("Emojis"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))

local novo = Estilo.novo
local LARGURA_COLUNA = 470
local GRUPO_HERMIT = 809949405

local Inicio = {}
Inicio.__index = Inicio

export type Inicio = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		raiz: Frame,
		escalado: Frame,
		escala: UIScale,
		conteudo: Frame,
		aoJogar: BindableEvent,
		aoRebirth: BindableEvent, -- o rebirth deu certo no servidor (o init remonta o menu e comemora)
		aberto: boolean,
		conexoes: { RBXScriptConnection },
		_medir: (boolean?) -> (),
	},
	Inicio
))

local function L(pt: string, en: string): string
	return Idioma.t({ pt = pt, en = en })
end

function Inicio.new(playerGui: Instance): Inicio
	local gui = novo("ScreenGui", {
		Name = "Inicio",
		DisplayOrder = 20,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.None,
	}, playerGui) :: ScreenGui
	local raiz = novo("Frame", {
		Name = "Raiz",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0, -- tela preta até o estado chegar
		Active = true, -- segura cliques e roda do mouse: o mapa de fundo não mexe
	}, gui) :: Frame
	local carregando = novo("TextLabel", {
		Name = "Carregando",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(400, 40),
		BackgroundTransparency = 1,
		Text = L("Carregando a companhia…", "Loading your company…"),
		TextColor3 = Color3.fromRGB(230, 225, 210),
		FontFace = Font.fromEnum(Enum.Font.GothamMedium),
		TextSize = 20,
	}, raiz)
	carregando.Name = "Carregando"
	-- O conteúdo do menu fica num quadro "Escalado" com UIScale (a raiz cobre a tela, sem escala).
	-- A raiz é um Frame comum: com CanvasGroup (que dava o fade) o menu saía pixelizado, porque ele
	-- desenha tudo numa textura de resolução limitada. A saída agora é deslizando para a esquerda.
	local escalado = novo("Frame", {
		Name = "Escalado",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, raiz) :: Frame
	local escala = novo("UIScale", { Name = "Escala" }, escalado) :: UIScale
	local self = setmetatable({
		gui = gui,
		raiz = raiz,
		escalado = escalado,
		escala = escala,
		conteudo = nil :: any,
		aoJogar = Instance.new("BindableEvent"),
		aoRebirth = Instance.new("BindableEvent"),
		aberto = true,
		conexoes = {},
		_medir = function() end,
	}, Inicio)
	-- O quadro escalado encolhe/estica a partir do canto de cima à esquerda; por isso ele tem tamanho
	-- 1/escala: depois de escalado, cobre a tela exata e o centro fica no centro.
	-- `soEncolher` vale para mudanças no conteúdo: mudar a escala faz o texto quebrar de outro jeito,
	-- o que muda a altura da coluna e dispara outra medição. Só encolher quebra esse laço (flicker).
	local function medir(soEncolher: boolean?)
		local t = gui.AbsoluteSize
		if t.X > 0 and t.Y > 0 then
			-- cabe na tela: pela largura e pela altura da coluna (em pontos virtuais)
			local coluna = self.conteudo and self.conteudo:FindFirstChild("Coluna") :: Frame?
			local alturaColuna = if coluna then coluna.AbsoluteSize.Y / math.max(escala.Scale, 0.01) else 560
			local novoEsc = math.clamp(math.min(t.X / 1000, t.Y * 0.92 / math.max(alturaColuna, 400)), 0.55, 1.1)
			if soEncolher then
				novoEsc = math.min(novoEsc, escala.Scale)
			end
			if math.abs(novoEsc - escala.Scale) > 0.005 then
				escala.Scale = novoEsc
				escalado.Size = UDim2.fromScale(1 / math.max(novoEsc, 0.01), 1 / math.max(novoEsc, 0.01))
			end
		end
	end
	self._medir = medir
	table.insert(self.conexoes, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		medir()
	end))
	medir()
	return self
end

-- Monta o menu com o visual da era do save. `estado` pode ser de um jogador novo (sem trechos).
function Inicio.montar(self: Inicio, estado: any, era: any, dados: any)
	if self.conteudo then
		self.conteudo:Destroy()
	end
	local carregando = self.raiz:FindFirstChild("Carregando")
	if carregando then
		carregando:Destroy()
	end
	self.raiz.BackgroundTransparency = 1
	local est = Estilo.new(era)
	local c = est.c
	-- tudo dentro de um quadro em "pontos virtuais" (a raiz já compensa a escala: o quadro ocupa a raiz toda)
	local conteudo = novo("Frame", {
		Name = "Conteudo",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, (self :: any).escalado) :: Frame
	self.conteudo = conteudo

	-- faixa à esquerda na cor do painel da era, sumindo para a direita: o mapa aparece à direita
	local faixa = novo("Frame", {
		Name = "Faixa",
		Size = UDim2.new(0, LARGURA_COLUNA + 260, 1, 0),
		BackgroundColor3 = c.panel,
		BorderSizePixel = 0,
	}, conteudo)
	novo("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.02),
			NumberSequenceKeypoint.new(0.62, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, faixa)

	local coluna = novo("Frame", {
		Name = "Coluna",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 56 + Estilo.INSET_ESQ, 0.5, 0),
		Size = UDim2.fromOffset(LARGURA_COLUNA, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, conteudo) :: Frame
	est:lista(coluna, 12)

	-- título
	local titulo = est:texto("titulo", L("Ferrovia Tycoon", "Railway Tycoon"), coluna, 1)
	titulo.TextSize = 40
	titulo.TextColor3 = c.ink
	local sub = est:texto("corpo", L(
		"Construa as ferrovias de um país inteiro, do trem a vapor ao trem-bala.",
		"Build a whole country's railways, from steam engines to bullet trains."
	), coluna, 2)
	sub.TextSize = 17

	-- boas-vindas
	local jogador = Players.LocalPlayer
	local nome = jogador and jogador.DisplayName or ""
	local temCompanhia = estado and estado.trechos and next(estado.trechos) ~= nil
	local nivel = if estado then (Economia.nivel(estado)) else 1
	local ola = if temCompanhia
		then L(`Que bom te ver de novo, {nome}!`, `Good to see you again, {nome}!`)
		else L(`Bem-vindo, {nome}!`, `Welcome, {nome}!`)
	local linhaOla = est:texto("subtitulo", ola, coluna, 3)
	linhaOla.TextSize = 22
	local situacao = if temCompanhia
		then L(
			`{estado.nomeCompanhia or "Sua companhia"} está na {era.nome}, nível {nivel}.`,
			`{estado.nomeCompanhia or "Your company"} is in the {Idioma.t(era.nomeEn or era.nome)}, level {nivel}.`
		)
		else L(
			"Escolha um mapa e construa o primeiro trecho de ferrovia.",
			"Pick a map and build the first stretch of railway."
		)
	est:texto("fraco", situacao, coluna, 4)

	-- escolha do mapa
	local rotuloMapa = est:texto("rotulo", Idioma.maiusculas(L("Escolha o mapa", "Choose a map")), coluna, 5)
	rotuloMapa.TextSize = 14
	local fileira = novo("Frame", {
		Name = "Mapas",
		LayoutOrder = 6,
		Size = UDim2.new(1, 0, 0, 146),
		BackgroundTransparency = 1,
	}, coluna)
	est:lista(fileira, 10, true)
	local nLinhasBrasil, nLinhasEUA, nLinhasEuropa = #DadosBrasil.linhas, #DadosEUA.linhas, #DadosEuropa.linhas
	local mapas = {
		{
			id = "eua",
			nome = L("Estados Unidos", "United States"),
			info = L(`{nLinhasEUA} linhas · 1830 até hoje`, `{nLinhasEUA} lines · 1830 to today`),
			pronto = true,
		},
		{
			id = "brasil",
			nome = L("Brasil", "Brazil"),
			info = L(`{nLinhasBrasil} linhas · 1854 até hoje`, `{nLinhasBrasil} lines · 1854 to today`),
			pronto = true,
		},
		{
			id = "europa",
			nome = L("Europa", "Europe"),
			info = L(`{nLinhasEuropa} linhas · 1825 até hoje`, `{nLinhasEuropa} lines · 1825 to today`),
			pronto = true,
		},
	}
	local nomePorId = {}
	for _, m in mapas do
		nomePorId[m.id] = m.nome
	end
	for i, m in mapas do
		local prog = ((estado or {}).progressoMapas or {})[m.id]
		-- trancado até completar o primeiro mapa (o servidor decide; aqui só mostra)
		local trancado = m.pronto and prog ~= nil and prog.liberado == false
		local cartao = est:cartao({
			Name = "Mapa_" .. m.id,
			LayoutOrder = i,
			Size = UDim2.new(1 / 3, -7, 1, 0),
		}, fileira, m.pronto and not trancado)
		est:lista(cartao, 6)
		local n = est:texto("subtitulo", m.nome, cartao, 1)
		n.TextSize = 19
		local inf = est:texto("fraco", m.info, cartao, 2)
		inf.TextSize = 13
		if m.pronto and prog and prog.linhas > 0 then
			local completo = prog.linhas >= prog.total
			local lProg = est:texto("rotulo", if completo then L(`{Emojis.medalha} Mapa completo`, `{Emojis.medalha} Map complete`)
				else L(`{prog.linhas} de {prog.total} linhas completas`, `{prog.linhas} of {prog.total} lines complete`), cartao, 3)
			lProg.TextSize = 12
			if completo then
				lProg.TextColor3 = est:paleta(cartao).positive
			end
		end
		if trancado then
			if cartao:IsA("ImageLabel") then
				(cartao :: ImageLabel).ImageTransparency = 0.45
			end
			n.TextTransparency = 0.4
			inf.TextTransparency = 0.3
			local falta = nomePorId[prog.falta] or ""
			local aviso = L(`Complete {falta} para liberar`, `Complete {falta} to unlock`)
			local cadeado = est:texto("fraco", `{Emojis.cadeado} {aviso}`, cartao, 4)
			cadeado.TextSize = 13
			cadeado.TextTransparency = 0.2
		elseif m.pronto then
			-- cada mapa é uma companhia separada: "Continuar" só no mapa aberto agora
			local continuar = temCompanhia and m.id == (dados.id or "eua")
			local b = est:botao(if continuar or m.id == (dados.id or "eua") then "principal" else "discreto", if continuar then L("Continuar", "Continue") else L("Jogar", "Play"), cartao, 4)
			b.Size = UDim2.new(1, 0, 0, 40)
			b.Name = "Jogar"
			b.Activated:Connect(function()
				if self.aberto then
					self.aoJogar:Fire(m.id)
				end
			end)
		else
			if cartao:IsA("ImageLabel") then
				(cartao :: ImageLabel).ImageTransparency = 0.45
			end
			n.TextTransparency = 0.4
			inf.TextTransparency = 0.3
			local cadeado = est:texto("fraco", `{Emojis.cadeado} {L("Em construção", "Under construction")}`, cartao, 4)
			cadeado.TextSize = 13
			cadeado.TextTransparency = 0.3
		end
	end

	-- novidades
	self:_cartaoGrupo(est, coluna, estado, 7)
	self:_cartaoRebirth(est, coluna, estado, 8)

	local rotuloNov = est:texto("rotulo", Idioma.maiusculas(L("Novidades", "What's new")), coluna, 9)
	rotuloNov.TextSize = 14
	local caixa = est:cartao({
		Name = "Novidades",
		LayoutOrder = 10,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, coluna)
	est:lista(caixa, 8)
	for i = 1, math.min(3, #Novidades) do
		local nov = Novidades[i]
		local ano, mes, dia = string.match(nov.data, "(%d+)-(%d+)-(%d+)")
		local data = if ano then `{dia}/{mes}` else nov.data
		local l = est:texto("corpo", `<b>{data} · {Idioma.t(nov.titulo)}</b>  {Idioma.t(nov.texto)}`, caixa, i)
		l.TextSize = 14
	end
	-- versão do jogo: canto inferior direito do menu, sobre o mapa de fundo
	local versao = novo("TextLabel", {
		Name = "Versao",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18 - Estilo.INSET_DIR, 1, -14),
		Size = UDim2.fromOffset(90, 20),
		BackgroundTransparency = 1,
		Text = "v0.1.6",
		FontFace = era.fontes.label,
		TextSize = 12,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		ZIndex = 31,
	}, conteudo) :: TextLabel

	-- ranking global (todos os servidores): nível e linhas completas, com a foto de cada jogador.
	-- O servidor guarda o top 10 num OrderedDataStore e manda pelo Remotes.Ranking.
	local CORES_PODIO = { Color3.fromRGB(222, 178, 58), Color3.fromRGB(178, 184, 192), Color3.fromRGB(186, 122, 72) }
	local ranking = est:cartao({
		Name = "Ranking",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24 - Estilo.INSET_DIR, 0, 24),
		Size = UDim2.fromOffset(290, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, conteudo)
	est:lista(ranking, 4)
	-- os recortes da tela (INSET_*) podem mudar depois de o menu montar (a área segura às vezes chega
	-- com o tamanho errado no começo): reposiciona o que encosta nas laterais
	local function reposicionar()
		ranking.Position = UDim2.new(1, -24 - Estilo.INSET_DIR, 0, 24)
		-- janela estreita: se o ranking não cabe ao lado da coluna, ele some (em vez de cobrir os mapas)
		local larguraVirtual = conteudo.AbsoluteSize.X / math.max(self.escala.Scale, 0.01)
		local precisa = 56 + Estilo.INSET_ESQ + LARGURA_COLUNA + 24 + 290 + 24 + Estilo.INSET_DIR
		ranking.Visible = conteudo.AbsoluteSize.X <= 0 or larguraVirtual >= precisa
		versao.Position = UDim2.new(1, -18 - Estilo.INSET_DIR, 1, -14)
		local coluna = conteudo:FindFirstChild("Coluna") :: Frame?
		if coluna then
			coluna.Position = UDim2.new(0, 56 + Estilo.INSET_ESQ, 0.5, 0)
		end
	end
	local conexaoEscala = Estilo.escalaMudou:Connect(reposicionar)
	local conexaoTamanho = conteudo:GetPropertyChangedSignal("AbsoluteSize"):Connect(reposicionar)
	conteudo.Destroying:Connect(function()
		conexaoEscala:Disconnect()
		conexaoTamanho:Disconnect()
	end)
	reposicionar()
	local tituloRanking = est:texto("rotulo", `{Emojis.nivel} {Idioma.maiusculas(L("Ranking global", "Global leaderboard"))}`, ranking, 0)
	tituloRanking.TextSize = 14
	local avisoRanking = est:texto("fraco", L("Carregando…", "Loading…"), ranking, 1)
	avisoRanking.TextSize = 13
	local linhasRanking: { any } = {}
	-- cores do cartão (papel claro em qualquer era): na Alta, est.c tem tinta clara e o nome sumia
	local cr = est:paleta(ranking)
	local fotos: { [number]: string } = {}
	for i = 1, 10 do
		local linha = novo("Frame", {
			Name = "Linha" .. i,
			LayoutOrder = 10 + i,
			Size = UDim2.new(1, 0, 0, 36),
			BackgroundColor3 = cr.accent,
			BackgroundTransparency = 1,
			Visible = false,
		}, ranking)
		novo("UICorner", { CornerRadius = UDim.new(0, 6) }, linha)
		local pos = novo("TextLabel", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 2, 0.5, 0),
			Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = CORES_PODIO[i] or cr.panel,
			BackgroundTransparency = if CORES_PODIO[i] then 0 else 1,
			Text = tostring(i),
			FontFace = era.fontes.display,
			TextSize = 13,
			TextColor3 = if CORES_PODIO[i] then Color3.fromRGB(40, 28, 18) else cr.inkMuted,
		}, linha)
		novo("UICorner", { CornerRadius = UDim.new(1, 0) }, pos)
		local foto = novo("ImageLabel", {
			Name = "Foto",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 28, 0.5, 0),
			Size = UDim2.fromOffset(30, 30),
			BackgroundColor3 = cr.rule,
			Image = "",
		}, linha)
		novo("UICorner", { CornerRadius = UDim.new(1, 0) }, foto)
		novo("UIStroke", { Color = cr.ink, Thickness = 1.5, Transparency = 0.3 }, foto)
		local nomeL = novo("TextLabel", {
			Position = UDim2.fromOffset(66, 2),
			Size = UDim2.new(1, -66 - 70, 0, 17),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = Font.new(era.fontes.body.Family, Enum.FontWeight.Bold),
			TextSize = 14,
			TextColor3 = cr.ink,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, linha)
		local nivelL = novo("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 2),
			Size = UDim2.fromOffset(68, 17),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = Font.new(era.fontes.body.Family, Enum.FontWeight.Bold),
			TextSize = 14,
			TextColor3 = cr.accent,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, linha)
		local linhasL = novo("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 19),
			Size = UDim2.fromOffset(68, 14),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = era.fontes.body,
			TextSize = 12,
			TextColor3 = cr.inkMuted,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, linha)
		-- embaixo do nome: o título (pelo nível e pela era da melhor companhia) e o prego dourado de Pioneer
		local tituloL = novo("TextLabel", {
			Position = UDim2.fromOffset(66, 19),
			Size = UDim2.new(1, -66 - 70, 0, 14),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = Font.new(era.fontes.body.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic),
			TextSize = 12,
			TextColor3 = cr.inkMuted,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			RichText = true,
		}, linha)
		-- prego dourado da badge Pioneer, logo depois do nome (o texto "Pioneer" não cabia na linha do título)
		local pregoL = novo("ImageLabel", {
			Name = "Pioneer",
			Position = UDim2.fromOffset(66, 3),
			Size = UDim2.fromOffset(15, 15),
			BackgroundTransparency = 1,
			Image = "rbxassetid://122315803621053",
			Visible = false,
		}, linha)
		linhasRanking[i] = { frame = linha, foto = foto, nome = nomeL, titulo = tituloL, prego = pregoL, nivel = nivelL, linhas = linhasL }
	end
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local function atualizarRanking()
		local remote = remotes:FindFirstChild("Ranking") :: RemoteFunction?
		if not remote then
			return
		end
		local ok, r = pcall(function()
			return remote:InvokeServer()
		end)
		if not ok or type(r) ~= "table" or not conteudo.Parent then
			return
		end
		local lista = r.lista or {}
		avisoRanking.Visible = #lista == 0
		avisoRanking.Text = if r.disponivel == false
			then L("O ranking global aparece no jogo publicado.", "The global leaderboard shows up in the published game.")
			else L("Ainda ninguém no ranking. Ele atualiza a cada poucos minutos.", "No one on the leaderboard yet. It updates every few minutes.")
		for i, l in linhasRanking do
			local item = lista[i]
			l.frame.Visible = item ~= nil
			if item then
				local eu = item.userId == (jogador and jogador.UserId)
				l.frame.BackgroundTransparency = if eu then 0.8 else 1
				l.nome.Text = tostring(item.nome)
				local titulo = Economia.tituloNivel(tonumber(item.nivel) or 1, item.era, Idioma.atual)
				-- quem é Pioneer: o nome encolhe um pouco para o prego caber antes do nível
				l.prego.Visible = item.pioneiro == true
				l.nome.Size = UDim2.new(1, -66 - 70 - (if item.pioneiro then 19 else 0), 0, 17)
				if item.pioneiro then
					task.defer(function()
						local esc = math.max(Estilo.escalaDe(l.nome), 0.01)
						local larg = math.min(l.nome.TextBounds.X, l.nome.AbsoluteSize.X) / esc
						l.prego.Position = UDim2.fromOffset(66 + larg + 4, 3)
					end)
				end
				-- rebirths na frente do título: "🔁 2 · Barão"
				local reb = tonumber(item.rebirths) or 0
				if reb > 0 then
					titulo = `<b>🔁 {reb}</b> · ` .. titulo
				end
				if Equipe[item.userId] then
					titulo = `<font color="#B8382B"><b>{L("Dono", "Owner")}</b></font> · ` .. titulo
				end
				l.titulo.Text = titulo
				l.nivel.Text = `{L("Nível", "Level")} {item.nivel}`
				l.linhas.Text = L(`{item.linhas} linha{if item.linhas == 1 then "" else "s"}`, `{item.linhas} line{if item.linhas == 1 then "" else "s"}`)
				local id = item.userId
				if fotos[id] then
					l.foto.Image = fotos[id]
				else
					l.foto.Image = ""
					task.spawn(function()
						local okFoto, img = pcall(function()
							return Players:GetUserThumbnailAsync(id, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
						end)
						if okFoto and img then
							fotos[id] = img
							if l.frame.Parent and lista[i] == item then
								l.foto.Image = img
							end
						end
					end)
				end
			end
		end
	end
	task.spawn(function()
		while conteudo.Parent do
			if self.aberto then
				atualizarRanking()
			end
			-- enquanto a lista não chegou (servidor recém-aberto), pergunta de novo em poucos segundos
			task.wait(if avisoRanking.Visible then 3 else 30)
		end
	end)

	-- ajusta a escala para a coluna inteira caber na altura da tela
	task.defer(function()
		self._medir()
	end)
	coluna:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self._medir(true)
	end)
end

-- Desliza para a esquerda (o mapa continua embaixo) e para de segurar os cliques.
-- Aviso do grupo Hermit Entertainment: quem entra ganha +10% de lucro em todos os mapas.
-- Fora do grupo: cartão com contorno na cor de destaque da era, pulsando devagar, e o botão que abre o
-- convite do próprio Roblox. No grupo: só uma linha discreta confirmando o bônus.
function Inicio._cartaoGrupo(self: Inicio, est: any, coluna: Instance, estado: any, ordem: number)
	local c = est.c
	local pct = math.round(Economia.BONUS_GRUPO * 100)
	local membro = estado and estado.loja and estado.loja.grupo == true

	local function linhaAtiva(pai: Instance, ordemLinha: number): TextLabel
		local t = est:texto("rotulo", L(
			`{Emojis.confirmar} Bônus do grupo Hermit ativo: +{pct}% de lucro`,
			`{Emojis.confirmar} Hermit group bonus active: +{pct}% profit`
		), pai, ordemLinha)
		t.TextSize = 13
		t.TextColor3 = est:paleta(pai).positive
		return t
	end

	if membro then
		local t = linhaAtiva(coluna, ordem)
		t.Name = "Grupo"
		return
	end

	local cartao = est:cartao({
		Name = "Grupo",
		LayoutOrder = ordem,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, coluna, true)
	est:lista(cartao, 8, true)
	local lista = cartao:FindFirstChildOfClass("UIListLayout")
	if lista then
		lista.VerticalAlignment = Enum.VerticalAlignment.Center
	end

	local textos = novo("Frame", {
		Name = "Textos",
		LayoutOrder = 1,
		Size = UDim2.new(1, -150, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, cartao)
	est:lista(textos, 2)
	local titulo = est:texto("subtitulo", L(`{Emojis.presente} +{pct}% de lucro`, `{Emojis.presente} +{pct}% profit`), textos, 1)
	titulo.TextSize = 17
	local corpo = est:texto("fraco", L(
		"Entre no grupo Hermit Entertainment e ganhe o bônus em todos os mapas.",
		"Join the Hermit Entertainment group and get the bonus on every map."
	), textos, 2)
	corpo.TextSize = 13

	local botao = est:botao("principal", L("Entrar no grupo", "Join group"), cartao, 2)
	botao.Name = "EntrarGrupo"
	botao.Size = UDim2.fromOffset(140, 40)

	-- pulso lento no contorno: chama a atenção sem piscar
	local contorno = cartao:FindFirstChildOfClass("UIStroke")
	local pulso: Tween? = nil
	if contorno then
		pulso = TweenService:Create(contorno, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Thickness = 3.5,
			Transparency = 0.35,
		})
		;(pulso :: Tween):Play()
	end

	local ocupado = false
	local function aviso(txt: string)
		corpo.Text = txt
	end
	botao.Activated:Connect(function()
		if ocupado or not self.aberto then
			return
		end
		ocupado = true
		est:habilitar(botao, false)
		-- convite do Roblox (pode não existir em algum aparelho: aí só confere)
		pcall(function()
			GroupService:PromptJoinAsync(GRUPO_HERMIT)
		end)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local acao = remotes and remotes:FindFirstChild("Acao")
		local ok, resposta = false, nil
		if acao then
			ok, resposta = pcall(function()
				return (acao :: RemoteFunction):InvokeServer("verificarGrupo", {})
			end)
		end
		if ok and type(resposta) == "table" and resposta.ok then
			if pulso then
				pulso:Cancel()
			end
			if cartao.Parent then
				local ordemCartao = cartao.LayoutOrder
				cartao:Destroy()
				local t = linhaAtiva(coluna, ordemCartao)
				t.Name = "Grupo"
			end
			return
		end
		local erro = if ok and type(resposta) == "table" and type(resposta.erro) == "string" then resposta.erro else nil
		aviso(erro or L(
			"Procure Hermit Entertainment em Comunidades, entre e toque em \"Já entrei\".",
			"Find Hermit Entertainment under Communities, join, then tap \"I joined\"."
		))
		botao.Text = L("Já entrei", "I joined")
		task.wait(1)
		ocupado = false
		if botao.Parent then
			est:habilitar(botao, true)
		end
	end)
end

-- Rebirth: aparece quando o jogador já completou algum mapa (ou já fez rebirth). Com os três mapas
-- completos, o botão pede confirmação duas vezes, porque tudo volta ao começo.
function Inicio._cartaoRebirth(self: Inicio, est: any, coluna: Instance, estado: any, ordem: number)
	if not estado then
		return
	end
	local feitos = estado.rebirths or 0
	local completos = 0
	for _, prog in estado.progressoMapas or {} do
		if prog.total and prog.total > 0 and prog.linhas >= prog.total then
			completos += 1
		end
	end
	if feitos == 0 and completos == 0 then
		return
	end
	local cada = math.round(Economia.BONUS_REBIRTH * 100)
	local cartao = est:cartao({
		Name = "Rebirth",
		LayoutOrder = ordem,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, coluna, estado.podeRebirth == true)
	est:lista(cartao, 8, true)
	local lista = cartao:FindFirstChildOfClass("UIListLayout")
	if lista then
		lista.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	local textos = novo("Frame", {
		Name = "Textos",
		LayoutOrder = 1,
		Size = UDim2.new(1, if estado.podeRebirth then -150 else 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, cartao)
	est:lista(textos, 2)
	local titulo = if feitos > 0
		then L(`🔁 Rebirth · {feitos} {if feitos == 1 then "feito" else "feitos"} · +{cada * feitos}% de lucro`, `🔁 Rebirth · {feitos} done · +{cada * feitos}% profit`)
		else "🔁 Rebirth"
	est:texto("subtitulo", titulo, textos, 1).TextSize = 17
	local corpo = est:texto("fraco", if estado.podeRebirth
		then L(`Você completou os três mapas! Recomece tudo do zero e ganhe +{cada}% de lucro para sempre.`,
			`You completed all three maps! Start over from scratch and earn +{cada}% profit forever.`)
		else L(`Complete os três mapas ({completos}/3) para recomeçar do zero e ganhar +{cada}% de lucro para sempre.`,
			`Complete all three maps ({completos}/3) to start over from scratch and earn +{cada}% profit forever.`), textos, 2)
	corpo.TextSize = 13
	if not estado.podeRebirth then
		return
	end
	local botao = est:botao("principal", L("Fazer rebirth", "Rebirth"), cartao, 2)
	botao.Name = "FazerRebirth"
	botao.Size = UDim2.fromOffset(140, 40)
	local confirmando = false
	local ocupado = false
	botao.Activated:Connect(function()
		if ocupado or not self.aberto then
			return
		end
		if not confirmando then
			-- primeiro toque: explica o que se perde e pede o segundo toque
			confirmando = true
			corpo.Text = L("Tem certeza? Dinheiro, trilhos, trens, eras, monumentos e conquistas dos três mapas voltam ao começo. As compras da loja continuam.",
				"Are you sure? Money, tracks, trains, eras, monuments and achievements on all three maps go back to the start. Store purchases stay.")
			botao.Text = L("Confirmar", "Confirm")
			return
		end
		ocupado = true
		est:habilitar(botao, false)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local acao = remotes and remotes:FindFirstChild("Acao")
		local ok, resposta = false, nil
		if acao then
			ok, resposta = pcall(function()
				return (acao :: RemoteFunction):InvokeServer("rebirth", { confirmar = true })
			end)
		end
		if ok and type(resposta) == "table" and resposta.ok then
			self.aoRebirth:Fire(resposta.mensagem)
			return
		end
		corpo.Text = if ok and type(resposta) == "table" and type(resposta.erro) == "string" then resposta.erro else L("Não deu agora. Tente de novo.", "Couldn't do it now. Try again.")
		ocupado = false
		if botao.Parent then
			est:habilitar(botao, true)
		end
	end)
end

function Inicio.fechar(self: Inicio, duracao: number?)
	if not self.aberto then
		return
	end
	self.aberto = false
	local d = duracao or 0.45
	local tw = TweenService:Create(self.raiz, TweenInfo.new(d, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(-1, 0) })
	tw.Completed:Once(function()
		if not self.aberto then
			self.gui.Enabled = false
		end
	end)
	tw:Play()
end

-- Volta a mostrar (botão "Menu inicial" em Ajustes).
function Inicio.abrir(self: Inicio)
	self.aberto = true
	self.gui.Enabled = true
	self.raiz.Position = UDim2.fromScale(-1, 0)
	TweenService:Create(self.raiz, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0, 0) }):Play()
end

function Inicio.destruir(self: Inicio)
	for _, c in self.conexoes do
		c:Disconnect()
	end
	self.gui:Destroy()
	self.aoJogar:Destroy()
end

return Inicio
