-- Objets du parcours (maillages figés) : tons fondus selon la normale, comme la DA du grand croc.
-- Rend : formes() -> { croc, corde, os, poil }, givre(m, x, z) -> maillage posé sur le sol affiché.
local EM = IKER_EM

local SOLEIL = Vector(0.35, -0.5, 0.79):GetNormalized()
local function pas_doux(a, b, v)
	local t = math.Clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function teinte(n, base, f)
	local d = n:Dot(SOLEIL)
	local moyen, clair = pas_doux(-0.05, 0.15, d), pas_doux(0.45, 0.65, d)
	local function canal(v, ombre, haut) return math.min(255, v * (f or 1) * Lerp(clair, Lerp(moyen, ombre, 1), haut)) end
	return Color(canal(base.r, 0.82, 1.13), canal(base.g, 0.8, 1.14), canal(base.b, 0.84, 1.2))
end

-- liste plate de sommets { p, c }, trois par triangle
local function figer(liste)
	local forme = Mesh()
	mesh.Begin(forme, MATERIAL_TRIANGLES, #liste / 3)
	for _, s in ipairs(liste) do
		mesh.Position(s.p)
		mesh.Color(s.c.r, s.c.g, s.c.b, 255)
		mesh.TexCoord(0, 0, 0)
		mesh.AdvanceVertex()
	end
	mesh.End()
	return forme
end

local function quad(liste, a, b, c, d)
	for _, s in ipairs({ a, b, c, c, b, d }) do liste[#liste + 1] = s end
end

-- tube lisse le long de chemin(t) avec rayon(t), t de 0 à 1 ; o : base, seg, cotes, plat, rainure, facteur(t)
local function tube(liste, chemin, rayon, o)
	local seg, cotes, plat = o.seg, o.cotes, o.plat or 1
	local anneaux = {}
	for i = 0, seg do
		local t = i / seg
		local axe = (chemin(math.min(1, t + 0.01)) - chemin(math.max(0, t - 0.01))):GetNormalized()
		local u = axe:Cross(math.abs(axe.y) < 0.9 and Vector(0, 1, 0) or Vector(1, 0, 0)):GetNormalized()
		local v = axe:Cross(u)
		local centre, r, f = chemin(t), rayon(t), o.facteur and o.facteur(t) or 1
		anneaux[i] = {}
		for k = 0, cotes - 1 do
			local a = k / cotes * math.pi * 2
			local g = o.rainure and 1 - 0.13 * math.max(0, math.cos(a * 2 - 0.9)) ^ 8 or 1
			local n = (u * (math.cos(a) * plat) + v * math.sin(a)):GetNormalized()
			local p = centre + (u * math.cos(a) + v * (math.sin(a) * plat)) * (r * g)
			anneaux[i][k] = { p = p, c = teinte(n, o.base, f) }
		end
	end
	for i = 0, seg - 1 do
		for k = 0, cotes - 1 do
			local n = (k + 1) % cotes
			quad(liste, anneaux[i][k], anneaux[i + 1][k], anneaux[i][n], anneaux[i + 1][n])
		end
	end
end

local function boule(liste, centre, rx, ry, rz, base)
	local function point(i, k)
		local a, b = i / 8 * math.pi, k / 12 * math.pi * 2
		local n = Vector(-math.cos(a), math.sin(a) * math.cos(b), math.sin(a) * math.sin(b))
		return { p = centre + Vector(n.x * rx, n.y * ry, n.z * rz), c = teinte(n, base) }
	end
	for i = 0, 7 do
		for k = 0, 11 do quad(liste, point(i, k), point(i + 1, k), point(i, k + 1), point(i + 1, k + 1)) end
	end
end

local function croc()
	local liste = {}
	tube(liste, function(t) return Vector(-30 * t * t, 0, -9 + 98 * t) end, function(t) return 13 * (1 - t) ^ 0.8 + 0.5 end,
		{ seg = 18, cotes = 16, plat = 0.72, rainure = true, base = Color(224, 210, 182),
			facteur = function(t) return Lerp(pas_doux(0.05, 0.45, t), 0.68, 1) end })
	return figer(liste)
end

-- corde rongée : trois torons torsadés enroulés, bout effiloché
local function corde()
	local liste, base = {}, Color(168, 138, 98)
	local function ame(t)
		local a, r = t * 8.2, 24 - 9 * t
		return Vector(math.cos(a) * r, math.sin(a) * r, 3.6 + 3.5 * pas_doux(0.55, 0.95, t))
	end
	for toron = 0, 2 do
		tube(liste, function(t)
			local a = t * 8.2
			local tour = t * 62 + toron * math.pi * 2 / 3
			return ame(t) + Vector(math.cos(a), math.sin(a), 0) * (math.cos(tour) * 1.8) + Vector(0, 0, math.sin(tour) * 1.8)
		end, function() return 1.9 end, { seg = 150, cotes = 6, base = base })
	end
	local bout, axe = ame(1), (ame(1) - ame(0.98)):GetNormalized()
	local travers = axe:Cross(Vector(0, 0, 1))
	for k = -3, 3 do
		local fin = axe * (9 + (k * 5) % 4) + travers * (k * 2.2) + Vector(0, 0, (k % 3) * 1.6 - 2)
		tube(liste, function(t) return bout + fin * t + travers * (math.sin(t * 4 + k) * 1.2 * t) end,
			function(t) return 0.9 * (1 - t) + 0.08 end, { seg = 5, cotes = 4, base = Color(196, 170, 128) })
	end
	return figer(liste)
end

-- os partagé : diaphyse cintrée, deux têtes à deux bosses, marques de deux mâchoires
local function os_partage()
	local liste, base = {}, Color(222, 210, 180)
	tube(liste, function(t) return Vector(-25 + 50 * t, math.sin(t * math.pi) * 2.5, 5) end,
		function(t) return 3.4 + 2.6 * (2 * t - 1) ^ 4 end,
		{ seg = 20, cotes = 12, plat = 0.85, base = base, facteur = function(t) return Lerp(pas_doux(0, 0.35, math.min(t, 1 - t)), 0.82, 1) end })
	for _, sx in ipairs({ -1, 1 }) do
		boule(liste, Vector(sx * 26, -4.2, 5.2), 6, 5.2, 4.8, base)
		boule(liste, Vector(sx * 27, 4, 5), 5, 4.6, 4.4, base)
	end
	local marque = Color(104, 88, 68)
	for k = 0, 2 do boule(liste, Vector(-10 + k * 4.6, 2.2 - k * 0.3, 8.2), 1, 2.1, 0.5, marque) end
	for k = 0, 3 do boule(liste, Vector(7 + k * 2.4, 3, 8.1), 0.5, 1.1, 0.4, marque) end
	return figer(liste)
end

-- touffe de poil pâle : mèches courbes nouées ensemble (flotte et tourne)
local function poil()
	local liste = {}
	for k = 0, 43 do
		local a, h = k * 2.4, (k % 11) / 11
		local long = 13 + (k * 7) % 14
		local dir = Vector(math.cos(a) * (0.35 + 0.5 * h), math.sin(a) * (0.35 + 0.5 * h), k % 3 == 0 and -0.5 or 1):GetNormalized()
		local cote = dir:Cross(Vector(0.3, 0.2, 1)):GetNormalized()
		tube(liste, function(t) return dir * (long * t) + cote * (math.sin(t * 3.4 + k) * 3.5 * t) - Vector(0, 0, 6 * t * t) end,
			function(t) return 1.15 * (1 - t) + 0.05 end,
			{ seg = 6, cotes = 4, base = k % 4 == 0 and Color(170, 205, 238) or Color(226, 238, 250) })
	end
	boule(liste, vector_origin, 3, 3, 2.4, Color(120, 140, 176))
	return figer(liste)
end

local cache
local function formes()
	cache = cache or { croc = croc(), corde = corde(), os = os_partage(), poil = poil() }
	return cache
end

-- empreinte de givre : patte de loup épousant le sol affiché, liseré net, griffes et éclats de glace
local COUSSINS = { -- avant, droite, demi-longueur, demi-largeur
	{ -7, 0, 11, 13 }, { 10, -14, 7, 4.8 }, { 18, -5, 7.5, 5 }, { 18, 5, 7.5, 5 }, { 10, 14, 7, 4.8 } }
local givre_de, givre_forme
local function givre(m, x, z, yaw)
	if givre_de == m.origine then return givre_forme end
	local liste, avant = {}, Angle(0, yaw, 0):Forward()
	local droite = Angle(0, yaw, 0):Right()
	local function pose(a, d, haut)
		local px, pz = x + avant.x * a + droite.x * d, z - avant.y * a - droite.y * d
		local p = EM.monde(m.origine, px, pz)
		p.z = EM.sol_fin(m.origine, px, pz) + haut
		return p
	end
	local function disque(ca, cd, ra, rd, haut, bord, centre)
		local milieu = { p = pose(ca, cd, haut), c = centre }
		for k = 0, 19 do
			local function s(n)
				local t = n / 20 * math.pi * 2
				return { p = pose(ca + math.cos(t) * ra, cd + math.sin(t) * rd, haut), c = bord }
			end
			liste[#liste + 1], liste[#liste + 2], liste[#liste + 3] = milieu, s(k), s(k + 1)
		end
	end
	for i, c in ipairs(COUSSINS) do
		local a, d, ra, rd = c[1], c[2], c[3], c[4]
		disque(a, d, ra + 1.8, rd + 1.8, 1.6, Color(82, 170, 232), Color(82, 170, 232))
		disque(a, d, ra, rd, 2.1, Color(190, 236, 255), Color(236, 250, 255))
		if i > 1 then -- griffe
			local c1 = Color(214, 244, 255)
			liste[#liste + 1] = { p = pose(a + ra + 2, d - 1.6, 2.2), c = c1 }
			liste[#liste + 1] = { p = pose(a + ra + 9, d * 1.12, 2.2), c = c1 }
			liste[#liste + 1] = { p = pose(a + ra + 2, d + 1.6, 2.2), c = c1 }
		end
	end
	for k = 0, 10 do -- éclats de glace dressés autour
		local t, r = k * 2.1, 28 + (k * 5) % 9
		local a, d = math.cos(t) * r, math.sin(t) * r
		local pied, h = pose(a, d, 0), 5 + (k * 3) % 8
		local pointe = pied + Vector((k % 3) - 1, (k % 5) - 2, h)
		for _, cote in ipairs({ Vector(2, 0, 0), Vector(0, 2, 0) }) do
			liste[#liste + 1] = { p = pied - cote, c = Color(82, 170, 232) }
			liste[#liste + 1] = { p = pointe, c = Color(240, 252, 255) }
			liste[#liste + 1] = { p = pied + cote, c = Color(150, 212, 250) }
		end
	end
	givre_de, givre_forme = m.origine, figer(liste)
	return givre_forme
end

return formes, givre
