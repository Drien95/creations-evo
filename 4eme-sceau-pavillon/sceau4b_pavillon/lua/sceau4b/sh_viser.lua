-- Partagé : cible d'interaction « E » par PROXIMITÉ + CÔNE de visée (aucun trace-ray sur un maillage).
-- Cibles : les 3 pupitres (« Lire ») et les 4 repères de la margelle (« Bassin »).
-- Règle (client = affichage, serveur = autorité, même fonction) : l'oeil est à moins de PORTEE u du point, et l'angle entre
-- l'axe de visée et la direction du point est au plus CONE ; tout près (PROCHE u), un cône large (CONE_PROCHE) suffit.
-- Parmi les candidates, la plus proche de l'axe de visée gagne ; à angle égal, la plus proche.
SCEAU4B.VISER = { PORTEE = 200, CONE = 38, PROCHE = 80, CONE_PROCHE = 75 }
local cosCone, cosProche = math.cos(math.rad(SCEAU4B.VISER.CONE)), math.cos(math.rad(SCEAU4B.VISER.CONE_PROCHE))
local HAUT = Vector(0, 0, 24)   -- le point de visée est un peu au-dessus de la plaque (la plaque se regarde, ne se vise pas)

-- liste fixe, recalculée seulement si l'origine change
local liste, origineListe
local function cibles(o)
	if liste and origineListe == o then return liste end
	liste, origineListe = {}, o
	for _, p in ipairs(SCEAU4B.PUPITRES) do liste[#liste + 1] = { type = "pupitre", cle = p.cle, pos = o + p.pos + HAUT } end
	for i, r in ipairs(SCEAU4B.REPERES) do liste[#liste + 1] = { type = "bassin", cle = i, pos = o + r + HAUT } end
	return liste
end

-- oeil, dir : position de l'oeil et vecteur de visée normalisé ; o : origine du décor. Renvoie la cible ou nil.
function SCEAU4B.viser(oeil, dir, o)
	local V, meilleure, mc, md = SCEAU4B.VISER, nil, -2, math.huge
	local portee2, proche2 = V.PORTEE ^ 2, V.PROCHE ^ 2
	for _, c in ipairs(cibles(o)) do
		local d = c.pos - oeil
		local d2 = d:LengthSqr()
		if d2 <= portee2 then
			local cs = d2 > 1 and d:Dot(dir) / math.sqrt(d2) or 1
			local seuil = d2 <= proche2 and cosProche or cosCone
			if cs >= seuil and (cs > mc + 0.0001 or (cs > mc - 0.0001 and d2 < md)) then meilleure, mc, md = c, cs, d2 end
		end
	end
	return meilleure
end
