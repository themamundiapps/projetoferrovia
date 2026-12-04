--!strict
-- Novidades mostradas no menu inicial (as mais recentes primeiro). A cada atualização publicada,
-- acrescente uma entrada no topo; o menu mostra as 3 primeiras.

type Texto = { pt: string, en: string }
export type Novidade = { data: string, titulo: Texto, texto: Texto }

local Novidades: { Novidade } = {
	{
		data = "2026-12-04",
		titulo = { pt = "Tutorial mais claro e menu mais simples", en = "Clearer tutorial and a simpler menu" },
		texto = {
			pt = "O tutorial agora aponta cada passo com a mãozinha, inclusive o segundo trilho e a melhoria da estação. A aba Tarifas saiu: as passagens ficam no preço normal para todo mundo. Fumaça e rastros dos trens não ficam mais soltos pelo mapa ao dar zoom.",
			en = "The tutorial now points out every step with the hand, including the second track and the station upgrade. The Fares tab is gone: tickets stay at the normal price for everyone. Train smoke and trails no longer get left behind on the map when zooming.",
		},
	},
	{
		data = "2026-12-03",
		titulo = { pt = "Versão 0.1.4: ferrovias novas em cada era", en = "Version 0.1.4: new railways in every era" },
		texto = {
			pt = "Cada era agora abre ferrovias próprias, com cidades novas no mapa, e o ritmo ficou mais equilibrado do começo ao fim. Quem já jogava ganhou um presente. Entre no grupo Hermit Entertainment e ganhe +10% de lucro em todos os mapas. O mapa ficou mais leve e o zoom mais suave.",
			en = "Each era now opens railways of its own, with new cities on the map, and the pace is more balanced from start to finish. Returning players got a gift. Join the Hermit Entertainment group and get +10% profit on every map. The map runs smoother and zooming is smooth.",
		},
	},
	{
		data = "2026-12-01",
		titulo = { pt = "Versão 0.1.3: um começo novo", en = "Version 0.1.3: a fresh start" },
		texto = {
			pt = "O tutorial agora acontece no próprio mapa: etiquetas de preço, uma mãozinha e uma comemoração com R$ 500 no fim. Todo trilho que você já pode pagar pisca no mapa. Jogadores novos começam nos Estados Unidos, a Baltimore and Ohio ganhou a parada de Frederick e, no Brasil, a primeira linha agora é a Dom Pedro II.",
			en = "The tutorial now happens right on the map: price tags, a pointing hand and a celebration with $500 at the end. Every track you can already afford blinks on the map. New players start in the United States, the Baltimore and Ohio gets a Frederick stop and, in Brazil, the first line is now the Dom Pedro II.",
		},
	},
	{
		data = "2026-11-28",
		titulo = { pt = "Versão 0.1.2: monumentos e trens de carga", en = "Version 0.1.2: monuments and freight trains" },
		texto = {
			pt = "Construa três monumentos em cada mapa: cada um dá +5% de renda. Os trens agora engatam um vagão a cada carga que pegam, soltam fumaça, faíscas e rastro conforme a era, e as mercadorias ganharam ícones novos.",
			en = "Build three monuments on each map: each one gives +5% income. Trains now couple a wagon for every load they pick up, puff smoke, sparks and trails depending on the era, and goods have brand-new icons.",
		},
	},
	{
		data = "2026-11-26",
		titulo = { pt = "Versão 0.1.1: mapas e chat", en = "Version 0.1.1: maps and chat" },
		texto = {
			pt = "Quem jogar até 31 de dezembro ganha para sempre o título Pioneiro no chat. Escolha o seu primeiro mapa e complete todas as linhas para liberar os outros; no chat, o seu título aparece antes do nome e as conquistas são anunciadas.",
			en = "Play before December 31 to earn the Pioneer title in chat, forever. Pick your first map and complete every line to unlock the others; in chat, your title shows before your name and achievements are announced.",
		},
	},
	{
		data = "2026-11-25",
		titulo = { pt = "O jogo lançou hoje!", en = "The game launched today!" },
		texto = {
			pt = "Primeira versão do Ferrovia Tycoon: três mapas, quatro eras e ferrovias para construir do zero.",
			en = "First version of Railway Tycoon: three maps, four eras and railways to build from scratch.",
		},
	},
}

return Novidades
