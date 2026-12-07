-- Assets.lua · ids das imagens. Depois do Bulk Import, cole cada rbxassetid no lugar do 0.
-- Todas as imagens (exceto identidade/) são brancas: tingir com ImageColor3 usando a cor da era.
-- Ícones: na v2 são emojis, veja Emojis.lua.

local Assets = {}

Assets.Ids = {
	-- identidade
	logo_branco = "rbxassetid://0",
	logo_vapor = "rbxassetid://0",
	-- marcadores
	anel_selecao = "rbxassetid://0",
	carimbo = "rbxassetid://0",
	disco = "rbxassetid://0",
	estacao_anel = "rbxassetid://0",
	estacao_disco = "rbxassetid://0",
	estacao_fechada = "rbxassetid://0",
	trem_ficha = "rbxassetid://0",
	-- molduras
	bilhete_contorno = "rbxassetid://0",
	bilhete_fundo = "rbxassetid://0",
	brilho = "rbxassetid://0",
	moldura_dupla = "rbxassetid://0",
	perfuracao = "rbxassetid://0",
	pilula_contorno = "rbxassetid://0",
	pilula_fundo = "rbxassetid://0",
	sombra_painel = "rbxassetid://0",
	tracejado = "rbxassetid://0",
	-- texturas
	mar_hachura = "rbxassetid://122559079201789",
	mar_ondas = "rbxassetid://0",
	mar_pontos = "rbxassetid://0",
	papel_grao = "rbxassetid://0",
	vinheta = "rbxassetid://0",
	-- trens
	trem_alta_velocidade = "rbxassetid://0",
	trem_diesel = "rbxassetid://0",
	trem_eletrico = "rbxassetid://0",
	trem_vapor = "rbxassetid://0",
}

-- Imagens das fichas das cidades (arte/cidades/). Cidades grandes têm a sua; as outras usam a paisagem
-- genérica indicada em "paisagem" nos dados. Sem id, a ficha mostra um espaço reservado.
Assets.Cidades = {
	bh = "rbxassetid://123305865514688",
	campinas = "rbxassetid://134173839324956",
	juiz_de_fora = "rbxassetid://103491706018429",
	ponta_grossa = "rbxassetid://79031387184703",
	porto_alegre = "rbxassetid://95754414027158",
	recife = "rbxassetid://75128127492856",
	rio = "rbxassetid://76051103728708",
	salvador = "rbxassetid://83326118671292",
	santa_maria = "rbxassetid://137804371375076",
	santos = "rbxassetid://79639713529193",
	sao_jose_campos = "rbxassetid://98597069519831",
	sao_paulo = "rbxassetid://132099806211623",
	sorocaba = "rbxassetid://124503637752148",
	vitoria = "rbxassetid://101719837411189",
	belem = "rbxassetid://134356227697843",
	manaus = "rbxassetid://95614450848492",
	fortaleza = "rbxassetid://89186145862491",
	maceio = "rbxassetid://103935824842638",
	brasilia = "rbxassetid://79565466653076", -- Missão Cruls (1892): a cidade ainda não existia
	-- faltam: curitiba, campo_grande, florianopolis, natal
} :: { [string]: string } -- id da cidade -> imagem

-- A mesma cidade em outras épocas (fotos do Wikimedia Commons, baixadas por tools/assetgen/baixar_commons.py
-- para arte/cidades_jogo/<id>_<era>.jpg): a ficha e o jornal só mostram a da era atual
-- (Assets.imagemExata); sem ela, a ficha diz "foto desta época em breve".
-- Créditos e licenças em arte/cidades/CREDITOS.md.
Assets.CidadesPorEra = {
	-- REGRA: nada de foto com texto, legenda, marca-d'água, site ou marca comercial legível (a moderação
	-- do Roblox pune; em 18/11 uma foto com "www.prati.com.br" gerou advertência na conta). Conferir antes de subir.
	diesel = { -- anos 1940 a 60
		rio = "rbxassetid://135579898289241",
		bh = "rbxassetid://123753631123145",
		recife = "rbxassetid://135225194485484",
		curitiba = "rbxassetid://126531802998455",
		brasilia = "rbxassetid://101632991045395",
		campinas = "rbxassetid://81664618257487",
	},
	eletrico = { -- anos 1970 a 90
		sao_paulo = "rbxassetid://106681665662907",
		bh = "rbxassetid://91389403186756",
		recife = "rbxassetid://102108774045832",
		salvador = "rbxassetid://128570153136771",
		brasilia = "rbxassetid://117131966493901",
		fortaleza = "rbxassetid://98520877535882",
	},
	alta = { -- de 2000 em diante
		rio = "rbxassetid://89155604362901",
		sao_paulo = "rbxassetid://108146991216183",
		bh = "rbxassetid://123823193311155",
		recife = "rbxassetid://72280178716241",
		salvador = "rbxassetid://123312769953240",
		curitiba = "rbxassetid://90022407904638",
		porto_alegre = "rbxassetid://70673635621415",
		belem = "rbxassetid://72142297258488",
		manaus = "rbxassetid://116102566634775",
		brasilia = "rbxassetid://89282537299919",
		fortaleza = "rbxassetid://94496300521866",
		juiz_de_fora = "rbxassetid://109098449030455",
		santos = "rbxassetid://133661609932272",
		campinas = "rbxassetid://70775832729419",
		vitoria = "rbxassetid://133560219564941",
		sao_jose_campos = "rbxassetid://96992870357437",
		sorocaba = "rbxassetid://109809768642866",
		ponta_grossa = "rbxassetid://130706239662377",
		santa_maria = "rbxassetid://78392111626781",
		campo_grande = "rbxassetid://113099857840426",
		florianopolis = "rbxassetid://107658690090247",
		maceio = "rbxassetid://133495915599319",
		natal = "rbxassetid://140368768553861",
	},
} :: { [string]: { [string]: string } }

local ORDEM_ERAS = { "vapor", "diesel", "eletrico", "alta" }
function Assets.imagemCidade(id: string, eraId: string?): string?
	local ate = table.find(ORDEM_ERAS, eraId or "vapor") or 1
	for i = ate, 2, -1 do
		local img = Assets.CidadesPorEra[ORDEM_ERAS[i]][id]
		if img and img ~= "rbxassetid://0" then
			return img
		end
	end
	return Assets.Cidades[id]
end
-- Só a imagem desta cidade nesta era (sem voltar para outra época nem usar paisagem genérica).
-- Sem ela, a ficha mostra "foto em breve" e o jornal sai sem foto.
function Assets.imagemExata(id: string, eraId: string?): string?
	local img: string?
	if (eraId or "vapor") == "vapor" then
		img = Assets.Cidades[id]
	else
		local daEra = Assets.CidadesPorEra[eraId :: string]
		img = daEra and daEra[id]
	end
	if img and img ~= "rbxassetid://0" then
		return img
	end
	return nil
end
-- Imagem da ficha: a desta cidade nesta era; cidade pequena (porte até 3) sem foto própria usa a
-- paisagem genérica da região. Cidade grande sem foto da era: nil ("foto desta época em breve").
function Assets.imagemFicha(id: string, eraId: string?, estacao: any): string?
	local img = Assets.imagemExata(id, eraId)
	if img then
		return img
	end
	if estacao and (estacao.porte or 0) <= 3 then
		local p = (Assets.Paisagens :: any)[estacao.paisagem or ""]
		if p and p ~= "rbxassetid://0" then
			return p
		end
	end
	return nil
end
-- Kit de UI (imagens fatiadas em 9, arte/ui/<kit>/). slice = SliceCenter na imagem de 512 px;
-- escala = SliceScale (tamanho dos cantos na tela); borda = quanto a moldura sai para fora da caixa (px).
Assets.KitUI = {
	classico = {
		-- painel_3.png (mogno e dourado, 728 x 359); as outras opções ficam em arte/ui/classico/
		-- botao.png (686 x 159): pílula; os cantos verticais ocupam a altura toda, as pontas ficam fixas
		botao = { id = "rbxassetid://129345331580728", slice = Rect.new(130, 78, 556, 81), escala = 1, borda = 0 },
		aba = { id = "rbxassetid://136913156478333", slice = Rect.new(90, 98, 594, 101), escala = 1, borda = 0 },
		aba_ativa = { id = "rbxassetid://126520576895217", slice = Rect.new(90, 85, 594, 87), escala = 1, borda = 0 },
		-- barra_fundo.png (714 x 82): o preenchimento enche o miolo de papel entre os aros (canal = frações da peça)
		barra_fundo = { id = "rbxassetid://139803880663244", slice = Rect.new(100, 40, 614, 42), escala = 1, borda = 0, largura = 714,
			canal = { x = 44 / 714, topo = 13 / 82, base = 69 / 82 } }, -- miolo de papel entre os aros
		-- barra_cheia.png (620 x 22): cápsula em tons de cinza, tingida no jogo com a cor da barra
		barra_cheia = { id = "rbxassetid://72380358480744", slice = Rect.new(11, 10, 609, 12), escala = 1, borda = 0 },
		-- divisor.png (710 x 47): não estica; entra inteiro na largura e a altura acompanha
		divisor = { id = "rbxassetid://113765996318309", largura = 710, altura = 47 },
		-- botao_redondo.png (256 x 256): inteiro, sem fatiar (zoom)
		botao_redondo = { id = "rbxassetid://103059791524567", slice = Rect.new(1, 1, 255, 255), escala = 1, borda = 0, redondo = true },
		-- barra de medalhões (base_medalhoes 724 x 146, medalhao 684 x 684, placa_nome 693 x 146, icones/*.png 256 x 256)
		base_medalhoes = { id = "rbxassetid://120111634736868", slice = Rect.new(150, 32, 574, 116), altura = 146 },
		medalhao = { id = "rbxassetid://128950311487213" },
		placa_nome = { id = "rbxassetid://75187457767464", slice = Rect.new(45, 22, 648, 124), altura = 146 },
		icones = {
			linhas = "rbxassetid://124616010697030", projetos = "rbxassetid://139710033315937", metas = "rbxassetid://94651761536153", jornal = "rbxassetid://89354465281414",
			banco = "rbxassetid://86039982344484", companhia = "rbxassetid://124510769365600", ajustes = "rbxassetid://109103751111585", loja = "rbxassetid://72175699330909",
			tarifas = "rbxassetid://88664995413135",
			-- faixa de recursos da barra de cima
			trens = "rbxassetid://98916675648299", passageiros = "rbxassetid://133528029339571", satisfacao = "rbxassetid://123709817927502", carga = "rbxassetid://81200504601477",
			decisao = "rbxassetid://135146390610624", dinheiro = "rbxassetid://88438622516582",
		},
		-- barra de cima: pontas (76 x 117) e miolo que se repete (324 x 117, rebites a cada ~65 px)
		barra_topo = { esq = "rbxassetid://105283269005279", meio = "rbxassetid://120142804099562", dir = "rbxassetid://99733052499187", altura = 117, ponta = 76, largMeio = 324 },
		-- aba das gavetas laterais (179 x 685): reta à esquerda, arredondada à direita; a da direita gira 180°
		aba_lateral = { id = "rbxassetid://124877746206647", slice = Rect.new(40, 96, 140, 590), largura = 179 },
		-- placa das capitais no mapa (691 x 218)
		placa_cidade = { id = "rbxassetid://119947908776647", slice = Rect.new(110, 50, 581, 168), altura = 218 },
		-- vinheta sobre o mapa (512 x 512, bordas escuras)
		vinheta = { id = "rbxassetid://124911406118957" },
		-- selo.png (256 x 256): emblema com coroa de café, no canto do caixa, com as iniciais da companhia
		selo = { id = "rbxassetid://124081081269666" },
		cabecalho = { id = "rbxassetid://100328537844181", slice = Rect.new(100, 114, 596, 117), escala = 1, borda = 0 },
		botao_discreto = { id = "rbxassetid://79100120490162", slice = Rect.new(70, 84, 614, 86), escala = 1, borda = 0 },
		cartao = { id = "rbxassetid://130952075358434", slice = Rect.new(80, 80, 378, 614), escala = 0.3, borda = 0 },
		painel = { id = "rbxassetid://116203976251217", slice = Rect.new(160, 155, 568, 204), escala = 0.42, borda = 9 },
	},
	moderno = {
		-- Era Elétrica (arte/ui/moderno/, referencia.png): painéis verde-petróleo com aro de alumínio,
		-- cartões creme, laranja de sinalização. Painel escuro: o texto fica creme (ver Estilo.new).
		escuro = {
			panel = Color3.fromHex("#0F3F44"), bg = Color3.fromHex("#1C5257"),
			ink = Color3.fromHex("#F3EAD3"), inkMuted = Color3.fromHex("#A8C6C2"), rule = Color3.fromHex("#3F7276"),
			positive = Color3.fromHex("#5CC584"), negative = Color3.fromHex("#F07A64"),
			accent = Color3.fromHex("#E8661E"), onAccent = Color3.fromHex("#FFFFFF"),
		},
		-- dentro dos cartões creme: texto escuro, laranja de sinalização
		claro = { accent = Color3.fromHex("#E8661E"), onAccent = Color3.fromHex("#FFFFFF") },
		-- painel.png (468 x 692): aro de 21 px com parafusos nos cantos
		painel = { id = "rbxassetid://104261795075604", slice = Rect.new(40, 40, 428, 652), escala = 0.7, borda = 6 },
		-- cartao.png (489 x 687): aro + filete verde, miolo creme
		cartao = { id = "rbxassetid://119690855507683", slice = Rect.new(70, 70, 419, 617), escala = 0.2 },
		-- cabecalho.png (698 x 149): faixa verde clara com bloco laranja à esquerda
		cabecalho = { id = "rbxassetid://71783122573500", slice = Rect.new(60, 60, 638, 89), escala = 1, borda = 0 },
		divisor = { id = "rbxassetid://70421255292879", largura = 683, altura = 98 },
		-- botao.png (683 x 210) e botao_discreto.png (693 x 207): pílulas; as pontas ocupam a altura toda
		botao = { id = "rbxassetid://71341439254798", slice = Rect.new(110, 100, 573, 110), escala = 1, borda = 0 },
		botao_discreto = { id = "rbxassetid://130238144743071", slice = Rect.new(110, 100, 583, 107), escala = 1, borda = 0 },
		-- aba.png (731 x 237, creme) e aba_ativa.png (686 x 188, verde com filete laranja)
		aba = { id = "rbxassetid://97047927863286", slice = Rect.new(50, 110, 681, 127), escala = 1, borda = 0 },
		aba_ativa = { id = "rbxassetid://95941319180467", slice = Rect.new(100, 90, 586, 98), escala = 1, borda = 0 },
		botao_redondo = { id = "rbxassetid://139642214874567", slice = Rect.new(1, 1, 690, 689), escala = 1, borda = 0, redondo = true },
		-- barra_fundo.png (700 x 136): canal creme entre as pontas laranja
		barra_fundo = { id = "rbxassetid://130330154754315", slice = Rect.new(70, 60, 630, 76), escala = 1, borda = 0, largura = 700,
			canal = { x = 48 / 700, topo = 24 / 136, base = 112 / 136 } },
		-- barra_cheia.png (620 x 22): cápsula clara, tingida no jogo
		barra_cheia = { id = "rbxassetid://74585385523884", slice = Rect.new(11, 10, 609, 12), escala = 1, borda = 0 },
		-- barra de medalhões: medalhão laranja (662 x 662), base verde (701 x 107), plaquinha creme (688 x 125)
		medalhao = { id = "rbxassetid://124097729945680" },
		base_medalhoes = { id = "rbxassetid://123129169660105", slice = Rect.new(30, 25, 671, 85), altura = 107 },
		placa_nome = { id = "rbxassetid://80977521036351", slice = Rect.new(70, 40, 618, 85), altura = 125 },
		icones = {
			linhas = "rbxassetid://85393785842125", projetos = "rbxassetid://91279992232316", metas = "rbxassetid://73217979775880", jornal = "rbxassetid://107757684115810",
			banco = "rbxassetid://120934664683423", companhia = "rbxassetid://121237617541090", ajustes = "rbxassetid://83128418319280", tarifas = "rbxassetid://132348330715099", loja = "rbxassetid://82527459914930",
			trens = "rbxassetid://78959096146433", passageiros = "rbxassetid://133137813160664", satisfacao = "rbxassetid://80084517003035", carga = "rbxassetid://77203171847456",
			decisao = "rbxassetid://127861378694056", dinheiro = "rbxassetid://118642541903059",
		},
		-- barra de cima de alumínio escovado: pontas (60 x 122) e miolo que se repete (320 x 122)
		barra_topo = { esq = "rbxassetid://77556622655051", meio = "rbxassetid://121101497027510", dir = "rbxassetid://100092499959279", altura = 122, ponta = 60, largMeio = 320 },
		aba_lateral = { id = "rbxassetid://80321106075672", slice = Rect.new(40, 110, 200, 555), largura = 258 },
		-- placa de estação (686 x 208): o bloco verde da esquerda ocupa 130 px
		placa_cidade = { id = "rbxassetid://80797652274775", slice = Rect.new(130, 50, 640, 158), altura = 208, margem = 130 },
		vinheta = { id = "rbxassetid://112862034031597" },
		-- textos sobre as peças claras: barra de cima (alumínio) e plaquinhas/medalhões
		coresTopo = { forte = Color3.fromHex("#1F2B2E"), fraco = Color3.fromHex("#4E6A6E"), verde = Color3.fromHex("#1E7D4F"),
			vermelho = Color3.fromHex("#C0392B"), separador = Color3.fromHex("#2F6E73") },
		coresMedalhao = { nome = Color3.fromHex("#1F2B2E"), ativo = Color3.fromHex("#E8661E"), simbolo = Color3.fromHex("#1F2B2E"), fonte = "label" },
	},
	alta = {
		-- Era da Alta Velocidade (arte/ui/alta/, referencia.png): vidro azul-marinho, aro grafite com cantos
		-- chanfrados e frisos de neon ciano. Peças preparadas por tools/assetgen/kit_alta.py.
		-- Tudo é escuro, até os cartões: o texto fica claro em todo lugar (escuro e claro com o gelo da era).
		escuro = {
			panel = Color3.fromHex("#121A29"), bg = Color3.fromHex("#0C111C"),
			ink = Color3.fromHex("#E8EEF8"), inkMuted = Color3.fromHex("#8A9BB8"), rule = Color3.fromHex("#2C3D5C"),
			positive = Color3.fromHex("#3DDC97"), negative = Color3.fromHex("#FF5C7A"),
			accent = Color3.fromHex("#7CF7FF"), onAccent = Color3.fromHex("#0C111C"),
		},
		claro = { ink = Color3.fromHex("#E8EEF8"), inkMuted = Color3.fromHex("#A9B7CE"), accent = Color3.fromHex("#7CF7FF") },
		-- o botão principal é vidro escuro com contorno ciano: texto claro (não o onAccent)
		textoPrincipal = Color3.fromHex("#E8EEF8"),
		-- painel.png (372 x 700): aro grafite chanfrado com filete ciano por dentro
		painel = { id = "rbxassetid://72284683473934", slice = Rect.new(40, 40, 332, 660), escala = 0.7, borda = 6 },
		-- cartao.png (362 x 694): vidro um tom acima do painel
		cartao = { id = "rbxassetid://108152316396044", slice = Rect.new(50, 50, 312, 644), escala = 0.2 },
		-- cabecalho.png (716 x 130): faixa chanfrada com o filete ciano à esquerda
		cabecalho = { id = "rbxassetid://93808167629835", slice = Rect.new(130, 60, 656, 70), escala = 1, borda = 0 },
		divisor = { id = "rbxassetid://88475529921027", largura = 768, altura = 21 },
		-- botao.png (699 x 287, com o brilho em volta) e botao_discreto.png (694 x 219, pílula de aro grafite)
		botao = { id = "rbxassetid://120400951359545", slice = Rect.new(120, 140, 579, 147), escala = 1, borda = 0 },
		botao_discreto = { id = "rbxassetid://116485315073509", slice = Rect.new(115, 100, 579, 119), escala = 1, borda = 0 },
		-- aba.png (694 x 219, aro grafite) e aba_ativa.png (690 x 174, aro ciano)
		aba = { id = "rbxassetid://137056185562505", slice = Rect.new(50, 100, 644, 119), escala = 1, borda = 0 },
		aba_ativa = { id = "rbxassetid://92455075034293", slice = Rect.new(50, 80, 640, 94), escala = 1, borda = 0 },
		botao_redondo = { id = "rbxassetid://79957157289699", slice = Rect.new(1, 1, 684, 684), escala = 1, borda = 0, redondo = true },
		-- barra_fundo.png (693 x 137): canal de vidro entre os aros
		barra_fundo = { id = "rbxassetid://133198570605129", slice = Rect.new(75, 62, 618, 75), escala = 1, borda = 0, largura = 693,
			canal = { x = 40 / 693, topo = 16 / 137, base = 121 / 137 } },
		-- barra_cheia.png (620 x 22): cápsula clara gerada, tingida no jogo
		barra_cheia = { id = "rbxassetid://104094739145441", slice = Rect.new(11, 10, 609, 12), escala = 1, borda = 0 },
		-- barra de medalhões: medalhão de aro ciano (686 x 686), base chanfrada (721 x 106), plaquinha (698 x 200)
		medalhao = { id = "rbxassetid://115395087493828" },
		base_medalhoes = { id = "rbxassetid://94685708515932", slice = Rect.new(85, 30, 636, 76), altura = 106 },
		placa_nome = { id = "rbxassetid://138416525934399", slice = Rect.new(45, 60, 653, 140), altura = 200 },
		-- ícones em traço claro (arte/ui/alta/icones/, 256 x 256)
		icones = {
			linhas = "rbxassetid://101087471621557", projetos = "rbxassetid://75869290254947", metas = "rbxassetid://91814380112470", jornal = "rbxassetid://91573003851306",
			banco = "rbxassetid://113317883188764", companhia = "rbxassetid://75018367266315", ajustes = "rbxassetid://124375020468860", tarifas = "rbxassetid://122981018243405", loja = "rbxassetid://93601290380347",
			trens = "rbxassetid://75920150833923", passageiros = "rbxassetid://95006154184330", satisfacao = "rbxassetid://120825840140428", carga = "rbxassetid://98847533496613",
			decisao = "rbxassetid://135175366130531", dinheiro = "rbxassetid://126937211757792",
		},
		-- barra de cima de vidro com friso ciano: pontas chanfradas (60 x 98) e miolo que se repete (320 x 98)
		barra_topo = { esq = "rbxassetid://121541487540547", meio = "rbxassetid://125122002476431", dir = "rbxassetid://105582098588796", altura = 98, ponta = 60, largMeio = 320 },
		aba_lateral = { id = "rbxassetid://123503997998608", slice = Rect.new(40, 100, 118, 586), largura = 168 },
		-- placa de cidade (694 x 212): o friso ciano da esquerda ocupa 60 px
		placa_cidade = { id = "rbxassetid://95426146631147", slice = Rect.new(60, 60, 649, 152), altura = 212, margem = 60 },
		vinheta = { id = "rbxassetid://92534481569643" },
		-- textos sobre a barra de cima e as plaquinhas (escuras): gelo, com o ciano de destaque
		coresTopo = { forte = Color3.fromHex("#E8EEF8"), fraco = Color3.fromHex("#8A9BB8"), verde = Color3.fromHex("#3DDC97"),
			vermelho = Color3.fromHex("#FF5C7A"), separador = Color3.fromHex("#3A4F75") },
		coresMedalhao = { nome = Color3.fromHex("#C9D3E3"), ativo = Color3.fromHex("#7CF7FF"), simbolo = Color3.fromHex("#7CF7FF"), fonte = "label" },
	},
} :: { [string]: { [string]: any } }

-- Ilustrações das decisões (arte/decisoes/<id>.jpg, 16:9). Decisão sem imagem mostra só o emoji.
Assets.Decisoes = {} :: { [string]: string } -- id da decisão -> imagem
Assets.Paisagens = {
	cafe = "rbxassetid://99633245591988",
	canavial = "rbxassetid://103359671020446",
	cerrado = "rbxassetid://70621750823885",
	litoral = "rbxassetid://73614860693104",
	serra = "rbxassetid://115932616309235",
	sertao = "rbxassetid://86422171112588", -- cafe, litoral, sertao: versões sem a assinatura do rodapé
	sul = "rbxassetid://85172850577106",
	amazonia = "rbxassetid://84630693769642",
} :: { [string]: string } -- paisagem genérica (campo "paisagem" das cidades) -> imagem

-- Configuração de 9-slice e tiles.
Assets.Slice = {
	moldura_dupla = Rect.new(12, 12, 116, 116),
	bilhete_fundo = Rect.new(18, 18, 110, 110),
	bilhete_contorno = Rect.new(18, 18, 110, 110),
	sombra_painel = Rect.new(64, 64, 96, 96),
	pilula_fundo = Rect.new(32, 32, 96, 32),
	pilula_contorno = Rect.new(32, 32, 96, 32),
}

Assets.Tile = {
	perfuracao = UDim2.fromOffset(16, 8),
	tracejado = UDim2.fromOffset(24, 4),
	mar_hachura = UDim2.fromOffset(128, 128),
	mar_ondas = UDim2.fromOffset(128, 64),
	mar_pontos = UDim2.fromOffset(96, 96),
	papel_grao = UDim2.fromOffset(512, 512),
}

-- Som (Som.luau). REGRA: só áudios licenciados pelo próprio Roblox (APM Music e Pro Sound Effects,
-- da Creator Store) ou os sons embutidos do Roblox (rbxasset://sounds/...). Nada enviado por
-- usuários: pode ser privado (não toca em outro jogo) ou ter direito autoral de terceiros.
Assets.Musicas = {
	vapor = { -- ragtime e piano dos anos 1910-20 (APM, álbum "Ragtime Piano / Cinema Organ")
		"rbxassetid://1842259245", -- Klassicle Rag
		"rbxassetid://1842259180", -- Straw Hat And Cane
		"rbxassetid://1842259219", -- Itchy Feet
		"rbxassetid://1842259058", -- Striding Stomp
		"rbxassetid://1842259252", -- Mississippi Paddle Wheel
	},
	diesel = { -- swing, big band e música ligeira dos anos 1940-60 (APM)
		"rbxassetid://9047001422", -- Swing Shift (d)
		"rbxassetid://1838894724", -- Scat Express
		"rbxassetid://1845448260", -- Doing The Town
		"rbxassetid://1845439658", -- City Gent
		"rbxassetid://1839284362", -- Americano
	},
	eletrico = { -- bossa nova (APM; "A Dream Of Bossa Nova" é gravação de 1970)
		"rbxassetid://9043921564", -- A Dream Of Bossa Nova
		"rbxassetid://1837070127", -- Prima Bossa Nova
		"rbxassetid://1846207861", -- A Touch Of Bossa Nova
		"rbxassetid://1843640051", -- Nova Bossa Nova
		"rbxassetid://1839331078", -- Bossa Nova
	},
	alta = { -- lo-fi e chill hop atuais (APM)
		"rbxassetid://9047105533", -- No Smoking
		"rbxassetid://9046863253", -- Poolside
		"rbxassetid://9044565681", -- Low Rider (c)
		"rbxassetid://9048511378", -- Just Chilling
		"rbxassetid://1837796200", -- Beach Vibes (b)
	},
} :: { [string]: { string } }

-- Trilha própria de um mapa, a mesma em todas as eras (no lugar de Assets.Musicas). O Brasil é todo em
-- bossa nova (pedido do Leonardo em 20/11). APM e DistroKid: as duas fontes que o Roblox libera para
-- todos os criadores usarem de graça.
-- Faixa que toca primeiro ao entrar no mapa (o "tema"); as outras seguem embaralhadas.
-- Hora do Rush (meta do servidor): clássicos agitados no lugar da trilha do mapa enquanto o evento dura,
-- e a Ode à Alegria quando a meta é batida (APM e DistroKid; as obras são de domínio público).
Assets.MusicaEvento = { -- começo da contagem: a cada evento abre com as Valquírias OU a Bumblebee (sorteio)
	"rbxassetid://1844280119", -- Ride Of The Valkyries (Wagner)
	"rbxassetid://1839900537", -- Flight of the Bumblebee (Rimsky-Korsakov; APM, orquestra)
	"rbxassetid://1839902553", -- William Tell Overture Finale (Rossini, banda de metais) — se sobrar tempo
} :: { string }
Assets.MusicaFinal = { -- os 2:35 finais da contagem: vai acelerando e explode bem no fim do relógio
	"rbxassetid://1839900676", -- In the Hall of the Mountain King (Grieg; APM, 155 s)
} :: { string }
Assets.MusicaAviso = { -- os 30 s de "começa em...": o final de Guilherme Tell já abre com a fanfarra
	"rbxassetid://1839902553", -- William Tell Overture Finale (Rossini, banda de metais)
} :: { string }
Assets.MusicaVitoria = {
	"rbxassetid://1836280076", -- Symphony #9 - Finale "Ode To Joy" (APM, 57 s; escolhida pelo Leonardo)
	-- reservas: "rbxassetid://78508056925287" (Freude, schöner Götterfunken, cantada; DistroKid)
	-- e "rbxassetid://1846418194" (Beethoven's Ode To Joy, só orquestra; APM)
} :: { string }

-- Volume de faixas específicas (1 = normal); a Ode foi gravada mais baixa que as outras.
Assets.VolumeMusica = {
	["rbxassetid://1836280076"] = 3,
} :: { [string]: number }

Assets.TemaMapa = {
	europa = "rbxassetid://9045765295", -- O Danúbio Azul no piano
}

Assets.MusicasMapa = {
	brasil = {
		"rbxassetid://9043921564", -- A Dream Of Bossa Nova (APM)
		"rbxassetid://1837070127", -- Prima Bossa Nova (APM)
		"rbxassetid://1846207861", -- A Touch Of Bossa Nova (APM)
		"rbxassetid://1843640051", -- Nova Bossa Nova (APM)
		"rbxassetid://1839331078", -- Bossa Nova (APM)
		"rbxassetid://1845764031", -- Bossa Nova Party (APM)
		"rbxassetid://127251981695845", -- Chill Bossa Nova Lounge Music (DistroKid)
		"rbxassetid://138487938962973", -- Sunday in Brazil (DistroKid)
		"rbxassetid://135535869409208", -- Lazy Sunday Bossa Cafe (DistroKid)
		"rbxassetid://138093550740219", -- Relaxing Jazz Bossa Evening (DistroKid)
		"rbxassetid://126206022862185", -- Bossa Nova Brasileira Nº 11 (DistroKid)
		"rbxassetid://139336439200914", -- Bossinha Jazzy (DistroKid)
		"rbxassetid://88397474917981", -- Soft Bossa Horizon (DistroKid)
		"rbxassetid://132521872324308", -- Beach Tropical Coffee Bossa Nova (DistroKid)
		"rbxassetid://104346473858174", -- Rio After Midnight (DistroKid)
	},
	-- Europa: valsas e música de câmara (Viena, Paris, o "Grand Tour" de trem)
	-- Europa: piano clássico (álbuns de piano da APM); o Danúbio Azul é o tema (Assets.TemaMapa)
	europa = {
		"rbxassetid://9045765295", -- O Danúbio Azul, Strauss (APM, piano)
		"rbxassetid://9045765634", -- Noturno op. 9 nº 2, Chopin (APM, piano)
		"rbxassetid://9045766377", -- Gymnopédie nº 1, Satie (APM, piano)
		"rbxassetid://9045764969", -- Arabesque nº 1, Debussy (APM, piano)
		"rbxassetid://9045766074", -- Primavera, Vivaldi (APM, piano)
		"rbxassetid://9043486120", -- Für Elise, Beethoven (APM, piano)
		"rbxassetid://9043485735", -- Marcha Turca, Mozart (APM, piano)
		"rbxassetid://9043486594", -- Sonata ao Luar, Beethoven (APM, piano)
		"rbxassetid://9045766372", -- Marcha Radetzky, Strauss (APM, piano)
		"rbxassetid://9045765647", -- Sinfonia nº 5, Beethoven (APM, piano)
		"rbxassetid://1848058483", -- Prelúdio op. 28 nº 20, Chopin (APM, piano)
		"rbxassetid://1847114467", -- Prelúdio op. 28 nº 4, Chopin (APM, piano)
		"rbxassetid://1842164726", -- Sonho de Amor nº 3 (Liebestraum), Liszt (APM, piano)
		"rbxassetid://1843563752", -- Träumerei (Cenas Infantis nº 7), Schumann (APM, piano)
	},
	-- Menu inicial: trilha de viagem de trem, calma (não é de nenhum país)
	menu = {
		"rbxassetid://71758690602083", -- Vintage Train Journey (DistroKid)
		"rbxassetid://101712510941745", -- Alpine Station (DistroKid)
		"rbxassetid://1844804693", -- Night Train Journey (APM)
		"rbxassetid://106628706778250", -- Starlight Train Journey (DistroKid)
		"rbxassetid://138279773671408", -- Mahogany Sleeper (DistroKid)
		"rbxassetid://83205983205107", -- Platform Zero (DistroKid)
		"rbxassetid://83682632338335", -- Brass Tea Trolley (DistroKid)
		"rbxassetid://116754068259639", -- Last Car Home (DistroKid)
		"rbxassetid://9042189669", -- Inspirational Moment (APM)
		"rbxassetid://94872458305406", -- Building Empires, legato (APM)
	},
	-- EUA: jazz (swing e dixieland dos anos 1920–30, mais o jazz de clube, mais calmo)
	eua = {
		"rbxassetid://104748407843789", -- 1930s Jazz Vibes (DistroKid)
		"rbxassetid://101004452669583", -- Retro Jazz Swing (DistroKid)
		"rbxassetid://100514571439295", -- 1920s Jazz Classics (DistroKid)
		"rbxassetid://94784059565847", -- Classic Retro Jazz Flow (DistroKid)
		"rbxassetid://97006702987518", -- 1930s Hot Swing (DistroKid)
		"rbxassetid://132010103819517", -- Classic Swing & Smoke (DistroKid)
		"rbxassetid://139380518285040", -- Steamboat Swing (DistroKid)
		"rbxassetid://105410597171906", -- Stepping Out (APM)
		"rbxassetid://115420825080811", -- Swingin' the Delta (DistroKid)
		"rbxassetid://127096078553556", -- Riverboat Rhythms (DistroKid)
		"rbxassetid://113662786769403", -- Bourbon Street Vibes (DistroKid)
		"rbxassetid://128896004555699", -- Evening Dixie (DistroKid)
		"rbxassetid://81617335589427", -- Blue Room Reverie (DistroKid)
		"rbxassetid://109558786368038", -- The Saxophone Stayed Late (DistroKid)
		"rbxassetid://131816993948681", -- Cool Jazz in Leather Chairs (DistroKid)
		"rbxassetid://106655535358127", -- Silhouettes in the City (DistroKid)
	},
} :: { [string]: { string } }

Assets.Sons = {
	clique = "rbxasset://sounds/clickfast.wav", -- embutido no Roblox
	compra = "rbxassetid://9113728042", -- Cash Register 1 (Pro Sound Effects)
	apito = "rbxassetid://9119628070", -- Steam Train Whistle Single Blows Airy 2 (Pro Sound Effects)
	sinal = "rbxasset://sounds/electronicpingshort.wav", -- embutido: trem novo nas eras Elétrica e Alta
	premio = "rbxassetid://9125509503", -- moeda caindo (Pro Sound Effects)
	conquista = "rbxassetid://1840101410", -- Orchestral Effect (F) (APM): nível, linha completa; corta em 2,5 s com fade
	era = "rbxassetid://9119628070", -- apito a vapor (o mesmo da compra de trem): era nova; o Leonardo preferiu à vinheta
	jornal = "rbxassetid://9118835414", -- páginas virando (Pro Sound Effects)
	erro = "rbxasset://sounds/switch.wav", -- embutido
	canhao = "rbxassetid://9114361763", -- Explosion Oxyacetylene Gas 1: estouro de morteiro (Pro Sound Effects); corta em 1,2 s
} :: { [string]: string }

-- Sons de ambiente dos eventos no mapa (em loop; o volume sobe quando o jogador chega perto)
Assets.SonsAmbiente = {
	muvuca = "rbxassetid://9114360485", -- Excited Foreign Crowd 4: grupo gritando, protesto (Pro Sound Effects)
	vapor = "rbxassetid://9125353894", -- Air Release Slow Dull Hiss: vapor vazando da locomotiva quebrada (Pro Sound Effects)
	chique = "rbxassetid://9112842038", -- Party Walla 1: conversa e muitos copos brindando, passageiro ilustre (Pro Sound Effects)
	festa = "rbxassetid://9112779173", -- Festival Of Fools 1: multidão animada, cornetas (Pro Sound Effects)
} :: { [string]: string }

-- Locomotivas de lado no mapa (frente para a direita, 256x112): base, camada pintada com a cor da
-- linha (tons de cinza, multiplicados pelo ImageColor3) e a versão dourada do passe Pinturas Especiais.
-- vagao*: vagão de carga da era (192x112), engatado quando o trem pega carga numa produtora.
Assets.Trens = {
	vapor = {
		base = "rbxassetid://95411491519125", faixa = "rbxassetid://113483144434442", ouro = "rbxassetid://118021593896725",
		vagao = "rbxassetid://107469567904993", vagaoFaixa = "rbxassetid://137382908133030", vagaoOuro = "rbxassetid://126834343116918",
	},
	diesel = {
		base = "rbxassetid://100978108080395", faixa = "rbxassetid://91355435957509", ouro = "rbxassetid://74337192810964",
		vagao = "rbxassetid://79947399018852", vagaoFaixa = "rbxassetid://81892998871419", vagaoOuro = "rbxassetid://133990626259224",
	},
	eletrico = {
		base = "rbxassetid://80137198097487", faixa = "rbxassetid://114248278852419", ouro = "rbxassetid://140433552052068",
		vagao = "rbxassetid://85490161240641", vagaoFaixa = "rbxassetid://106521171527774", vagaoOuro = "rbxassetid://137225548265162",
	},
	alta = {
		base = "rbxassetid://136896518621794", faixa = "rbxassetid://123088739042690", ouro = "rbxassetid://108617170900162",
		vagao = "rbxassetid://102215001187891", vagaoFaixa = "rbxassetid://93517574749788", vagaoOuro = "rbxassetid://110423729761925",
	},
} :: { [string]: { [string]: string } }

-- Ícones das mercadorias (256x256, fundo transparente), no estilo dos monumentos: selo das cidades
-- produtoras e carga em cima dos trens no mapa.
Assets.Cargas = {
	cafe = "rbxassetid://111431949288429",
	acucar = "rbxassetid://81031904216562",
	minerio = "rbxassetid://116437473712313",
	madeira = "rbxassetid://77218592939274",
	gado = "rbxassetid://121624625828684",
	borracha = "rbxassetid://74850970254639",
	graos = "rbxassetid://104629314373931",
	carvao = "rbxassetid://84855756207462",
	petroleo = "rbxassetid://130207863769123",
	aco = "rbxassetid://113555053466293",
} :: { [string]: string }

return Assets
