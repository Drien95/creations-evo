-- Textes validés (parcours.html v8b).
return {
	croc = { titre = "Croc de la meute", corps = "Croc arraché à une mâchoire qui n'existe plus. Il est encore tiède.\nLes loups du désert blanc ne laissent rien derrière eux, pas même leurs morts. Celui-ci est resté planté dans le sable, comme une promesse qu'on n'a pas tenue.\nQui le ramasse entend courir quelque chose, très loin, du côté où l'on ne regarde jamais." },
	objets = {
		{ titre = "Corde rongée", corps = "Corde tressée, coupée net. Pas par l'usure : par des dents.\nUn loup ne porte pas de corde. Quelqu'un l'a nouée pour qu'on le reconnaisse de loin, et quelqu'un l'a rongée pour ne plus l'être.", souv = "La première nuit, tu as rongé ta corde pour suivre la meute. Ils ne t'ont pas chassé. Ils t'ont fait une place, juste assez large pour toi." },
		{ titre = "Os partagé", corps = "Os de proie rongé des deux bouts. Deux mâchoires, deux tailles.\nLa plus petite n'a jamais réussi à le briser.", souv = "Il te laissait toujours le côté tendre. Tu croyais que c'était de la pitié. C'était sa façon de dire frère." },
		{ titre = "Empreinte de givre", corps = "Une seule empreinte, prise dans un sable qui ne gèle jamais.\nLe froid ne vient pas du ciel. Il vient d'en dessous, de ce qui attend.", souv = "Cette nuit-là, tu as trompé la meute pour une proie de plus. La ruse a marché. Au matin, il ne restait que des traces, et aucune ne revenait vers toi." },
		{ titre = "Poil pâle", corps = "Touffe de pelage blanc bleuté, accrochée à rien. Elle ne retombe pas.\nOn dit que les loups du désert blanc perdent leur poil quand ils cessent d'attendre quelqu'un.", souv = "Il est resté le dernier. Il t'a attendu au pied du croc jusqu'à ce que le sable le recouvre. Tu n'es jamais revenu." },
	},
	-- trois par souvenir, dans l'ordre de P.INDICES
	indices = {
		{
			{ titre = "Nœud intact", corps = "Le nœud n'a pas bougé. Personne ne l'a défait : on a rongé juste à côté." },
			{ titre = "Piquet près du foyer", corps = "Un piquet planté près d'un feu mort. La terre autour est tassée, comme si quelqu'un avait veillé là longtemps." },
			{ titre = "Petites traces", corps = "Des pas d'enfant, puis des pas qui s'appuient aussi sur les mains. Ils quittent le feu et ne reviennent pas." },
		},
		{
			{ titre = "Os brisé", corps = "L'os a été cassé net par la plus grande des deux mâchoires. Pas pour la moelle : pour qu'on puisse y mordre." },
			{ titre = "Deux creux", corps = "Deux creux dans le sable, côte à côte. Le grand est tourné vers l'extérieur, du côté d'où vient le vent." },
			{ titre = "Morceau mis de côté", corps = "Un morceau tendre, posé à l'écart et couvert de sable pour qu'il reste frais. Il n'a jamais été mangé." },
		},
		{
			{ titre = "Piste d'une proie", corps = "Une bête blessée est passée ici. La suivre était facile. Trop facile pour qu'on la partage." },
			{ titre = "Piste qui revient", corps = "Des traces reviennent sur elles-mêmes, puis sautent de côté. Quelqu'un voulait qu'on ne puisse pas le suivre." },
			{ titre = "Couche vide", corps = "Une couche encore creusée à ta taille. Le sable n'y a gardé aucune chaleur." },
		},
		{
			{ titre = "Sable creusé", corps = "Au pied de la pierre, le sable est creusé en rond, repris, creusé encore. On s'est relevé souvent pour regarder au loin." },
			{ titre = "Griffures", corps = "Des griffures alignées sur la roche. Une par nuit. La dernière n'est pas finie." },
			{ titre = "Part gardée", corps = "Une part de proie, intacte. Elle n'a pas été oubliée : elle a été attendue." },
		},
	},
	-- la question du loup après chaque souvenir : le joueur répond en RP, le maître de jeu décide de la suite
	questions = {
		{ "Pourquoi l'as-tu rongée ?", "q_1" },
		{ "Qui te laissait le meilleur côté ?", "q_2" },
		{ "Où étais-tu, cette nuit-là ?", "q_3" },
		{ "Qui t'a attendu ?", "q_4" },
	},
	eclat = { titre = "Éclat d'écho", corps = "Fragment de lumière froide, taillé comme un croc.\nIl bat comme un cœur qui court.",
		reste = { "Il en manque trois.", "Il en manque deux.", "Il en manque un.", "Il n'en manque plus." } },
	fin = { titre = "", corps = "Quatre échos, une seule voix.\nLa meute n'est pas morte. Elle s'est arrêtée là où tu l'as laissée.\nLe croc ne demande pas pardon. Il demande un nom." },
	brise = { titre = "Le temps se brise", corps = "" },
}
