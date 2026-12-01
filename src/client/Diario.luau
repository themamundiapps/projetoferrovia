--!strict
-- Janela da recompensa diária: aparece no meio da tela no primeiro estado do dia (depois do tutorial),
-- com os 7 dias da sequência e o botão de coletar. Fechar sem coletar deixa um botão no canto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Emojis = require(Shared:WaitForChild("Emojis"))
local Idioma = require(Shared:WaitForChild("Idioma"))
local L = Idioma.L
local Estilo = require(script.Parent:WaitForChild("Estilo"))

local novo = Estilo.novo

local Diario = {}
Diario.__index = Diario

export type Diario = typeof(setmetatable({} :: any, Diario))

local Z = 52

local function subirZ(raiz: Instance, base: number)
	for _, d in raiz:GetDescendants() do
		if d:IsA("GuiObject") and not string.find(d.Name, "Kit$") then
			d.ZIndex = base + 1 + (if d:IsA("TextButton") then 1 else 0)
		end
	end
end

function Diario.new(tela: ScreenGui, era: any): Diario
	local est = Estilo.new(era)
	local self = setmetatable({}, Diario)
	self.est = est
	self.tela = tela
	self.fechado = false -- o jogador fechou sem coletar (fica o botão no canto)
	self.estado = nil :: any
	self.aoAgir = Instance.new("BindableEvent")

	local caixa = est:caixa({
		Name = "Diario",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = Z,
	}, tela)
	self.caixa = caixa
	local contorno = caixa:FindFirstChildOfClass("UIStroke")
	if contorno then
		contorno.Color = est.c.accent
		contorno.Thickness = 3
	end
	est:padding(caixa, 18, 16)
	est:lista(caixa, 10)
	self.lblTitulo = est:texto("titulo", L(`{Emojis.presente} Recompensa diária`, `{Emojis.presente} Daily reward`), caixa, 1)
	self.lblSub = est:texto("corpo", "", caixa, 2)
	self.dias = novo("Frame", { Name = "Dias", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 92), BackgroundTransparency = 1 }, caixa)
	local grade = novo("UIGridLayout", {
		CellSize = UDim2.new(1 / 7, -6, 1, 0),
		CellPadding = UDim2.fromOffset(6, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, self.dias)
	local _ = grade
	self.celulas = {} :: { any }
	for i = 1, 7 do
		local c = novo("Frame", { Name = `Dia{i}`, LayoutOrder = i, BackgroundColor3 = est.c.bg, BorderSizePixel = 0 }, self.dias)
		est:cantos(c)
		local borda = novo("UIStroke", { Color = est.c.rule, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, c)
		local dia = novo("TextLabel", {
			Size = UDim2.new(1, 0, 0, 20),
			Position = UDim2.fromOffset(0, 4),
			BackgroundTransparency = 1,
			Text = L(`Dia {i}`, `Day {i}`),
			FontFace = est.f.display,
			TextSize = 13,
			TextColor3 = est.c.ink,
		}, c)
		local icone = novo("TextLabel", {
			Size = UDim2.new(1, 0, 0, 30),
			Position = UDim2.fromOffset(0, 24),
			BackgroundTransparency = 1,
			Text = "",
			TextSize = 24,
		}, c)
		local premio = novo("TextLabel", {
			Size = UDim2.new(1, -4, 0, 32),
			Position = UDim2.new(0, 2, 0, 56),
			BackgroundTransparency = 1,
			Text = "",
			FontFace = est.f.body,
			TextSize = 11,
			TextWrapped = true,
			TextColor3 = est.c.inkMuted,
		}, c)
		self.celulas[i] = { frame = c, borda = borda, dia = dia, icone = icone, premio = premio }
	end
	self.lblDica = est:texto("fraco", L("Entre todo dia para não perder a sequência: no 7º dia vem o prêmio maior.", "Play every day to keep your streak: day 7 has the biggest reward."), caixa, 4)
	local botoes = novo("Frame", { LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, caixa)
	est:lista(botoes, 8, true)
	self.btnColetar = est:botao("principal", L("Coletar", "Collect"), botoes, 1)
	self.btnColetar.Size = UDim2.new(0.62, -4, 1, 0)
	self.btnDepois = est:botao("discreto", L("Depois", "Later"), botoes, 2)
	self.btnDepois.Size = UDim2.new(0.38, -4, 1, 0)
	self.btnColetar.Activated:Connect(function()
		self.aoAgir:Fire("diario", {})
	end)
	self.btnDepois.Activated:Connect(function()
		self.fechado = true
		self:_mostrar()
	end)

	-- botão para voltar (no meio, acima da barra de baixo, um pouco acima do de decisão pendente)
	self.btnPendente = est:botao("principal", L(`{Emojis.presente} Recompensa diária`, `{Emojis.presente} Daily reward`), tela)
	self.btnPendente.Name = "DiarioPendente"
	self.btnPendente.AnchorPoint = Vector2.new(0.5, 1)
	self.btnPendente.Position = UDim2.new(0.5, 0, 1, -180)
	self.btnPendente.Size = UDim2.fromOffset(210, 40)
	self.btnPendente.Visible = false
	self.btnPendente.ZIndex = 40
	self.btnPendente.Activated:Connect(function()
		self.fechado = false
		self:_mostrar()
	end)
	subirZ(caixa, Z)
	return self
end

-- Depois de terminar o tutorial nesta sessão, o prêmio diário espera um pouco para não disputar a
-- atenção com a comemoração e com as primeiras escolhas livres do jogador.
local ESPERA_DEPOIS_TUTORIAL = 180

function Diario._mostrar(self: Diario)
	local d = self.estado and self.estado.diario
	local esperando = self.esperarAte ~= nil and os.clock() < self.esperarAte
	local pode = d ~= nil and d.pendente == true and self.estado.tutorial == true and not esperando
	self.caixa.Visible = pode and not self.fechado
	self.btnPendente.Visible = pode and self.fechado
end

function Diario.atualizarEstado(self: Diario, estado: any)
	if estado.tutorial ~= true then
		self.viuTutorial = true
	elseif self.viuTutorial and not self.esperarAte then
		-- acabou de terminar o tutorial: o prêmio diário aparece daqui a alguns minutos
		self.esperarAte = os.clock() + ESPERA_DEPOIS_TUTORIAL
		task.delay(ESPERA_DEPOIS_TUTORIAL + 0.5, function()
			if self.caixa.Parent then
				self:_mostrar()
			end
		end)
	end
	self.estado = estado
	local d = estado.diario
	if not d then
		self:_mostrar()
		return
	end
	local proxima = d.proxima or 1
	self.lblSub.Text = if d.pendente
		then L(`Hoje é o dia {proxima} da sua sequência.`, `Today is day {proxima} of your streak.`)
		else L("Você já coletou hoje. Volte amanhã!", "You already collected today. Come back tomorrow!")
	local c = self.est.c
	for i, cel in self.celulas do
		local p = d.premios and d.premios[i]
		if p then
			cel.icone.Text = if p.tipo == "impulso" then Emojis.velocidade else Emojis.dinheiro
			cel.premio.Text = if p.tipo == "impulso"
				then L(`2x por {p.minutos} min`, `2x for {p.minutos} min`)
				else L(`{p.minutos} min de renda`, `{p.minutos} min of income`)
		end
		local feito = i < proxima or (not d.pendente and i == proxima)
		local hoje = d.pendente and i == proxima
		cel.borda.Color = if hoje then c.accent else c.rule
		cel.borda.Thickness = if hoje then 3 else 1
		cel.frame.BackgroundTransparency = if feito then 0.5 else 0
		if feito then
			cel.icone.Text = Emojis.confirmar
		end
	end
	self:_mostrar()
end

function Diario.destruir(self: Diario)
	self.caixa:Destroy()
	self.btnPendente:Destroy()
	self.aoAgir:Destroy()
end

return Diario
