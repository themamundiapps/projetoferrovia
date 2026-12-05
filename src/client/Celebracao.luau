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

-- Canhões de confete (Hora do Rush batida): um canhão de bronze em cada canto de baixo atira confete
-- para cima e para o meio da tela, em salvas, por `duracao` segundos (o tempo do pódio). O confete cai
-- balançando como papel. Não pega cliques. `aoAtirar` toca o som de cada tiro.
local chuvaAtiva = 0 -- muda a cada chuva nova: a anterior para de atirar
function Celebracao.chuvaConfete(duracao: number?, aoAtirar: (() -> ())?)
	local dur = duracao or 30
	local t = garantirTela()
	local RunService = game:GetService("RunService")
	-- a tela pode ter acabado de nascer (AbsoluteSize ainda zero): usa o tamanho da janela
	local tam = t.AbsoluteSize
	if tam.X <= 0 or tam.Y <= 0 then
		local cam = workspace.CurrentCamera
		tam = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end
	chuvaAtiva += 1
	local minha = chuvaAtiva
	local antiga = t:FindFirstChild("Confete")
	if antiga then
		antiga:Destroy()
	end
	local camada = novo("Frame", {
		Name = "Confete",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Interactable = false,
	}, t)
	local escala = math.clamp(tam.Y / 700, 0.6, 1.4)
	local GRAV = 1400 * escala

	-- os canhões: cano de bronze inclinado para o meio, roda de madeira; entram deslizando de fora
	local BRONZE = Color3.fromRGB(176, 120, 52)
	local canhoes = {}
	for lado = 1, 2 do
		local dir = if lado == 1 then 1 else -1
		local base = novo("Frame", {
			Name = "Canhao" .. lado,
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromOffset(90 * escala, 70 * escala),
			Position = UDim2.new(if lado == 1 then 0 else 1, -dir * 90 * escala, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, camada)
		local cano = novo("Frame", {
			Name = "Cano",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55),
			Size = UDim2.fromOffset(78 * escala, 26 * escala),
			BackgroundColor3 = BRONZE,
			BorderSizePixel = 0,
			Rotation = if lado == 1 then -55 else -125,
			ZIndex = 5,
		}, base)
		novo("UICorner", { CornerRadius = UDim.new(0.45, 0) }, cano)
		novo("UIStroke", { Color = Color3.fromRGB(90, 56, 20), Thickness = 2 }, cano)
		novo("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.fromRGB(235, 190, 110), Color3.fromRGB(120, 76, 28)),
		}, cano)
		-- boca do cano (anel mais escuro na ponta)
		novo("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.new(0, 10 * escala, 1, 6 * escala),
			BackgroundColor3 = Color3.fromRGB(110, 70, 26),
			BorderSizePixel = 0,
			ZIndex = 6,
		}, cano)
		local roda = novo("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.78),
			Size = UDim2.fromOffset(40 * escala, 40 * escala),
			BackgroundColor3 = Color3.fromRGB(120, 72, 36),
			BorderSizePixel = 0,
			ZIndex = 7,
		}, base)
		novo("UICorner", { CornerRadius = UDim.new(1, 0) }, roda)
		novo("UIStroke", { Color = Color3.fromRGB(60, 34, 14), Thickness = 3 }, roda)
		novo("Frame", { -- cubo da roda
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.3, 0.3),
			BackgroundColor3 = BRONZE,
			BorderSizePixel = 0,
			ZIndex = 8,
		}, roda)
		local xFinal = if lado == 1 then 70 * escala else tam.X - 70 * escala
		tween(base, 0.5, { Position = UDim2.new(0, xFinal, 1, 0) }, Enum.EasingStyle.Back)
		canhoes[lado] = { base = base, cano = cano, x = xFinal, dir = dir }
	end

	local pecas = {}
	local inicio = os.clock()
	local function soltar(lado: number, quantos: number)
		local cn = canhoes[lado]
		-- boca do cano: um pouco acima e para dentro da base
		local x = cn.x + cn.dir * 34 * escala
		local y = tam.Y - 62 * escala
		-- coice: o canhão recua e volta
		cn.base.Position = UDim2.new(0, cn.x - cn.dir * 10 * escala, 1, 4 * escala)
		tween(cn.base, 0.35, { Position = UDim2.new(0, cn.x, 1, 0) }, Enum.EasingStyle.Quad)
		-- fumaça na boca
		local fumaca = novo("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(20 * escala, 20 * escala),
			BackgroundColor3 = Color3.fromRGB(245, 240, 225),
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			ZIndex = 9,
		}, camada)
		novo("UICorner", { CornerRadius = UDim.new(1, 0) }, fumaca)
		tween(fumaca, 0.6, { Size = UDim2.fromOffset(90 * escala, 90 * escala), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		task.delay(0.65, function()
			fumaca:Destroy()
		end)
		for _ = 1, quantos do
			local w = math.random(12, 20) * escala
			local c = novo("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, w * 0.55),
				BackgroundColor3 = CORES_CONFETE[math.random(#CORES_CONFETE)],
				BorderSizePixel = 0,
				Rotation = math.random(0, 360),
			}, camada)
			-- sobe até 55-95% da altura da tela (velocidade calculada pela altura) e anda para o meio
			local altura = tam.Y * (0.55 + math.random() * 0.4)
			table.insert(pecas, {
				f = c,
				w = w,
				x = x,
				y = y,
				vx = tam.X * (0.35 + math.random() * 0.75) * cn.dir,
				vy = -math.sqrt(2 * GRAV * altura),
				giro = math.random(-400, 400),
				fase = math.random() * 6.28,
				nasceu = os.clock(),
			})
		end
		if aoAtirar then
			aoAtirar()
		end
	end

	-- salvas: esquerda, direita, as duas... a cada ~1,6 s até o fim
	task.spawn(function()
		task.wait(0.5) -- os canhões chegam
		local i = 0
		while minha == chuvaAtiva and camada.Parent and os.clock() - inicio < dur - 1 do
			i += 1
			local qual = i % 3
			if qual == 1 or qual == 0 then
				soltar(1, 45)
			end
			if qual == 2 or qual == 0 then
				soltar(2, 45)
			end
			task.wait(1.6)
		end
	end)

	local saindo = false
	local con
	con = RunService.RenderStepped:Connect(function(dt: number)
		local agora = os.clock()
		local vivas = {}
		for _, p in pecas do
			local vida = agora - p.nasceu
			if vida < 7 then
				-- gravidade e resistência do ar: sobe rápido, depois cai devagar balançando
				p.vy = math.min(p.vy + GRAV * dt, 170 * escala)
				p.vx *= (1 - 1.2 * dt)
				p.fase += dt * 5
				p.x += (p.vx + math.sin(p.fase) * 40) * dt
				p.y += p.vy * dt
				p.f.Position = UDim2.fromOffset(p.x, p.y)
				p.f.Rotation += p.giro * dt
				-- vira de lado (efeito de papel girando)
				p.f.Size = UDim2.fromOffset(p.w, math.abs(math.cos(p.fase)) * p.w * 0.55 + 1)
				if vida > 5.5 then
					p.f.BackgroundTransparency = math.min(1, (vida - 5.5) / 1.5)
				end
				if p.y < tam.Y + 40 then
					table.insert(vivas, p)
				else
					p.f:Destroy()
				end
			else
				p.f:Destroy()
			end
		end
		pecas = vivas
		local passou = agora - inicio
		if passou > dur and not saindo then
			saindo = true
			for lado, cn in canhoes do
				tween(cn.base, 0.5, { Position = UDim2.new(if lado == 1 then 0 else 1, -cn.dir * 90 * escala, 1, 0) }, Enum.EasingStyle.Quad)
			end
		end
		if (passou > dur + 7) or minha ~= chuvaAtiva then
			con:Disconnect()
			if camada.Parent then
				camada:Destroy()
			end
		end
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
