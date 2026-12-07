--!strict
-- Som: música de fundo por era (playlist embaralhada, com fade entre faixas) e efeitos sonoros.
-- Os ids ficam em Assets.Musicas e Assets.Sons. Liga/desliga em Ajustes (chaves "musica" e "efeitos").

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Assets"))

local VOLUME_MUSICA = 0.1 -- era 0.15 até 06/12 (o Leonardo pediu a trilha mais baixa)
local VOLUME_EFEITOS = 0.35
local FADE = 1.5

local Som = {}

local grupoMusica = Instance.new("SoundGroup")
grupoMusica.Name = "Musica"
grupoMusica.Volume = VOLUME_MUSICA
grupoMusica.Parent = SoundService

local grupoEfeitos = Instance.new("SoundGroup")
grupoEfeitos.Name = "Efeitos"
grupoEfeitos.Volume = VOLUME_EFEITOS
grupoEfeitos.Parent = SoundService

local musicaLigada = true
local efeitosLigados = true
local eraAtual: string? = nil
local fila: { string } = {}
local tocando: Sound? = nil
local conexaoFim: RBXScriptConnection? = nil
local geracao = 0 -- muda a cada troca de era: faixas antigas não puxam a próxima

-- volume próprio de cada efeito (1 = o do grupo): as vinhetas da APM são gravadas bem mais altas
local VOLUME_EFEITO: { [string]: number } = {
	conquista = 0.35,
	canhao = 0.7,
}
-- efeitos que cortam (com fade) depois de alguns segundos: quem deixa o jogo de fundo não leva susto
local DURACAO_MAX: { [string]: number } = {
	conquista = 2.5,
	canhao = 1.2,
}

-- efeitos ficam pré-carregados (um Sound por nome, reaproveitado)
local efeitos: { [string]: Sound } = {}
for nome, id in Assets.Sons do
	local s = Instance.new("Sound")
	s.Name = nome
	s.SoundId = id
	s.Volume = VOLUME_EFEITO[nome] or 1
	s.SoundGroup = grupoEfeitos
	s.Parent = grupoEfeitos
	efeitos[nome] = s
end

local function embaralhar(lista: { string }): { string }
	local t = table.clone(lista)
	for i = #t, 2, -1 do
		local j = math.random(i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

local function sumir(s: Sound)
	local tw = TweenService:Create(s, TweenInfo.new(FADE), { Volume = 0 })
	tw.Completed:Once(function()
		s:Destroy()
	end)
	tw:Play()
end

-- Playlist que toca agora: a do mapa (a mesma em todas as eras) ou, sem ela, a da era.
local mapaAtual = "eua"
local noMenu = true -- o jogo abre no menu inicial, que tem a trilha dele
local emEvento: string? = nil -- Hora do Rush: "aviso", "rush" (durante) ou "vitoria" (meta batida), no lugar do mapa
local function listaAtual(): { string }?
	local musicas = (Assets :: any).MusicasMapa
	if emEvento then -- a Hora do Rush toca até no menu inicial
		return if emEvento == "vitoria" then (Assets :: any).MusicaVitoria
			elseif emEvento == "aviso" then (Assets :: any).MusicaAviso
			elseif emEvento == "final" then (Assets :: any).MusicaFinal
			else (Assets :: any).MusicaEvento
	end
	if noMenu and musicas.menu then
		return musicas.menu
	end
	return musicas[mapaAtual] or (eraAtual and Assets.Musicas[eraAtual])
end

-- Retomar de onde parou: ao trocar de playlist (menu ↔ mapa, evento ↔ mapa), a faixa que tocava
-- fica guardada com a posição; voltando para aquela playlist em até 10 min, ela continua dali
-- (com fade) em vez de recomeçar do zero.
local listaTocando: { string }? = nil
local inicioForcado: number? = nil
local ultimaTocada: string? = nil
local retomar: { [any]: { id: string, pos: number, quando: number } } = {}
local RETOMAR_ATE = 600

local function proxima()
	if conexaoFim then
		conexaoFim:Disconnect()
		conexaoFim = nil
	end
	local lista = listaAtual()
	if not musicaLigada or not lista or #lista == 0 then
		return
	end
	local guardada = retomar[lista]
	retomar[lista] = nil
	local id: string
	local posInicial = 0
	if guardada and os.clock() - guardada.quando < RETOMAR_ATE and table.find(lista, guardada.id) then
		id = guardada.id
		posInicial = guardada.pos
		local i = table.find(fila, id)
		if i then
			table.remove(fila, i)
		end
	else
		if #fila == 0 and emEvento then
			fila = table.clone(lista) -- Hora do Rush: na ordem, sem sortear...
			if emEvento == "rush" and #fila >= 2 and math.random() < 0.5 then
				fila[1], fila[2] = fila[2], fila[1] -- ...menos a abertura da contagem: Valquírias ou Bumblebee
			end
		elseif #fila == 0 then
			fila = embaralhar(lista)
			-- embaralhou de novo: a primeira não pode ser a que acabou de tocar (senão parece que recomeçou)
			if #fila > 1 and fila[1] == ultimaTocada then
				table.insert(fila, table.remove(fila, 1))
			end
		end
		id = table.remove(fila, 1) :: string
	end
	ultimaTocada = id
	listaTocando = lista
	if inicioForcado and inicioForcado > 0 then
		posInicial = inicioForcado
	end
	local s = Instance.new("Sound")
	s.Name = "Faixa"
	s.SoundId = id
	s.SoundGroup = grupoMusica
	s.Volume = 0
	s.Parent = grupoMusica
	if posInicial > 0 then
		s.TimePosition = posInicial
	end
	s:Play()
	local vol = ((Assets :: any).VolumeMusica or {})[id] or 1
	TweenService:Create(s, TweenInfo.new(FADE), { Volume = vol }):Play()
	tocando = s
	local minha = geracao
	-- faixa que não carrega (tirada do ar, sem permissão) não pode travar a playlist: pula
	task.delay(12, function()
		if minha == geracao and tocando == s and not s.IsLoaded then
			s:Destroy()
			proxima()
		end
	end)
	conexaoFim = s.Ended:Connect(function()
		s:Destroy()
		if minha == geracao then
			task.wait(2) -- um respiro entre as faixas
			if minha == geracao then
				proxima()
			end
		end
	end)
end

local function pararMusica()
	geracao += 1
	if conexaoFim then
		conexaoFim:Disconnect()
		conexaoFim = nil
	end
	if tocando then
		if listaTocando and tocando.IsLoaded and tocando.TimeLength > 0 and tocando.TimePosition < tocando.TimeLength - 5 then
			retomar[listaTocando] = { id = tocando.SoundId, pos = tocando.TimePosition, quando = os.clock() }
		end
		sumir(tocando)
		tocando = nil
	end
	listaTocando = nil
end

-- Troca a playlist para a era (não faz nada se já é a mesma).
-- Troca o mapa da trilha (o Brasil toca bossa nova em todas as eras; sem trilha própria, a da era).
-- A música atual para e a próxima chamada a Som.musica começa a playlist nova.
function Som.definirMapa(id: string)
	if id == mapaAtual then
		return
	end
	mapaAtual = id
	fila = {} -- a fila embaralhada era do mapa anterior
	-- mapa com tema: a primeira faixa ao entrar é sempre o tema, depois o resto embaralhado
	local tema = (Assets.TemaMapa :: any)[id]
	local lista = (Assets.MusicasMapa :: any)[id]
	if tema and lista then
		fila = embaralhar(lista)
		for i, f in fila do
			if f == tema then
				table.remove(fila, i)
				break
			end
		end
		table.insert(fila, 1, tema)
	end
	if emEvento and tocando then
		return -- Hora do Rush tocando: escolher o mapa no menu não reinicia a música do evento
	end
	if tocando then
		local s = tocando
		tocando = nil
		geracao += 1
		s:Stop()
		s:Destroy()
	end
end

-- Menu inicial aberto (trilha do menu) ou fechado (trilha do mapa). Troca a música na hora.
function Som.definirMenu(aberto: boolean)
	if aberto == noMenu then
		return
	end
	noMenu = aberto
	if emEvento then
		return -- Hora do Rush tocando: abrir ou fechar o menu não corta a música do evento
	end
	fila = {}
	pararMusica()
	proxima()
end

-- Hora do Rush: "aviso" (começa em...), "rush" (durante), "vitoria" (meta batida) ou nil (trilha do mapa). Troca na hora, com fade.
-- `inicio` (segundos): começa a primeira faixa já nesse ponto (a reta final usa para o auge da
-- Mountain King cair na hora em que a meta deve ser batida).
function Som.definirEvento(modo: string?, inicio: number?)
	if modo == emEvento then
		return
	end
	emEvento = modo
	fila = {}
	pararMusica()
	inicioForcado = inicio
	proxima()
	inicioForcado = nil
end

function Som.musica(eraId: string)
	if eraId == eraAtual and tocando then
		return
	end
	if emEvento and tocando then
		eraAtual = eraId -- Hora do Rush tocando: entrar no mapa (ou mudar de era) não reinicia a música do evento
		return
	end
	-- com trilha do mapa, trocar de era não reinicia a música
	local antes = listaAtual()
	eraAtual = eraId
	if tocando and antes and antes == listaAtual() then
		return
	end
	fila = {}
	pararMusica()
	proxima()
end

-- Pula para outra faixa da mesma era (debug).
function Som.pular()
	pararMusica()
	proxima()
end

function Som.efeito(nome: string)
	if not efeitosLigados then
		return
	end
	local s = efeitos[nome]
	if s then
		-- toca um clone: o mesmo efeito pode se sobrepor (cliques seguidos)
		local c = s:Clone()
		c.Parent = grupoEfeitos
		c:Play()
		c.Ended:Once(function()
			c:Destroy()
		end)
		local max = DURACAO_MAX[nome]
		if max then
			task.delay(max, function()
				if c.Parent and c.IsPlaying then
					local tw = TweenService:Create(c, TweenInfo.new(0.8), { Volume = 0 })
					tw.Completed:Once(function()
						c:Destroy()
					end)
					tw:Play()
				end
			end)
		end
	end
end

-- Abaixa a trilha quando um som de ambiente do mapa está audível (0 = normal, 1 = bem baixa).
function Som.abafar(fator: number)
	grupoMusica.Volume = VOLUME_MUSICA * (1 - 0.5 * math.clamp(fator, 0, 1))
end

-- Som de ambiente em loop (eventos no mapa). Começa mudo: quem chama controla o volume e destrói o Sound.
-- nil com os efeitos desligados.
function Som.ambiente(nome: string): Sound?
	local id = (Assets.SonsAmbiente :: any)[nome]
	if not efeitosLigados or not id then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "Ambiente_" .. nome
	s.SoundId = id
	s.Looped = true
	s.Volume = 0
	s.SoundGroup = grupoEfeitos
	s.Parent = grupoEfeitos
	s:Play()
	return s
end

function Som.definir(chave: string, valor: boolean)
	if chave == "musica" then
		musicaLigada = valor
		if valor then
			if not tocando then
				proxima()
			end
		else
			pararMusica()
		end
	elseif chave == "efeitos" then
		efeitosLigados = valor
	end
end

-- Clique em qualquer botão da interface (não do mapa): liga uma vez por botão.
function Som.observarCliques(raiz: Instance)
	local function ligar(obj: Instance)
		if obj:IsA("GuiButton") and not obj:GetAttribute("SemClique") then
			(obj :: GuiButton).Activated:Connect(function()
				Som.efeito("clique")
			end)
		end
	end
	for _, d in raiz:GetDescendants() do
		ligar(d)
	end
	raiz.DescendantAdded:Connect(ligar)
end

return Som
