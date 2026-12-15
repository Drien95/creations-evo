-- Partagé : les 3 arcs témoins du puits et les 4 repères de la margelle (touche « utiliser »).
SCEAU4B.ARCS = {
	{ cle = "kuga", nom = "KUGA", bit = 1, couleur = Color(165, 80, 255) },
	{ cle = "reiga", nom = "REIGA", bit = 2, couleur = Color(70, 150, 255) },
	{ cle = "charge", nom = "CHARGE", bit = 4, couleur = Color(255, 190, 60) },
}
SCEAU4B.REPERES = { Vector(195, 0, 62), Vector(0, 195, 62), Vector(-195, 0, 62), Vector(0, -195, 62) }

if CLIENT then   -- le repère est invisible ; sans cet enregistrement le client ne connaît pas la classe
	local ENT = { Type = "anim", Base = "base_anim" }
	function ENT:Draw() end
	scripted_ents.Register(ENT, "sceau4b_repere")
end

-- Texte de lecture du bassin (touche E à la margelle). Partagé : le serveur envoie seulement « lu », le client compose le
-- texte depuis l'état global répliqué (aucun message dans le tchat, voir sv_bassin.lua / cl_bassin.lua).
local TEXTES = {
	veille = "Sous la surface, les arcs tremblent sans nom.",
	stable = "Les arcs tournent ensemble, réguliers : le bassin est stabilisé.",
	relaye = "La lumière passe d'un arc à l'autre : le relais tient.",
	coupe = "L'arc violet s'est rompu. Kuga est coupé.",
}
function SCEAU4B.lectureBassin(mode, vus)
	local noms = {}
	for _, a in ipairs(SCEAU4B.ARCS) do
		if bit.band(vus, a.bit) ~= 0 and not (mode == "coupe" and a.cle == "kuga") then noms[#noms + 1] = a.nom end
	end
	return (TEXTES[mode] or TEXTES.veille) .. " Arcs lisibles : " .. (#noms > 0 and table.concat(noms, ", ") or "aucun") .. "."
end
