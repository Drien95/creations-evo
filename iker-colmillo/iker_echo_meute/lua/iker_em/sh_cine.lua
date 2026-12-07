-- Où se tiennent et courent les loups de la cinématique : jamais dans un rocher, une paroi ni le croc.
-- Lua pur sur la carte des obstacles (contrôlé hors jeu : echo-meute/outils/controle_cine.lua).
-- Repère de l'aperçu (x, z) ; la carte se lit en (x, -z).
local C, S = ...
local T = {}
local sqrt, cos, sin, atan2, floor, ceil, max, min = math.sqrt, math.cos, math.sin, math.atan2, math.floor, math.ceil, math.max, math.min

T.DEMI_LOUP, T.DEMI_GRIS, T.DEMI_CHEF = 53, 58, 165 -- demi-longueur du corps (échelles 1,5 ; 1,65 ; 4,65)
T.JEU_LOUP, T.JEU_CHEF = 10, 55                     -- demi-largeur à garder libre autour de l'axe du corps
local PAS = 10
T.ECART_IKER = 90      -- aucun loup ne passe à travers lui
T.CHEF_V, T.CHEF_RETARD = 110, 0.8

-- distance parcourue « temps » secondes après le départ de la chasse
function T.avance(temps, retard, v, long) return max(0, min(long, (temps - retard) * v)) end

local function loin(ax, az, bx, bz) return sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end

-- le corps entier (centre, poitrail, croupe) est-il hors du décor avec ce cap (ux, uz) ?
function T.corps(x, z, ux, uz, demi, jeu)
	for k = -2, 2 do
		local d = demi * k / 2
		if not C.degage(x + ux * d, -(z + uz * d), jeu) then return false end
	end
	return true
end

local function brut(trajet, d)
	for k = 2, #trajet do
		local a, b = trajet[k - 1], trajet[k]
		local n = loin(a[1], a[2], b[1], b[2])
		if (d <= n or k == #trajet) and n > 0 then
			local f = max(0, min(1, d / n))
			return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, (b[1] - a[1]) / n, (b[2] - a[2]) / n
		end
		d = d - n
	end
	return trajet[1][1], trajet[1][2], 1, 0
end

function T.longueur(trajet)
	local total = 0
	for k = 2, #trajet do total = total + loin(trajet[k - 1][1], trajet[k - 1][2], trajet[k][1], trajet[k][2]) end
	return total
end

-- point et cap à la distance d le long d'un trajet { {x, z}, ... } ; le cap vise 80 u autour : pas de volte-face
-- sur les petits crochets du chemin
function T.sur(trajet, d)
	local x, z, ux, uz = brut(trajet, d)
	local ax, az = brut(trajet, max(0, d - 80))
	local bx, bz = brut(trajet, min(T.longueur(trajet), d + 80))
	local n = loin(ax, az, bx, bz)
	if n > 1 then ux, uz = (bx - ax) / n, (bz - az) / n end
	return x, z, ux, uz
end

-- jusqu'où le corps passe sur ce trajet sans toucher le décor
local function passe(trajet, demi, jeu)
	local total, bon = T.longueur(trajet), 0
	for d = 0, total, PAS do
		local x, z, ux, uz = T.sur(trajet, d)
		if not T.corps(x, z, ux, uz, demi, jeu) then return bon end
		bon = d
	end
	return bon
end

-- le chef : où il s'arrête face à Iker, d'où il arrive. Cherché au plus près de l'axe Iker → croc.
local function chercher_chef(ix, iz, face)
	for k = 0, 40 do
		local a = face + (k % 2 == 0 and 1 or -1) * ceil(k / 2) * 0.12
		local ux, uz = cos(a), sin(a)
		for _, arret in ipairs({ 340, 380, 300, 440 }) do
			for _, elan in ipairs({ 260, 180, 100 }) do
				local depart = { ix + ux * (arret + elan), iz + uz * (arret + elan) }
				local stop = { ix + ux * arret, iz + uz * arret }
				-- il arrive tourné vers Iker : cap (-ux, -uz) tout du long
				if passe({ depart, stop }, T.DEMI_CHEF, T.JEU_CHEF) >= elan - PAS then return depart, stop end
			end
		end
	end
end

-- dix places couchées autour d'Iker : au repos, en vue de lui, espacées, hors du couloir du chef
local function chercher_cercle(ix, iz, face, chef_depart, chef_stop)
	local places = {}
	local function libre(x, z)
		if not C.au_repos(x, -z) or not C.droit(ix, -iz, x, -z) then return false end
		for _, p in ipairs(places) do
			if loin(x, z, p[1], p[2]) < 140 then return false end
		end
		-- à l'écart du corps du chef : de sa croupe à l'arrivée à son poitrail à l'arrêt
		local elan = loin(chef_depart[1], chef_depart[2], chef_stop[1], chef_stop[2])
		local ux, uz = (chef_depart[1] - chef_stop[1]) / elan, (chef_depart[2] - chef_stop[2]) / elan
		for d = -T.DEMI_CHEF, elan + T.DEMI_CHEF, 25 do
			if loin(x, z, chef_stop[1] + ux * d, chef_stop[2] + uz * d) < 150 then return false end
		end
		return true
	end
	for k = 1, 10 do
		local cote = k % 2 == 0 and 1 or -1
		local a, r = face + cote * (0.75 + floor((k - 1) / 2) * 0.48), 230 + (k % 3) * 55
		for essai = 0, 199 do
			local a2 = a + (essai % 2 == 0 and 1 or -1) * ceil(floor(essai / 8) / 2) * 0.2
			local r2 = r + (essai % 8) * 45
			local x, z = ix + cos(a2) * r2, iz + sin(a2) * r2
			if libre(x, z) then
				places[#places + 1] = { x, z }
				break
			end
		end
	end
	return places
end

-- le pied du croc côté Iker : le premier point dégagé en revenant du croc
local function pied(ix, iz)
	local cx, cz = S.CROC[1], S.CROC[2]
	local n = loin(ix, iz, cx, cz)
	local ux, uz = (ix - cx) / n, (iz - cz) / n
	for d = 0, n, 20 do
		local x, z = cx + ux * d, cz + uz * d
		if C.degage(x, -z, 100) then return x, z, ux, uz end
	end
	return ix, iz, ux, uz
end

-- chemin qui contourne le décor (celui de la meute du parcours), coupé dès que le corps ne passerait plus
local function course(depart, bx, bz, demi, jeu, vias)
	local trajet = { depart }
	local etapes = {}
	for _, v in ipairs(vias or {}) do etapes[#etapes + 1] = v end
	etapes[#etapes + 1] = { bx, bz }
	for _, but in ipairs(etapes) do
		local ici = trajet[#trajet]
		for _, p in ipairs(C.chemin(ici[1], -ici[2], but[1], -but[2]) or {}) do trajet[#trajet + 1] = { p[1], -p[2] } end
	end
	return trajet, passe(trajet, demi, jeu)
end

-- le loup gris part en travers de la vue, puis revient par le même trajet
local function trajet_gris(vue)
	local d0 = S.COUCHES[0]
	local base = atan2(-(vue[1] - d0[1]), vue[2] - d0[2])
	local mieux, long = { d0, d0 }, 0
	for _, ecart in ipairs({ 0, math.pi, 0.3, math.pi - 0.3, -0.3, math.pi + 0.3, 0.6, math.pi - 0.6, -0.6, math.pi + 0.6 }) do
		local a = base + ecart
		local essai = { d0, { d0[1] + cos(a) * 420, d0[2] + sin(a) * 420 } }
		-- à l'aller comme au retour le corps occupe le même axe
		local l = passe(essai, T.DEMI_GRIS, T.JEU_LOUP)
		for d = 0, l, PAS do
			local x, z = T.sur(essai, d)
			for i = 1, S.NB - 1 do
				if loin(x, z, S.COUCHES[i][1], S.COUCHES[i][2]) < 110 then l = min(l, max(0, d - PAS)) end
			end
		end
		if l > long then mieux, long = essai, l end
		if l >= 400 then break end
	end
	return mieux, long
end

-- iker, vue : { x, z } de l'aperçu
function T.preparer(iker, vue)
	local ix, iz = iker[1], iker[2]
	local face = atan2(S.CROC[2] - iz, S.CROC[1] - ix)
	local P = {}
	P.gris, P.gris_long = trajet_gris(vue)
	local depart, stop = chercher_chef(ix, iz, face)
	if not depart then return nil, "aucune place pour le chef" end
	P.chef_depart, P.chef_stop = depart, stop
	local bx, bz, ux, uz = pied(ix, iz)
	P.chef_course, P.chef_long = course(stop, bx, bz, T.DEMI_CHEF, T.JEU_CHEF)
	P.meute = {}
	-- chacun garde son côté de l'axe et laisse le milieu au chef : les courses ne se croisent pas
	local function travers(p) return (p[1] - ix) * -uz + (p[2] - iz) * ux end
	local places = chercher_cercle(ix, iz, face, depart, stop)
	table.sort(places, function(a, b) return math.abs(travers(a)) < math.abs(travers(b)) end)
	local rang = { [-1] = 0, [1] = 0 }
	for k, p in ipairs(places) do
		local cote = travers(p) < 0 and -1 or 1
		local ecart = cote * (190 + rang[cote] * 70)
		rang[cote] = rang[cote] + 1
		local cx, cz = bx - uz * ecart, bz + ux * ecart
		local vias = {}
		for f = 0, 20 do
			local x, z = p[1] + (cx - p[1]) * f / 20, p[2] + (cz - p[2]) * f / 20
			if loin(x, z, ix, iz) < T.ECART_IKER + 30 then
				vias[1] = { ix - uz * cote * 170, iz + ux * cote * 170 }
				break
			end
		end
		-- parti de derrière le chef : il le double par son côté
		if (p[1] - stop[1]) * ux + (p[2] - stop[2]) * uz > 0 then
			vias[#vias + 1] = { stop[1] - uz * cote * 210, stop[2] + ux * cote * 210 }
		end
		local trajet, long = course(p, cx, cz, T.DEMI_LOUP, T.JEU_LOUP, vias)
		P.meute[k] = { place = p, trajet = trajet, long = long, v = 190 + (k % 4) * 30, retard = (k % 5) * 0.45 }
	end
	return P
end

return T
