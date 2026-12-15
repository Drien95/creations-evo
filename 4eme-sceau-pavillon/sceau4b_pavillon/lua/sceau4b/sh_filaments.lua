-- Partagé : les 3 filaments (foyer de chaque poste -> centre des anneaux) et les 3 pupitres à « utiliser ».
SCEAU4B.FILAMENTS = {   -- foyers et courbes de pieces/filaments/sortie/filaments.json
	{ cle = "kuga", bit = 1, a = Vector(930, 200, 700), b = Vector(445.6, 187.7, 1040), couleur = Color(165, 80, 255) },
	{ cle = "reiga", bit = 2, a = Vector(-1250, 270, 215), b = Vector(-605.8, 47, 1040), couleur = Color(70, 150, 255) },
	{ cle = "charge", bit = 4, a = Vector(22, -984, 396), b = Vector(101, -490, 1040), couleur = Color(255, 190, 60) },
}
SCEAU4B.PUPITRES = {
	{ cle = "kuga", pos = Vector(761, 202, 90) },
	{ cle = "reiga", pos = Vector(-1250, 270, 224) },
	{ cle = "charge", pos = Vector(51, -765, 90) },
}
SCEAU4B.GOUTTE_PERIODE, SCEAU4B.GOUTTE_CHUTE = 4.5, 1.5
