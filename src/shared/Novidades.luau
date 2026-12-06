--!strict
-- Novidades mostradas no menu inicial (as mais recentes primeiro). A cada atualização publicada,
-- acrescente uma entrada no topo; o menu mostra as 3 primeiras.

type Texto = { pt: string, en: string }
export type Novidade = { data: string, titulo: Texto, texto: Texto }

local Novidades: { Novidade } = {
	{
		data = "2026-12-07",
		titulo = { pt = "Versão 0.1.6: eventos no mapa e carga do dia", en = "Version 0.1.6: map events and cargo of the day" },
		texto = {
			pt = "Agora coisas acontecem no seu mapa: protestos com cartazes, greves, locomotivas quebradas, passageiros ilustres e festas nas cidades. Toque no desenho e decida o que fazer. A cada 3 horas uma carga fica em alta e rende +50% nas linhas que a levam a um porto. Ao voltar, uma tabela mostra quanto cada mapa rendeu enquanto você esteve fora. A Era Diesel ficou mais barata e o botão da era mostra quanto falta.",
			en = "Things now happen on your map: protests with signs, strikes, broken-down locomotives, distinguished passengers and city festivals. Tap the drawing and decide what to do. Every 3 hours one cargo is in demand and earns +50% on lines carrying it to a port. When you come back, a table shows how much each map earned while you were away. The Diesel Era is cheaper and the era button shows how much is left.",
		},
	},
	{
		data = "2026-12-04",
		titulo = { pt = "Versão 0.1.5: Hora do Rush, visitas e Rebirth", en = "Version 0.1.5: Rush Hour, visits and Rebirth" },
		texto = {
			pt = "Hora do Rush: de tempos em tempos o servidor inteiro ganha uma meta para bater junto em 5 minutos. Batida, todos ganham +25% de renda por 15 minutos, e os 3 que mais ajudaram vão para o pódio. Toque num jogador do placar para visitar a rede dele. Jogar com amigos no mesmo servidor dá +5% de renda por amigo. Completou os três mapas? Faça o Rebirth no menu inicial: tudo volta ao começo e você ganha +25% de lucro para sempre.",
			en = "Rush Hour: every now and then the whole server gets a goal to hit together in 5 minutes. Hit it and everyone gets +25% income for 15 minutes, and the top 3 helpers make the podium. Tap a player on the board to visit their network. Playing with friends on the same server gives +5% income per friend. Completed all three maps? Rebirth from the main menu: everything goes back to the start and you earn +25% profit forever.",
		},
	},
	{
		data = "2026-12-04",
		titulo = { pt = "Sete monumentos por mapa", en = "Seven monuments per map" },
		texto = {
			pt = "Cada mapa agora tem sete monumentos: os novos abrem na Era Elétrica, na Alta Velocidade e depois do mapa completo, e os dois últimos dão +10% de renda cada. O tutorial aponta cada passo com a mãozinha. A aba Tarifas saiu: as passagens ficam no preço normal para todo mundo.",
			en = "Every map now has seven monuments: the new ones open in the Electric Era, the High-Speed Era and after the map is complete, and the last two give +10% income each. The tutorial points out every step with the hand. The Fares tab is gone: tickets stay at the normal price for everyone.",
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
