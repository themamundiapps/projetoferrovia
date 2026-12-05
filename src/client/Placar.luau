--!strict
-- Ranking dos jogadores deste servidor, no canto de cima à direita: foto, nome, companhia, nível e
-- linhas completas. Ranking justo: ordena pelo nível (e linhas completas no desempate), que vêm de
-- jogar; o dinheiro não entra porque dá para comprar na loja. Clicar no título recolhe e abre. Some
-- quando o painel do trecho (que abre no mesmo canto) está aberto.
-- Os números vêm dos atributos que o servidor põe em cada jogador (Jogo.atualizarPlacar):
-- Nivel, Linhas, Companhia (nome já filtrado pelo Roblox) e Pinturas (selo ✨ do passe).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Idioma = require(Shared:WaitForChild("Idioma"))
local Emojis = require(Shared:WaitForChild("Emojis"))
local Economia = require(Shared:WaitForChild("Economia"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))

local L = Idioma.L

local MAX_LINHAS = 8
-- mapa aberto de cada jogador (atributo "Mapa" que o servidor põe), na frente do nome da companhia
local NOMES_MAPA: { [string]: { pt: string, en: string } } = {
	brasil = { pt = "Brasil", en = "Brazil" },
	eua = { pt = "EUA", en = "USA" },
	europa = { pt = "Europa", en = "Europe" },
}
local LARGURA = 310 -- largo o bastante para nome, mapa e companhia (com 250 cortava tudo)
local ALTURA_LINHA = 38
local INTERVALO = 2 -- segundos entre atualizações
-- cor da medalha do 1º, 2º e 3º lugar
local CORES_PODIO = { Color3.fromRGB(222, 178, 58), Color3.fromRGB(178, 184, 192), Color3.fromRGB(186, 122, 72) }

local Placar = {}
Placar.__index = Placar

export type Placar = typeof(setmetatable(
	{} :: {
		raiz: Frame,
		lista: Frame,
		titulo: TextButton,
		linhas: { any },
		aberto: boolean,
		escondido: boolean,
		vivo: boolean,
		simbolo: string?,
		fotos: { [number]: string },
		dica: TextLabel,
		dicaAmigos: TextLabel,
		aoVisitar: BindableEvent, -- (userId): tocou na linha de outro jogador para visitar a rede dele
	},
	Placar
))

local function novo(classe: string, props: { [string]: any }, pai: Instance?): any
	local inst = Instance.new(classe)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if pai then
		inst.Parent = pai
	end
	return inst
end

function Placar.new(tela: ScreenGui, era: any, simbolo: string?): Placar
	local est = Estilo.new(era)
	local c, f = est.c, era.fontes
	local self = setmetatable({}, Placar) :: Placar
	self.linhas = {}
	-- fechado (só o título) quando o jogador está sozinho; abre sozinho com 2 ou mais no servidor,
	-- até o jogador abrir ou fechar na mão
	self.aberto = #Players:GetPlayers() >= 2;
	(self :: any).escolhaManual = false
	self.escondido = false
	self.vivo = true
	self.simbolo = simbolo
	self.fotos = {}
	self.aoVisitar = Instance.new("BindableEvent")

	local raiz = est:caixa({
		Name = "Placar",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Estilo.MARGEM_LATERAL, 0, Estilo.TOPO_TELA + 12),
		Size = UDim2.fromOffset(LARGURA, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 30,
	}, tela)
	-- abaixo dos painéis do menu (que abrem por cima dele)
	raiz.ZIndex = 26
	self.raiz = raiz
	-- a margem e a altura da barra de cima podem mudar depois (área segura medida de novo, janela
	-- redimensionada): o placar acompanha, em vez de ficar onde nasceu
	local conexaoEscala = Estilo.escalaMudou:Connect(function()
		raiz.Position = UDim2.new(1, -Estilo.MARGEM_LATERAL, 0, Estilo.TOPO_TELA + 12)
	end)
	raiz.Destroying:Connect(function()
		conexaoEscala:Disconnect()
	end)
	local corpo = novo("Frame", {
		Name = "Corpo",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 27,
	}, raiz)
	novo("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}, corpo)
	novo("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, corpo)

	self.titulo = novo("TextButton", {
		Name = "Titulo",
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Text = "",
		FontFace = f.display,
		TextSize = 15,
		TextColor3 = c.ink,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		ZIndex = 28,
	}, corpo)
	self.titulo.Activated:Connect(function()
		self.aberto = not self.aberto;
		(self :: any).escolhaManual = true
		self.lista.Visible = self.aberto
		self:_titulo()
	end)

	self.lista = novo("Frame", {
		Name = "Lista",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 27,
	}, corpo)
	novo("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, self.lista)

	-- embaixo da lista: ensina que dá para tocar num jogador e ver a rede dele
	self.dica = novo("TextLabel", {
		Name = "Dica",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = L("👁 Toque num jogador para visitar a rede dele", "👁 Tap a player to visit their network"),
		FontFace = f.body,
		TextSize = 13,
		TextColor3 = c.inkMuted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
		ZIndex = 28,
	}, corpo)

	-- sempre à mostra (aberto ou fechado): jogar com amigos dá bônus
	self.dicaAmigos = novo("TextLabel", {
		Name = "DicaAmigos",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = "",
		RichText = true,
		FontFace = f.body,
		TextSize = 13,
		TextColor3 = c.inkMuted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 28,
	}, corpo)
	self:definirAmigos(0)

	for i = 1, MAX_LINHAS do
		local linha = novo("Frame", {
			Name = "Linha" .. i,
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, ALTURA_LINHA),
			BackgroundColor3 = c.accent,
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 27,
		}, self.lista)
		novo("UICorner", { CornerRadius = UDim.new(0, 6) }, linha)
		-- posição: medalha colorida no pódio, número simples dali para baixo
		local pos = novo("TextLabel", {
			Name = "Posicao",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 2, 0.5, 0),
			Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = CORES_PODIO[i] or c.panel,
			BackgroundTransparency = if CORES_PODIO[i] then 0 else 1,
			Text = tostring(i),
			FontFace = f.display,
			TextSize = 13,
			TextColor3 = if CORES_PODIO[i] then Color3.fromRGB(40, 28, 18) else c.inkMuted,
			ZIndex = 28,
		}, linha)
		novo("UICorner", { CornerRadius = UDim.new(1, 0) }, pos)
		local foto = novo("ImageLabel", {
			Name = "Foto",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 28, 0.5, 0),
			Size = UDim2.fromOffset(30, 30),
			BackgroundColor3 = c.rule,
			Image = "",
			ZIndex = 28,
		}, linha)
		novo("UICorner", { CornerRadius = UDim.new(1, 0) }, foto)
		novo("UIStroke", { Color = c.ink, Thickness = 1.5, Transparency = 0.3 }, foto)
		local nome = novo("TextLabel", {
			Name = "Nome",
			Position = UDim2.fromOffset(66, 3),
			Size = UDim2.new(1, -66 - 78, 0, 17),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = Font.new(f.body.Family, Enum.FontWeight.Bold),
			TextSize = 14,
			TextColor3 = c.ink,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 28,
		}, linha)
		local companhia = novo("TextLabel", {
			Name = "Companhia",
			Position = UDim2.fromOffset(66, 20),
			Size = UDim2.new(1, -66 - 78, 0, 14),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = f.body,
			TextSize = 12,
			TextColor3 = c.inkMuted,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 28,
		}, linha)
		-- à direita: o nível em destaque e, embaixo, as linhas completas
		local nivel = novo("TextLabel", {
			Name = "Nivel",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 3),
			Size = UDim2.fromOffset(76, 17),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = Font.new(f.body.Family, Enum.FontWeight.Bold),
			TextSize = 14,
			TextColor3 = c.accent,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 28,
		}, linha)
		local linhasTxt = novo("TextLabel", {
			Name = "Linhas",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 20),
			Size = UDim2.fromOffset(76, 14),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = f.body,
			TextSize = 12,
			TextColor3 = c.inkMuted,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 28,
		}, linha)
		-- a linha inteira é um botão: tocar em outro jogador abre a rede dele (só para ver)
		local clique = novo("TextButton", {
			Name = "Visitar",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 29,
		}, linha)
		local registro = { frame = linha, foto = foto, nome = nome, companhia = companhia, nivel = nivel, linhas = linhasTxt, userId = 0 }
		clique.MouseEnter:Connect(function()
			if registro.userId ~= Players.LocalPlayer.UserId then
				linha.BackgroundTransparency = 0.85
			end
		end)
		clique.MouseLeave:Connect(function()
			linha.BackgroundTransparency = if registro.userId == Players.LocalPlayer.UserId then 0.8 else 1
		end)
		clique.Activated:Connect(function()
			if registro.userId ~= 0 and registro.userId ~= Players.LocalPlayer.UserId then
				self.aoVisitar:Fire(registro.userId)
			end
		end)
		self.linhas[i] = registro
	end

	self:atualizar()
	task.spawn(function()
		while self.vivo do
			task.wait(INTERVALO)
			if self.vivo then
				self:atualizar()
			end
		end
	end)
	return self
end

-- Bônus de amigos (Economia.BONUS_AMIGO): sem amigos aqui, convida; com amigos, mostra quanto já dá.
function Placar.definirAmigos(self: Placar, n: number)
	local cada = math.round(Economia.BONUS_AMIGO * 100)
	local max = math.round(Economia.BONUS_AMIGO * Economia.MAX_AMIGOS * 100)
	if n <= 0 then
		self.dicaAmigos.Text = L(`🤝 Jogue com amigos: +{cada}% de renda por amigo no servidor (até +{max}%)`,
			`🤝 Play with friends: +{cada}% income per friend on the server (up to +{max}%)`)
	else
		local pct = math.round(Economia.BONUS_AMIGO * math.min(n, Economia.MAX_AMIGOS) * 100)
		self.dicaAmigos.Text = L(`🤝 <b>{n} {if n == 1 then "amigo" else "amigos"} aqui: +{pct}% de renda</b> (até +{max}%)`,
			`🤝 <b>{n} {if n == 1 then "friend" else "friends"} here: +{pct}% income</b> (up to +{max}%)`)
	end
end

function Placar._titulo(self: Placar)
	local n = #Players:GetPlayers()
	local seta = if self.aberto then "-" else "+" -- ▾ e ▸ não existem na fonte da Alta Velocidade
	self.titulo.Text = `{Emojis.nivel or "🏆"} {Idioma.maiusculas(L("Neste servidor", "On this server"))} ({n})  {seta}`
	-- só faz sentido com outra pessoa no servidor
	self.dica.Visible = self.aberto and n >= 2
end

-- Foto do jogador (rosto), pedida uma vez por jogador.
function Placar._foto(self: Placar, img: ImageLabel, userId: number)
	local cache = self.fotos[userId]
	if cache then
		img.Image = cache
		return
	end
	img.Image = ""
	task.spawn(function()
		local ok, conteudo = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		end)
		if ok and conteudo then
			self.fotos[userId] = conteudo
			if img.Parent and img:GetAttribute("UserId") == userId then
				img.Image = conteudo
			end
		end
	end)
end

function Placar.atualizar(self: Placar)
	if not (self :: any).escolhaManual then
		self.aberto = #Players:GetPlayers() >= 2
		self.lista.Visible = self.aberto
	end
	self:_titulo()
	local lista = {}
	for _, j in Players:GetPlayers() do
		table.insert(lista, {
			jogador = j,
			linhas = tonumber(j:GetAttribute("Linhas")) or 0,
			companhia = tostring(j:GetAttribute("Companhia") or ""),
			nivel = tonumber(j:GetAttribute("Nivel")) or 0,
			pinturas = j:GetAttribute("Pinturas") == true,
			mapa = tostring(j:GetAttribute("Mapa") or ""),
		})
	end
	table.sort(lista, function(a, b)
		if a.nivel ~= b.nivel then
			return a.nivel > b.nivel
		elseif a.linhas ~= b.linhas then
			return a.linhas > b.linhas
		end
		return a.jogador.UserId < b.jogador.UserId
	end)
	for i, l in self.linhas do
		local item = lista[i]
		l.frame.Visible = item ~= nil
		if not item then
			continue
		end
		local eu = item.jogador == Players.LocalPlayer
		-- a linha do próprio jogador ganha um fundo leve
		l.frame.BackgroundTransparency = if eu then 0.8 else 1
		l.userId = item.jogador.UserId
		local reb = item.jogador:GetAttribute("Rebirths")
		l.nome.Text = item.jogador.DisplayName .. (if type(reb) == "number" and reb > 0 then ` 🔁{reb}` else "")
			.. (if item.pinturas then " ✨" else "") .. (if eu then "" else " 👁")
		local companhia = if item.companhia ~= "" then item.companhia else Idioma.T("companhia_padrao")
		local mapa = NOMES_MAPA[item.mapa]
		l.companhia.Text = if mapa then `{L(mapa.pt, mapa.en)} · {companhia}` else companhia
		l.nivel.Text = `{L("Nível", "Level")} {item.nivel}`
		l.linhas.Text = L(`{item.linhas} linha{if item.linhas == 1 then "" else "s"}`, `{item.linhas} line{if item.linhas == 1 then "" else "s"}`)
		if l.foto:GetAttribute("UserId") ~= item.jogador.UserId then
			l.foto:SetAttribute("UserId", item.jogador.UserId)
			self:_foto(l.foto, item.jogador.UserId)
		end
	end
end

-- Esconde enquanto outro painel ocupa o canto (o painel do trecho, por exemplo).
function Placar.esconder(self: Placar, sim: boolean)
	self.escondido = sim
	self.raiz.Visible = not sim
end

-- Topo do painel, em pixels da interface (logo abaixo da barra de cima e do botão da era).
function Placar.posicionar(self: Placar, y: number)
	self.raiz.Position = UDim2.new(1, -Estilo.MARGEM_LATERAL, 0, y + 10)
end

function Placar.destruir(self: Placar)
	self.vivo = false
	self.aoVisitar:Destroy()
	self.raiz:Destroy()
end

return Placar
