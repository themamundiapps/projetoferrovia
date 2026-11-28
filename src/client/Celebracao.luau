--!strict
-- Comemoração no meio da tela para os marcos do jogo (subir de nível, linha completa, conquista,
-- recompensa diária): raios girando, medalhão dourado, título grande e confete. Fica numa tela própria,
-- acima de tudo, não pega cliques e não some quando a interface é remontada (troca de era).
-- Várias ao mesmo tempo entram em fila; se a fila crescer, as menores (conquistas) são puladas.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Celebracao = {}

export type Pedido = {
	emoji: string,
	titulo: string,
	sub: string?,
	detalhe: string?,
	grande: boolean?, -- nível e linha completa: maior e mais longa
	fonte: Font?,
}

local fila: { Pedido } = {}
local tocando = false
local tela: ScreenGui? = nil

local OURO = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 190)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(246, 205, 100)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 128, 30)),
})
local CORES_CONFETE = {
	Color3.fromRGB(240, 196, 80), Color3.fromRGB(220, 60, 50), Color3.fromRGB(70, 160, 90),
	Color3.fromRGB(70, 130, 220), Color3.fromRGB(250, 245, 230),
}

local function novo(classe: string, props: { [string]: any }, pai: Instance?): any
	local i = Instance.new(classe)
	for k, v in props do
		(i :: any)[k] = v
	end
	if pai then
		i.Parent = pai
	end
	return i
end

local function garantirTela(): ScreenGui
	if tela and tela.Parent then
		return tela
	end
	local t = novo("ScreenGui", {
		Name = "Celebracao",
		DisplayOrder = 60,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, Players.LocalPlayer:WaitForChild("PlayerGui"))
	tela = t
	return t
end

local function tween(obj: Instance, t: number, props: { [string]: any }, estilo: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(obj, TweenInfo.new(t, estilo or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function tocar(p: Pedido)
	local t = garantirTela()
	local grande = p.grande == true
	local fonte = p.fonte or Font.fromEnum(Enum.Font.GothamBlack)
	local raiz = novo("Frame", {
		Name = "Comemoracao",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromOffset(520, 360),
		BackgroundTransparency = 1,
		Active = false,
	}, t)
	local escala = novo("UIScale", { Scale = 0.3 }, raiz)
	-- escala da tela (celular): não deixa passar de 90% da largura
	local cam = workspace.CurrentCamera
	local max = if cam then math.min(1, cam.ViewportSize.X * 0.9 / 520, cam.ViewportSize.Y * 0.8 / 360) else 1
	if not grande then
		max *= 0.82
	end

	-- raios
	local raios = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, Rotation = 0 }, raiz)
	-- cada raio atravessa o centro (o Rotation gira em volta do meio do Frame), 12 deles fazem 24 pontas
	for i = 0, 11 do
		local r = novo("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(if i % 2 == 0 then 34 else 22, 400),
			BackgroundColor3 = Color3.fromRGB(255, 220, 120),
			BorderSizePixel = 0,
			Rotation = i * 15,
		}, raios)
		novo("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }),
		}, r)
	end
	-- medalhão
	local medalhao = novo("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 92),
		Size = UDim2.fromOffset(132, 132),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, raiz)
	novo("UICorner", { CornerRadius = UDim.new(1, 0) }, medalhao)
	novo("UIGradient", { Color = OURO, Rotation = 90 }, medalhao)
	novo("UIStroke", { Color = Color3.fromRGB(70, 36, 10), Thickness = 5 }, medalhao)
	local anel = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -18, 1, -18), BackgroundTransparency = 1 }, medalhao)
	novo("UICorner", { CornerRadius = UDim.new(1, 0) }, anel)
	novo("UIStroke", { Color = Color3.fromRGB(255, 240, 190), Thickness = 2, Transparency = 0.3 }, anel)
	novo("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = p.emoji, TextSize = 64, TextColor3 = Color3.new(1, 1, 1) }, medalhao)
	-- título com letras douradas
	local titulo = novo("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 170),
		Size = UDim2.new(1, 0, 0, 64),
		BackgroundTransparency = 1,
		Text = p.titulo,
		FontFace = fonte,
		TextSize = if grande then 56 else 44,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = false,
		TextWrapped = false,
	}, raiz)
	novo("UIGradient", { Color = OURO, Rotation = 90 }, titulo)
	novo("UIStroke", { Color = Color3.fromRGB(50, 22, 6), Thickness = 4 }, titulo)
	local sub = novo("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 236),
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundTransparency = 1,
		Text = p.sub or "",
		FontFace = fonte,
		TextSize = 28,
		TextColor3 = Color3.fromRGB(255, 252, 240),
	}, raiz)
	novo("UIStroke", { Color = Color3.fromRGB(40, 18, 6), Thickness = 3 }, sub)
	local det = novo("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 276),
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Text = p.detalhe or "",
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = Color3.fromRGB(140, 230, 150),
	}, raiz)
	novo("UIStroke", { Color = Color3.fromRGB(20, 40, 20), Thickness = 2.5 }, det)

	-- confete
	local confetes = {}
	local n = if grande then 46 else 24
	for i = 1, n do
		local c = novo("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 92),
			Size = UDim2.fromOffset(math.random(8, 14), math.random(5, 9)),
			BackgroundColor3 = CORES_CONFETE[(i % #CORES_CONFETE) + 1],
			BorderSizePixel = 0,
			Rotation = math.random(0, 360),
		}, raiz)
		table.insert(confetes, c)
	end

	-- animação
	local dur = if grande then 2.6 else 1.8
	tween(escala, 0.45, { Scale = max }, Enum.EasingStyle.Back)
	local giro = true
	task.spawn(function()
		while giro and raios.Parent do
			raios.Rotation += 0.6
			task.wait()
		end
	end)
	for _, c in confetes do
		local ang = math.rad(math.random(0, 360))
		local dist = math.random(140, 300)
		local alvo = UDim2.new(0.5, math.cos(ang) * dist, 0, 92 + math.sin(ang) * dist * 0.7 + math.random(80, 200))
		tween(c, dur, { Position = alvo, Rotation = c.Rotation + math.random(-360, 360), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
	task.wait(dur)
	-- some
	for _, d in raiz:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, 0.35, { TextTransparency = 1 })
		elseif d:IsA("Frame") then
			tween(d, 0.35, { BackgroundTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, 0.35, { Transparency = 1 })
		end
	end
	tween(escala, 0.35, { Scale = max * 1.15 })
	task.wait(0.4)
	giro = false
	raiz:Destroy()
end

local function proxima()
	if tocando then
		return
	end
	tocando = true
	task.spawn(function()
		while #fila > 0 do
			local p = table.remove(fila, 1) :: Pedido
			local ok = pcall(tocar, p)
			if not ok then
				task.wait(0.1)
			end
		end
		tocando = false
	end)
end

function Celebracao.mostrar(p: Pedido)
	-- fila longa (várias conquistas de uma vez): as pequenas são puladas, o aviso em texto continua
	if not p.grande and #fila >= 2 then
		return
	end
	table.insert(fila, p)
	proxima()
end

return Celebracao
