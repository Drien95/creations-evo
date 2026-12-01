-- Liberación de Varen, P4 : anneau de dunes et rochers de bord, ouvert dans l'axe de la lune. Commun serveur et clients.
-- Le dessin (varen_p4_bord.lua) et la collision (varen_p4_solide.lua) sortent des mêmes fonctions : 0 prop, 0 relevé.
-- Repère de la dalle (x latéral, y vers la lune, z depuis le centre de la plaque repère).

VarenP4 = VarenP4 or {}
local F = {}
VarenP4.forme = F

F.H_BASE = -6.75                    -- pied sous le sable (-0,75) : le raccord est enterré
F.LARGEUR = 1100                    -- de t = 0 (pied intérieur, environ 2 800 u) à t = 1 (pied extérieur, avant le mur)
local MX, MY, P = 3880, 3920, 5     -- bord extérieur : rectangle très arrondi, aucun coin de boîte lisible
F.CHOIX = 2                          -- S2, choisie par l'auteur le 01/12/2026
F.GAIN = 1.2                        -- v2 : les crêtes se lisent par-dessus les ruines

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function rayon(a)
	return ((math.abs(math.cos(a)) / MX) ^ P + (math.abs(math.sin(a)) / MY) ^ P) ^ (-1 / P)
end
local function ecart(a, b) return math.abs(math.atan2(math.sin(a - b), math.cos(a - b))) end
local function cloche(x, demi)
	local t = math.abs(x) / demi
	if t >= 1 then return 0 end
	return math.cos(t * math.pi / 2) ^ 2
end

-- l'axe de la lune (90°) reste ouvert : la dune du Hollow et la lune y sont seules
local function ouverture(a) return lisse(0.52, 0.95, ecart(a, math.pi / 2)) end
-- rien ne monte au pied des colonnes lointaines des Ruines
local PIEDS_P3 = { { -2450, 250 }, { 2500, 700 }, { -2750, 1500 }, { 2800, 1900 }, { -3050, 2600 }, { 3000, -300 } }
local function degage(x, y)
	local k = 1
	for _, c in ipairs(PIEDS_P3) do k = math.min(k, lisse(90, 640, math.sqrt((x - c[1]) ^ 2 + (y - c[2]) ^ 2))) end
	return k
end

-- bosse dissymétrique : montée douce depuis t0, sommet en c, retombée jusqu'à t1
local function bosse(t, t0, c, t1)
	if t <= t0 or t >= t1 then return 0 end
	if t < c then return lisse(t0, c, t) end
	return 1 - lisse(c, t1, t)
end

-- les barkhanes de S2 : { azimut (°), demi-largeur (°), hauteur }
local BARKHANES = { { 137, 21, 235 }, { 163, 15, 140 }, { 189, 23, 265 }, { 219, 17, 175 }, { 243, 22, 205 }, { 270, 17, 120 },
	{ 297, 22, 225 }, { 324, 17, 160 }, { 351, 23, 255 }, { 17, 17, 180 }, { 43, 21, 230 } }

local PROFILS = {
	-- S1 « houle longue » : une seule crête continue qui ondule
	function(a, t)
		local h = 150 + 58 * math.sin(3 * a + 1.1) + 34 * math.sin(7 * a + 0.4) + 14 * math.sin(13 * a + 2)
		local c = 0.62 + 0.08 * math.sin(5 * a + 0.7)
		return h * bosse(t, 0, c, 1)
	end,
	-- S2 « barkhanes » : des dunes séparées, croissants dont les pointes reculent, des creux entre elles
	function(a, t)
		local z = 24 * bosse(t, 0, 0.6, 1)
		for _, b in ipairs(BARKHANES) do
			local k = cloche(ecart(a, math.rad(b[1])), math.rad(b[2]))
			if k > 0 then
				local c = 0.54 + 0.14 * (1 - k)
				z = math.max(z, b[3] * k ^ 0.8 * bosse(t, 0.22 * (1 - k), c, 1))
			end
		end
		return z
	end,
	-- S3 « double rang » : un cordon bas devant, une haute ligne derrière
	function(a, t)
		local pres = (62 + 26 * math.sin(11 * a + 0.9) + 12 * math.sin(5 * a)) * bosse(t, 0, 0.24, 0.5)
		local loin = (200 + 66 * math.sin(4 * a + 2) + 28 * math.sin(9 * a + 0.3)) * bosse(t, 0.3, 0.72, 1)
		return math.max(pres, loin)
	end,
}

-- hauteur de la dune (depuis H_BASE) à l'azimut a et à la position t
local function hauteur(n, a, t, x, y) return F.GAIN * PROFILS[n](a, t) * ouverture(a) * degage(x, y) end

function F.point(n, a, t)
	local r = rayon(a) - (1 - t) * F.LARGEUR
	local x, y = math.cos(a) * r, math.sin(a) * r
	return x, y, hauteur(n, a, t, x, y)
end

-- hauteur de la surface au-dessus de (x, y) ; nil hors de l'anneau
function F.surface(n, x, y)
	local a = math.atan2(y, x)
	local t = 1 - (rayon(a) - math.sqrt(x * x + y * y)) / F.LARGEUR
	if t <= 0 or t >= 1 then return nil end
	return F.H_BASE + hauteur(n, a, t, x, y)
end

-- ---------- rochers ----------
-- même taille de pierre que les rochers de la Dalle : anneaux irréguliers, quatre profils, sommet cassé en biais
local SILHOUETTES_ROC = {
	{ { 0, 1.18 }, { 0.2, 0.98 }, { 0.43, 0.9 }, { 0.64, 0.74 }, { 0.84, 0.62 }, { 1, 0.4 } },
	{ { 0, 1.25 }, { 0.17, 0.9 }, { 0.4, 0.68 }, { 0.62, 0.5 }, { 0.82, 0.32 }, { 1, 0.12 } },
	{ { 0, 1.08 }, { 0.24, 1.08 }, { 0.46, 1.0 }, { 0.66, 0.94 }, { 0.85, 0.86 }, { 1, 0.66 } },
	{ { 0, 1.3 }, { 0.28, 1.12 }, { 0.34, 0.68 }, { 0.62, 0.62 }, { 0.86, 0.5 }, { 1, 0.22 } },
}
local graine = 0
local function alea(a, b)                    -- suite fixe : la même pierre au serveur et chez tous
	graine = (graine * 16807 + 11) % 2147483647
	return a + (b - a) * graine / 2147483647
end
local LUNE_PIERRE = Vector(0, 0.72, 0.69)

local function face(liste, centre, a, b, c, teinte)
	local n = (b - a):Cross(c - a)
	if n:LengthSqr() < 1e-6 then return end
	n:Normalize()
	if n:Dot((a + b + c) / 3 - centre) < 0 then n = -n end
	local k = teinte * (0.72 + 0.55 * math.max(0, n:Dot(LUNE_PIERRE)) + 0.28 * math.max(0, n.z))
	liste[#liste + 1] = { a, b, c, n = n, k = k }
end

-- un rocher : ses faces et une coque convexe par tranche (la silhouette resserrée reste suivie)
function F.roc(sortie, pied, ex, ey, haut, penche, lacet, teinte)
	local ETAGES = SILHOUETTES_ROC[1 + math.floor(alea(0, 3.999))]
	local FACETTES = 6 + math.floor(alea(0, 4.999))
	local ang = Angle(0, lacet, penche)
	local pente = alea(0, math.pi * 2)
	local facette, sommets = {}, {}
	for i = 1, FACETTES do
		facette[i] = { a = (i - 1) / FACETTES * math.pi * 2 + alea(-0.17, 0.17), r = alea(0.76, 1.16) }
		sommets[i] = haut * (0.74 + 0.22 * math.cos(facette[i].a - pente) + alea(-0.05, 0.05))
	end
	local function pt(x, y, z)
		local v = Vector(x, y, z)
		v:Rotate(ang)
		return pied + v
	end
	local anneaux = {}
	for e, etage in ipairs(ETAGES) do
		anneaux[e] = {}
		local dx, dy = alea(-0.09, 0.09) * ex, alea(-0.09, 0.09) * ey
		for i, f in ipairs(facette) do
			local r = f.r * etage[2] * alea(0.9, 1.1)
			local z = sommets[i] * etage[1] + ((e > 1 and e < #ETAGES) and alea(-0.045, 0.045) * haut or 0)
			anneaux[e][i] = pt(math.cos(f.a) * ex * r + dx, math.sin(f.a) * ey * r + dy, z)
		end
	end
	local centre = pt(0, 0, haut * 0.4)
	local moy = 0
	for i = 1, FACETTES do moy = moy + sommets[i] / FACETTES end
	local dessus = pt(math.cos(pente) * ex * 0.2, math.sin(pente) * ey * 0.2, moy * 1.09)
	for e = 1, #ETAGES - 1 do
		local coque = {}
		for i = 1, FACETTES do
			local j = i % FACETTES + 1
			local k = teinte * alea(0.84, 1.06)
			face(sortie.faces, centre, anneaux[e][i], anneaux[e][j], anneaux[e + 1][j], k)
			face(sortie.faces, centre, anneaux[e][i], anneaux[e + 1][j], anneaux[e + 1][i], k * alea(0.93, 1.07))
			coque[#coque + 1], coque[#coque + 2] = anneaux[e][i], anneaux[e + 1][i]
		end
		if e == #ETAGES - 1 then coque[#coque + 1] = dessus end
		sortie.coques[#sortie.coques + 1] = coque
	end
	for i = 1, FACETTES do
		face(sortie.faces, centre, anneaux[#ETAGES][i], anneaux[#ETAGES][i % FACETTES + 1], dessus, teinte * alea(0.9, 1.08))
	end
end

-- un groupe : un pan principal, deux éclats penchés à ses côtés, des petits blocs au pied
-- { azimut (°), position t, demi-largeur, hauteur, penché }
local function groupe(sortie, n, g)
	local a, t, demi, haut, penche = math.rad(g[1]), g[2], g[3], g[4], g[5]
	local function poser(da, dt, ex, ey, h, p, enfoui, teinte)
		local x, y, z = F.point(n, a + da, t + dt)
		local lacet = math.deg(a + da) + alea(-22, 22)          -- la face large regarde le centre
		F.roc(sortie, Vector(x, y, F.H_BASE + z - enfoui), ex, ey, h, p, lacet, teinte)
	end
	poser(0, 0, demi * 0.55, demi, haut, penche, 34, alea(0.9, 1.04))
	for cote = -1, 1, 2 do
		poser(cote * demi * alea(0.9, 1.35) / 3200, alea(-0.05, 0.05), demi * 0.3, demi * alea(0.36, 0.52), haut * alea(0.34, 0.6),
			-cote * alea(10, 28), 22, alea(0.86, 1))
	end
	for _ = 1, 4 do
		local c = alea(14, 34)
		poser(alea(-1.8, 1.8) * demi / 3200, alea(-0.13, 0.04), c, c * alea(0.9, 1.5), c * alea(0.7, 1.2), alea(-24, 24), c * 0.35, alea(0.84, 1.02))
	end
end

local GROUPES = {
	{ { 143, 0.58, 130, 210, 9 }, { 176, 0.34, 95, 130, -14 }, { 206, 0.56, 170, 290, 6 }, { 236, 0.3, 80, 110, 18 },
		{ 288, 0.52, 150, 240, -8 }, { 332, 0.32, 90, 125, 13 }, { 4, 0.55, 175, 300, -6 }, { 33, 0.4, 110, 170, 12 } },
	{ { 152, 0.45, 120, 200, 10 }, { 177, 0.5, 150, 260, -9 }, { 205, 0.38, 100, 150, 15 }, { 231, 0.5, 130, 230, -12 },
		{ 257, 0.42, 90, 130, 8 }, { 284, 0.47, 120, 190, -15 }, { 311, 0.5, 150, 270, 7 }, { 337, 0.38, 100, 140, -11 },
		{ 4, 0.5, 140, 250, 12 }, { 30, 0.45, 110, 180, -8 } },
	{ { 134, 0.7, 120, 190, 8 }, { 150, 0.72, 160, 300, -7 }, { 168, 0.25, 70, 90, 16 }, { 186, 0.7, 130, 230, 11 },
		{ 199, 0.74, 90, 170, -18 }, { 222, 0.7, 170, 270, 5 }, { 247, 0.24, 75, 100, -13 }, { 262, 0.72, 140, 210, 9 },
		{ 292, 0.7, 120, 250, -10 }, { 308, 0.74, 80, 150, 17 }, { 329, 0.25, 85, 110, -15 }, { 346, 0.72, 175, 320, 6 },
		{ 16, 0.7, 130, 220, -8 }, { 39, 0.72, 150, 260, 10 } },
}

local ROCHERS = {}
-- { faces = triangles { a, b, c, n, k }, coques = listes de points }, calculés une fois par côté et par silhouette
function F.rochers(n)
	if ROCHERS[n] then return ROCHERS[n] end
	local sortie = { faces = {}, coques = {} }
	graine = 20261201 + 977 * n
	for _, g in ipairs(GROUPES[n]) do groupe(sortie, n, g) end
	ROCHERS[n] = sortie
	return sortie
end

-- ---------- collision de l'anneau ----------
local COLONNES, RANGS = 112, 18
local PLAT, PIEDS, PIEDS_MAX, FOND, SEUIL = 2.5, 13, 11, -24, 4

local function noeuds(n)
	local grille = {}
	for i = 0, COLONNES do
		local a = i / COLONNES * math.pi * 2
		grille[i] = {}
		for j = 0, RANGS do
			local x, y, z = F.point(n, a, j / RANGS)
			local ici = F.surface(n, x, y)
			local pente = 0
			if ici then                          -- la boîte du joueur porte par son bord amont : la coque descend avec la pente
				local dx = ((F.surface(n, x + 12, y) or ici) - (F.surface(n, x - 12, y) or ici)) / 24
				local dy = ((F.surface(n, x, y + 12) or ici) - (F.surface(n, x, y - 12) or ici)) / 24
				pente = math.max(math.abs(dx), math.abs(dy))
			end
			grille[i][j] = Vector(x, y, F.H_BASE + z - math.min(PIEDS_MAX, PIEDS * pente))
		end
	end
	return grille
end

-- toutes les coques convexes de la silhouette : prismes de la dune puis tranches des rochers
function F.coques(n)
	local dunes, g = {}, noeuds(n)
	local function colonne(pts)
		local haut = -1e9
		for _, v in ipairs(pts) do haut = math.max(haut, v.z) end
		if haut < F.H_BASE + SEUIL then return end      -- entièrement sous le sable
		local coque = {}
		for _, v in ipairs(pts) do coque[#coque + 1] = v end
		for _, v in ipairs(pts) do coque[#coque + 1] = Vector(v.x, v.y, F.H_BASE + FOND) end
		dunes[#dunes + 1] = coque
	end
	for i = 0, COLONNES - 1 do
		for j = 0, RANGS - 1 do
			local a, b, c, d = g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]
			local normale = (c - a):Cross(d - b):GetNormalized()
			if math.abs(normale:Dot(b - a)) < PLAT then colonne({ a, b, c, d }) else colonne({ a, b, c }) colonne({ a, c, d }) end
		end
	end
	return dunes, F.rochers(n).coques
end
