-- Liberación de Varen : les trois scénarios, d'après sequence.md. Données seulement (serveur), le conducteur les lit.
-- Une séquence : id, nom, voit (console du MJ), dire (phrase « 3 sur 5 » prête), joue, auto, boucle, choix, attend.
--   joue   : { effet, n, t = délai en s, p = true : passager, jamais rejoué quand on revient en arrière }
--   auto   : secondes avant d'enchaîner seul sur la séquence suivante
--   attend : commande qui seule fait avancer (varen_suite est alors refusé)
--   choix  : lettre -> { nom, joue, vers = rang visé, retour = { délai, rang } , compteur, exige }

local E = {}

E[1] = { nom = "L'écho", sequences = {
	{ id = "1.1", nom = "Le noir", voit = "noir total, la lune apparaît seule, puis le sable",
		dire = "Plus rien. Puis une lune immense, un souffle très bas, et sous tes pieds un froid de pierre.",
		joue = { { "ambiance", 1 }, { "ouverture", 15 } } },
	{ id = "1.2", nom = "Les lignes", voit = "des lignes d'argent brisées s'allument en onde vers la dune",
		dire = "Sous tes pieds l'argent s'allume, brisé. Un bourdonnement fin file vers la dune.",
		joue = { { "brisees" } } },
	{ id = "1.3", nom = "La silhouette", voit = "silhouette sur la crête, de dos (varen_ombre <toi> avant)",
		dire = "Sur la crête, devant la lune, quelqu'un est accroupi, de dos. Même le vent s'est arrêté.",
		joue = { { "ambiance", 0, p = true }, { "ambiance", 1, t = 1.4 } } },
	{ id = "1.4", nom = "La poursuite", voit = "ses pas laissent des traces d'argent ; recule à la main",
		dire = "Chacun de tes pas laisse une trace d'argent qui meurt derrière toi. Là-bas, la distance ne change pas.",
		joue = { { "pascible" } }, boucle = true,
		choix = {
			a = { nom = "il appelle", joue = { { "voile", p = true } } },
			b = { nom = "il court ou fait un pas éclair (place-toi, la gerbe part d'où tu étais)", joue = { { "fuite", p = true } } },
			c = { nom = "il s'arrête", joue = { { "palir" }, { "lunegrossit" } } },
		} },
	{ id = "1.5", nom = "Silence", voit = "tout se fige, le sable reste suspendu, une seule ligne",
		dire = "Tout s'arrête. Le sable pend dans l'air. Plus un son. Une seule ligne brille encore.",
		joue = { { "ambiance", 0 }, { "suspens" } }, auto = 3 },
	{ id = "1.6", nom = "La lame", voit = "un trait d'argent coupe son écran, blanc",
		dire = "(rien à dire : laisse le tintement)",
		joue = { { "trait", p = true } }, auto = 1.6 },
	{ id = "1.7", nom = "Le réveil", voit = "le blanc retombe en noir, puis plus rien (sortie par l'anim)",
		dire = "Le noir. Puis le plafond, ton souffle, tes mains vides.",
		joue = { { "reveil", p = true }, { "pas", 0 } } },
} }

E[2] = { nom = "La salle d'armes", sequences = {
	{ id = "2.1", nom = "Le retour", voit = "le même noir, la même lune, les lignes de l'écho éteintes",
		dire = "La même lune. Le même souffle bas. Sous la poussière, les lignes brisées attendent.",
		joue = { { "ambiance", 1 }, { "dormantes" }, { "ouverture", 12 } } },
	{ id = "2.2", nom = "La piste", voit = "les morceaux glissent et se raccordent en une piste",
		dire = "La pierre grince. Les morceaux glissent, se trouvent, et tracent une piste droite jusqu'au bout.",
		joue = { { "raccord" } } },
	{ id = "2.3", nom = "Les râteliers", voit = "des râteliers sortent du sable de chaque côté",
		dire = "Des deux côtés, du fer monte du sable qui ruisselle. Des épées plantées, qui tintent.",
		joue = { { "rateliers" } } },
	{ id = "2.4", nom = "L'escrimeur", voit = "toi, au bout de la piste, en ombre liserée (varen_ombre <toi> avant)",
		dire = "Au bout de la piste, une forme noire bordée d'argent. Pas un bruit. Elle t'attend.",
		joue = {} },
	{ id = "2.5", nom = "Le salut", voit = "deux lignes de garde sous leurs pieds",
		dire = "Deux lignes de garde s'allument. Une note de métal, claire, entre vous.",
		joue = { { "garde" } } },
	{ id = "2.6", nom = "Les assauts", voit = "à chaque touche, un choix",
		dire = "(selon la touche)", joue = {}, boucle = true,
		choix = {
			a = { nom = "touche de Varen : un souvenir dans la lune", compteur = "souvenir", max = 3, joue = { { "souvenir" } } },
			b = { nom = "touche de l'escrimeur : une épée tombe", compteur = "chute", max = 12,
				joue = { { "tombe" }, { "fele", p = true } } },
			c = { nom = "l'orgueil : la piste s'allonge, la lune se voile", joue = { { "allonger" }, { "lunevoile" } } },
			d = { nom = "la faute reconnue", vers = 7 },
		} },
	{ id = "2.7", nom = "Silence", voit = "tout s'éteint sauf l'axe, plus de vent (puis varen_nom au masque levé)",
		dire = "Tout se tait. Il ne reste que l'axe, d'un bout à l'autre, entre vous.",
		joue = { { "ambiance", 0 }, { "coupe" } }, attend = "varen_nom" },
	{ id = "2.8", nom = "Le nom", voit = "la piste s'allume de l'escrimeur vers Varen, lune blanche, lames en accord",
		dire = "(le nom, en personnage, puis laisse sonner)",
		joue = { { "nom" }, { "luneblanche", 6, p = true }, { "vibre", p = true } } },
	{ id = "2.9", nom = "Le réveil", voit = "blanc puis noir (sortie)",
		dire = "Le blanc, le noir. Puis le sol sous toi et ton propre souffle.",
		joue = { { "reveil", p = true } } },
} }

E[5] = { nom = "La faim", sequences = {
	{ id = "5.1", nom = "Le retour", voit = "la piste faible, la lune plus grosse et plus basse",
		dire = "La lune est plus lourde, plus basse. Un souffle épais. La piste luit à peine.",
		joue = { { "ambiance", 2 }, { "piste" }, { "faible" }, { "lunefaim" }, { "ouverture", 12 } } },
	{ id = "5.2", nom = "La fente", voit = "la fissure court de la dune à ses pieds",
		dire = "La dalle craque et roule. Une fente d'argent fonce vers toi et crache du sable.",
		joue = { { "fente" }, { "eclats" } } },
	{ id = "5.3", nom = "Le Hollow", voit = "sur la dune, le Hollow se retourne (varen_hollow <animateur>)",
		dire = "Sur la crête, le sable glisse. Quelque chose se retourne, et son souffle t'arrive en pleine face.",
		joue = { { "glisse", p = true }, { "grondement", p = true } } },
	{ id = "5.4", nom = "Le cercle", voit = "double anneau, 8 graduations éteintes",
		dire = "Les lignes se courbent et chantent en se fermant. Au-delà, il fait nuit. Il n'y a plus de dehors.",
		joue = { { "cercle" } } },
	{ id = "5.5", nom = "La traque", voit = "varen_estoc en visant avant chaque attaque du Hollow",
		dire = "(à chaque échange)", joue = {}, boucle = true,
		choix = {
			a = { nom = "il tient, aucun instinct : une graduation de plus", compteur = "grad", max = 8, joue = { { "grad" } } },
			b = { nom = "l'instinct : écran qui pulse, graduations éteintes, retour en 5.4",
				joue = { { "instinct" }, { "pulse", p = true } }, retour = { 6, 4 } },
			c = { nom = "il prend la lame (8 graduations)", vers = 6, exige = { "grad", 8 } },
		} },
	{ id = "5.6", nom = "Silence", voit = "le sable s'arrête en l'air, tout se tait (puis varen_lame)",
		dire = "Le sable s'arrête en l'air. Plus rien ne respire. La main te brûle.",
		joue = { { "ambiance", 0 }, { "suspens" } }, attend = "varen_lame" },
	{ id = "5.7", nom = "La lame prise", voit = "le Hollow se défait en lignes qui coulent dans sa main ; une graduation reste éteinte (sors ton arme en jeu)",
		dire = "Il se défait en fils d'argent qui coulent vers ta main. Un accord de lame qui dure. Pas encore tout.",
		joue = { { "lame" }, { "defait" } }, attend = "varen_traza" },
	{ id = "5.8", nom = "Traza, Compás", voit = "cercles sous ses pieds, onde sur le désert, lune blanche, fente refermée",
		dire = "(au cri : laisse l'onde passer)",
		joue = { { "ambiance", 1 }, { "traza" }, { "luneblanche", 9, p = true }, { "refermer" } } },
	{ id = "5.9", nom = "Retombée", voit = "le sable retombe, la lune descend, noir (sortie, don de la Liberación)",
		dire = "Le sable retombe, grain par grain. La lune s'en va. Il te reste le poids de la lame.",
		joue = { { "retombee" }, { "lunedescend" }, { "ambiance", 0, t = 6 }, { "fin", 15, p = true } } },
} }

return E
