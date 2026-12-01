-- Liberación de Varen : râteliers et éclats de dalle rendus solides. Commun serveur et clients, 0 prop.
-- Ils ne sont posés que quand le scénario les sort (choix = 0 au départ ; le conducteur les règle).
-- Console (MJ) : varen_rateliers_solide <0|1>   varen_eclats_solide <0|1>

local F = VarenObjets.forme

VarenSolide.declarer({
	classe = "varen_rateliers", titre = "Râteliers de Varen", matiere = "metal", pave = 640,
	choix = 0, nombre = 1, commande = "varen_rateliers_solide",
	coques = function() return F.coquesRateliers() end,
})

VarenSolide.declarer({
	classe = "varen_eclat", titre = "Éclats de dalle de Varen", matiere = "concrete", pave = 640,
	choix = 0, nombre = 1, commande = "varen_eclats_solide",
	coques = function() return F.coquesEclats() end,
})
