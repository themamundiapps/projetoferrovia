--!strict
-- Janela do acontecimento do mapa (0.1.6): abre quando o jogador toca no desenho (protesto, greve...).
-- Mostra o que aconteceu, as opções (com o efeito de cada uma, como nas Decisões) e quanto tempo falta
-- para o acontecimento sumir do mapa. "Depois" só fecha a janela; o desenho continua no mapa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economia = require(Shared:WaitForChild("Economia"))
local Decisoes = require(Shared:WaitForChild("Decisoes"))
local Incidentes = require(Shared:WaitForChild("Incidentes"))
local Emojis = require(Shared:WaitForChild("Emojis"))
local Idioma = require(Shared:WaitForChild("Idioma"))
local L = Idioma.L
local Estilo = require(script.Parent:WaitForChild("Estilo"))

local novo = Estilo.novo

local IncidenteCard = {}
IncidenteCard.__index = IncidenteCard

export type IncidenteCard = typeof(setmetatable({} :: any, IncidenteCard))

local Z = 54

local function subirZ(raiz: Instance, base: number)
	for _, d in raiz:GetDescendants() do
		if d:IsA("GuiObject") and not string.find(d.Name, "Kit$") then
			d.ZIndex = base + 1 + (if d:IsA("TextButton") then 1 else 0)
		end
	end
end

function IncidenteCard.new(tela: ScreenGui, era: any, dados: any): IncidenteCard
	local est = Estilo.new(era)
	local self = setmetatable({}, IncidenteCard)
	self.est = est
	self.dados = dados
	self.tela = tela
	self.chave = nil :: string?
	self.aberto = false
	self.estado = nil :: any
	self.botoes = {} :: { TextButton }
	self.liberado = {} :: { boolean }
	self.aoAgir = Instance.new("BindableEvent")

	local caixa = est:caixa({
		Name = "Incidente",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(480, 0),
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
	local topo = novo("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, caixa)
	est:lista(topo, 12, true)
	self.lblEmoji = novo("TextLabel", { LayoutOrder = 1, Size = UDim2.fromOffset(48, 48), BackgroundTransparency = 1, Text = "", TextSize = 40 }, topo) :: TextLabel
	self.lblTitulo = est:texto("titulo", "", topo, 2)
	self.lblTitulo.Size = UDim2.new(1, -60, 0, 0)
	self.lblRotulo = est:texto("rotulo", "", caixa, 0)
	self.lblTexto = est:texto("corpo", "", caixa, 2)
	est:divisor(caixa, 3)
	self.opcoes = novo("Frame", { Name = "Opcoes", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, caixa)
	est:lista(self.opcoes, 8)
	self.btnDepois = est:botao("discreto", L("Depois", "Later"), caixa, 5)
	self.btnDepois.Size = UDim2.new(1, 0, 0, 34)
	self.btnDepois.TextSize = 14
	self.btnDepois.Activated:Connect(function()
		self:fechar()
	end)
	local function ajustarLargura()
		caixa.Size = UDim2.fromOffset(math.clamp(Estilo.px(tela.AbsoluteSize.X) - 40, 280, 480), 0)
	end
	self.conexao = tela:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustarLargura)
	ajustarLargura()
	subirZ(caixa, Z)
	return self
end

function IncidenteCard._contexto(self: IncidenteCard, estado: any, def: any, alvo: string): Decisoes.Contexto
	return {
		estado = estado,
		lucro = estado.renda or 0,
		simbolo = self.dados.simbolo,
		tipo = def.alvo,
		alvo = alvo,
		dados = self.dados,
		idioma = Idioma.atual,
	}
end

function IncidenteCard.abrir(self: IncidenteCard)
	local inc = self.estado and self.estado.incidente
	local def = inc and Incidentes.achar(inc.id)
	if not inc or not def then
		return
	end
	local chave = `{inc.id}:{inc.em}`
	if chave ~= self.chave then
		self.chave = chave
		self:_desenhar(def, inc)
	end
	self.aberto = true
	self.caixa.Visible = true
	self:_atualizar()
end

function IncidenteCard.fechar(self: IncidenteCard)
	self.aberto = false
	self.caixa.Visible = false
end

function IncidenteCard._desenhar(self: IncidenteCard, def: any, inc: any)
	local est = self.est
	local titulo, texto = Incidentes.textos(def, inc.alvo, self.dados, Idioma.atual)
	self.lblEmoji.Text = def.emoji
	self.lblTitulo.Text = titulo
	self.lblTexto.Text = texto
	for _, b in self.botoes do
		b:Destroy()
	end
	table.clear(self.botoes)
	table.clear(self.liberado)
	for i, _ in def.opcoes do
		local b = est:botao(if i == 1 then "principal" else "secundario", "", self.opcoes, i)
		b.Name = `Opcao_{i}`
		b.Size = UDim2.new(1, 0, 0, 0)
		b.AutomaticSize = Enum.AutomaticSize.Y
		b.RichText = true
		b.TextXAlignment = Enum.TextXAlignment.Left
		est:padding(b, 14, 9)
		b.Activated:Connect(function()
			if self.liberado[i] then
				self.aoAgir:Fire("incidente", { opcao = i })
				self:fechar()
			end
		end)
		self.botoes[i] = b
	end
	subirZ(self.caixa, Z)
end

-- Valores e tempo mudam a cada estado: reescreve os botões e o rótulo.
function IncidenteCard._atualizar(self: IncidenteCard)
	local estado = self.estado
	local inc = estado and estado.incidente
	local def = inc and Incidentes.achar(inc.id)
	if not inc or not def then
		return
	end
	local resta = math.max(0, inc.ate - Economia.relogio())
	local tempo = string.format("%d:%02d", resta // 60, resta % 60)
	local rotulo = L(`{Emojis.alerta} ACONTECENDO NO MAPA · some em {tempo}`, `{Emojis.alerta} HAPPENING ON THE MAP · gone in {tempo}`)
	if self.lblRotulo.Text ~= rotulo then
		self.lblRotulo.Text = rotulo
	end
	local ctx = self:_contexto(estado, def, inc.alvo)
	local simbolo = self.dados.simbolo
	for i, op in def.opcoes do
		local b = self.botoes[i]
		if b then
			local nome = if Idioma.atual == "en" then op.en else op.pt
			local custo = Decisoes.custo(estado, ctx.lucro, op)
			local pode = estado.dinheiro >= custo
			local efeitos = Decisoes.descrever(op, ctx)
			if efeitos == "" then
				efeitos = L("nada muda", "nothing changes")
			end
			local falta = if pode then "" else L(`  ({Emojis.alerta} faltam {Economia.formatar(custo - estado.dinheiro, simbolo)})`, `  ({Emojis.alerta} {Economia.formatar(custo - estado.dinheiro, simbolo)} short)`)
			-- só mexe no botão quando algo mudou: reescrever a cada segundo fazia a janela piscar
			local texto = `<b>{nome}</b>\n<font size="13">{efeitos}{falta}</font>`
			if b.Text ~= texto then
				b.Text = texto
			end
			if self.liberado[i] ~= pode then
				self.liberado[i] = pode
				self.est:habilitar(b, pode)
			end
		end
	end
end

function IncidenteCard.atualizarEstado(self: IncidenteCard, estado: any)
	self.estado = estado
	local inc = estado.incidente
	if not inc or (self.chave and self.chave ~= `{inc.id}:{inc.em}`) then
		-- acabou (ou já é outro): fecha a janela
		if self.aberto then
			self:fechar()
		end
		if not inc then
			self.chave = nil
		end
		return
	end
	if self.aberto then
		self:_atualizar()
	end
end

function IncidenteCard.destruir(self: IncidenteCard)
	self.conexao:Disconnect()
	self.caixa:Destroy()
	self.aoAgir:Destroy()
end

return IncidenteCard
