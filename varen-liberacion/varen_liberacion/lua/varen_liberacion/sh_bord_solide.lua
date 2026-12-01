-- Liberación de Varen, P4 : l'anneau de dunes et ses rochers rendus solides. Commun serveur et clients, 0 prop.
-- Deux classes : « varen_bord » (sable) et « varen_roche » (pierre, bruit de pas pierre dans varen_p2_solide.lua).
-- Console (MJ) : varen_bord_solide <0|1|2|3>   varen_roche_solide <0|1|2|3>

local F = VarenP4.forme
local CACHE = {}
local function coques(n)
	if not CACHE[n] then
		local dunes, rochers = F.coques(n)
		CACHE[n] = { dunes, rochers }
	end
	return CACHE[n]
end

VarenSolide.declarer({
	classe = "varen_bord", titre = "Dunes de bord de Varen", matiere = "sand", pave = 960,
	choix = F.CHOIX, nombre = 3, commande = "varen_bord_solide",
	coques = function(n) return coques(n)[1] end,
})
VarenSolide.declarer({
	classe = "varen_roche", titre = "Rocher de bord de Varen", matiere = "rock", pave = 960,
	choix = F.CHOIX, nombre = 3, commande = "varen_roche_solide",
	coques = function(n) return coques(n)[2] end,
})
