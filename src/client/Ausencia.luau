--!strict
-- Janela "Enquanto você esteve fora": aparece quando o jogador sai do menu inicial e entra no mapa,
-- com uma tabelinha do que cada mapa rendeu offline, os trens que trabalharam e o cofre offline.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economia = require(Shared:WaitForChild("Economia"))
local Emojis = require(Shared:WaitForChild("Emojis"))
local Idioma = require(Shared:WaitForChild("Idioma"))
local L = Idioma.L
local Estilo = require(script.Parent:WaitForChild("Estilo"))

local novo = Estilo.novo

local Ausencia = {}

local Z = 60

local function duracao(seg: number): string
	seg = math.max(0, math.floor(seg))
	local d, h, m = seg // 86400, (seg % 86400) // 3600, (seg % 3600) // 60
	if d > 0 then
		return L(`{d} d {h} h`, `{d} d {h} h`)
	elseif h > 0 then
		return if m > 0 then `{h} h {m} min` else `{h} h`
	end
	return `{math.max(m, 1)} min`
end

local function celula(est: any, pai: Instance, txt: string, largura: number, ordem: number, alinhar: Enum.TextXAlignment, cor: Color3?, fonte: Font?): TextLabel
	return novo("TextLabel", {
		LayoutOrder = ordem,
		Size = UDim2.new(largura, -6, 1, 0),
		BackgroundTransparency = 1,
		Text = txt,
		RichText = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = alinhar,
		FontFace = fonte or est.f.body,
		TextSize = 16,
		TextColor3 = cor or est.c.ink,
	}, pai)
end

-- resumo: lista vinda do servidor ({ mapa, nome = {pt,en}, simbolo, ganho, seg, max, trens, atual }).
-- aoFechar: chamado quando o jogador coleta (para liberar a recompensa diária, que espera esta janela).
function Ausencia.mostrar(tela: ScreenGui, era: any, resumo: { any }, aoFechar: (() -> ())?)
	if #resumo == 0 then
		if aoFechar then
			aoFechar()
		end
		return
	end
	-- o mapa aberto primeiro, depois os outros pelo maior ganho
	table.sort(resumo, function(a, b)
		if a.atual ~= b.atual then
			return a.atual == true
		end
		return a.ganho > b.ganho
	end)
	local est = Estilo.new(era)
	local c = est.c
	local antiga = tela:FindFirstChild("Ausencia")
	if antiga then
		antiga:Destroy()
	end
	local fundo = novo("TextButton", {
		Name = "Ausencia",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Text = "",
		AutoButtonColor = false,
		ZIndex = Z,
	}, tela)
	local caixa = est:caixa({
		Name = "Caixa",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(520, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = Z + 1,
	}, fundo)
	local limite = novo("UISizeConstraint", { MaxSize = Vector2.new(520, math.huge) }, caixa)
	local _ = limite
	caixa.Size = UDim2.new(0.92, 0, 0, 0)
	local contorno = caixa:FindFirstChildOfClass("UIStroke")
	if contorno then
		contorno.Color = c.accent
		contorno.Thickness = 3
	end
	est:padding(caixa, 18, 16)
	est:lista(caixa, 10)

	-- tempo fora: o maior entre os mapas (todos contam desde a última vez que o jogador esteve aqui)
	local fora, cheio, maxSeg, trens = 0, false, 0, 0
	for _, r in resumo do
		fora = math.max(fora, r.seg or 0)
		maxSeg = math.max(maxSeg, r.max or 0)
		trens += r.trens or 0
		if (r.seg or 0) > (r.max or math.huge) then
			cheio = true
		end
	end
	local titulo = est:texto("titulo", L(`{Emojis.relogio} Enquanto você esteve fora`, `{Emojis.relogio} While you were away`), caixa, 1)
	titulo.TextXAlignment = Enum.TextXAlignment.Center
	local sub = est:texto("fraco", L(`Você ficou fora por <b>{duracao(fora)}</b>`, `You were away for <b>{duracao(fora)}</b>`), caixa, 2)
	sub.TextXAlignment = Enum.TextXAlignment.Center

	-- tabela: Mapa | Tempo rendendo | Ganho
	local tabela = novo("Frame", { Name = "Tabela", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = c.bg, BorderSizePixel = 0 }, caixa)
	est:cantos(tabela)
	novo("UIStroke", { Color = c.rule, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, tabela)
	est:padding(tabela, 12, 6)
	est:lista(tabela, 0)
	local LARG = { 0.42, 0.26, 0.32 }
	local function linha(ordem: number, altura: number): Frame
		local f = novo("Frame", { LayoutOrder = ordem, Size = UDim2.new(1, 0, 0, altura), BackgroundTransparency = 1 }, tabela)
		est:lista(f, 0, true)
		return f
	end
	local cab = linha(0, 26)
	celula(est, cab, L("MAPA", "MAP"), LARG[1], 1, Enum.TextXAlignment.Left, c.inkMuted, est.f.label).TextSize = 13
	celula(est, cab, L("RENDEU POR", "EARNED FOR"), LARG[2], 2, Enum.TextXAlignment.Left, c.inkMuted, est.f.label).TextSize = 13
	celula(est, cab, L("GANHO", "EARNED"), LARG[3], 3, Enum.TextXAlignment.Right, c.inkMuted, est.f.label).TextSize = 13
	for i, r in resumo do
		local divisa = novo("Frame", { LayoutOrder = i * 2 - 1, Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = c.rule, BorderSizePixel = 0 }, tabela)
		local _ = divisa
		local f = linha(i * 2, 36)
		local nome = if type(r.nome) == "table" then L(r.nome.pt, r.nome.en) else tostring(r.nome)
		celula(est, f, `<b>{nome}</b>`, LARG[1], 1, Enum.TextXAlignment.Left)
		celula(est, f, duracao(math.min(r.seg or 0, r.max or 0)), LARG[2], 2, Enum.TextXAlignment.Left, c.inkMuted)
		celula(est, f, `<b>+ {Economia.formatar(r.ganho, r.simbolo)}</b>`, LARG[3], 3, Enum.TextXAlignment.Right, Color3.fromRGB(70, 170, 90), est.f.number)
	end

	if trens > 0 then
		local t = est:texto("corpo", L(`{Emojis.trens} <b>{trens}</b> trens trabalharam por você`, `{Emojis.trens} <b>{trens}</b> trains worked for you`), caixa, 4)
		t.TextXAlignment = Enum.TextXAlignment.Center
	end

	-- cofre offline: quanto do limite o tempo fora usou
	local maxH = math.max(1, math.floor(maxSeg / 3600 + 0.5))
	local rot = est:texto("rotulo", if cheio
		then L(`COFRE OFFLINE · CHEIO ({maxH} h de {maxH} h)`, `OFFLINE VAULT · FULL ({maxH} h of {maxH} h)`)
		else L(`COFRE OFFLINE · {duracao(fora)} de {maxH} h`, `OFFLINE VAULT · {duracao(fora)} of {maxH} h`), caixa, 5)
	rot.TextXAlignment = Enum.TextXAlignment.Center
	local trilho = novo("Frame", { LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = c.rule, BorderSizePixel = 0 }, caixa)
	novo("UICorner", { CornerRadius = UDim.new(1, 0) }, trilho)
	local cheioBarra = novo("Frame", {
		Size = UDim2.fromScale(math.clamp(fora / math.max(maxSeg, 1), 0, 1), 1),
		BackgroundColor3 = if cheio then Color3.fromRGB(220, 150, 60) else c.accent,
		BorderSizePixel = 0,
	}, trilho)
	novo("UICorner", { CornerRadius = UDim.new(1, 0) }, cheioBarra)
	if cheio then
		local dica = est:texto("fraco", L(
			`O cofre guarda até {maxH} h de renda. Volte antes disso para não perder nada.`,
			`The vault holds up to {maxH} h of income. Come back before that so you don't miss any.`
		), caixa, 7)
		dica.TextXAlignment = Enum.TextXAlignment.Center
	end

	local btn = est:botao("principal", L(`{Emojis.dinheiro} Coletar`, `{Emojis.dinheiro} Collect`), caixa, 8)
	btn.Size = UDim2.new(1, 0, 0, 46)

	-- tudo acima do fundo escuro
	for _, d in caixa:GetDescendants() do
		if d:IsA("GuiObject") and not string.find(d.Name, "Kit$") then
			d.ZIndex = Z + 2 + (if d:IsA("TextButton") then 1 else 0)
		end
	end

	local fechou = false
	local function fechar()
		if fechou then
			return
		end
		fechou = true
		fundo:Destroy()
		if aoFechar then
			aoFechar()
		end
	end
	btn.Activated:Connect(fechar)
end

return Ausencia
