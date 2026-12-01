-- Liberación de Varen, P3 : les Ruines rendues solides. Commun serveur et clients, 0 prop.
-- Coques prises sur la forme dessinée (varen_p3_forme.lua) ; la fabrique est dans varen_solide.lua.
-- Les bruits de pas « pierre » sur les ruines sont dans varen_p2_solide.lua (règle unique pour toute la scène).
-- Console (MJ) : varen_ruines_solide <0|1|2|3>

local F = VarenP3.forme

local function coquesDe(n, invisibles)          -- « invisible » : la coque de la moitié dressée de la rapière
	local liste = {}
	for _, s in ipairs(F.plan(n)) do
		if (s.genre == "invisible") == invisibles then liste[#liste + 1] = s.coque end
	end
	return liste
end

VarenSolide.declarer({
	classe = "varen_rapiere", titre = "Rapière brisée de Varen", matiere = "metal", pave = 640,
	choix = F.CHOIX, nombre = 3, commande = "varen_rapiere_solide",
	coques = function(n) return coquesDe(n, true) end,
})

VarenSolide.declarer({
	classe = "varen_ruine", titre = "Ruine de Varen", matiere = "concrete", pave = 640,
	choix = F.CHOIX, nombre = 3, commande = "varen_ruines_solide",
	coques = function(n) return coquesDe(n, false) end,
})
