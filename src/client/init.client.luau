--!strict
-- Ponto de entrada do cliente: mapa do Brasil + interface da economia.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local Mapas = require(Shared:WaitForChild("Mapas"))
local Assets = require(Shared:WaitForChild("Assets"))
local Economia = require(Shared:WaitForChild("Economia"))
local Tracado = require(Shared:WaitForChild("Tracado"))
local Metas = require(Shared:WaitForChild("Metas"))
local Jornal = require(Shared:WaitForChild("Jornal"))
local Idioma = require(Shared:WaitForChild("Idioma"))
local L = Idioma.L
local Emojis = require(Shared:WaitForChild("Emojis"))
local Equipe = require(Shared:WaitForChild("Equipe"))
local Monumentos = require(Shared:WaitForChild("Monumentos"))
-- Mapas jogáveis; dadosAtual é o do mapa aberto (o servidor diz qual no estado: estado.mapa).
local DADOS: { [string]: any } = {
	brasil = require(Shared:WaitForChild("Dados"):WaitForChild("Brasil")),
	eua = require(Shared:WaitForChild("Dados"):WaitForChild("EUA")),
	europa = require(Shared:WaitForChild("Dados"):WaitForChild("Europa")),
}
local dadosAtual: any = DADOS.eua
local MapaView = require(script:WaitForChild("MapaView"))
local Interface = require(script:WaitForChild("Interface"))
local Menu = require(script:WaitForChild("Menu"))
local Tutorial = require(script:WaitForChild("Tutorial"))
local Decisao = require(script:WaitForChild("Decisao"))
local Diario = require(script:WaitForChild("Diario"))
local Ausencia = require(script:WaitForChild("Ausencia"))
local IncidenteCard = require(script:WaitForChild("IncidenteCard"))
local Incidentes = require(Shared:WaitForChild("Incidentes"))
local Celebracao = require(script:WaitForChild("Celebracao"))
local Estilo = require(script:WaitForChild("Estilo"))
local Ficha = require(script:WaitForChild("Ficha"))
local Som = require(script:WaitForChild("Som"))
local Inicio = require(script:WaitForChild("Inicio"))
local Vinheta = require(script:WaitForChild("Vinheta"))
local Placar = require(script:WaitForChild("Placar"))
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- nomes das eras, das cargas e dos níveis de estação no idioma do jogador
Economia.traduzir(Idioma.atual)
Theme.traduzir(Idioma.atual)
Metas.traduzir(Idioma.atual)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local remoteEstado = Remotes:WaitForChild("Estado") :: RemoteEvent
local remoteAcao = Remotes:WaitForChild("Acao") :: RemoteFunction
local remotePedirEstado = Remotes:WaitForChild("PedirEstado") :: RemoteFunction

-- Pesquisas usam o horário do servidor (o relógio do aparelho pode estar errado).
Economia.relogio = function(): number
	return workspace:GetServerTimeNow()
end

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- painel de debug (temporário): só existe no Studio, quando o servidor cria Remotes.Debug
if game:GetService("RunService"):IsStudio() then
	task.spawn(function()
		local remoteDebug = Remotes:WaitForChild("Debug", 15)
		if remoteDebug and remoteDebug:IsA("RemoteFunction") then
			require(script:WaitForChild("Debug")).iniciar(remoteDebug, playerGui)
		end
	end)
end

-- O jogo é só interface: câmera parada e controles do personagem desligados.
local camera = workspace.CurrentCamera
if camera then
	camera.CameraType = Enum.CameraType.Scriptable
end
task.spawn(function()
	local ok, erro = pcall(function()
		local modulo = jogador:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
		if modulo then
			local playerModule = require(modulo :: ModuleScript) :: any
			playerModule:GetControls():Disable()
		end
	end)
	if not ok then
		warn("[Ferrovia] Não consegui desligar os controles:", erro)
	end
end)
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	-- a lista de jogadores do Roblox cobriria a barra de cima; o ranking do servidor fica no menu
	-- inicial e na aba Companhia (os dados vêm do mesmo placar "leaderstats")
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

local tela = Instance.new("ScreenGui")
tela.Name = "Ferrovia"
tela.IgnoreGuiInset = true
tela.ResetOnSpawn = false
tela.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
tela.Parent = playerGui

-- Painéis, caixa e menu ficam numa segunda tela que respeita a barra do Roblox (botão do menu, chat):
-- o mapa ocupa a tela inteira, mas nada clicável fica embaixo dos botões do Roblox.
local telaUI = Instance.new("ScreenGui")
telaUI.Name = "FerroviaUI"
-- a barra de cima vai até o topo da tela; ela mesma desvia dos botões do Roblox (GuiService.TopbarInset).
-- Ela vai até a borda física da tela; o recorte da câmera do celular é medido pela "AreaSegura" abaixo.
telaUI.ScreenInsets = Enum.ScreenInsets.None
telaUI.DisplayOrder = 1
telaUI.ResetOnSpawn = false
telaUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
telaUI.Parent = playerGui

-- Escala da interface: a tela "virtual" tem pelo menos 1000 x 560 pontos. No computador a escala é 1;
-- num celular deitado (uns 750 x 380), fica perto de 0,68 e tudo cabe: barras, gavetas e painéis.
-- O mapa (tela "Ferrovia") não entra na escala.
local escalaUI = Instance.new("UIScale")
escalaUI.Name = "EscalaUI"
escalaUI.Parent = telaUI
-- tela vazia só para medir a área segura (fora do recorte da câmera e dos cantos arredondados)
local areaSegura = Instance.new("ScreenGui")
areaSegura.Name = "AreaSegura"
areaSegura.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
areaSegura.ResetOnSpawn = false
areaSegura.Enabled = true
areaSegura.Parent = playerGui
local function atualizarEscala()
	-- a tela do mapa (sem UIScale, de borda a borda) é a referência: o AbsoluteSize da FerroviaUI,
	-- que tem UIScale, às vezes vem diferente da tela real e inventava um recorte enorme à direita
	local t, a = tela.AbsoluteSize, areaSegura.AbsoluteSize
	if t.X <= 0 or t.Y <= 0 or a.X <= 0 or a.Y <= 0 then
		return
	end
	-- a escala sai da área segura (o que dá para usar de fato)
	local s = math.clamp(math.min(a.X / 1000, a.Y / 560), 0.6, 1)
	-- recorte de câmera/cantos de celular é pequeno: mais que isso é medida errada
	local MAX_RECORTE = 90
	local esq = math.clamp((areaSegura.AbsolutePosition.X - tela.AbsolutePosition.X) / s, 0, MAX_RECORTE)
	local dir = math.clamp(((tela.AbsolutePosition.X + t.X) - (areaSegura.AbsolutePosition.X + a.X)) / s, 0, MAX_RECORTE)
	Estilo.definirEscala(s, esq, dir) -- antes do UIScale: quem recalcula ao mudar o tamanho já lê a escala nova
	escalaUI.Scale = s
end
telaUI:GetPropertyChangedSignal("AbsoluteSize"):Connect(atualizarEscala)
tela:GetPropertyChangedSignal("AbsoluteSize"):Connect(atualizarEscala)
areaSegura:GetPropertyChangedSignal("AbsoluteSize"):Connect(atualizarEscala)
atualizarEscala()

-- Onde a câmera começa (e volta, em "Reenquadrar"): a região das primeiras linhas, definida nos dados.
local minimo: Vector2 = dadosAtual.foco.min
local maximo: Vector2 = dadosAtual.foco.max

-- Nomes de estações, linhas e projetos no idioma (só alguns mudam, como "Nova York" / "New York").
local function traduzirNomes(idioma: string)
	for _, dados in DADOS do
		local listas = { dados.estacoes, dados.linhas, dados.projetos or {} }
		for _, lista in listas do
			for _, x in lista do
				if x.nomeEn then
					x.nomePt = x.nomePt or x.nome
					x.nome = if idioma == "en" then x.nomeEn else x.nomePt
				end
			end
		end
	end
end
traduzirNomes(Idioma.atual)

local mapa: any = nil

-- Só no Studio: câmera do mapa controlada por código, para gravar vídeos e thumbnails sem mouse
-- simulado (o indicador de clique aparece na gravação). Uso, no cliente:
-- ReplicatedStorage.CameraGravacao:Invoke("cidades", { ids = {"rio", "sao_paulo"}, margem = 80, duracao = 3 })
-- modos: "cidades" (enquadra as estações), "tudo" (o mapa inteiro), "camera" ({ zoom, x, y }), "estado".
if RunService:IsStudio() then
	local camGravacao = Instance.new("BindableFunction")
	camGravacao.Name = "CameraGravacao"
	camGravacao.OnInvoke = function(modo: string, args: any)
		if not mapa then
			return nil
		end
		args = args or {}
		if modo == "estado" then
			return { zoom = mapa.zoom, x = mapa.pan.X, y = mapa.pan.Y, mapa = dadosAtual.id }
		end
		mapa.interagiu = true
		if modo == "camera" then
			mapa:definirCamera(args.zoom or mapa.zoom, Vector2.new(args.x or mapa.pan.X, args.y or mapa.pan.Y))
			return true
		end
		local minimo, maximo = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
		for id, est in dadosAtual.estacoes do
			if modo == "tudo" or table.find(args.ids or {}, id) then
				minimo, maximo = minimo:Min(est.pos), maximo:Max(est.pos)
			end
		end
		if minimo.X == math.huge then
			return false
		end
		if args.duracao then
			mapa:animarPara(minimo, maximo, args.margem, args.duracao)
		else
			mapa:focar(minimo, maximo, args.margem)
		end
		return true
	end
	camGravacao.Parent = ReplicatedStorage
end
local ui: any = nil
local menu: any = nil
local tutorial: any = nil
-- menu inicial aberto: o mapa fica de fundo, sem etiquetas de preço, mãozinha nem pulsos do tutorial
local noMenu = true
local passoVisto: string? = nil -- último passo do tutorial já mostrado no mapa
local decisao: any = nil
local incidenteCard: any = nil
local diario: any = nil
local ficha: any = nil
local placar: any = nil
local ajustesSalvos: { [string]: boolean } = { nomesEstacoes = true, nomesMapa = true, trens = true, musica = true, efeitos = true }
local eraAtual: string? = nil
local ultimoEstado: any = nil
-- Visitando a rede de outro jogador do servidor (só para ver): o pacote dele, ou nil.
local visita: any = nil
local conexoesTela: { RBXScriptConnection } = {}

local function situacoes(estado: any): { [string]: string }
	local s = {}
	for i, linha in dadosAtual.linhas do
		for j, t in linha.trechos do
			s[t.id] = Economia.situacaoTrecho(estado, dadosAtual, i, j)
		end
	end
	return s
end

-- Metas do começo de jogo, desenhadas no mapa como etiquetas de preço que enchem com o dinheiro:
-- os trechos mais baratos que dá para construir, um trem para a linha mais lotada e a melhoria de
-- estação mais barata. Nos passos do tutorial, a mãozinha aponta a etiqueta certa.
local NIVEL_METAS = 10
local function primeiroTrechoLivre(estado: any, linhaId: string?): string?
	for i, linha in dadosAtual.linhas do
		if linha.id == linhaId then
			for j, t in linha.trechos do
				if Economia.situacaoTrecho(estado, dadosAtual, i, j) == "disponivel" then
					return t.id
				end
			end
		end
	end
	return nil
end
local function metasDoMapa(estado: any): { any }
	local metas = {}
	if estado.tutorial and (Economia.nivel(estado)) >= NIVEL_METAS then
		return metas
	end
	local simbolo = dadosAtual.simbolo
	local passo = if not estado.tutorial then Metas.passoTutorial(estado, dadosAtual) else nil
	local alvoTrecho = if passo and (passo.id == "primeiro" or passo.id == "segunda") then primeiroTrechoLivre(estado, passo.alvo) else nil
	local function meio(t: any): Vector2
		return (dadosAtual.estacoes[t.de].pos + dadosAtual.estacoes[t.para].pos) / 2
	end
	-- trechos disponíveis, dos mais baratos
	local livres = {}
	for i, linha in dadosAtual.linhas do
		for j, t in linha.trechos do
			if Economia.situacaoTrecho(estado, dadosAtual, i, j) == "disponivel" then
				table.insert(livres, { t = t, custo = Economia.opcaoTrecho(t, nil).custo })
			end
		end
	end
	table.sort(livres, function(a, b)
		return a.custo < b.custo
	end)
	local function addTrecho(t: any, custo: number)
		table.insert(metas, {
			id = "t:" .. t.id,
			pos = meio(t),
			custo = custo,
			texto = Economia.formatar(custo, simbolo),
			mao = t.id == alvoTrecho,
		})
	end
	-- só o primeiro trilho ganha etiqueta (com a mãozinha); depois, os trechos que forem liberando
	-- piscam no mapa (MapaView) para chamar a atenção
	-- (no tutorial, os dois primeiros trechos: o funil mostrou 31% saindo no passo de estender a linha
	-- quando só o trecho piscava e a caixinha "🚂+" chamava mais a atenção)
	if passo and (passo.id == "primeiro" or passo.id == "segunda") and alvoTrecho then
		for _, l in livres do
			if l.t.id == alvoTrecho then
				addTrecho(l.t, l.custo)
			end
		end
	end
	-- linhas lotadas (passageiro ficando na plataforma): caixinha "🚂+" em cima da linha; um toque compra
	-- um trem (se o dinheiro der) ou abre a ficha. As três mais lotadas, para não encher o mapa.
	-- passo da estação: caixinha com a mãozinha em cima da cidade; um toque melhora (ou abre a ficha)
	if passo and passo.id == "estacao" and passo.alvo and dadosAtual.estacoes[passo.alvo] then
		local custo = Economia.custoMelhoria(estado, dadosAtual, passo.alvo)
		if custo then
			table.insert(metas, {
				id = "est:" .. passo.alvo,
				pos = dadosAtual.estacoes[passo.alvo].pos,
				custo = custo,
				texto = "🏛️+",
				mao = true,
			})
		end
	end
	local emTrecho = passo ~= nil and (passo.id == "primeiro" or passo.id == "segunda")
	if (Economia.nivel(estado) < NIVEL_METAS or not estado.tutorial) and not emTrecho then
		local rede = Economia.rede(estado, dadosAtual)
		local lotadas = {}
		for _, linha in dadosAtual.linhas do
			local falta = Economia.trensFaltando(estado, dadosAtual, linha, rede)
			if falta > 0 and Economia.trechosConstruidos(estado, linha) > 0 then
				table.insert(lotadas, { linha = linha, falta = falta })
			end
		end
		table.sort(lotadas, function(a, b)
			return a.falta > b.falta
		end)
		for k = 1, math.min(3, #lotadas) do
			local linha = lotadas[k].linha
			-- no meio da parte construída da linha
			local feitos = {}
			for _, t in linha.trechos do
				if estado.trechos[t.id] then
					table.insert(feitos, t)
				end
			end
			local t = feitos[math.max(1, math.ceil(#feitos / 2))]
			table.insert(metas, {
				id = "trem:" .. linha.id,
				pos = meio(t),
				custo = Economia.custoTrem(estado, linha),
				texto = "🚂+",
				mao = passo ~= nil and passo.id == "trem" and k == 1,
			})
		end
	end
	return metas
end

-- Trens de cada linha para o mapa animar: a trilha são os trechos construídos, em ordem.
local function trensDoMapa(estado: any): { any }
	local lista = {}
	local rede = Economia.rede(estado, dadosAtual)
	for _, linha in dadosAtual.linhas do
		local pontos: { Vector2 } = {}
		local ids: { string } = {}
		for _, t in linha.trechos do
			if estado.trechos[t.id] then
				if #pontos == 0 then
					table.insert(pontos, dadosAtual.estacoes[t.de].pos)
					table.insert(ids, t.de)
				end
				-- desvios do traçado, com as dobras arredondadas (os mesmos pontos de MapaView): não são estações
				for _, v in Tracado.via(dadosAtual.estacoes[t.de].pos, t.via, dadosAtual.estacoes[t.para].pos) do
					table.insert(pontos, v)
					table.insert(ids, "")
				end
				table.insert(pontos, dadosAtual.estacoes[t.para].pos)
				table.insert(ids, t.para)
			end
		end
		if #pontos >= 2 then
			local situacao = if Economia.trensFaltando(estado, dadosAtual, linha, rede) > 0 then "lotado"
				elseif Economia.trensSobrando(estado, dadosAtual, linha, rede) > 0 then "vazio"
				else "normal"
			table.insert(lista, { id = linha.id, pontos = pontos, ids = ids, n = estado.trens[linha.id] or 0, situacao = situacao })
		end
	end
	return lista
end

-- Frete para o mapa: os trens pegam a carga das produtoras ligadas a um porto (as que rendem frete) e levam
-- até a cidade onde a linha começa. O valor de cada coleta é o que a produtora rende em 4 s.
local function freteDoMapa(estado: any): any
	local coletas: { [string]: { carga: string, valor: number } } = {}
	for id, v in (Economia.valorCargas(estado, dadosAtual)) do
		if v.conectada and v.reaisDia > 0 then
			coletas[id] = { carga = v.carga, valor = v.reaisDia * 4 / 60 }
		end
	end
	local emojis: { [string]: string } = {}
	for id, c in Economia.CARGAS :: any do
		emojis[id] = (Emojis :: any)[c.emoji] or ""
	end
	return {
		emojis = emojis,
		coletas = coletas,
		formatar = function(v: number): string
			return Economia.formatar(v, dadosAtual.simbolo)
		end,
	}
end

local function aplicarNaTela(estado: any)
	(mapa :: any).semDicas = noMenu or visita ~= nil
	mapa:definirSituacao(situacoes(estado))
	mapa:definirMetas(if noMenu or visita then {} else metasDoMapa(estado), estado.dinheiro)
	-- hora de melhorar a estação (passo do tutorial): só a cidade dele cresce e diminui (a maior com
	-- trilho, o Rio no Brasil), para o jogador entender onde tocar
	do
		local pulsar: string? = nil
		local passo = if not estado.tutorial and not noMenu and not visita then Metas.passoTutorial(estado, dadosAtual) else nil
		if passo and passo.id == "estacao" then
			pulsar = passo.alvo
		end
		mapa:pulsarEstacao(pulsar)
		ficha.destaqueMelhoria = pulsar -- e o botão de melhorar na ficha dessa cidade pulsa
		-- segundo trilho noutra linha (na Europa a primeira linha tem um trecho só): se ele está fora
		-- da tela, a câmera mostra o trilho já feito e o próximo juntos
		local idPasso = if passo then passo.id else nil
		if idPasso ~= passoVisto and not noMenu then
			passoVisto = idPasso
			if idPasso == "segunda" then
				local _, _, t = Economia.acharTrecho(dadosAtual, primeiroTrechoLivre(estado, passo.alvo) or "")
				if t then
					local a, b = dadosAtual.estacoes[t.de].pos, dadosAtual.estacoes[t.para].pos
					local tela = mapa.raiz.AbsoluteSize
					local meio = (a + b) / 2 * mapa.zoom + mapa.pan
					if meio.X < 40 or meio.Y < 40 or meio.X > tela.X - 40 or meio.Y > tela.Y - 40 then
						local mn, mx = a:Min(b), a:Max(b)
						for _, linha in dadosAtual.linhas do
							for _, f in linha.trechos do
								if estado.trechos[f.id] then
									local p1, p2 = dadosAtual.estacoes[f.de].pos, dadosAtual.estacoes[f.para].pos
									mn, mx = mn:Min(p1):Min(p2), mx:Max(p1):Max(p2)
								end
							end
						end
						mapa:focar(mn, mx, 90)
					end
				end
			end
		end
		menu:destacarContratos(passo ~= nil and passo.id == "contrato")
	end
	do
		local b = Economia.balanco(estado, dadosAtual)
		local rendas = {}
		for id, l in b.linhas do
			rendas[id] = l.receita
		end
		mapa:definirRendas(rendas, (Economia.nivel(estado)) < 15)
	end
	mapa:definirCargas(Economia.conectadasAoPorto(estado, dadosAtual))
	mapa:definirNiveis(estado.estacoes or {})
	mapa.pinturas = (estado.loja or {}).pinturas == true -- passe Pinturas Especiais: locomotivas douradas
	mapa:definirTrens(trensDoMapa(estado))
	mapa:definirFrete(freteDoMapa(estado))
	local sitMonumentos = {}
	for _, m in Monumentos.doMapa(dadosAtual.id) do
		sitMonumentos[m.id] = Monumentos.situacao(estado, dadosAtual, m)
	end
	mapa:definirMonumentos(sitMonumentos)
	if visita then
		mapa:definirIncidente(nil)
		return -- visitando: a interface (escondida) continua com o estado do próprio jogador
	end
	do
		-- evento no mapa (protesto, greve...): desenhado na cidade ou no meio da linha
		local inc = estado.incidente
		local def = inc and Incidentes.achar(inc.id)
		if inc and def and not noMenu then
			local placas = {}
			for _, p in def.placas or {} do
				table.insert(placas, if Idioma.atual == "en" then p.en else p.pt)
			end
			mapa:definirIncidente({
				chave = `{inc.id}:{inc.em}`,
				visual = def.visual,
				pos = Incidentes.posicao(def, inc.alvo, estado, dadosAtual),
				placas = placas,
				-- muvuca nos protestos e greves, multidão animada na festa
				criarSom = function()
					local nome = ({ festa = "festa", protesto = "muvuca", greve = "muvuca", quebra = "vapor", vip = "chique" } :: any)[def.visual]
					return if nome then Som.ambiente(nome) else nil
				end,
				-- volume de cada um (o grupo de efeitos ainda multiplica por 0,35)
				volume = ({ festa = 1.6, protesto = 2.5, greve = 2.5, quebra = 2.5, vip = 2 } :: any)[def.visual] or 1.5,
				aoVolume = Som.abafar,
			})
		else
			mapa:definirIncidente(nil)
		end
	end
	ui:atualizarEstado(estado)
	menu:atualizarEstado(estado)
	tutorial:atualizarEstado(estado)
	decisao:atualizarEstado(estado)
	incidenteCard:atualizarEstado(estado)
	diario:atualizarEstado(estado)
	ficha:atualizarEstado(estado)
end

-- Mensagem do sistema no chat (TextChatService novo). Usada para as conquistas: a sua e a dos outros jogadores.
local TextChatService = game:GetService("TextChatService")
local COR_CHAT = "#E8B04A"
local COR_EQUIPE = "#FF6B5B" -- vermelho da etiqueta [Owner] (Leonardo e Enzo)
local COR_PODIO_CHAT = { "#F2C230", "#9AA3AF", "#C4783A" } -- ouro, prata, bronze (Hora do Rush)
local COR_PIONEIRO = "#5FD17A" -- verde do título Pioneer (primeiros jogadores, até 31/12/2026)
local function chatSistema(texto: string)
	task.spawn(function()
		local canais = TextChatService:FindFirstChild("TextChannels") or TextChatService:WaitForChild("TextChannels", 10)
		local sistema = canais and canais:FindFirstChild("RBXSystem")
		if sistema and sistema:IsA("TextChannel") then
			pcall(function()
				local seguro = texto:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
				sistema:DisplaySystemMessage(`<font color="{COR_CHAT}">{seguro}</font>`)
			end)
		end
	end)
end

-- Etiqueta no chat: [título] antes do nome, pelo nível e pela era do mapa aberto de quem escreveu
-- (o título sai no idioma de quem lê). Só para mensagens de jogadores; as do sistema ficam como estão.
TextChatService.OnIncomingMessage = function(mensagem: TextChatMessage)
	local props = Instance.new("TextChatMessageProperties")
	local fonte = mensagem.TextSource
	if fonte then
		local jogador = Players:GetPlayerByUserId(fonte.UserId)
		local nivel = jogador and (jogador:GetAttribute("NivelMapa") or jogador:GetAttribute("Nivel"))
		if jogador and type(nivel) == "number" then
			local titulo = Economia.tituloNivel(nivel, jogador:GetAttribute("Era") :: string?, Idioma.atual)
			local pioneiro = if jogador:GetAttribute("Pioneiro") == true
				then `<font color="{COR_PIONEIRO}">[{L("Pioneiro", "Pioneer")}]</font> `
				else ""
			local equipe = if Equipe[jogador.UserId] then `<font color="{COR_EQUIPE}"><b>[{L("Dono", "Owner")}]</b></font> ` else ""
			-- pódio da última Hora do Rush: o nome pintado de ouro, prata ou bronze
			local podio = jogador:GetAttribute("PodioRush")
			local nomeChat = mensagem.PrefixText
			if type(podio) == "number" and COR_PODIO_CHAT[podio] then
				nomeChat = `<font color="{COR_PODIO_CHAT[podio]}">{nomeChat}</font>`
			end
			props.PrefixText = equipe .. pioneiro .. `<font color="{COR_CHAT}">[{titulo}]</font> ` .. nomeChat
		end
	end
	return props
end

-- Novidades que o servidor manda uma vez só (contrato, medalha, nível, linha completa): viram avisos em fila.
local function fonteComemoracao(): Font?
	local tema = Theme.PorId[eraAtual or "vapor"] or Theme.PorId.vapor
	return tema and tema.fontes and tema.fontes.display or nil
end

-- Conquistas que chegaram juntas (até 1,5 s uma da outra) viram uma comemoração, um aviso e uma
-- linha no chat só.
local medalhasPendentes: { any } = {}
local medalhasAte = 0
local function anunciarMedalhas()
	if #medalhasPendentes == 0 or os.clock() < medalhasAte then
		return
	end
	local lista = medalhasPendentes
	medalhasPendentes = {}
	local eu = Players.LocalPlayer.DisplayName
	Som.efeito("premio")
	if #lista == 1 then
		local m = lista[1]
		ui:enfileirar(L(`{Emojis.medalha} Medalha: {m.nome}! +{m.xp} XP`, `{Emojis.medalha} Medal: {m.nome}! +{m.xp} XP`), 4)
		Celebracao.mostrar({ emoji = Emojis.medalha, titulo = L("CONQUISTA!", "ACHIEVEMENT!"), sub = m.nome, detalhe = `+{m.xp} XP`, fonte = fonteComemoracao() })
		chatSistema(L(`{Emojis.medalha} {eu} ganhou a conquista "{m.nome}"!`, `{Emojis.medalha} {eu} earned the achievement "{m.nome}"!`))
		return
	end
	local xp, nomes = 0, {}
	for i, m in lista do
		xp += m.xp
		if i <= 2 then
			table.insert(nomes, `"{m.nome}"`)
		end
	end
	local resto = #lista - #nomes
	local listaTxt = table.concat(nomes, ", ")
	ui:enfileirar(L(`{Emojis.medalha} {#lista} medalhas: {listaTxt}{if resto > 0 then ` e mais {resto}` else ""}! +{xp} XP`, `{Emojis.medalha} {#lista} medals: {listaTxt}{if resto > 0 then ` and {resto} more` else ""}! +{xp} XP`), 5)
	Celebracao.mostrar({
		emoji = Emojis.medalha,
		titulo = L(`{#lista} CONQUISTAS!`, `{#lista} ACHIEVEMENTS!`),
		sub = table.concat(nomes, " · ") .. (if resto > 0 then L(` e mais {resto}`, ` and {resto} more`) else ""),
		detalhe = `+{xp} XP`,
		fonte = fonteComemoracao(),
	})
	chatSistema(L(`{Emojis.medalha} {eu} ganhou {#lista} conquistas: {listaTxt}{if resto > 0 then ` e mais {resto}` else ""}!`, `{Emojis.medalha} {eu} earned {#lista} achievements: {listaTxt}{if resto > 0 then ` and {resto} more` else ""}!`))
end

local function avisarEventos(estado: any)
	local simbolo = dadosAtual.simbolo
	for _, ev in estado.eventos or {} do
		if ev.tipo == "incidente" then
			local def = Incidentes.achar(ev.id)
			if def then
				ui:enfileirar(L(`{def.emoji} Algo está acontecendo no mapa! Toque no desenho para decidir.`, `{def.emoji} Something is happening on the map! Tap the drawing to decide.`), 5)
			end
		elseif ev.tipo == "contrato" and ev.cumprido then
			Som.efeito("premio")
			ui:enfileirar(L(`{Emojis.contratos} Contrato cumprido! Prêmio: {Economia.formatar(ev.premio, simbolo)}`, `{Emojis.contratos} Contract completed! Reward: {Economia.formatar(ev.premio, simbolo)}`), 5)
		elseif ev.tipo == "contrato" then
			ui:enfileirar(L(`{Emojis.relogio} O prazo do contrato acabou. Há ofertas novas na aba Contratos.`, `{Emojis.relogio} The contract deadline ran out. There are new offers in the Contracts tab.`), 5)
		elseif ev.tipo == "medalha" then
			-- juntas num aviso só (ver anunciarMedalhas): construir tudo de uma vez soltava várias seguidas
			local m = Metas.acharMedalha(ev.id)
			if m then
				table.insert(medalhasPendentes, m)
				medalhasAte = os.clock() + 1.5
				task.delay(1.6, anunciarMedalhas)
			end
		elseif ev.tipo == "monumento" then
			local m = Monumentos.achar(dadosAtual.id, ev.id)
			if m then
				local nome = Idioma.t(m.nome)
				Som.efeito("conquista")
				ui:enfileirar(L(`{Emojis.monumento} Monumento construído: {nome}! +5% de renda no mapa`, `{Emojis.monumento} Monument built: {nome}! +5% income on this map`), 5)
				Celebracao.mostrar({
					emoji = Emojis.monumento,
					titulo = L("MONUMENTO!", "MONUMENT!"),
					sub = nome,
					detalhe = L("+5% de renda no mapa", "+5% income on this map"),
					grande = true,
					fonte = fonteComemoracao(),
				})
				local eu = Players.LocalPlayer.DisplayName
				chatSistema(L(`{Emojis.monumento} {eu} construiu "{nome}"!`, `{Emojis.monumento} {eu} built "{nome}"!`))
			end
		elseif ev.tipo == "nivel" then
			Som.efeito("conquista")
			ui:enfileirar(L(`{Emojis.nivel} Nível {ev.nivel}: {ev.titulo}! Bônus de receita: +{ev.nivel - 1}%`, `{Emojis.nivel} Level {ev.nivel}: {ev.titulo}! Income bonus: +{ev.nivel - 1}%`), 5)
			Celebracao.mostrar({
				emoji = Emojis.nivel,
				titulo = L(`NÍVEL {ev.nivel}!`, `LEVEL {ev.nivel}!`),
				sub = tostring(ev.titulo or ""),
				detalhe = L(`Receita +{ev.nivel - 1}%`, `Income +{ev.nivel - 1}%`),
				grande = true,
				fonte = fonteComemoracao(),
			})
		elseif ev.tipo == "linha" then
			Som.efeito("conquista")
			ui:enfileirar(L(`{Emojis.confirmar} Linha completa: {ev.nome}!`, `{Emojis.confirmar} Line complete: {ev.nome}!`), 4)
			Celebracao.mostrar({ emoji = Emojis.linhas, titulo = L("LINHA COMPLETA!", "LINE COMPLETE!"), sub = tostring(ev.nome or ""), grande = true, fonte = fonteComemoracao() })
		elseif ev.tipo == "compra" then
			Som.efeito("premio")
			ui:enfileirar(`{Emojis.loja} {L("Obrigado pela compra!", "Thanks for your purchase!")} {ev.texto or ""}`, 5)
		elseif ev.tipo == "jornal" then
			Som.efeito("jornal")
			local manchete = Jornal.textos({ id = ev.id, alvo = ev.alvo, tipo = ev.tipoEfeito or "" }, dadosAtual, Idioma.atual)
			ui:enfileirar(L(`{Emojis.jornal} EXTRA! {manchete}`, `{Emojis.jornal} EXTRA! {manchete}`), 6)
			menu:marcarJornal()
		end
	end
end

local function agir(tipo: string, args: any)
	if visita then
		return -- na rede dos outros só se olha
	end
	local resposta = remoteAcao:InvokeServer(tipo, args)
	if resposta and not resposta.ok then
		Som.efeito("erro")
		ui:avisar(`{Emojis.alerta} {resposta.erro or L("Não deu certo.", "That didn't work.")}`)
	elseif resposta and resposta.ok then
		if tipo == "trem" then
			-- apito a vapor até o Diesel; nas eras Elétrica e Alta, um sinal eletrônico
			Som.efeito(if eraAtual == "vapor" or eraAtual == "diesel" then "apito" else "sinal")
		elseif tipo == "construir" or tipo == "melhorarEstacao" or tipo == "completarFrotas" or tipo == "construirTudo" or tipo == "modernizar" then
			Som.efeito("compra")
		elseif tipo == "resgatarMissao" or tipo == "tomarEmprestimo" or tipo == "diario" then
			Som.efeito("premio")
		end
		if tipo == "diario" then
			Celebracao.mostrar({ emoji = Emojis.presente, titulo = L("RECOMPENSA!", "REWARD!"), sub = tostring(resposta.mensagem or ""), grande = true, fonte = fonteComemoracao() })
		elseif (tipo == "tutorial" and not (args and args.pular))
			or (tipo == "aceitarContrato" and type(resposta.mensagem) == "string" and string.find(resposta.mensagem, "Tutorial", 1, true)) then
			-- fim do tutorial: comemoração grande com o prêmio
			Som.efeito("premio")
			Celebracao.mostrar({
				emoji = Emojis.presente,
				titulo = L("TUTORIAL COMPLETO!", "TUTORIAL COMPLETE!"),
				sub = `+ {Economia.formatar(Metas.PREMIO_TUTORIAL, dadosAtual.simbolo)}`,
				detalhe = L("Agora é com você: complete linhas para liberar as próximas!", "Now it's up to you: complete lines to unlock the next ones!"),
				grande = true,
				fonte = fonteComemoracao(),
			})
		elseif resposta.mensagem then
			ui:avisar(`{Emojis.confirmar} {resposta.mensagem}`, 3)
		elseif tipo == "acelerar" then
			ui:avisar(L(`{Emojis.velocidade} Estudo concluído na hora!`, `{Emojis.velocidade} Study finished instantly!`), 2)
		elseif tipo == "melhorarEstacao" then
			ui:avisar(L(`{Emojis.melhorar} Estação melhorada!`, `{Emojis.melhorar} Station upgraded!`), 2)
		elseif tipo == "trem" then
			ui:avisar(L(`{Emojis.trens} Trem comprado!`, `{Emojis.trens} Train bought!`), 2)
		elseif tipo == "aceitarContrato" or tipo == "trocarOfertas" or tipo == "tutorial" or tipo == "resolverEvento" then
			-- sem aviso próprio: a tela já mostra o que mudou
		elseif tipo == "venderTrem" then
			ui:avisar(L(`{Emojis.dinheiro} Trem vendido.`, `{Emojis.dinheiro} Train sold.`), 2)
		elseif tipo == "construir" then
			ui:avisar(L(`{Emojis.construir} Trecho construído!`, `{Emojis.construir} Section built!`), 2)
			-- se o trecho novo fez a linha precisar de mais trens, avisa
			task.delay(0.4, function()
				local linha = Economia.acharTrecho(dadosAtual, args.trecho)
				local estado = ui.estado
				local faltando = if linha and estado then Economia.trensFaltando(estado, dadosAtual, linha) else 0
				if linha and faltando > 0 then
					ui:avisar(L(`{Emojis.trens} A linha {linha.nome} cresceu: faltam {faltando} trem(ns) para levar todos os passageiros.`, `{Emojis.trens} The {linha.nome} line grew: {faltando} more train(s) needed to carry every passenger.`), 5)
				end
			end)
		end
	end
end

local abrirMenuInicial: () -> () -- definida mais abaixo (menu inicial)
local visitarRede: (userId: number) -> () -- definida mais abaixo (visitas)
local amigosPlacar = 0 -- amigos no servidor (bônus), para o placar novo começar certo

-- Monta (ou remonta, ao trocar de era) o mapa e a interface com o visual da era.
local function montar(eraId: string, mapaNovo: boolean?)
	local era = Theme.PorId[eraId] or Theme.PorId.vapor
	local idMar = era.marPadrao and (Assets.Ids :: any)[era.marPadrao]
	era.marTextura = if idMar and idMar ~= "rbxassetid://0" then idMar else nil

	local camera: { zoom: number, pan: Vector2 }? = nil
	local selecionado: string? = nil
	local cidadeAberta: string? = nil
	if mapa then
		if not mapaNovo then -- outro país: começa enquadrado nas primeiras linhas dele
			camera = { zoom = mapa.zoom, pan = mapa.pan }
			selecionado = ui.trechoAberto
			cidadeAberta = ficha.aberta
		end
		ficha:destruir()
		for _, c in conexoesTela do
			c:Disconnect()
		end
		table.clear(conexoesTela)
		ui:destruir()
		placar:destruir()
		menu:destruir()
		tutorial:destruir()
		decisao:destruir()
		incidenteCard:destruir()
		diario:destruir()
		mapa:destruir()
	end

	mapa = MapaView.new(tela, (Mapas :: any)[dadosAtual.id], dadosAtual, era)
	-- vinheta: bordas do mapa escurecidas (só com o kit clássico); não pega cliques
	local vinheta = tela:FindFirstChild("Vinheta") :: ImageLabel?
	if not vinheta then
		local v = Instance.new("ImageLabel")
		v.Name = "Vinheta"
		v.Size = UDim2.fromScale(1, 1)
		v.BackgroundTransparency = 1
		v.ScaleType = Enum.ScaleType.Stretch
		v.ZIndex = 100
		v.Interactable = false
		v.Parent = tela
		-- segunda camada da mesma imagem: bordas mais escuras sem outra peça
		local dupla = v:Clone()
		dupla.Name = "Dupla"
		dupla.Size = UDim2.fromScale(1, 1)
		dupla.Parent = v
		vinheta = v
	end
	local kitVinheta = (Assets.KitUI :: any)[era.kit or ""]
	local idVinheta = kitVinheta and kitVinheta.vinheta and kitVinheta.vinheta.id
	local imgVinheta = vinheta :: ImageLabel
	imgVinheta.Image = if idVinheta and idVinheta ~= "rbxassetid://0" then idVinheta else ""
	local dupla = imgVinheta:FindFirstChild("Dupla") :: ImageLabel?
	if dupla then
		dupla.Image = imgVinheta.Image
	end
	ui = Interface.new(telaUI, era, dadosAtual)
	ui.eras = Theme.PorId
	menu = Menu.new(telaUI, era, dadosAtual)
	tutorial = Tutorial.new(telaUI, era, dadosAtual)
	decisao = Decisao.new(telaUI, era, dadosAtual)
	incidenteCard = IncidenteCard.new(telaUI, era, dadosAtual)
	diario = Diario.new(telaUI, era)
	ficha = Ficha.new(telaUI, era, dadosAtual)
	-- ranking dos jogadores do servidor (canto de cima à direita); some quando o painel do trecho abre ali
	placar = Placar.new(telaUI, era, dadosAtual.simbolo)
	placar:definirAmigos(amigosPlacar)
	table.insert(conexoesTela, placar.aoVisitar.Event:Connect(function(userId: number)
		visitarRede(userId)
	end))
	table.insert(conexoesTela, ui.painel:GetPropertyChangedSignal("Visible"):Connect(function()
		placar:esconder(ui.painel.Visible)
	end))
	menu.ajustes = ajustesSalvos
	for chave, valor in ajustesSalvos do
		mapa:definirAjuste(chave, valor)
	end
	eraAtual = eraId

	table.insert(conexoesTela, menu.aoAgir.Event:Connect(agir))
	table.insert(conexoesTela, menu.aoConcluirProjeto.Event:Connect(function(p: any)
		ui:avisar(L(`{Emojis.gabinete} Projeto aprovado: {p.nome}! A linha já pode ser construída.`, `{Emojis.gabinete} Project approved: {p.nome}! The line can now be built.`), 6)
	end))
	-- o painel do menu acompanha a altura do caixa (que cresce quando aparece o botão da era)
	local function reposicionar()
		-- posição relativa à tela do jogo (as posições absolutas vêm deslocadas pela barra do Roblox)
		local origem = (ui.hud.Parent :: any).AbsolutePosition.Y
		menu:posicionarAbaixoDe(Estilo.px(ui.hud.AbsolutePosition.Y - origem + ui.hud.AbsoluteSize.Y))
		-- a câmera do mapa pode passar das bordas pela altura das barras (cidades da borda não ficam presas debaixo delas)
		local raiz = mapa.raiz
		local barraMenu = menu.barra :: GuiObject?
		local topo = ui.hud.AbsolutePosition.Y + ui.hud.AbsoluteSize.Y - raiz.AbsolutePosition.Y
		local base = if barraMenu then raiz.AbsolutePosition.Y + raiz.AbsoluteSize.Y - barraMenu.AbsolutePosition.Y else 0
		mapa:definirFolgas(topo, base)
	end
	table.insert(conexoesTela, ui.hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(reposicionar))
	task.defer(reposicionar)
	table.insert(conexoesTela, menu.aoZoom.Event:Connect(function(fator: number)
		local centro = mapa.raiz.AbsolutePosition + mapa.raiz.AbsoluteSize / 2
		mapa.interagiu = true
		mapa:zoomEm(mapa.zoom * fator, centro)
	end))
	table.insert(conexoesTela, menu.aoAjuste.Event:Connect(function(chave: string, valor: boolean)
		if chave == "reenquadrar" then
			mapa:focar(minimo, maximo, 80)
		elseif chave == "menuInicial" then
			abrirMenuInicial()
		elseif chave == "musica" or chave == "efeitos" then
			ajustesSalvos[chave] = valor
			Som.definir(chave, valor)
		else
			ajustesSalvos[chave] = valor
			mapa:definirAjuste(chave, valor)
		end
	end))
	-- enquadra a linha e abre o próximo trecho a construir (ou o primeiro)
	local function focarLinha(linhaId: string)
		local mn = Vector2.new(math.huge, math.huge)
		local mx = Vector2.new(-math.huge, -math.huge)
		local alvo: string? = nil
		for i, linha in dadosAtual.linhas do
			if linha.id == linhaId then
				for j, t in linha.trechos do
					for _, id in { t.de, t.para } do
						local p = dadosAtual.estacoes[id].pos
						mn, mx = mn:Min(p), mx:Max(p)
					end
					if not alvo and ultimoEstado and Economia.situacaoTrecho(ultimoEstado, dadosAtual, i, j) ~= "construido" then
						alvo = t.id
					end
				end
				alvo = alvo or linha.trechos[1].id
			end
		end
		if alvo then
			ficha:fechar()
			mapa.interagiu = true
			mapa:focar(mn, mx, 140)
			mapa:selecionar(alvo, linhaId)
			ui:abrir(alvo)
		end
	end
	-- a ficha da cidade e o painel do trecho ocupam o mesmo canto: só um aberto por vez
	local function abrirCidade(id: string)
		ui:fechar()
		mapa:selecionar(nil)
		ficha:abrir(id)
	end
	table.insert(conexoesTela, ficha.aoAgir.Event:Connect(agir))
	table.insert(conexoesTela, ficha.aoFocarLinha.Event:Connect(focarLinha))
	table.insert(conexoesTela, menu.aoFocarLinha.Event:Connect(focarLinha))
	-- o painel da direita e a ficha/concessão ocupam o mesmo canto: só um aberto por vez
	table.insert(conexoesTela, menu.aoAbrirDireita.Event:Connect(function()
		ficha:fechar()
		ui:fechar()
		mapa:selecionar(nil)
	end))
	table.insert(conexoesTela, tutorial.aoAgir.Event:Connect(agir))
	table.insert(conexoesTela, decisao.aoAgir.Event:Connect(agir))
	table.insert(conexoesTela, incidenteCard.aoAgir.Event:Connect(agir))
	table.insert(conexoesTela, mapa.aoIncidente.Event:Connect(function()
		Som.efeito("clique")
		incidenteCard:abrir()
	end))
	table.insert(conexoesTela, diario.aoAgir.Event:Connect(agir))
	table.insert(conexoesTela, tutorial.aoAcao.Event:Connect(function(acao: string, alvo: string?)
		if acao == "linha" and alvo then
			focarLinha(alvo)
		elseif acao == "estacao" and alvo then
			local p = dadosAtual.estacoes[alvo].pos
			local folga = Vector2.new(60, 60)
			mapa.interagiu = true
			mapa:focar(p - folga, p + folga, 140)
			abrirCidade(alvo)
		elseif acao == "aba" and alvo then
			menu:abrirAba(alvo)
		end
	end))

	-- etiqueta de meta: se o dinheiro dá, faz na hora; se não, abre a ficha para ver o que é
	table.insert(conexoesTela, mapa.aoMeta.Event:Connect(function(id: string)
		local estado = ultimoEstado
		if not estado then
			return
		end
		local tipo, alvo = string.match(id, "^(%a+):(.+)$")
		if tipo == "t" and alvo then
			local _, _, t = Economia.acharTrecho(dadosAtual, alvo)
			if t and estado.dinheiro >= Economia.opcaoTrecho(t, nil).custo then
				agir("construir", { trecho = alvo })
			else
				ficha:fechar()
				mapa:selecionar(alvo)
				ui:abrir(alvo)
			end
		elseif tipo == "trem" and alvo then
			local linha = nil
			for _, l in dadosAtual.linhas do
				if l.id == alvo then
					linha = l
				end
			end
			if linha and estado.dinheiro >= Economia.custoTrem(estado, linha) then
				agir("trem", { linha = alvo })
			elseif linha then
				focarLinha(alvo)
			end
		elseif tipo == "est" and alvo then
			local custo = Economia.custoMelhoria(estado, dadosAtual, alvo)
			if custo and estado.dinheiro >= custo then
				agir("melhorarEstacao", { estacao = alvo })
			else
				abrirCidade(alvo)
			end
		end
	end))
	table.insert(conexoesTela, mapa.aoTocar.Event:Connect(function(pontoMapa: Vector2)
		-- estação tem prioridade sobre trecho quando o toque cai em cima dela; o ícone de um
		-- monumento abre a ficha da cidade dele, onde dá para construir
		local estacao = mapa:estacaoProxima(pontoMapa, 14) or mapa:monumentoProximo(pontoMapa, 4)
		if estacao then
			abrirCidade(estacao)
			return
		end
		ficha:fechar()
		local id = mapa:trechoProximo(pontoMapa, 22)
		mapa:selecionar(id)
		if id then
			ui:abrir(id)
		else
			ui:fechar()
		end
	end))
	table.insert(conexoesTela, ui.aoFechar.Event:Connect(function()
		mapa:selecionar(nil)
	end))
	table.insert(conexoesTela, ui.aoAgir.Event:Connect(agir))

	task.spawn(function()
		while mapa.raiz.AbsoluteSize.X <= 0 do
			task.wait()
		end
		mapa:_atualizarZoomMin()
		if camera then
			mapa.interagiu = true
			mapa.zoom = -1
			mapa:definirCamera(camera.zoom, camera.pan)
		else
			mapa:focar(minimo, maximo, 80)
		end
	end)

	if ultimoEstado then
		aplicarNaTela(ultimoEstado)
		if selecionado then
			mapa:selecionar(selecionado)
			ui:abrir(selecionado)
		elseif cidadeAberta then
			ficha:abrir(cidadeAberta)
		end
	end
end

-- ---------------------------------------------------------------- menu inicial

-- Enquanto o menu está aberto, a interface some e o mapa da companhia passeia devagar pelo país,
-- de cidade grande em cidade grande (provisório: um fundo mais caprichado pode vir depois).
local inicio = Inicio.new(playerGui)
telaUI.Enabled = false
local passeio: RBXScriptConnection? = nil
local ROTEIROS: { [string]: { string } } = {
	brasil = { "recife", "salvador", "brasilia", "rio", "sao_paulo", "curitiba", "porto_alegre" },
	eua = { "seattle", "san_francisco", "los_angeles", "denver", "chicago", "new_york", "washington", "atlanta", "new_orleans", "houston" },
	europa = { "lisboa", "madrid", "barcelona", "marseille", "milano", "roma", "wien", "berlin", "amsterdam", "london", "paris" },
}
local SEGUNDOS_POR_TRECHO = 16

local function pararPasseio()
	if passeio then
		passeio:Disconnect()
		passeio = nil
	end
	if mapa then
		mapa.bloqueado = false
	end
end

-- Presente da 0.1.4 para quem já jogava: guardado até o jogador sair do menu inicial.
local presentePendente: number? = nil
local function mostrarPresente()
	local valor = presentePendente
	if not valor or noMenu then
		return
	end
	presentePendente = nil
	task.delay(1.2, function()
		Som.efeito("premio")
		Celebracao.mostrar({
			emoji = Emojis.loja,
			titulo = L("ATUALIZAÇÃO 0.1.4", "UPDATE 0.1.4"),
			sub = "+ " .. Economia.formatar(valor, dadosAtual.simbolo),
			detalhe = L("Um presente pelo rebalanceamento. Cada era agora tem ferrovias novas!", "A gift for the rebalance. Every era now has new railways!"),
			grande = true,
			fonte = fonteComemoracao(),
		})
	end)
end

-- Renda offline: o resumo chega no primeiro estado (ainda no menu) e a tabelinha abre ao entrar no mapa.
-- A recompensa diária espera esta janela fechar para não aparecerem as duas juntas.
local offlinePendente: { any }? = nil
local function mostrarAusencia()
	local resumo = offlinePendente
	if not resumo or noMenu then
		return
	end
	offlinePendente = nil
	if diario then
		diario.esperarAte = math.huge
		diario:_mostrar()
	end
	task.delay(0.6, function()
		Som.efeito("premio")
		Ausencia.mostrar(telaUI, Theme.PorId[eraAtual] or Theme.PorId.vapor, resumo, function()
			Som.efeito("compra")
			if diario then
				diario.esperarAte = os.clock() + 1.5
				task.delay(1.6, function()
					if diario and diario.caixa.Parent then
						diario:_mostrar()
					end
				end)
			end
		end)
	end)
end

local function iniciarPasseio()
	if passeio then
		return
	end
	local pontos: { Vector2 } = {}
	for _, id in ROTEIROS[dadosAtual.id] or {} do
		local e = dadosAtual.estacoes[id]
		if e then
			table.insert(pontos, e.pos)
		end
	end
	if #pontos < 2 then
		return
	end
	local inicioPasseio = os.clock()
	passeio = RunService.RenderStepped:Connect(function()
		if not mapa or mapa.raiz.AbsoluteSize.X <= 0 then
			return
		end
		mapa.bloqueado = true
		-- vai e volta pelo roteiro; em cada trecho, desacelera perto das cidades
		local n = #pontos - 1
		local u = ((os.clock() - inicioPasseio) / SEGUNDOS_POR_TRECHO) % (2 * n)
		if u > n then
			u = 2 * n - u
		end
		local i = math.clamp(math.floor(u) + 1, 1, n)
		local f = u - (i - 1)
		f = f * f * (3 - 2 * f)
		local p = pontos[i]:Lerp(pontos[i + 1], f)
		local tela = mapa.raiz.AbsoluteSize
		local z = math.max(mapa.zoomMin * 2.4, 0.5)
		-- a cidade fica um pouco à direita do centro: a coluna do menu ocupa a esquerda
		mapa:definirCamera(z, Vector2.new(tela.X * 0.62, tela.Y * 0.5) - p * z)
	end)
end

inicio.aoJogar.Event:Connect(function(mapaId: string)
	-- passo "Pressed Play" do funil de onboarding (o servidor só conta uma vez, e só para jogadores novos)
	task.spawn(function()
		pcall(function()
			remoteAcao:InvokeServer("funil", {})
		end)
	end)
	-- outro país: o servidor troca o mapa e manda o estado; espera chegar antes de fechar o menu
	if ultimoEstado and mapaId and mapaId ~= ultimoEstado.mapa then
		local resposta = remoteAcao:InvokeServer("mapa", { mapa = mapaId })
		if not (resposta and resposta.ok) then
			return
		end
		local t0 = os.clock()
		while (not ultimoEstado or ultimoEstado.mapa ~= mapaId) and os.clock() - t0 < 8 do
			task.wait(0.1)
		end
	end
	inicio:fechar()
	noMenu = false
	mostrarPresente()
	mostrarAusencia()
	if ultimoEstado and mapa then
		aplicarNaTela(ultimoEstado)
	end
	Som.definirMenu(false)
	pararPasseio()
	telaUI.Enabled = true
	if mapa then
		mapa.interagiu = true
		mapa:focar(minimo, maximo, 80)
	end
	-- jogador novo: em vez de esperar ele achar o primeiro trilho, o mapa vai até lá e abre a ficha
	-- com o botão Construir em destaque (no funil, um terço saía antes do primeiro trecho)
	task.delay(0.9, function()
		local passo = tutorial and tutorial.passo
		if passo and passo.id == "primeiro" and passo.alvo and ultimoEstado then
			-- bem de perto: o primeiro trilho ocupa a tela, com a etiqueta de preço e a mãozinha em
			-- cima; depois de construir, a câmera abre devagar até a região
			local alvo = primeiroTrechoLivre(ultimoEstado, passo.alvo)
			local _, _, t = Economia.acharTrecho(dadosAtual, alvo or "")
			if t then
				local a, b = dadosAtual.estacoes[t.de].pos, dadosAtual.estacoes[t.para].pos
				mapa:focar(a:Min(b), a:Max(b), 60)
			end
		end
	end)
end)

abrirMenuInicial = function()
	if ultimoEstado then
		inicio:montar(ultimoEstado, Theme.PorId[ultimoEstado.era] or Theme.PorId.vapor, dadosAtual)
	end
	inicio:abrir()
	noMenu = true
	if ultimoEstado and mapa then
		aplicarNaTela(ultimoEstado)
	end
	Som.definirMenu(true)
	telaUI.Enabled = false
	iniciarPasseio()
end

-- ---------------------------------------------------------------- estado vindo do servidor

local trocandoEra = false

-- O servidor mudou o mapa aberto (o jogador escolheu outro país no menu inicial): troca os dados, os
-- anos das eras e a música, e remonta tudo do zero.
local function trocarMapa(id: string)
	local dados = DADOS[id]
	if not dados then
		return
	end
	dadosAtual = dados
	minimo, maximo = dados.foco.min, dados.foco.max
	Theme.definirAnos(dados)
	Theme.traduzir(Idioma.atual)
	Som.definirMapa(id)
	if passeio then -- o passeio do fundo do menu segue as cidades do país novo
		pararPasseio()
		iniciarPasseio()
	end
end

local function aplicarEstado(estado: any)
	if not estado then
		return
	end
	if visita then
		-- guarda o estado novo (e o presente, se vier) para quando voltar da visita
		if estado.presenteUpdate and estado.presenteUpdate > 0 then
			presentePendente = estado.presenteUpdate
		end
		if type(estado.offlineResumo) == "table" and #estado.offlineResumo > 0 then
			offlinePendente = estado.offlineResumo
		end
		ultimoEstado = estado
		return
	end
	if type(estado.offlineResumo) == "table" and #estado.offlineResumo > 0 then
		offlinePendente = estado.offlineResumo
		mostrarAusencia()
	end
	if estado.presenteUpdate and estado.presenteUpdate > 0 then
		presentePendente = estado.presenteUpdate
		mostrarPresente()
	end
	local primeiro = ultimoEstado == nil
	-- rebirth: tudo voltou ao começo (outra era, talvez outro mapa); remonta direto, sem a vinheta de era nova
	local renasceu = not primeiro and (estado.rebirths or 0) > ((ultimoEstado :: any).rebirths or 0)
	ultimoEstado = estado
	if renasceu then
		task.defer(function()
			if inicio.aberto and ultimoEstado then
				inicio:montar(ultimoEstado, Theme.PorId[ultimoEstado.era] or Theme.PorId.vapor, dadosAtual)
			end
			local pct = math.round(Economia.BONUS_REBIRTH * (estado.rebirths or 0) * 100)
			Som.efeito("conquista")
			Celebracao.mostrar({
				emoji = "🔁",
				titulo = "REBIRTH!",
				sub = L(`+{pct}% de lucro para sempre`, `+{pct}% profit forever`),
				grande = true,
				fonte = fonteComemoracao(),
			})
		end)
	end
	if trocandoEra then
		return -- a vinheta está escura; o estado mais novo é aplicado quando ela remontar a tela
	end
	local mapaNovo = estado.mapa ~= nil and estado.mapa ~= dadosAtual.id
	if mapaNovo then
		trocarMapa(estado.mapa)
		montar(estado.era, true)
		avisarEventos(estado)
		Som.musica(estado.era)
		if primeiro then
			inicio:montar(estado, Theme.PorId[estado.era] or Theme.PorId.vapor, dadosAtual)
			iniciarPasseio()
		end
		return
	end
	Som.musica(estado.era) -- a música só começa com a era do save (não toca o Vapor antes)
	if estado.era ~= eraAtual then
		if primeiro or not eraAtual or renasceu then
			-- entrando num save que já está noutra era (ou depois do rebirth): monta direto, sem vinheta
			montar(estado.era)
			avisarEventos(estado)
		else
			-- troca de era de verdade: escurece, remonta na era nova por baixo, mostra de onde para onde
			trocandoEra = true
			Som.efeito("era")
			local eraDe, eraPara = Theme.PorId[eraAtual], Theme.PorId[estado.era]
			Vinheta.mostrar(playerGui, eraDe, eraPara, function()
				trocandoEra = false
				local atual = ultimoEstado
				montar(atual.era)
				avisarEventos(atual)
				local emoji = (Emojis :: any)["era_" .. atual.era] or Emojis.era_diesel
				ui:enfileirar(L(`{emoji} Bem-vindo à {eraPara and eraPara.nome or "nova era"}! A receita dobrou e cada trem leva o dobro de passageiros.`, `{emoji} Welcome to the {eraPara and eraPara.nome or "new era"}! Income doubled and each train carries twice the passengers.`), 6)
			end)
		end
	else
		aplicarNaTela(estado)
		avisarEventos(estado)
	end
	if primeiro then
		inicio:montar(estado, Theme.PorId[estado.era] or Theme.PorId.vapor, dadosAtual)
		iniciarPasseio()
	end
end

montar("vapor")
Som.observarCliques(telaUI)

-- O idioma segue o do Roblox: quando o jogador troca no menu do Roblox, tudo é traduzido e remontado
-- e o servidor passa a responder no idioma novo.
Idioma.aoMudarNoRoblox(function(novo: string)
	Idioma.definir(novo)
	Economia.traduzir(novo)
	Theme.traduzir(novo)
	Metas.traduzir(novo)
	traduzirNomes(novo)
	task.spawn(function()
		remoteAcao:InvokeServer("idioma", { idioma = novo })
	end)
	task.defer(function()
		montar(eraAtual or "vapor")
		if inicio.aberto and ultimoEstado then
			inicio:montar(ultimoEstado, Theme.PorId[ultimoEstado.era] or Theme.PorId.vapor, dadosAtual)
		end
	end)
end)
remoteEstado.OnClientEvent:Connect(aplicarEstado)

-- ---------------------------------------------------------------- topo (evento, visita, visitantes)

-- Uma tela própria para o que aparece no alto, no centro: o evento do servidor, a faixa da visita e o
-- aviso de visitantes, empilhados. Fica fora da FerroviaUI porque ela some durante a visita; copia
-- a escala dela. Com a barra de cima à mostra, começa logo abaixo dela.
local telaTopo = Instance.new("ScreenGui")
telaTopo.Name = "Topo"
telaTopo.ScreenInsets = Enum.ScreenInsets.None
telaTopo.DisplayOrder = 2
telaTopo.ResetOnSpawn = false
telaTopo.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
telaTopo.Parent = playerGui
local escalaTopo = Instance.new("UIScale")
escalaTopo.Scale = escalaUI.Scale
escalaTopo.Parent = telaTopo
escalaUI:GetPropertyChangedSignal("Scale"):Connect(function()
	escalaTopo.Scale = escalaUI.Scale
end)
local pilhaTopo = Instance.new("Frame")
pilhaTopo.Name = "Pilha"
pilhaTopo.AnchorPoint = Vector2.new(0.5, 0)
pilhaTopo.BackgroundTransparency = 1
pilhaTopo.Size = UDim2.fromOffset(0, 0)
pilhaTopo.AutomaticSize = Enum.AutomaticSize.XY
pilhaTopo.Parent = telaTopo
do
	local l = Instance.new("UIListLayout")
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 8)
	l.Parent = pilhaTopo
end
-- foto (rosto) de um jogador, pedida uma vez; nil enquanto carrega ou se não tem (teste do Studio)
local fotosPresenca: { [number]: string | boolean } = {}
local function fotoDe(userId: number): string?
	local f = fotosPresenca[userId]
	if f == nil then
		fotosPresenca[userId] = false
		task.spawn(function()
			local ok, img = pcall(function()
				return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
			end)
			fotosPresenca[userId] = if ok then img else false
		end)
		return nil
	end
	return if type(f) == "string" then f else nil
end
-- texto sem caixa: claro com contorno escuro, legível sobre o mapa claro ou escuro
local function textoSolto(txt: string, tamanho: number, fonte: Font, classe: string?): TextLabel
	local t = Instance.new(classe or "TextLabel") :: TextLabel
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromOffset(0, 0)
	t.AutomaticSize = Enum.AutomaticSize.XY
	t.RichText = true
	t.Text = txt
	t.FontFace = fonte
	t.TextSize = tamanho
	t.TextColor3 = Color3.fromRGB(250, 245, 230)
	t.TextStrokeColor3 = Color3.fromRGB(25, 20, 15)
	t.TextStrokeTransparency = 0.2
	return t
end
-- acompanha a barra de cima (aparece e some) e empurra o aviso da interface para baixo da pilha
task.spawn(function()
	while true do
		task.wait(0.25)
		local comBarra = telaUI.Enabled and not noMenu
		pilhaTopo.Position = UDim2.new(0.5, 0, 0, if comBarra then Estilo.TOPO_TELA + 10 else 14)
		telaTopo.Enabled = not noMenu
		if ui and comBarra then
			local h = 0
			for _, filho in pilhaTopo:GetChildren() do
				if filho:IsA("GuiObject") and filho.Visible then
					h += filho.AbsoluteSize.Y / math.max(0.01, escalaTopo.Scale) + 8
				end
			end
			pcall(function()
				ui:deslocarTopo(h)
			end)
		end
	end
end)

-- ---------------------------------------------------------------- visitas e presença

local remoteVisitar = Remotes:WaitForChild("Visitar", 10) :: RemoteFunction?
local remotePresenca = Remotes:WaitForChild("Presenca", 10) :: RemoteEvent?
local faixaVisita: Frame? = nil
local cameraAntesDaVisita: { mapa: string, zoom: number, pan: Vector2 }? = nil

-- Enquadra a parte construída da rede (ou o mapa inteiro, se não tem nada).
local function enquadrarRede(estado: any)
	local mn, mx = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, linha in dadosAtual.linhas do
		for _, t in linha.trechos do
			if estado.trechos and estado.trechos[t.id] then
				for _, id in { t.de, t.para } do
					local p = dadosAtual.estacoes[id].pos
					mn, mx = mn:Min(p), mx:Max(p)
				end
			end
		end
	end
	if mn.X == math.huge then
		mn, mx = minimo, maximo
	end
	mapa.interagiu = true
	mapa:focar(mn, mx, 80)
end

local sairVisita: () -> ()

-- Faixa no topo: de quem é a rede e o botão de voltar. Sem caixa: texto claro com contorno escuro.
local function mostrarFaixa(v: any)
	if faixaVisita then
		faixaVisita:Destroy()
	end
	local era = Theme.PorId[v.era] or Theme.PorId.vapor
	local fr = Instance.new("Frame")
	fr.Name = "Visita"
	fr.LayoutOrder = 2
	fr.BackgroundTransparency = 1
	fr.Size = UDim2.fromOffset(0, 0)
	fr.AutomaticSize = Enum.AutomaticSize.XY
	local lista = Instance.new("UIListLayout")
	lista.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lista.SortOrder = Enum.SortOrder.LayoutOrder
	lista.Padding = UDim.new(0, 2)
	lista.Parent = fr
	local companhia = if v.nomeCompanhia and v.nomeCompanhia ~= "" then v.nomeCompanhia else Idioma.T("companhia_padrao")
	local nome = v.visita and v.visita.nome or ""
	local txt = textoSolto(L(`👁 Visitando {companhia}, de {nome}`, `👁 Visiting {companhia}, by {nome}`), 18, era.fontes.display)
	txt.LayoutOrder = 1
	txt.Parent = fr
	local voltar = textoSolto(L("<u>← Voltar à minha rede</u>", "<u>← Back to my network</u>"), 16, era.fontes.body, "TextButton") :: TextButton
	voltar.LayoutOrder = 2
	voltar.TextColor3 = Color3.fromRGB(255, 226, 140)
	voltar.Parent = fr
	voltar.Activated:Connect(function()
		sairVisita()
	end)
	fr.Parent = pilhaTopo
	faixaVisita = fr
end

-- Mostra um pacote de visita (o primeiro ou uma atualização).
local function mostrarVisita(v: any, primeira: boolean)
	local mudouMapa = v.mapa ~= dadosAtual.id
	if mudouMapa then
		trocarMapa(v.mapa)
	end
	if mudouMapa or v.era ~= eraAtual then
		montar(v.era, true)
		telaUI.Enabled = false
		primeira = true
		Som.musica(v.era)
	end
	aplicarNaTela(v)
	if primeira then
		enquadrarRede(v)
		mostrarFaixa(v)
	end
end

visitarRede = function(userId: number)
	if not remoteVisitar or noMenu or trocandoEra then
		return
	end
	local ok, v = pcall(function()
		return (remoteVisitar :: RemoteFunction):InvokeServer(userId)
	end)
	if not ok or type(v) ~= "table" or v.erro then
		if ui then
			ui:avisar(`{Emojis.alerta} {(type(v) == "table" and v.erro) or L("Não deu para visitar agora.", "Couldn't visit right now.")}`)
		end
		return
	end
	if not visita then
		cameraAntesDaVisita = { mapa = dadosAtual.id, zoom = mapa.zoom, pan = mapa.pan }
	end
	visita = v
	ficha:fechar()
	ui:fechar()
	telaUI.Enabled = false
	mostrarVisita(v, true)
	-- a rede visitada continua andando: atualiza a cada poucos segundos enquanto a visita durar
	task.spawn(function()
		while visita and visita.visita and visita.visita.userId == userId do
			task.wait(6)
			if not (visita and visita.visita and visita.visita.userId == userId) then
				break
			end
			local ok2, v2 = pcall(function()
				return (remoteVisitar :: RemoteFunction):InvokeServer(userId)
			end)
			if not (visita and visita.visita and visita.visita.userId == userId) then
				break
			end
			if not ok2 or type(v2) ~= "table" or v2.erro then
				if ok2 and type(v2) == "table" and v2.erro and not string.find(v2.erro, "instante") and not string.find(v2.erro, "moment") then
					sairVisita() -- o jogador saiu do servidor
				end
				continue
			end
			visita = v2
			mostrarVisita(v2, false)
		end
	end)
end

sairVisita = function()
	if not visita then
		return
	end
	visita = nil
	if remoteVisitar then
		task.spawn(pcall, function()
			(remoteVisitar :: RemoteFunction):InvokeServer(0) -- avisa o dono que a visita acabou
		end)
	end
	if faixaVisita then
		faixaVisita:Destroy()
		faixaVisita = nil
	end
	local meu = ultimoEstado
	if not meu then
		telaUI.Enabled = true
		return
	end
	if meu.mapa and meu.mapa ~= dadosAtual.id then
		trocarMapa(meu.mapa)
	end
	montar(meu.era, true)
	Som.musica(meu.era)
	aplicarNaTela(meu)
	local cam = cameraAntesDaVisita
	cameraAntesDaVisita = nil
	if cam and cam.mapa == dadosAtual.id then
		mapa.interagiu = true
		mapa:definirCamera(cam.zoom, cam.pan)
	end
	telaUI.Enabled = true
	if presentePendente then
		mostrarPresente()
	end
end

-- Aviso para o dono: quem está vendo a rede dele agora.
local remoteVisitantes = Remotes:WaitForChild("Visitantes", 10) :: RemoteEvent?
local avisoVisitantes: TextLabel? = nil
local nomesVisitantes: { string } = {}
local function mostrarVisitantes()
	if avisoVisitantes then
		avisoVisitantes:Destroy()
		avisoVisitantes = nil
	end
	if #nomesVisitantes == 0 or noMenu or visita then
		return
	end
	local era = Theme.PorId[eraAtual] or Theme.PorId.vapor
	local n = #nomesVisitantes
	local txt = if n == 1
		then L(`👁 {nomesVisitantes[1]} está vendo sua rede`, `👁 {nomesVisitantes[1]} is viewing your network`)
		else L(`👁 {n} jogadores estão vendo sua rede`, `👁 {n} players are viewing your network`)
	local rotulo = textoSolto(txt, 16, era.fontes.body)
	rotulo.Name = "Visitantes"
	rotulo.LayoutOrder = 3
	rotulo.Parent = pilhaTopo
	avisoVisitantes = rotulo
end
if remoteVisitantes then
	remoteVisitantes.OnClientEvent:Connect(function(nomes: any)
		if type(nomes) ~= "table" then
			return
		end
		local novos = {}
		for _, nome in nomes do
			if type(nome) == "string" then
				table.insert(novos, nome)
			end
		end
		-- quem chegou agora ganha também um aviso rápido
		local antes = {}
		for _, nome in nomesVisitantes do
			antes[nome] = true
		end
		nomesVisitantes = novos
		if ui and not noMenu and not visita then
			for _, nome in novos do
				if not antes[nome] then
					Som.efeito("sinal")
					break
				end
			end
		end
		mostrarVisitantes()
	end)
	-- some enquanto visita alguém ou está no menu, e volta depois
	task.spawn(function()
		local estavaVisivel = false
		while true do
			task.wait(0.5)
			local deveria = #nomesVisitantes > 0 and not noMenu and not visita
			if deveria ~= estavaVisivel or (deveria and not avisoVisitantes) then
				estavaVisivel = deveria
				mostrarVisitantes()
			end
		end
	end)
end

-- ---------------------------------------------------------------- Hora do Rush (meta do servidor)

-- O servidor manda o evento a cada segundo enquanto dura (e o bônus enquanto vale). Painel chamativo no
-- alto: o que todo mundo precisa fazer junto, a barra, o tempo e o prêmio; no fim, o pódio. Com só o
-- bônus valendo, vira uma linha discreta.
local remoteEvento = Remotes:WaitForChild("EventoServidor", 10) :: RemoteEvent?
local CORES_PODIO = { Color3.fromRGB(242, 194, 48), Color3.fromRGB(150, 158, 170), Color3.fromRGB(196, 120, 58) }
local MEDALHAS_PODIO = { "🥇", "🥈", "🥉" }
local painelEvento: GuiObject? = nil
local chavePainel = "" -- fase + era: muda → monta de novo
local partesEvento: any = {}
local ultimaFaseEvento = "espera"
local amostrasRush: { { t: number, p: number } } = {} -- progresso dos últimos segundos (ritmo da meta)

local function relogioTxt(seg: number): string
	return string.format("%d:%02d", seg // 60, seg % 60)
end
local function valorEvento(tipo: string, v: number): string
	if tipo == "lucro" then
		return Economia.formatar(v, dadosAtual.simbolo)
	end
	return Economia.numero(v)
end

-- Barra da Hora do Rush: grossa, com o preenchimento em degradê (dourado → laranja → verde perto do
-- fim), um brilho que passa por ela sem parar, a porcentagem no meio, marcas de 25/50/75% e uma
-- locomotiva andando na ponta. Acima de 85% ela pulsa. Devolve o preenchimento (o Size muda a fração).
local animBarraRush: RBXScriptConnection? = nil
local function barraRush(pai: Instance, ordem: number): Frame
	if animBarraRush then
		animBarraRush:Disconnect()
		animBarraRush = nil
	end
	local caixa = Instance.new("Frame")
	caixa.Name = "BarraRush"
	caixa.LayoutOrder = ordem
	caixa.Size = UDim2.new(1, 0, 0, 34)
	caixa.BackgroundTransparency = 1
	caixa.Parent = pai
	local escala = Instance.new("UIScale")
	escala.Parent = caixa
	local fundo = Instance.new("Frame")
	fundo.Name = "Fundo"
	fundo.AnchorPoint = Vector2.new(0.5, 0.5)
	fundo.Position = UDim2.fromScale(0.5, 0.5)
	fundo.Size = UDim2.new(1, -16, 0, 26)
	fundo.BackgroundColor3 = Color3.fromRGB(38, 26, 20)
	fundo.ClipsDescendants = true
	fundo.ZIndex = 33
	fundo.Parent = caixa
	local cf = Instance.new("UICorner")
	cf.CornerRadius = UDim.new(1, 0)
	cf.Parent = fundo
	local borda = Instance.new("UIStroke")
	borda.Color = Color3.fromRGB(255, 214, 120)
	borda.Thickness = 2
	borda.Parent = fundo
	local cheio = Instance.new("Frame")
	cheio.Name = "Cheio"
	cheio.Size = UDim2.fromScale(0, 1)
	cheio.BackgroundColor3 = Color3.new(1, 1, 1)
	cheio.BorderSizePixel = 0
	cheio.ClipsDescendants = true
	cheio.ZIndex = 34
	cheio.Parent = fundo
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(1, 0)
	cc.Parent = cheio
	local cor = Instance.new("UIGradient")
	cor.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 196, 60)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 132, 40)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 90, 40)),
	})
	cor.Parent = cheio
	-- faixa de brilho que corre por dentro do preenchimento
	local brilhoB = Instance.new("Frame")
	brilhoB.Name = "Brilho"
	brilhoB.AnchorPoint = Vector2.new(0.5, 0)
	brilhoB.Size = UDim2.new(0, 70, 1, 0)
	brilhoB.BackgroundColor3 = Color3.new(1, 1, 1)
	brilhoB.BorderSizePixel = 0
	brilhoB.ZIndex = 35
	brilhoB.Parent = cheio
	local gb = Instance.new("UIGradient")
	gb.Rotation = 20
	gb.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	gb.Parent = brilhoB
	-- reflexo fixo na metade de cima (cara de vidro)
	local vidro = Instance.new("Frame")
	vidro.Size = UDim2.new(1, 0, 0.45, 0)
	vidro.BackgroundColor3 = Color3.new(1, 1, 1)
	vidro.BackgroundTransparency = 0.75
	vidro.BorderSizePixel = 0
	vidro.ZIndex = 35
	vidro.Parent = cheio
	-- marcas de 25/50/75%
	for _, m in { 0.25, 0.5, 0.75 } do
		local marca = Instance.new("Frame")
		marca.AnchorPoint = Vector2.new(0.5, 0.5)
		marca.Position = UDim2.fromScale(m, 0.5)
		marca.Size = UDim2.new(0, 2, 0.55, 0)
		marca.BackgroundColor3 = Color3.new(1, 1, 1)
		marca.BackgroundTransparency = 0.6
		marca.BorderSizePixel = 0
		marca.ZIndex = 36
		marca.Parent = fundo
	end
	-- porcentagem no meio
	local pct = Instance.new("TextLabel")
	pct.Name = "Pct"
	pct.Size = UDim2.fromScale(1, 1)
	pct.BackgroundTransparency = 1
	pct.Text = "0%"
	pct.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
	pct.TextSize = 17
	pct.TextColor3 = Color3.new(1, 1, 1)
	pct.TextStrokeTransparency = 0.3
	pct.ZIndex = 37
	pct.Parent = fundo
	-- locomotiva na ponta do preenchimento (fora do recorte, para não ser cortada)
	local loco = Instance.new("TextLabel")
	loco.Name = "Loco"
	loco.AnchorPoint = Vector2.new(0.5, 0.5)
	loco.Size = UDim2.fromOffset(34, 34)
	loco.BackgroundTransparency = 1
	loco.Text = "🚂"
	loco.TextSize = 26
	loco.ZIndex = 38
	loco.Parent = caixa
	-- faíscas na ponta
	local faisca = Instance.new("Frame")
	faisca.AnchorPoint = Vector2.new(0.5, 0.5)
	faisca.Size = UDim2.fromOffset(18, 18)
	faisca.BackgroundColor3 = Color3.fromRGB(255, 240, 180)
	faisca.BackgroundTransparency = 0.3
	faisca.ZIndex = 37
	faisca.Parent = caixa
	local cfa = Instance.new("UICorner")
	cfa.CornerRadius = UDim.new(1, 0)
	cfa.Parent = faisca
	-- faíscas soltas que saem da ponta: quanto mais perto dos 100%, mais, maiores e mais longe
	local faiscas: { { f: Frame, x: number, y: number, vx: number, vy: number, vida: number, max: number } } = {}
	local acumulado = 0
	local CORES_FAISCA = { Color3.fromRGB(255, 244, 190), Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 140, 50) }
	local t0 = os.clock()
	local ultimo = os.clock()
	animBarraRush = RunService.RenderStepped:Connect(function()
		if not caixa.Parent then
			if animBarraRush then
				animBarraRush:Disconnect()
				animBarraRush = nil
			end
			return
		end
		local t = os.clock() - t0
		local frac = cheio.Size.X.Scale
		-- brilho correndo
		brilhoB.Position = UDim2.new((t * 0.6) % 1.4 - 0.2, 0, 0, 0)
		-- verde quando está quase
		local verde = math.clamp((frac - 0.75) / 0.25, 0, 1)
		cor.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 196, 60):Lerp(Color3.fromRGB(120, 230, 90), verde)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 132, 40):Lerp(Color3.fromRGB(70, 210, 90), verde)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 90, 40):Lerp(Color3.fromRGB(40, 190, 80), verde)),
		})
		pct.Text = `{math.floor(frac * 100)}%`
		-- locomotiva e faísca na ponta, balançando
		local larg = fundo.AbsoluteSize.X / math.max(0.01, escala.Scale)
		local x = 8 + larg * frac
		loco.Position = UDim2.new(0, x, 0.5, -16 + math.sin(t * 12) * 1.5)
		faisca.Position = UDim2.new(0, x - 6, 0.5, 4)
		faisca.Visible = frac > 0.01
		faisca.Size = UDim2.fromOffset((12 + math.sin(t * 20) * 5) * (1 + frac), (12 + math.sin(t * 20) * 5) * (1 + frac))
		-- solta faíscas novas (de ~5 por segundo no começo a ~90 perto dos 100%)
		local agora = os.clock()
		local dt = math.min(0.1, agora - ultimo)
		ultimo = agora
		if frac > 0.01 then
			acumulado += dt * (5 + 85 * frac * frac)
			while acumulado >= 1 and #faiscas < 120 do
				acumulado -= 1
				local tam = math.random(2, 4) + math.floor(frac * 4)
				local f = Instance.new("Frame")
				f.AnchorPoint = Vector2.new(0.5, 0.5)
				f.Size = UDim2.fromOffset(tam, tam)
				f.BackgroundColor3 = CORES_FAISCA[math.random(#CORES_FAISCA)]
				f.BorderSizePixel = 0
				f.ZIndex = 39
				f.Parent = caixa
				local vel = 40 + 160 * frac
				local ang = math.rad(math.random(110, 250)) -- para trás e para cima/baixo
				table.insert(faiscas, {
					f = f, x = x - 4, y = 17 + math.random(-6, 6),
					vx = math.cos(ang) * vel * (0.5 + math.random()), vy = math.sin(ang) * vel * (0.5 + math.random()) - 30 * frac,
					vida = 0, max = 0.35 + 0.45 * math.random() + 0.3 * frac,
				})
			end
		end
		for i = #faiscas, 1, -1 do
			local fa = faiscas[i]
			fa.vida += dt
			if fa.vida >= fa.max then
				fa.f:Destroy()
				table.remove(faiscas, i)
			else
				fa.vy += 260 * dt -- gravidade
				fa.x += fa.vx * dt
				fa.y += fa.vy * dt
				fa.f.Position = UDim2.fromOffset(fa.x, fa.y)
				fa.f.BackgroundTransparency = fa.vida / fa.max
			end
		end
		-- pulso acima de 85%
		escala.Scale = if frac > 0.85 then 1 + 0.03 * math.abs(math.sin(t * 6)) else 1
		borda.Color = if frac > 0.85 then Color3.fromRGB(255, 240, 160):Lerp(Color3.new(1, 1, 1), math.abs(math.sin(t * 6))) else Color3.fromRGB(255, 214, 120)
	end)
	return cheio
end

local function montarPainelEvento(ev: any)
	if painelEvento then
		painelEvento:Destroy()
		painelEvento = nil
	end
	partesEvento = {}
	local era = Theme.PorId[eraAtual] or Theme.PorId.vapor
	if ev.fase == "espera" then
		if ev.bonusResta > 0 then
			-- só o bônus valendo: uma linha, sem caixa
			local t = textoSolto("", 16, era.fontes.body)
			t.Name = "Evento"
			t.LayoutOrder = 1
			t.TextColor3 = Color3.fromRGB(255, 226, 140)
			t.Parent = pilhaTopo
			partesEvento.linha = t
			painelEvento = t
		end
		return
	end
	local est = Estilo.new(era)
	local card = est:cartao({
		Name = "Evento",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(420, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, pilhaTopo, true)
	est:lista(card, 6)
	local titulo = est:texto("titulo", L("🚂 HORA DO RUSH", "🚂 RUSH HOUR"), card, 1)
	titulo.TextXAlignment = Enum.TextXAlignment.Center
	titulo.TextColor3 = est.c.accent
	local sub = est:texto("rotulo", Idioma.maiusculas(L("Evento do servidor · todo mundo colabora", "Server event · everyone pitches in")), card, 2)
	sub.TextXAlignment = Enum.TextXAlignment.Center
	partesEvento.desc = est:texto("corpo", "", card, 3)
	partesEvento.desc.TextXAlignment = Enum.TextXAlignment.Center
	if ev.fase == "ativo" then
		partesEvento.barra = barraRush(card, 4)
		local linha = Instance.new("Frame")
		linha.LayoutOrder = 5
		linha.BackgroundTransparency = 1
		linha.Size = UDim2.new(1, 0, 0, 22)
		linha.Parent = card
		partesEvento.numeros = est:texto("numero", "", linha)
		partesEvento.relogio = est:texto("numero", "", linha)
		partesEvento.relogio.TextXAlignment = Enum.TextXAlignment.Right
		partesEvento.relogio.TextSize = 20
		partesEvento.relogio.TextColor3 = est.c.accent
	end
	partesEvento.premio = est:texto("fraco", "", card, 6)
	partesEvento.premio.TextXAlignment = Enum.TextXAlignment.Center
	if ev.fase == "ok" or ev.fase == "falhou" then
		-- pódio de verdade: 2º à esquerda, 1º no meio (mais alto, foto maior), 3º à direita. Cada um com a
		-- foto de aro de ouro, prata ou bronze, a medalha, o nome, quanto ajudou e a fatia do total.
		local podio = Instance.new("Frame")
		podio.Name = "Podio"
		podio.LayoutOrder = 7
		podio.BackgroundTransparency = 1
		podio.Size = UDim2.new(1, 0, 0, 150)
		podio.Parent = card
		partesEvento.podio = {}
		local ORDEM_X = { 0.5, 0.17, 0.83 } -- centro de cada coluna (1º, 2º, 3º)
		local DEGRAU = { 46, 30, 18 } -- altura do degrau
		local FOTO = { 52, 42, 42 }
		for i = 1, 3 do
			local col = Instance.new("Frame")
			col.Name = "Lugar" .. i
			col.AnchorPoint = Vector2.new(0.5, 1)
			col.Position = UDim2.fromScale(ORDEM_X[i], 1)
			col.Size = UDim2.new(0.32, 0, 1, 0)
			col.BackgroundTransparency = 1
			col.Visible = false
			col.Parent = podio
			-- degrau
			local degrau = Instance.new("Frame")
			degrau.AnchorPoint = Vector2.new(0.5, 1)
			degrau.Position = UDim2.fromScale(0.5, 1)
			degrau.Size = UDim2.new(0.9, 0, 0, DEGRAU[i])
			degrau.BackgroundColor3 = CORES_PODIO[i]
			degrau.BackgroundTransparency = 0.35
			degrau.BorderSizePixel = 0
			degrau.Parent = col
			local cd = Instance.new("UICorner")
			cd.CornerRadius = UDim.new(0, 4)
			cd.Parent = degrau
			local pct = est:texto("numero", "", degrau)
			pct.Size = UDim2.fromScale(1, 1)
			pct.AutomaticSize = Enum.AutomaticSize.None
			pct.TextXAlignment = Enum.TextXAlignment.Center
			pct.TextYAlignment = Enum.TextYAlignment.Center
			pct.TextSize = 14
			-- valor e nome acima do degrau
			local valor = est:texto("fraco", "", col)
			valor.AnchorPoint = Vector2.new(0.5, 1)
			valor.Position = UDim2.new(0.5, 0, 1, -DEGRAU[i] - 2)
			valor.Size = UDim2.new(1, 0, 0, 16)
			valor.AutomaticSize = Enum.AutomaticSize.None
			valor.TextXAlignment = Enum.TextXAlignment.Center
			valor.TextSize = 13
			local nome = est:texto("corpo", "", col)
			nome.AnchorPoint = Vector2.new(0.5, 1)
			nome.Position = UDim2.new(0.5, 0, 1, -DEGRAU[i] - 18)
			nome.Size = UDim2.new(1, 0, 0, 18)
			nome.AutomaticSize = Enum.AutomaticSize.None
			nome.TextXAlignment = Enum.TextXAlignment.Center
			nome.TextTruncate = Enum.TextTruncate.AtEnd
			nome.TextWrapped = false
			nome.TextSize = if i == 1 then 16 else 14
			-- foto com aro e a medalha no canto
			local foto = Instance.new("ImageLabel")
			foto.AnchorPoint = Vector2.new(0.5, 1)
			foto.Position = UDim2.new(0.5, 0, 1, -DEGRAU[i] - 40)
			foto.Size = UDim2.fromOffset(FOTO[i], FOTO[i])
			foto.BackgroundColor3 = est.c.panel
			foto.Parent = col
			local cantos = Instance.new("UICorner")
			cantos.CornerRadius = UDim.new(1, 0)
			cantos.Parent = foto
			local aro = Instance.new("UIStroke")
			aro.Color = CORES_PODIO[i]
			aro.Thickness = if i == 1 then 4 else 3
			aro.Parent = foto
			local medalha = Instance.new("TextLabel")
			medalha.AnchorPoint = Vector2.new(0.5, 0.5)
			medalha.Position = UDim2.fromScale(0.92, 0.85)
			medalha.Size = UDim2.fromOffset(24, 24)
			medalha.BackgroundTransparency = 1
			medalha.Text = MEDALHAS_PODIO[i]
			medalha.TextSize = if i == 1 then 24 else 20
			medalha.Parent = foto
			partesEvento.podio[i] = { fila = col, foto = foto, nome = nome, valor = valor, pct = pct }
		end
		partesEvento.minhaPos = est:texto("fraco", "", card, 8)
		partesEvento.minhaPos.TextXAlignment = Enum.TextXAlignment.Center
	end
	painelEvento = card
end

local function atualizarEvento(ev: any)
	local chave = `{ev.fase}|{eraAtual}|{if ev.bonusResta > 0 then "b" else ""}`
	if chave ~= chavePainel then
		chavePainel = chave
		montarPainelEvento(ev)
	end
	local p = partesEvento
	local bonusPct = math.round(ev.bonus * 100)
	local metaTxt = valorEvento(ev.tipo, ev.meta)
	if p.linha then
		p.linha.Text = L(`⚡ Hora do Rush: +{bonusPct}% de renda para todos · {relogioTxt(ev.bonusResta)}`,
			`⚡ Rush Hour: +{bonusPct}% income for everyone · {relogioTxt(ev.bonusResta)}`)
	end
	if not p.desc then
		return
	end
	local premio = L(`Prêmio: +{bonusPct}% de renda por {ev.bonusMin} min para todos no servidor`,
		`Reward: +{bonusPct}% income for {ev.bonusMin} min for everyone on the server`)
	if ev.fase == "aviso" then
		p.desc.Text = L(`Começa em <b>{relogioTxt(ev.resta)}</b>. Fiquem por aqui!`, `Starts in <b>{relogioTxt(ev.resta)}</b>. Stick around!`)
		p.premio.Text = premio
	elseif ev.fase == "ativo" then
		p.desc.Text = if ev.tipo == "passageiros"
			then L(`Juntos, transportem <b>{metaTxt}</b> passageiros`, `Together, carry <b>{metaTxt}</b> passengers`)
			else L(`Juntos, lucrem <b>{metaTxt}</b>`, `Together, earn <b>{metaTxt}</b>`)
		local frac = if ev.meta > 0 then math.clamp(ev.progresso / ev.meta, 0, 1) else 0
		TweenService:Create(p.barra, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(frac, 1) }):Play()
		p.numeros.Text = `{valorEvento(ev.tipo, ev.progresso)} / {metaTxt}`
		p.relogio.Text = `⏱ {relogioTxt(ev.resta)}`
		p.premio.Text = premio .. L(` · Você: {valorEvento(ev.tipo, ev.meu or 0)}`, ` · You: {valorEvento(ev.tipo, ev.meu or 0)}`)
	else
		p.desc.Text = if ev.fase == "ok"
			then L(`🎉 <b>Meta batida!</b> +{bonusPct}% de renda por {ev.bonusMin} min para todos`, `🎉 <b>Goal reached!</b> +{bonusPct}% income for {ev.bonusMin} min for everyone`)
			else L("Não deu desta vez. A próxima Hora do Rush vem logo!", "Not this time. The next Rush Hour is coming soon!")
		p.premio.Text = if ev.participantes > 0
			then L(`{ev.participantes} {if ev.participantes == 1 then "jogador ajudou" else "jogadores ajudaram"} · total {valorEvento(ev.tipo, ev.progresso)} de {metaTxt}`,
				`{ev.participantes} {if ev.participantes == 1 then "player helped" else "players helped"} · total {valorEvento(ev.tipo, ev.progresso)} of {metaTxt}`)
			else ""
		for i = 1, 3 do
			local item = ev.top and ev.top[i]
			local f = p.podio[i]
			f.fila.Visible = item ~= nil
			if item then
				f.nome.Text = `<b>{item.n}</b>`
				f.valor.Text = valorEvento(ev.tipo, item.v)
				f.pct.Text = if ev.progresso > 0 then `{math.round(item.v / ev.progresso * 100)}%` else ""
				f.foto.Image = fotoDe(item.u) or ""
			end
		end
		local pos = ev.minhaPos or 0
		p.minhaPos.Text = if pos > 3
			then L(`Você ficou em {pos}º, com {valorEvento(ev.tipo, ev.meu or 0)}`, `You placed #{pos} with {valorEvento(ev.tipo, ev.meu or 0)}`)
			elseif pos >= 1 then L(`Você ficou em {pos}º lugar!`, `You placed #{pos}!`)
			else L("Você não participou desta vez.", "You didn't take part this time.")
	end
end

if remoteEvento then
	remoteEvento.OnClientEvent:Connect(function(ev: any)
		if type(ev) ~= "table" or type(ev.fase) ~= "string" then
			return
		end
		if ev.fase ~= ultimaFaseEvento then
			-- Guilherme Tell no aviso, Valquírias na contagem; meta batida: Ode à Alegria inteira (~1 min)
			if ev.fase == "aviso" then
				Som.definirEvento("aviso") -- Guilherme Tell nos 30 s antes
			elseif ev.fase == "ativo" then
				Som.definirEvento("rush") -- Valquírias na contagem
			elseif ev.fase == "ok" then
				Som.definirEvento("vitoria")
				task.delay(58, function() -- a Ode toca inteira (57 s) e a trilha do mapa volta
					if ultimaFaseEvento ~= "aviso" and ultimaFaseEvento ~= "ativo" then
						Som.definirEvento(nil)
					end
				end)
			elseif ultimaFaseEvento ~= "ok" then -- depois da vitória, a Ode termina sozinha (acima)
				Som.definirEvento(nil)
			end
			if ev.fase == "aviso" then
				Som.efeito("apito")
			elseif ev.fase == "ok" then
				Celebracao.chuvaConfete(ev.resta or 30, function()
					Som.efeito("canhao")
				end)
				chatSistema(L(`🚂 Hora do Rush: meta batida! +{math.round(ev.bonus * 100)}% de renda por {ev.bonusMin} min para todos.`,
					`🚂 Rush Hour: goal reached! +{math.round(ev.bonus * 100)}% income for {ev.bonusMin} min for everyone.`))
			end
			ultimaFaseEvento = ev.fase
		end
		-- reta final: a Mountain King (155 s) termina no auge. Ela entra de modo que o auge caia quando a
		-- meta deve ser batida (pelo ritmo dos últimos segundos) ou no 0:00, o que vier antes; se faltar
		-- menos que a música inteira, já começa do meio dela.
		if ev.fase == "ativo" and type(ev.resta) == "number" and type(ev.progresso) == "number" then
			local agora = os.clock()
			table.insert(amostrasRush, { t = agora, p = ev.progresso })
			while #amostrasRush > 1 and agora - amostrasRush[1].t > 8 do
				table.remove(amostrasRush, 1)
			end
			local primeira = amostrasRush[1]
			local ritmo = if agora - primeira.t > 2 then (ev.progresso - primeira.p) / (agora - primeira.t) else 0
			local eta = if ritmo > 0 then math.max(0, (ev.meta - ev.progresso) / ritmo) else math.huge
			local fim = math.min(ev.resta, eta)
			local DURACAO_FINAL = 155
			if fim <= DURACAO_FINAL then
				Som.definirEvento("final", math.max(0, DURACAO_FINAL - fim))
			end
		else
			amostrasRush = {}
		end
		atualizarEvento(ev)
	end)
end

-- Amigos no servidor: avisa quando o bônus sobe.
local amigosAntes = 0
local function conferirAmigos(estado: any)
	local n = estado and estado.loja and estado.loja.amigos or 0
	if n > amigosAntes and ui and not noMenu then
		local pct = math.round(Economia.BONUS_AMIGO * math.min(n, Economia.MAX_AMIGOS) * 100)
		ui:avisar(L(`🤝 Jogando com {n} {if n == 1 then "amigo" else "amigos"}: +{pct}% de renda`,
			`🤝 Playing with {n} {if n == 1 then "friend" else "friends"}: +{pct}% income`), 5)
	end
	amigosAntes = n
	amigosPlacar = n
	if placar then
		placar:definirAmigos(n)
	end
end
remoteEstado.OnClientEvent:Connect(function(estado: any)
	if estado and not visita then
		conferirAmigos(estado)
	end
end)

-- Só no Studio: ReplicatedStorage.TestarVisita:Invoke(userId) visita alguém (até a si mesmo) sem o placar.
if RunService:IsStudio() then
	local teste = Instance.new("BindableFunction")
	teste.Name = "TestarVisita"
	teste.OnInvoke = function(userId: number?)
		if userId then
			visitarRede(userId)
		else
			sairVisita()
		end
		return visita ~= nil
	end
	teste.Parent = ReplicatedStorage
end

-- Presença: manda o centro da tela a cada segundo e desenha a foto dos outros jogadores no mesmo mapa.
-- de quem é a rede na tela: a própria, ou a de quem está visitando
local function redeVista(): number
	return if visita and visita.visita then visita.visita.userId else jogador.UserId
end
if remotePresenca then
	task.spawn(function()
		while true do
			task.wait(1)
			if mapa and not noMenu and mapa.raiz.Parent then
				local centro = (mapa.raiz.AbsoluteSize / 2 - mapa.pan) / mapa.zoom
				pcall(function()
					(remotePresenca :: RemoteEvent):FireServer(dadosAtual.id, math.round(centro.X), math.round(centro.Y), redeVista())
				end)
			end
		end
	end)
	remotePresenca.OnClientEvent:Connect(function(lista: any)
		if not mapa or type(lista) ~= "table" then
			return
		end
		local meus = {}
		if not noMenu then
			for _, p in lista do
				-- (no Studio, o atributo PresencaPropria em workspace mostra a própria foto, para testar sozinho)
				local proprio = p.u == jogador.UserId and not (RunService:IsStudio() and workspace:GetAttribute("PresencaPropria") == true)
				-- só quem está vendo a mesma rede: na sua, quem visita você; numa visita, o dono e os outros visitantes
				if type(p) == "table" and not proprio and p.m == dadosAtual.id and (p.r or p.u) == redeVista() then
					table.insert(meus, { u = p.u, n = p.n, x = p.x, y = p.y, foto = fotoDe(p.u) })
				end
			end
		end
		mapa:definirPresencas(meus)
	end)
end
-- conquista de outro jogador do servidor
local remoteConquista = Remotes:WaitForChild("Conquista", 10) :: RemoteEvent?
if remoteConquista then
	remoteConquista.OnClientEvent:Connect(function(nome: string, medalhaId: string, qtd: number?)
		-- monumento construído por outro jogador: "monumento:<mapa>:<id>"
		local mapaId, monId = string.match(tostring(medalhaId), "^monumento:([%w_]+):([%w_]+)$")
		if mapaId and monId and type(nome) == "string" then
			local mon = Monumentos.achar(mapaId, monId)
			if mon and ui then
				local nomeMon = Idioma.t(mon.nome)
				ui:conquistaDeOutro(L(`{Emojis.monumento} <b>{nome}</b> construiu <b>{nomeMon}</b>`, `{Emojis.monumento} <b>{nome}</b> built <b>{nomeMon}</b>`))
				chatSistema(L(`{Emojis.monumento} {nome} construiu "{nomeMon}"!`, `{Emojis.monumento} {nome} built "{nomeMon}"!`))
			end
			return
		end
		local m = Metas.acharMedalha(medalhaId)
		if m and ui and type(nome) == "string" then
			local n = if type(qtd) == "number" then math.floor(qtd) else 1
			if n > 1 then
				ui:conquistaDeOutro(L(`{Emojis.medalha} <b>{nome}</b> ganhou {n} conquistas`, `{Emojis.medalha} <b>{nome}</b> earned {n} achievements`))
				chatSistema(L(`{Emojis.medalha} {nome} ganhou {n} conquistas, entre elas "{m.nome}"!`, `{Emojis.medalha} {nome} earned {n} achievements, including "{m.nome}"!`))
			else
				ui:conquistaDeOutro(L(`{Emojis.medalha} <b>{nome}</b> ganhou a conquista <b>{m.nome}</b>`, `{Emojis.medalha} <b>{nome}</b> earned the achievement <b>{m.nome}</b>`))
				chatSistema(L(`{Emojis.medalha} {nome} ganhou a conquista "{m.nome}"!`, `{Emojis.medalha} {nome} earned the achievement "{m.nome}"!`))
			end
		end
	end)
end
task.spawn(function()
	aplicarEstado(remotePedirEstado:InvokeServer())
end)

print(`[Ferrovia] Cliente iniciado: mapa do Brasil com {#DADOS.brasil.linhas} linhas.`)
