-- Liberación de Varen, P1 : fermeture de nuit et surfaces de la Dalle (v12, boîte solide, 30/11/2026). Client seulement.
-- Repris des méthodes d'A2 (référence de beauté de l'auteur) : sable et pierre dessinés en script (texture du jeu,
-- teinte et lumière par sommet), ciel et lune peints, props de la boîte rééclairés par la lune.
-- Tout est relatif à la dalle unique du dupe (plate16x32 teinte 118,115,124) : aucune coordonnée de map.
-- Console, aucune touche : varen_decor <0|1>   varen_diag

local MODELE = "models/hunter/plates/plate16x32.mdl"
local TEINTE = { 118, 115, 124 }
local DEMI_X, DEMI_Y = 949, 1898       -- demi-emprise de la plaque (échelle 2,5)
local H_DALLE = 3.75                   -- dessus de la plaque au-dessus de son centre
local H_SABLE = -0.75                  -- dessus du sable du banc, dans le repère de la dalle
local MUR_X, MUR_Y, MUR_H = 3920, 3960, 1900          -- boîte hermétique, dans la zone de build du Hueco
local BOITE_Z0 = -200
local NUIT = Color(6, 7, 11)
local HORIZON = Color(22, 23, 30)
local LUNE_DIR = Vector(0, 1, 0.185):GetNormalized()   -- basse, dans l'axe, derrière la future dune

-- pièces du bord, relevées dans le dupe v4 (écrites par build.py dans bords.lua) : pos (3), angles (3), bornes mini (3), maxi (3), basculée
local BORDS = {
	{ 949.0, -1594.3, 2.4, 0.0, 28.0, 0.0, -85.4, -85.4, -1.4, 85.4, 85.4, 1.4, false },
	{ 949.0, -873.1, 1.8, 0.0, 52.0, 0.0, -123.4, -123.4, -2.0, 123.4, 123.4, 2.0, false },
	{ 949.0, -531.4, 2.7, 0.0, 18.0, 0.0, -66.4, -66.4, -1.0, 66.4, 66.4, 1.0, false },
	{ 949.0, 607.4, 2.0, 0.0, 38.0, 0.0, -113.9, -113.9, -1.8, 113.9, 113.9, 1.8, false },
	{ 949.0, 1632.3, 2.5, 0.0, 63.0, 0.0, -75.9, -75.9, -1.2, 75.9, 75.9, 1.2, false },
	{ -949.0, -1442.5, 2.0, 0.0, 41.0, 0.0, -113.9, -113.9, -1.8, 113.9, 113.9, 1.8, false },
	{ -949.0, -645.3, 2.5, 0.0, 22.0, 0.0, -75.9, -75.9, -1.2, 75.9, 75.9, 1.2, false },
	{ -949.0, 759.2, 1.7, 0.0, 57.0, 0.0, -128.1, -128.1, -2.0, 128.1, 128.1, 2.0, false },
	{ -949.0, 1138.8, 2.6, 0.0, 33.0, 0.0, -71.2, -71.2, -1.1, 71.2, 71.2, 1.1, false },
	{ -379.6, 1898.0, 2.1, 0.0, 31.0, 0.0, -104.4, -104.4, -1.7, 104.4, 104.4, 1.7, false },
	{ 607.4, 1898.0, 2.5, 0.0, 56.0, 0.0, -80.7, -80.7, -1.3, 80.7, 80.7, 1.3, false },
	{ -759.2, -1898.0, 2.5, 0.0, 47.0, 0.0, -75.9, -75.9, -1.2, 75.9, 75.9, 1.2, false },
	{ 94.9, -1898.0, 2.0, 0.0, 24.0, 0.0, -113.9, -113.9, -1.8, 113.9, 113.9, 1.8, false },
	{ 816.1, -1898.0, 2.4, 0.0, 38.0, 0.0, -85.4, -85.4, -1.4, 85.4, 85.4, 1.4, false },
	{ 996.5, -1725.0, 17.4, -12.8, -9.0, -1.0, -92.1, -92.1, -11.5, 92.1, 92.1, 11.5, true },
	{ 1017.4, -1551.0, 18.6, -13.6, 7.7, -2.2, -83.5, -83.5, -10.5, 83.5, 83.5, 10.5, true },
	{ 993.2, -933.7, 19.2, -14.5, 4.6, 0.9, -84.8, -169.6, -10.6, 84.8, 169.6, 10.6, true },
	{ 1046.3, -721.2, 35.7, -21.7, -13.7, 0.6, -114.2, -114.2, -14.3, 114.2, 114.2, 14.3, true },
	{ 1006.6, -534.4, 24.6, -16.7, 10.2, 0.2, -98.5, -98.5, -12.3, 98.5, 98.5, 12.3, true },
	{ 1051.6, 278.6, 17.1, -12.8, 12.5, -0.3, -101.4, -101.4, -12.7, 101.4, 101.4, 12.7, true },
	{ 1056.8, 464.6, 31.2, -19.0, -12.0, -1.5, -100.4, -100.4, -12.6, 100.4, 100.4, 12.6, true },
	{ 1008.0, 1240.7, 23.1, -13.6, -3.1, -2.8, -79.5, -159.0, -10.0, 79.5, 159.0, 10.0, true },
	{ 1027.7, 1404.5, 27.2, -16.0, -8.3, -2.3, -107.2, -107.2, -13.4, 107.2, 107.2, 13.4, true },
	{ 1013.6, 1617.7, 26.7, -17.1, 2.6, -0.6, -100.2, -100.2, -12.6, 100.2, 100.2, 12.6, true },
	{ -980.3, -1591.7, 19.5, -16.1, 190.0, 0.9, -75.0, -149.9, -9.4, 75.0, 149.9, 9.4, true },
	{ -1092.8, -1404.5, 30.9, -15.5, 194.3, -2.0, -126.2, -126.2, -15.8, 126.2, 126.2, 15.8, true },
	{ -1023.0, -1221.8, 19.5, -12.1, 182.1, -2.0, -105.2, -105.2, -13.2, 105.2, 105.2, 13.2, true },
	{ -1052.8, -315.6, 30.0, -17.0, 173.4, -2.8, -104.8, -104.8, -13.1, 104.8, 104.8, 13.1, true },
	{ -1026.6, -119.9, 27.4, -16.8, 192.4, -2.5, -95.8, -95.8, -12.0, 95.8, 95.8, 12.0, true },
	{ -1030.2, 518.1, 25.7, -16.9, 182.4, 1.8, -81.9, -163.7, -10.3, 81.9, 163.7, 10.3, true },
	{ -1007.2, 683.3, 21.0, -11.4, 189.8, -2.4, -98.4, -98.4, -12.3, 98.4, 98.4, 12.3, true },
	{ -1057.0, 900.5, 33.9, -21.3, 194.1, -0.1, -123.8, -123.8, -15.5, 123.8, 123.8, 15.5, true },
	{ -1016.9, 1632.3, 18.7, -13.1, 194.4, 0.1, -90.9, -90.9, -11.4, 90.9, 90.9, 11.4, true },
	{ -633.2, 1957.1, 16.3, -10.9, 87.4, -0.8, -107.5, -107.5, -13.5, 107.5, 107.5, 13.5, true },
	{ -434.9, 1977.1, 24.0, -14.8, 76.7, -0.3, -123.0, -123.0, -15.4, 123.0, 123.0, 15.4, true },
	{ 295.3, 1933.3, 22.8, -16.5, 99.9, 1.8, -77.2, -154.4, -9.7, 77.2, 154.4, 9.7, true },
	{ 455.5, 2000.4, 34.4, -19.3, 101.7, -2.0, -116.9, -116.9, -14.7, 116.9, 116.9, 14.7, true },
	{ 666.8, 1970.6, 32.0, -20.8, 76.1, 2.2, -89.9, -89.9, -11.3, 89.9, 89.9, 11.3, true },
	{ -818.9, -1945.1, 27.5, -21.4, -80.3, 0.0, -83.3, -166.5, -10.4, 83.3, 166.5, 10.4, true },
	{ -626.3, -2017.4, 20.8, -10.5, -89.4, 2.9, -124.2, -124.2, -15.6, 124.2, 124.2, 15.6, true },
	{ -458.2, -1971.8, 29.6, -20.4, -102.1, -2.0, -95.9, -95.9, -12.0, 95.9, 95.9, 12.0, true },
	{ 310.2, -1968.4, 25.1, -15.9, -95.4, -0.3, -124.6, -124.6, -15.6, 124.6, 124.6, 15.6, true },
	{ 488.0, -1990.4, 32.2, -18.8, -90.9, 2.1, -109.5, -109.5, -13.7, 109.5, 109.5, 13.7, true },
}

local etat = { allume = true }
local ancre, prochaine = nil, 0
local meshes, cle = nil, nil
local appels = 0
local pannes = {}

-- ---------- repère ----------
local function chercherAncre()
	for _, e in ipairs(ents.FindByClass("prop_physics")) do
		if IsValid(e) and string.lower(e:GetModel() or "") == MODELE then
			local c = e:GetColor()
			if math.abs(c.r - TEINTE[1]) <= 1 and math.abs(c.g - TEINTE[2]) <= 1 and math.abs(c.b - TEINTE[3]) <= 1 then return e end
		end
	end
end
local function majAncre()
	if CurTime() >= prochaine then
		prochaine = CurTime() + 1
		ancre = chercherAncre()
	end
	return IsValid(ancre)
end
local function versMonde(x, y, z) return ancre:LocalToWorld(Vector(x, y, z)) end
local function dansBoite(pw)
	local p = ancre:WorldToLocal(pw)
	return math.abs(p.x) < MUR_X and math.abs(p.y) < MUR_Y and p.z >= BOITE_Z0 and p.z < MUR_H
end
local function dedans() return etat.allume and majAncre() and dansBoite(EyePos()) end

local function garde(nom, f)
	return function(...)
		if pannes[nom] then return end
		local ok, res = pcall(f, ...)
		if not ok then
			pannes[nom] = true
			print("[varen_decor] " .. nom .. " arrêté après une erreur : " .. tostring(res))
			return
		end
		return res
	end
end

-- ---------- matériaux : première texture du jeu qui existe ----------
local function creer(cleNom, liste, extra)
	for _, nom in ipairs(liste) do
		local params = { ["$basetexture"] = nom, ["$vertexcolor"] = 1, ["$nocull"] = 1 }
		for k, v in pairs(extra or {}) do params[k] = v end
		local m = CreateMaterial("varen_p1_" .. cleNom .. "_" .. string.gsub(nom, "%W", "_"), "UnlitGeneric", params)
		local tex = m:GetTexture("$basetexture")
		if not m:IsError() and tex and not tex:IsError() then
			print("[varen_decor] " .. cleNom .. " : " .. nom)
			return m
		end
	end
	print("[varen_decor] aucune texture pour " .. cleNom)
end
local MAT = nil
local function materiaux()
	if MAT then return MAT end
	local SABLES = { "nature/sandfloor009a", "nature/sandfloor010a", "nature/dirtfloor_mine001a", "vgui/white" }
	-- 30/11 : concretefloor023a a des joints en carrés dans la texture (coupures !) : roche naturelle d'abord
	local PIERRES = { "nature/rockfloor005a", "nature/rockwall012a", "nature/rockfloor003a", "vgui/white" }
	local DECAL = { ["$translucent"] = 1, ["$vertexalpha"] = 1, ["$decal"] = 1 }
	MAT = {
		sable = creer("sable", SABLES),
		pierre = creer("pierre", PIERRES),
		usure = creer("usure", PIERRES, DECAL),
		voile = creer("voile", { "vgui/white" }, DECAL),
		frange = creer("frange", SABLES, DECAL),
	}
	return MAT
end
local LUEUR = Material("sprites/light_glow02_add")
-- ---------- bruit lisse à phases fixes (même image chez tous, aucune grille visible) ----------
local function bruit(x, y)
	return 0.5 * math.sin(x / 233 + 1.7 * math.sin(y / 311)) + 0.3 * math.sin(y / 127 + 2.1 * math.sin(x / 173 + 0.8))
		+ 0.2 * math.sin((x + y) / 71 + 1.3 * math.sin((x - y) / 97))
end
local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
-- lumière de la lune peinte : plus claire vers la lune (+y), tache douce au centre de la piste, nuit au loin
local function lumiere(x, y)
	local d = math.sqrt(x * x + y * y)
	local k = 0.78 + 0.22 * lisse(-1900, 1900, y) + 0.18 * math.exp(-(d / 700) ^ 2)
	return k * (1 - 0.75 * lisse(2100, 3900, d))
end

-- ---------- maillage en grille, par lots de 4 000 quads au plus ----------
local BUDGET_PAS = 0.012                      -- secondes de calcul par image pendant la construction
local ou = "début"                             -- étape en cours, pour nommer les pas longs
local function grille(x0, x1, y0, y1, pas, hauteur, couleur, echelle, rot, dz)
	local nx, ny = math.ceil((x1 - x0) / pas), math.ceil((y1 - y0) / pas)
	local px, py = (x1 - x0) / nx, (y1 - y0) / ny
	local cr, sr = math.cos(rot), math.sin(rot)
	-- v10 : chaque nœud n'est calculé qu'une fois (au lieu de quatre) ; on rend la main toutes les quelques millisecondes
	local noeuds, depuis = {}, SysTime()
	ou = "nœuds"
	for jj = 0, ny do
		local rang = {}
		for i = 0, nx do
			local x, y = x0 + i * px, y0 + jj * py
			local r, g, b, a = couleur(x, y)
			rang[i] = { p = versMonde(x, y, hauteur(x, y) + dz), u = (x * cr - y * sr) / echelle, v = (x * sr + y * cr) / echelle,
				r = math.Clamp(r, 0, 255), g = math.Clamp(g, 0, 255), b = math.Clamp(b, 0, 255), a = math.Clamp(a, 0, 255) }
			if SysTime() - depuis > BUDGET_PAS then coroutine.yield() depuis = SysTime() end
		end
		noeuds[jj] = rang
	end
	local parts, parLot = {}, math.max(1, math.floor(4000 / nx))
	local j = 0
	while j < ny do
		local lignes = math.min(parLot, ny - j)
		ou = "maillage grille " .. nx * lignes .. " quads"
		local m = Mesh()
		mesh.Begin(m, MATERIAL_QUADS, nx * lignes)
		for jj = j, j + lignes - 1 do
			for i = 0, nx - 1 do
				for _, s in ipairs({ noeuds[jj][i], noeuds[jj + 1][i], noeuds[jj + 1][i + 1], noeuds[jj][i + 1] }) do
					mesh.Position(s.p)
					mesh.TexCoord(0, s.u, s.v)
					mesh.Color(s.r, s.g, s.b, s.a)
					mesh.AdvanceVertex()
				end
			end
		end
		mesh.End()
		parts[#parts + 1] = m
		j = j + lignes
		coroutine.yield()
		depuis = SysTime()
	end
	return parts
end

-- ---------- sable : au ras du sable, il monte en langues sur le bord cassé de la dalle ----------
local function distanceBord(x, y)            -- positive dans la dalle, négative dehors
	return math.min(DEMI_X - math.abs(x), DEMI_Y - math.abs(y))
end
-- v7 (retour de l'auteur : pierres à moitié en l'air) : le sable monte jusqu'au milieu de l'épaisseur de chaque dalle
-- basculée, et un cordon de dune court tout le long du bord. Plus aucun vide visible sous une pierre.
local APPUIS = nil
local function preparerAppuis()
	APPUIS = {}
	for _, b in ipairs(BORDS) do
		if b[13] then
			local pente, lacet = math.rad(b[4]), math.rad(b[5])
			local milieu = Vector((b[7] + b[10]) / 2, (b[8] + b[11]) / 2, (b[9] + b[12]) / 2)
			milieu:Rotate(Angle(b[4], b[5], b[6]))
			local hx = (b[10] - b[7]) / 2
			APPUIS[#APPUIS + 1] = { x = b[1] + milieu.x, y = b[2] + milieu.y, z = b[3] + milieu.z, c = math.cos(lacet), s = math.sin(lacet),
				hx = hx * math.cos(pente), hy = (b[11] - b[8]) / 2, pente = math.tan(pente), ep = (b[12] - b[9]) / 2 }
		end
	end
end
local function talus(x, y)                     -- hauteur de sable demandée par les pierres en ce point (ou nil)
	if not APPUIS then preparerAppuis() end
	local haut = nil
	for _, a in ipairs(APPUIS) do
		local dx, dy = x - a.x, y - a.y
		if dx > -560 and dx < 560 and dy > -560 and dy < 560 then
			local u, v = dx * a.c + dy * a.s, -dx * a.s + dy * a.c       -- u : vers l'extérieur ; v : le long du bord
			local uc = math.Clamp(u, -a.hx, a.hx)
			local plan = a.z - uc * a.pente - a.ep * 0.62                -- juste au-dessus du dessous : la pierre sort du sable
			local eu = u < -a.hx and (-a.hx - u) / 75 or (u > a.hx and (u - a.hx) / 190 or 0)   -- court côté piste, long dehors
			local ev = math.max(0, math.abs(v) - a.hy * 0.82) / 120
			local poids = 1 - lisse(0, 1, math.sqrt(eu * eu + ev * ev))
			if poids > 0 then
				local h = H_SABLE + 0.6 + (plan - H_SABLE - 0.6) * poids
				if not haut or h > haut then haut = h end
			end
		end
	end
	return haut
end
local function hDessine(x, y)                  -- le relief imaginé : il donne l'ombrage
	local d = distanceBord(x, y)
	local langue = 55 + 265 * lisse(-0.25, 0.8, bruit(x * 1.5 + 400, y * 1.5 - 200)) + 18 * bruit(x * 6, y * 6)   -- 40 à 340 u
	local monte = 1 - lisse(langue - 45, langue, d)                                -- 1 hors de la dalle et au bord
	local rides = 2.2 * math.sin((x * 0.82 + y * 0.57) / 32 + 1.5 * math.sin(y / 190 + 0.7 * math.sin(x / 260))) * (1 - lisse(-150, 0, d))
	local dune = 14 * math.max(0, bruit(x * 0.6, y * 0.6)) * lisse(250, 900, -d)
	-- v12 : hors de la dalle, relevé de 2,2 u pour que le creux des rides ne laisse pas percer le sable posé
	local sous = H_SABLE + 0.6 + 2.2 * (1 - lisse(-150, 0, d))
	-- cordon de dune hors de la dalle : monte sur 110 u, redescend sur 240 u, hauteur inégale
	local dehors = -d
	local cordon = (26 * lisse(0.2, 0.9, bruit(x * 2.1 - 700, y * 2.1 + 300))) * lisse(10, 160, dehors) * (1 - lisse(170, 380, dehors))
	local h = sous + (H_DALLE + 1.3 - sous) * monte + rides + dune + cordon
	local t = talus(x, y)
	if t and t + rides * 0.6 > h then h = t + rides * 0.6 end
	-- v11 (choix A) : côté piste le sable reste sous la cheville ; la limite ondule et se relève vers l'extérieur
	local de = d + 18 * bruit(x * 5, y * 5)
	if de > -60 then
		local plafond = H_DALLE + (de > 0 and math.max(1.3, 6 - de * 0.12) or 6 - de * 0.8)
		if h > plafond then h = plafond end
	end
	return h
end
-- 01/12 (l'auteur traversait le sol) : le sable dessiné doit être là où il est solide. Près du bord il garde son relief
-- (coques relevées) ; au-delà de 300 u dehors il redescend au ras des plaques de sable, l'ombrage garde les dunes.
local function hSable(x, y)
	local dehors = -distanceBord(x, y)
	if dehors <= 300 then return hDessine(x, y) end
	if dehors >= 440 then return H_SABLE + 1.2 end
	return Lerp(lisse(300, 440, dehors), hDessine(x, y), H_SABLE + 1.2)
end
-- la grande nappe grossière passe sous la bande fine du bord (sinon ses triangles percent la pierre)
-- v12 : sous la bande fine elle plonge ; elle ne la rejoint que là où la bande s'arrête (deux surfaces au même
-- niveau se croisaient et dessinaient des bandes droites en travers du sol, vues d'en haut)
local function hSableLarge(x, y)
	local dehors = -distanceBord(x, y)
	if dehors < 400 then return H_SABLE - 4 end
	return Lerp(lisse(400, 450, dehors), H_SABLE - 4, hSable(x, y) - 0.2)
end
local function rideSable(x, y)
	local u = (x * 0.82 + y * 0.57) / 32 + 1.5 * math.sin(y / 190 + 0.7 * math.sin(x / 260))
	local f = math.sin(u) + 0.35 * math.sin(2 * u)
	return f * math.max(0, math.min(1, 0.55 + bruit(x * 0.9, y * 0.9)))
end
local function eclat(x, y)
	return lumiere(x, y) * (1 + 0.08 * bruit(x * 2.3, y * 2.3) + 0.17 * rideSable(x, y))
end
local function relief(x, y)
	if distanceBord(x, y) < -380 then return 1 end
	local gx = (hDessine(x + 9, y) - hDessine(x - 9, y)) / 18
	local gy = (hDessine(x, y + 9) - hDessine(x, y - 9)) / 18
	local n = math.sqrt(gx * gx + gy * gy + 1)
	local face = (-gx * 0.34 - gy * 0.66 + 0.67) / n           -- lune devant et un peu de côté
	return math.Clamp(1 + 0.85 * (face - 0.67), 0.52, 1.32)
end
-- v10 : le sable s'éteint avant les murs, en suivant le même arrondi que les dunes (aucun coin de boîte lisible)
local function fonduBoite(x, y)
	local ax, ay = math.abs(x) / MUR_X, math.abs(y) / MUR_Y
	return lisse(0.76, 0.93, (ax ^ 5 + ay ^ 5) ^ 0.2)
end
local function cSable(x, y)
	local k = eclat(x, y) * relief(x, y) * (1 - 0.8 * fonduBoite(x, y))
	return 172 * k, 173 * k, 188 * k, 255
end
local function cVoile(x, y)                  -- voile gris froid : désature la texture brune du jeu
	local k = eclat(x, y) * relief(x, y)
	local a = 118
	if distanceBord(x, y) > 0 then a = a * lisse(H_DALLE + 0.2, H_DALLE + 1.1, hSable(x, y)) end
	local f = fonduBoite(x, y)
	return Lerp(f, 142 * k, HORIZON.r), Lerp(f, 145 * k, HORIZON.g), Lerp(f, 162 * k, HORIZON.b), Lerp(f, a, 255)
end

-- ---------- pierre : une seule surface continue, usure en grandes taches douces, aucun joint ----------
local function hPierre() return H_DALLE + 0.35 end
local function cPierre(x, y)
	local k = lumiere(x, y) * (1 + 0.10 * bruit(x, y) + 0.05 * bruit(y * 3.1, x * 3.1))
	return 132 * k, 132 * k, 146 * k, 255
end
local function cUsure(x, y)
	local a = 150 * lisse(-0.1, 0.7, bruit(x * 1.4 - 900, y * 1.4 + 500)) * lisse(0, 120, distanceBord(x, y))
	local k = lumiere(x, y)
	return 80 * k, 79 * k, 90 * k, a
end

local function cVoilePierre(x, y)             -- voile gris froid : calme les fissures et le brun de la roche
	local k = lumiere(x, y) * (1 + 0.06 * bruit(x * 0.7 + 300, y * 0.7))
	return 66 * k, 68 * k, 82 * k, 125
end

-- v12 : poussière de sable qui déborde sur la pierre et s'éclaircit : la nappe n'a plus de contour net
local function partFrange(x, y)
	if distanceBord(x, y) < -8 then return 0 end
	local grain = bruit(x * 7 + 130, y * 7 - 90)
	return lisse(H_DALLE - 3.2, H_DALLE + 0.8, hSable(x, y) + 0.9 * grain) * (0.82 + 0.18 * grain)
end
local function cFrange(x, y)
	local r, g, b = cSable(x, y)
	return r, g, b, 215 * partFrange(x, y)
end
local function cVoileFrange(x, y)
	local r, g, b = cVoile(x, y)
	return r, g, b, 118 * partFrange(x, y)
end

-- ---------- bord brisé : les blocs du dupe donnent la collision, le script dessine de la pierre cassée à leur place ----------
local function hasard(g)                      -- suite fixe : la même cassure chez tous
	return function(a, b)
		g = (g * 9301 + 0.49297) % 1
		return a + (b - a) * g
	end
end
local LUNE_PIERRE = Vector(0, 0.72, 0.69)
local function sommet(liste, p, uv, k) liste[#liste + 1] = { p = p, u = uv[1], v = uv[2], k = k } end
local function triangle(liste, centre, a, b, c, teinte, uva, uvb, uvc)
	local n = (b - a):Cross(c - a)
	n:Normalize()
	if n:Dot((a + b + c) / 3 - centre) < 0 then n = -n end
	local k = teinte * (0.72 + 0.55 * math.max(0, n:Dot(LUNE_PIERRE)) + 0.28 * math.max(0, n.z))
	sommet(liste, a, uva, k) sommet(liste, b, uvb, k) sommet(liste, c, uvc, k)
end
local PIERRES_POSEES = {}                    -- les dalles cassées telles que dessinées, pour relever leur collision
-- une dalle cassée : contour irrégulier, dessus légèrement bosselé, tranches fracturées plus sombres
local function dalleCassee(liste, o, ang, hx, hy, hz, alea, teinte)
	local function pt(s)
		local v = Vector(s.x, s.y, s.z)
		v:Rotate(ang)
		return o + v
	end
	local function uv(s) local w = pt(s) return { w.x / 300, w.y / 300 } end
	local coins = { { -hx, -hy }, { hx, -hy }, { hx, hy }, { -hx, hy } }
	local haut, bas = {}, {}
	for c = 1, 4 do
		local a, b = coins[c], coins[c % 4 + 1]
		local pas = math.max(3, math.floor(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / 38))
		for i = 0, pas - 1 do
			local t = i / pas
			local x, y = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
			local rentre = (i == 0) and alea(14, 46) or (alea(0, 1) < 0.22 and alea(18, 40) or alea(0, 13))
			local k = math.max(0.35, 1 - rentre / math.sqrt(x * x + y * y + 1))
			haut[#haut + 1] = { x = x * k, y = y * k, z = hz - alea(0, 5) }
			local kb = k * (1 - alea(0.01, 0.09))
			bas[#bas + 1] = { x = x * kb, y = y * kb, z = -hz - alea(0, 7) }
		end
	end
	local centre = pt({ x = 0, y = 0, z = 0 })
	local releve = { haut = {}, bas = {}, dessus = pt({ x = 0, y = 0, z = hz }) }
	for i, h in ipairs(haut) do releve.haut[i], releve.bas[i] = pt(h), pt(bas[i]) end
	PIERRES_POSEES[#PIERRES_POSEES + 1] = releve
	local milieu = {}
	for i, h in ipairs(haut) do milieu[i] = { x = h.x * 0.55 + alea(-9, 9), y = h.y * 0.55 + alea(-9, 9), z = hz + alea(-2, 4) } end
	local c0 = { x = 0, y = 0, z = hz + 1.5 }
	local n = #haut
	local tour = 0
	for i = 1, n do
		local j = i % n + 1
		local k = teinte * (0.93 + alea(0, 0.14))
		triangle(liste, centre, pt(c0), pt(milieu[i]), pt(milieu[j]), k, uv(c0), uv(milieu[i]), uv(milieu[j]))
		triangle(liste, centre, pt(milieu[i]), pt(haut[i]), pt(haut[j]), k, uv(milieu[i]), uv(haut[i]), uv(haut[j]))
		triangle(liste, centre, pt(milieu[i]), pt(haut[j]), pt(milieu[j]), k, uv(milieu[i]), uv(haut[j]), uv(milieu[j]))
		local long = math.sqrt((haut[j].x - haut[i].x) ^ 2 + (haut[j].y - haut[i].y) ^ 2) / 130
		local t0, t1 = tour, tour + long
		tour = t1
		local kc = teinte * (0.72 + alea(0, 0.24))
		triangle(liste, centre, pt(haut[i]), pt(bas[i]), pt(bas[j]), kc, { t0, 0 }, { t0, 0.3 }, { t1, 0.3 })
		triangle(liste, centre, pt(haut[i]), pt(bas[j]), pt(haut[j]), kc, { t0, 0 }, { t1, 0.3 }, { t1, 0 })
	end
end
-- v10 : rocher dressé, par anneaux : base large, flancs à facettes qui se resserrent, sommet cassé en biais
-- v12 : quatre profils { hauteur, largeur } (aiguille, pan, bloc trapu, rocher à ressaut), 6 à 11 facettes
local PROFILS = {
	{ { 0, 1.18 }, { 0.2, 0.98 }, { 0.43, 0.9 }, { 0.64, 0.74 }, { 0.84, 0.62 }, { 1, 0.4 } },
	{ { 0, 1.25 }, { 0.17, 0.9 }, { 0.4, 0.68 }, { 0.62, 0.5 }, { 0.82, 0.32 }, { 1, 0.12 } },
	{ { 0, 1.08 }, { 0.24, 1.08 }, { 0.46, 1.0 }, { 0.66, 0.94 }, { 0.85, 0.86 }, { 1, 0.66 } },
	{ { 0, 1.3 }, { 0.28, 1.12 }, { 0.34, 0.68 }, { 0.62, 0.62 }, { 0.86, 0.5 }, { 1, 0.22 } },
}
local ROCS = {}                              -- les rochers tels que dessinés, pour relever leur collision
local function roc(liste, pied, ex, ey, haut, penche, lacet, alea, teinte)
	local ETAGES = PROFILS[1 + math.floor(alea(0, 3.999))]
	local FACETTES = 6 + math.floor(alea(0, 5.999))
	local ang = Angle(0, lacet, penche)
	local pente = alea(0, math.pi * 2)                       -- côté où la cassure monte
	local facette, sommets = {}, {}
	for i = 1, FACETTES do
		local a = (i - 1) / FACETTES * math.pi * 2 + alea(-0.17, 0.17)
		facette[i] = { a = a, r = alea(0.72, 1.18) }
		sommets[i] = haut * (0.74 + 0.22 * math.cos(a - pente) + (alea(0, 1) < 0.2 and alea(-0.16, -0.08) or alea(-0.04, 0.05)))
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
			anneaux[e][i] = { p = pt(math.cos(f.a) * ex * r + dx, math.sin(f.a) * ey * r + dy, z), z = z, u = f.a * (ex + ey) * 0.5 / 260 }
		end
	end
	local centre = pt(0, 0, haut * 0.4)
	local function uv(s, tour) return { s.u + tour, -s.z / 260 } end
	for e = 1, #ETAGES - 1 do
		for i = 1, FACETTES do
			local j = i % FACETTES + 1
			local tour = (j == 1) and (math.pi * 2 * (ex + ey) * 0.5 / 260) or 0
			local a, b, c, d = anneaux[e][i], anneaux[e][j], anneaux[e + 1][j], anneaux[e + 1][i]
			local k = teinte * alea(0.84, 1.06)
			triangle(liste, centre, a.p, b.p, c.p, k, uv(a, 0), uv(b, tour), uv(c, tour))
			triangle(liste, centre, a.p, c.p, d.p, k * alea(0.93, 1.07), uv(a, 0), uv(c, tour), uv(d, 0))
		end
	end
	local moy = 0
	for i = 1, FACETTES do moy = moy + sommets[i] / FACETTES end
	local dessus = pt(math.cos(pente) * ex * 0.2, math.sin(pente) * ey * 0.2, moy * 1.09)
	ROCS[#ROCS + 1] = { anneaux = anneaux, dessus = dessus }
	for i = 1, FACETTES do
		local a, b = anneaux[#ETAGES][i], anneaux[#ETAGES][i % FACETTES + 1]
		local function plat(p) return { p.x / 220, p.y / 220 } end
		triangle(liste, centre, a.p, b.p, dessus, teinte * alea(0.9, 1.08), plat(a.p), plat(b.p), plat(dessus))
	end
end

local function construireBords()
	local liste = {}                              -- en coordonnées de la dalle
	ROCS, PIERRES_POSEES = {}, {}
	for i, b in ipairs(BORDS) do
		local alea = hasard((i * 0.6180339) % 1)
		coroutine.yield()
		local o, ang = Vector(b[1], b[2], b[3]), Angle(b[4], b[5], b[6])
		local milieu = Vector((b[7] + b[10]) / 2, (b[8] + b[11]) / 2, (b[9] + b[12]) / 2)
		milieu:Rotate(ang)
		local hx, hy, hz = (b[10] - b[7]) / 2, (b[11] - b[8]) / 2, (b[12] - b[9]) / 2
		if b[13] then dalleCassee(liste, o + milieu, ang, hx, hy, hz, alea, alea(0.9, 1.08)) end
		-- éboulis : petits morceaux au pied de chaque pièce du bord, côté sable
		local dehors
		if math.abs(o.x / DEMI_X) > math.abs(o.y / DEMI_Y) then dehors = Vector(o.x > 0 and 1 or -1, 0, 0)
		else dehors = Vector(0, o.y > 0 and 1 or -1, 0) end
		local long = Vector(-dehors.y, dehors.x, 0)
		for _ = 1, (b[13] and 6 or 3) do
			local t = alea(6, 24) * (alea(0, 1) < 0.15 and 1.9 or 1)
			local q = Vector(o.x, o.y, 0) + dehors * alea(40, 230) + long * (alea(-1, 1) * math.max(hx, hy))
			q.z = hSable(q.x, q.y) + t * 0.1
			dalleCassee(liste, q, Angle(alea(-24, 24), alea(0, 360), alea(-24, 24)), t * alea(0.9, 1.6), t, t * alea(0.3, 0.6), alea, alea(0.8, 1.05))
		end
	end
	-- pans dressés (retour de l'auteur : « comme tu le sens ») : { côté, y, écart au bord, demi-largeur, demi-hauteur, penché }
	local PANS = { { 1, -1420, 150, 70, 95, 13 }, { 1, -1290, 215, 38, 55, -21 }, { 1, -330, 175, 95, 135, -9 }, { 1, 640, 135, 55, 75, 17 },
		{ 1, 1460, 230, 105, 165, 7 }, { 1, 1600, 160, 40, 60, 24 }, { -1, -1010, 190, 85, 150, -12 }, { -1, -880, 130, 42, 62, 19 },
		{ -1, 120, 145, 60, 82, -18 }, { -1, 930, 210, 110, 120, 10 }, { -1, 1700, 150, 65, 105, -15 }, { -1, -1760, 205, 50, 70, 22 } }
	for i, q in ipairs(PANS) do
		local alea = hasard((i * 0.3819) % 1)
		coroutine.yield()
		local x, y = q[1] * (DEMI_X + q[3]), q[2]
		local hx, hz = q[4], q[5]
		local pied = Vector(x, y, hSable(x, y) - 30)            -- le pied reste sous le sable
		local lacet, penche = alea(-22, 22), q[6]
		roc(liste, pied, 24 + hx * 0.3, hx * 0.86, 30 + hz * 1.75, penche, lacet, alea, alea(0.9, 1.05))
		for cote = -1, 1, 2 do                                    -- deux éclats plus bas, inclinés vers l'extérieur du pan
			if cote == -1 or alea(0, 1) < 0.65 then
				local yy = y + cote * hx * alea(0.85, 1.15)
				local xx = x + alea(-45, 45)
				local t = alea(0.28, 0.52)
				roc(liste, Vector(xx, yy, hSable(xx, yy) - 18), 18 + hx * 0.2, hx * alea(0.34, 0.5), 18 + hz * 1.75 * t,
					cote * -alea(10, 30), lacet + alea(-35, 35), alea, alea(0.86, 1.02))
			end
		end
		for _ = 1, 5 do                                           -- débris au pied de chaque pan
			local t = alea(7, 22)
			local pos = Vector(x + alea(-90, 90), y + alea(-130, 130), 0)
			pos.z = hSable(pos.x, pos.y) + t * 0.1
			dalleCassee(liste, pos, Angle(alea(-25, 25), alea(0, 360), alea(-25, 25)), t * alea(0.9, 1.5), t, t * alea(0.35, 0.65), alea, alea(0.8, 1.05))
		end
	end
	local parts, voiles, i = {}, {}, 1
	while i <= #liste do
		local nb = math.min(#liste - i + 1, 9000)
		ou = "maillage rochers"
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, nb / 3)
		for j = i, i + nb - 1 do
			local s = liste[j]
			local k = s.k * lumiere(s.p.x, s.p.y)
			mesh.Position(versMonde(s.p.x, s.p.y, s.p.z))
			mesh.TexCoord(0, s.u, s.v)
			mesh.Color(math.Clamp(176 * k, 0, 255), math.Clamp(178 * k, 0, 255), math.Clamp(198 * k, 0, 255), 255)
			mesh.AdvanceVertex()
		end
		mesh.End()
		parts[#parts + 1] = m
		coroutine.yield()                        -- v15 : la pierre et son voile dans deux images (pas de 43 ms sinon)
		local v = Mesh()
		mesh.Begin(v, MATERIAL_TRIANGLES, nb / 3)
		for j = i, i + nb - 1 do
			local s = liste[j]
			local k = s.k * lumiere(s.p.x, s.p.y)
			mesh.Position(versMonde(s.p.x, s.p.y, s.p.z))
			mesh.TexCoord(0, s.u, s.v)
			mesh.Color(math.Clamp(88 * k, 0, 255), math.Clamp(92 * k, 0, 255), math.Clamp(108 * k, 0, 255), 138)
			mesh.AdvanceVertex()
		end
		mesh.End()
		voiles[#voiles + 1] = v
		i = i + nb
		coroutine.yield()
	end
	return parts, voiles
end
local function pieceDuBord(e)                  -- ce prop du dupe est-il une pièce du bord ? (alors le script le remplace)
	local p = ancre:WorldToLocal(e:GetPos())
	for _, b in ipairs(BORDS) do
		if math.abs(p.x - b[1]) < 8 and math.abs(p.y - b[2]) < 8 and math.abs(p.z - b[3]) < 8 then return true end
	end
	return false
end

local construction = nil
local function construire()
	local liste = {}
	local function ajoute(mat, parts) liste[#liste + 1] = { mat = mat, parts = parts } end
	ajoute("sable", grille(-MUR_X - 2, MUR_X + 2, -MUR_Y - 2, MUR_Y + 2, 40, hSableLarge, cSable, 384, 0.37, 0))
	coroutine.yield()
	ajoute("voile", grille(-MUR_X - 2, MUR_X + 2, -MUR_Y - 2, MUR_Y + 2, 40, hSableLarge, cVoile, 384, 0.37, 0.05))
	coroutine.yield()
	ajoute("pierre", grille(-DEMI_X, DEMI_X, -DEMI_Y, DEMI_Y, 48, hPierre, cPierre, 512, 0.0, 0))
	coroutine.yield()
	ajoute("usure", grille(-DEMI_X, DEMI_X, -DEMI_Y, DEMI_Y, 48, hPierre, cUsure, 197, 0.61, 0.35))
	coroutine.yield()
	ajoute("voile", grille(-DEMI_X, DEMI_X, -DEMI_Y, DEMI_Y, 48, hPierre, cVoilePierre, 512, 0.0, 0.7))
	coroutine.yield()
	-- les langues de sable passent au-dessus de la pierre : seconde passe fine sur la bande du bord
	local D, E = 370, 470                                       -- bande fine : 370 u dans la dalle, 470 u dehors
	for _, b in ipairs({ { -DEMI_X - E, -DEMI_X + D, -DEMI_Y - E, DEMI_Y + E }, { DEMI_X - D, DEMI_X + E, -DEMI_Y - E, DEMI_Y + E },
		{ -DEMI_X + D, DEMI_X - D, -DEMI_Y - E, -DEMI_Y + D }, { -DEMI_X + D, DEMI_X - D, DEMI_Y - D, DEMI_Y + E } }) do
		ajoute("sable", grille(b[1], b[2], b[3], b[4], 14, hSable, cSable, 384, 0.37, 0.1))
		coroutine.yield()
		ajoute("voile", grille(b[1], b[2], b[3], b[4], 14, hSable, cVoile, 384, 0.37, 0.45))
		coroutine.yield()
	end
	for _, b in ipairs({ { -DEMI_X, -DEMI_X + D, -DEMI_Y, DEMI_Y }, { DEMI_X - D, DEMI_X, -DEMI_Y, DEMI_Y },
		{ -DEMI_X + D, DEMI_X - D, -DEMI_Y, -DEMI_Y + D }, { -DEMI_X + D, DEMI_X - D, DEMI_Y - D, DEMI_Y } }) do
		ajoute("frange", grille(b[1], b[2], b[3], b[4], 12, hPierre, cFrange, 384, 0.37, 0.9))
		coroutine.yield()
		ajoute("voile", grille(b[1], b[2], b[3], b[4], 12, hPierre, cVoileFrange, 384, 0.37, 1.15))
		coroutine.yield()
	end
	ou = "liste des rochers"
	local pierres, voiles = construireBords()
	ajoute("pierre", pierres)
	ajoute("voile", voiles)                       -- v12 : le même voile gris froid sur les rochers (la roche du jeu est brune)
	return liste
end
local function detruire()
	for _, c in ipairs(meshes or {}) do for _, m in ipairs(c.parts) do m:Destroy() end end
	meshes = nil
end
-- mesures écrites en console (le banc la lit) : temps de construction, et sable dessiné au-dessus de la pierre marchable
local chrono = { pas = 0, total = 0, pire = 0, images = 0, dessin = 0 }
local function mesurerBord()                  -- enfoncement = sable dessiné au-dessus de ce qui porte vraiment les pieds
	local pire, loin, hauts, vus = 0, 0, 0, 0
	for x = -DEMI_X, DEMI_X, 16 do
		for y = -DEMI_Y, DEMI_Y, 16 do
			local d = distanceBord(x, y)
			local sable = hSable(x, y)
			local tr = util.TraceLine({ start = versMonde(x, y, 300), endpos = versMonde(x, y, -100), filter = player.GetAll() })
			local solide = tr.Hit and ancre:WorldToLocal(tr.HitPos).z or H_SABLE
			local dessus = sable - math.max(solide, hPierre())
			vus = vus + 1
			if dessus > pire then pire = dessus end
			if dessus > 8 then hauts = hauts + 1 end
			if dessus > 8 and d > loin then loin = d end
		end
	end
	print(string.format("[varen_decor] marche : enfoncement au plus %.1f u, %.2f %% de la dalle à plus de 8 u, jusqu'à %.0f u du bord", pire, 100 * hauts / vus, loin))
end

hook.Add("Think", "varen_p1_construire", garde("construction", function()
	if not etat.allume then return end
	if not majAncre() then
		if cle then detruire() cle, construction = nil, nil end      -- build retiré : maillages libérés
		return
	end
	local nouvelle = tostring(ancre:GetPos()) .. tostring(ancre:GetAngles())
	if nouvelle ~= cle then
		cle = nouvelle
		print("[varen_decor] repère posé : " .. ancre:EntIndex() .. " " .. nouvelle)
		detruire()
		construction = coroutine.create(construire)
	end
	if construction then
		local debut = SysTime()
		local ok, res = coroutine.resume(construction)
		local duree = (SysTime() - debut) * 1000
		chrono.pas, chrono.total, chrono.pire = chrono.pas + 1, chrono.total + duree, math.max(chrono.pire, duree)
		if duree > 20 then print(string.format("[varen_decor] pas long %.0f ms : %s", duree, ou)) end
		if not ok then construction = nil error(res) end
		if coroutine.status(construction) == "dead" then
			meshes, construction = res, nil
			print(string.format("[varen_decor] surfaces construites : %d pas, %.0f ms au total, pas le plus long %.0f ms", chrono.pas, chrono.total, chrono.pire))
			chrono.pas, chrono.total, chrono.pire, chrono.images, chrono.dessin = 0, 0, 0, 0, 0
		end
	end
end))

hook.Add("PostDrawOpaqueRenderables", "varen_p1_surfaces", garde("surfaces", function(prof, ciel)
	if prof or ciel or not meshes or not dedans() then return end
	local M = materiaux()
	local debut = SysTime()
	for _, c in ipairs(meshes) do
		if M[c.mat] then
			render.SetMaterial(M[c.mat])
			for _, m in ipairs(c.parts) do m:Draw() end
		end
	end
	appels = appels + 1
	chrono.images, chrono.dessin = chrono.images + 1, chrono.dessin + (SysTime() - debut) * 1000
	if chrono.images == 200 then print(string.format("[varen_decor] dessin des surfaces : %.2f ms par image (processeur, 200 images)", chrono.dessin / 200)) end
end))

-- ---------- ciel de nuit et lune (remplace tout le ciel, ciel 3D de la map compris) ----------
local etoiles = {}
do
	local g = 0.417
	local function alea() g = (g * 9301 + 0.49297) % 1 return g end
	for i = 1, 420 do
		local a, h = alea() * math.pi * 2, 0.04 + 0.95 * alea() ^ 1.4
		local c = math.sqrt(1 - h * h)
		etoiles[i] = { d = Vector(math.cos(a) * c, math.sin(a) * c, h), t = 5 + 9 * alea() ^ 3, k = 70 + 150 * alea() }
	end
end
-- lune : disque détaillé (bord assombri, mers, cratères à lèvre claire)
local MERS = { { -0.34, 0.34, 0.24, 0.21, 1 }, { -0.04, 0.50, 0.17, 0.13, 0.85 }, { 0.26, 0.26, 0.19, 0.17, 1 }, { -0.50, -0.02, 0.14, 0.24, 0.7 },
	{ 0.46, 0.00, 0.12, 0.13, 0.8 }, { 0.30, -0.18, 0.11, 0.12, 0.6 }, { -0.16, 0.08, 0.17, 0.12, 0.65 }, { -0.30, -0.40, 0.12, 0.09, 0.55 } }
local CRATERES = { { 0.12, -0.62, 0.085 }, { -0.52, 0.18, 0.045 }, { 0.55, 0.38, 0.055 }, { 0.30, -0.48, 0.035 }, { -0.20, -0.68, 0.05 },
	{ 0.66, -0.25, 0.03 }, { -0.62, -0.38, 0.04 }, { 0.02, 0.72, 0.035 } }
-- bruit de valeur à quatre échelles : le grain de la surface, sans motif qui se répète à l'oeil
local function hasard(i, j) return (math.sin(i * 127.1 + j * 311.7) * 43758.5453) % 1 end
local function bruitLune(x, y)
	local i, j = math.floor(x), math.floor(y)
	local fx, fy = x - i, y - j
	fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
	return Lerp(fy, Lerp(fx, hasard(i, j), hasard(i + 1, j)), Lerp(fx, hasard(i, j + 1), hasard(i + 1, j + 1)))
end
local function grainLune(u, v)                  -- environ -0,5 à 0,5
	local s, a, f = 0, 0.5, 3.2
	for _ = 1, 4 do
		s = s + a * (bruitLune(u * f + 11.3, v * f + 4.7) - 0.5)
		a, f = a * 0.6, f * 2.15
	end
	return s
end
local PETITS = {}                               -- petits cratères, toujours aux mêmes places
for i = 1, 54 do
	local a, r = hasard(i, 1) * math.pi * 2, math.sqrt(hasard(i, 2)) * 0.94
	PETITS[i] = { math.cos(a) * r, math.sin(a) * r, 0.018 + 0.034 * hasard(i, 3) ^ 2 }
end
-- Peinte entre 60 et 205 : le rendu encre pousse le contraste, une lune plus claire devient un rond blanc.
local function teinteLune(u, v)                -- u, v dans le disque unité
	local r2 = u * u + v * v
	local g = grainLune(u, v)
	-- contour des mers déchiqueté par le grain
	local bu = u + 0.05 * math.sin(v * 11 + 2 * math.sin(u * 7)) + 0.2 * grainLune(v + 3.1, u)
	local bv = v + 0.05 * math.sin(u * 13 + 2 * math.sin(v * 9)) + 0.2 * grainLune(u + 7.9, v)
	local mer = 0
	for _, m in ipairs(MERS) do
		local d = ((bu - m[1]) / m[3]) ^ 2 + ((bv - m[2]) / m[4]) ^ 2
		mer = math.max(mer, m[5] * (1 - lisse(0.55, 1.35, d)))
	end
	local k = (0.77 - 0.17 * r2) * (1 - 0.4 * mer) + g * (0.3 - 0.12 * mer)
	for i, c in ipairs(CRATERES) do
		local d = math.sqrt((u - c[1]) ^ 2 + (v - c[2]) ^ 2) / c[3]
		if d < 1 then k = k * (0.8 + 0.2 * d) end
		k = k + 0.16 * math.exp(-((d - 1.05) / 0.2) ^ 2)
		if i == 1 and d > 1 and d < 7 then     -- grand cratère rayonnant
			k = k + 0.14 * math.max(0, math.sin(math.atan2(v - c[2], u - c[1]) * 13 + 3 * g)) ^ 5 * (1 - (d - 1) / 6)
		end
	end
	for _, c in ipairs(PETITS) do
		local du, dv = u - c[1], v - c[2]
		local q = du * du + dv * dv
		if q < 4 * c[3] * c[3] then               -- un côté de la lèvre éclairé, l'autre dans l'ombre
			local d = math.sqrt(q) / c[3]
			local jour = (-du * 0.6 + dv * 0.8) / math.max(math.sqrt(q), 0.0001)
			k = k + 0.15 * math.exp(-((d - 1) / 0.35) ^ 2) * jour - (d < 0.8 and 0.05 * jour or 0)
		end
	end
	k = k + 0.2 * lisse(0.86, 0.995, math.sqrt(r2))    -- le liseré clair du bord, comme un trait de plume
	k = math.Clamp(k, 0.26, 0.93)
	return 220 * k, 225 * k, 238 * k
end
local maillageLune = nil
local ANNEAUX, SECTEURS, RAYON_LUNE = 72, 220, 270
local function construireLune()                -- à plat : x vers la droite, y vers le haut
	local m = Mesh()
	mesh.Begin(m, MATERIAL_QUADS, ANNEAUX * SECTEURS)
	for i = 0, ANNEAUX - 1 do
		for j = 0, SECTEURS - 1 do
			local r0, r1 = i / ANNEAUX, (i + 1) / ANNEAUX
			local a0, a1 = j / SECTEURS * math.pi * 2, (j + 1) / SECTEURS * math.pi * 2
			for _, s in ipairs({ { r0, a0 }, { r1, a0 }, { r1, a1 }, { r0, a1 } }) do
				local u, v = math.cos(s[2]) * s[1], math.sin(s[2]) * s[1]
				local cr, cg, cb = teinteLune(u, v)
				mesh.Position(Vector(u * RAYON_LUNE, v * RAYON_LUNE, 0))
				mesh.Color(cr, cg, cb, 255)
				mesh.AdvanceVertex()
			end
		end
	end
	mesh.End()
	return m
end
local MAT_VOILE = Material("particle/particle_smokegrenade")

-- ---------- boîte hermétique (l'auteur, 30/11) : quatre murs et un plafond peints, aucune partie de la map visible ----------
-- Dans la zone de build du Hueco (8 094 x 8 293 x 1 945 u), repère au centre de la dalle.
local function plancheMur(liste, a, b, c, d, ca, cb, cc, cd)
	for _, s in ipairs({ { a, ca }, { b, cb }, { c, cc }, { d, cd } }) do liste[#liste + 1] = s end
end
-- les quatre côtés : point à l'abscisse t (0 à 1), en retrait de i vers l'intérieur
local function surMur(cote, t, i, z)
	local x, y = MUR_X - i, MUR_Y - i
	if cote == 1 then return Vector(-x + 2 * x * t, y, z) end        -- nord (lune)
	if cote == 2 then return Vector(x, y - 2 * y * t, z) end
	if cote == 3 then return Vector(x - 2 * x * t, -y, z) end
	return Vector(-x, -y + 2 * y * t, z)
end
local function couleurCiel(z)
	local k = lisse(40, 620, z)
	return Color(Lerp(k, HORIZON.r, NUIT.r), Lerp(k, HORIZON.g, NUIT.g), Lerp(k, HORIZON.b, NUIT.b))
end
-- v12 : la boîte est solide (4 murs et un plafond posés par le dupe) : les dunes sont peintes À PLAT sur leur face
-- intérieure, à quelques unités les unes des autres, pour que personne ne traverse une dune peinte en marchant.
-- L'angle restant continu d'un mur à l'autre, la ligne de crête tourne les coins sans rupture.
local function surRang(a, i)
	local c, s = math.cos(a), math.sin(a)
	local ex, ey = MUR_X - i, MUR_Y - i
	local r = math.min(ex / math.max(math.abs(c), 1e-6), ey / math.max(math.abs(s), 1e-6))
	return c * r, s * r
end
-- une famille de dunes : montée douce, retombée raide (profil dissymétrique, comme sculpté par le vent)
local function houle(u)
	local p = u - math.floor(u)
	if p < 0.7 then return lisse(0, 1, p / 0.7) ^ 1.35 end
	return 1 - lisse(0, 1, (p - 0.7) / 0.3)
end
-- crête d'un rang : trois familles de dunes de tailles différentes ; plus basse dans l'axe de la lune (angle 90°)
local function crete(a, R)
	local v = a / (math.pi * 2)
	local h = R.base + R.amp * (0.9 * houle(v * R.n + R.ph + 0.18 * math.sin(a * 5 + R.ph)) * (0.65 + 0.35 * math.sin(a * 3 + 2 * R.ph))
		+ 0.34 * houle(v * (R.n * 2 + 3) + 2 * R.ph) + 0.08 * math.sin(a * 41 + R.ph))
	local axe = math.abs(math.atan2(math.sin(a - math.pi / 2), math.cos(a - math.pi / 2)))
	return math.max(14, h * (0.45 + 0.55 * lisse(0.08, 0.7, axe)))
end
local maillageBoite = nil
local function construireBoite()
	local liste = {}
	local function quad(p1, p2, p3, p4, c1, c2, c3, c4) plancheMur(liste, p1, p2, p3, p4, c1, c2, c3, c4) end
	local N = 720
	local ZS = { -260, 40, 150, 260, 380, 500, 620, 1000, MUR_H }
	for cote = 1, 4 do
		for i = 0, 7 do
			local t0, t1 = i / 8, (i + 1) / 8
			for j = 1, #ZS - 1 do
				local z0, z1 = ZS[j], ZS[j + 1]
				quad(surMur(cote, t0, 0, z0), surMur(cote, t1, 0, z0), surMur(cote, t1, 0, z1), surMur(cote, t0, 0, z1),
					couleurCiel(z0), couleurCiel(z0), couleurCiel(z1), couleurCiel(z1))
			end
		end
	end
	local plafond = Color(NUIT.r, NUIT.g, NUIT.b)
	quad(Vector(-MUR_X, -MUR_Y, MUR_H), Vector(MUR_X, -MUR_Y, MUR_H), Vector(MUR_X, MUR_Y, MUR_H), Vector(-MUR_X, MUR_Y, MUR_H),
		plafond, plafond, plafond, plafond)
	-- trois rangs de dunes lointaines, du plus loin (pâle, haut) au plus proche (sombre, bas) : la parallaxe donne la profondeur
	-- gris proche du sable, plus pâle au loin ; chaque colonne a un versant éclairé et un versant à l'ombre
	local RANGS = { { i = 2, base = 150, amp = 135, n = 11, ph = 0.7, clair = { 52, 55, 66 }, ombre = { 31, 33, 41 } },
		{ i = 5, base = 82, amp = 108, n = 14, ph = 2.9, clair = { 66, 68, 79 }, ombre = { 28, 29, 36 } },
		{ i = 8, base = 34, amp = 76, n = 17, ph = 5.1, clair = { 84, 86, 98 }, ombre = { 26, 27, 34 } } }
	local pied = Color(HORIZON.r, HORIZON.g, HORIZON.b)
	local function melange(a, b, k) return Color(Lerp(k, a[1], b[1]), Lerp(k, a[2], b[2]), Lerp(k, a[3], b[3])) end
	for _, R in ipairs(RANGS) do
		local function colonne(n)
			local a = n / N * math.pi * 2
			local h = crete(a, R)
			local pente = (crete(a + 0.012, R) - crete(a - 0.012, R)) / 0.024
			local versLune = math.cos(a) >= 0 and 1 or -1            -- sens dans lequel l'angle s'approche de la lune
			local face = lisse(-260, 260, -pente * versLune)           -- 0 : versant à l'ombre ; 1 : versant éclairé
			local x, y = surRang(a, R.i)
			local grain = 1 + 0.05 * math.sin(a * 173 + R.ph) * math.sin(a * 59)
			local haut = melange(R.ombre, R.clair, face)
			haut = Color(haut.r * grain, haut.g * grain, haut.b * grain)
			local milieu = melange(R.ombre, R.clair, face * 0.45)
			-- l'arête de partage entre les deux versants descend en biais sous la crête
			-- v17 : le sommet se dissout dans le ciel noir (transparent au fil de la crête) : plus de carte découpée vue de près
			local voile = Color(haut.r, haut.g, haut.b, 0)
			return { Vector(x, y, h), Vector(x, y, h * 0.68), Vector(x, y, h * (0.30 + 0.26 * face)), Vector(x, y, h * 0.1 - 6),
				Vector(x, y, -260) }, { voile, haut, milieu, pied, pied }
		end
		local p0, c0 = colonne(0)
		for n = 1, N do
			local p1, c1 = colonne(n)
			for j = 1, 4 do quad(p0[j + 1], p1[j + 1], p1[j], p0[j], c0[j + 1], c1[j + 1], c1[j], c0[j]) end
			p0, c0 = p1, c1
		end
	end
	local m = Mesh()
	mesh.Begin(m, MATERIAL_QUADS, #liste / 4)
	for _, s in ipairs(liste) do
		mesh.Position(versMonde(s[1].x, s[1].y, s[1].z))
		mesh.Color(s[2].r, s[2].g, s[2].b, s[2].a or 255)
		mesh.AdvanceVertex()
	end
	mesh.End()
	return m
end
-- distance de l'oeil au mur (ou au plafond) le long d'une direction, dans le repère de la dalle
local function distanceMur(o, d)
	local t = 1e9
	if d.x > 0.001 then t = math.min(t, (MUR_X - 3 - o.x) / d.x) elseif d.x < -0.001 then t = math.min(t, (-MUR_X + 3 - o.x) / d.x) end
	if d.y > 0.001 then t = math.min(t, (MUR_Y - 3 - o.y) / d.y) elseif d.y < -0.001 then t = math.min(t, (-MUR_Y + 3 - o.y) / d.y) end
	if d.z > 0.001 then t = math.min(t, (MUR_H - o.z) / d.z) end
	return math.max(t, 200)
end

-- v12 : le halo est un éventail dont chaque sommet est posé sur la paroi dans sa direction. Il épouse murs, coins et
-- plafond et s'éteint à zéro : aucun bord visible (les carrés des sprites étaient tranchés par le mur).
local MAT_HALO = CreateMaterial("varen_p1_halo", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$additive"] = 1, ["$nocull"] = 1 })
local ANNEAUX_HALO, SECTEURS_HALO, RAYON_HALO = 16, 48, 0.62      -- rayon en radians environ (disque de lune : 0,142)
local function eclatHalo(r)                  -- r : écart angulaire au centre de la lune
	local dehors = math.Clamp((r - 0.13) / (RAYON_HALO - 0.13), 0, 1)
	return 0.55 * (1 - dehors) ^ 5 + 0.45 * (1 - dehors) ^ 2
end
local function dessinerHalo(posDevant, dirLune, force)
	local cote = dirLune:Cross(Vector(0, 0, 1)):GetNormalized()
	local dessus = cote:Cross(dirLune):GetNormalized()
	local function point(i, j)
		local r, a = RAYON_HALO * i / ANNEAUX_HALO, j / SECTEURS_HALO * math.pi * 2
		local d = (dirLune + (cote * math.cos(a) + dessus * math.sin(a)) * math.tan(r)):GetNormalized()
		return (posDevant(d, 0.975)), eclatHalo(r)
	end
	render.SetMaterial(MAT_HALO)
	mesh.Begin(MATERIAL_QUADS, ANNEAUX_HALO * SECTEURS_HALO)
	for i = 0, ANNEAUX_HALO - 1 do
		for j = 0, SECTEURS_HALO - 1 do
			for _, s in ipairs({ { i, j }, { i + 1, j }, { i + 1, j + 1 }, { i, j + 1 } }) do
				local p, k = point(s[1], s[2])
				mesh.Position(p)
				mesh.TexCoord(0, 0.5, 0.5)
				mesh.Color(math.min(255, 78 * k * force), math.min(255, 92 * k * force), math.min(255, 126 * k * force), 255)
				mesh.AdvanceVertex()
			end
		end
	end
	mesh.End()
end

-- la boîte puis le ciel : tout est dessiné après le monde, devant lui, et ne dépend d'aucun ciel de map.
-- Lune et étoiles restent à direction et taille apparente fixes : on les pose juste devant le mur, le long du regard.
local function dessinerCiel()
	local o = ancre:WorldToLocal(EyePos())
	local function posDevant(d, part)          -- d : direction dans le repère de la dalle
		local t = distanceMur(o, d) * part
		return ancre:LocalToWorld(o + d * t), t
	end
	render.SetMaterial(LUEUR)
	for _, e in ipairs(etoiles) do
		local p, t = posDevant(e.d, 0.998)      -- derrière les rangs de dunes peints
		local taille = e.t * t / 1500
		render.DrawSprite(p, taille, taille, Color(e.k, e.k, e.k + 20))
	end
	-- la lune du scénario (varen_scene_cl.lua) : plus grosse, plus basse, voilée ou blanche selon la séquence
	local grosseur, bas, voile, blanc = 1, 0, 0, 0
	if VarenScene then grosseur, bas, voile, blanc = VarenScene.lune() end
	local dirLune = Vector(LUNE_DIR.x, LUNE_DIR.y, LUNE_DIR.z - bas):GetNormalized()
	local c, t = posDevant(dirLune, 0.962)    -- marge : le bas du disque ne doit pas passer derrière le mur
	local sousPlafond = (MUR_H - 20 - o.z) / (dirLune.z + 0.16 * grosseur)   -- ni le haut du disque à travers le plafond
	if t > sousPlafond then t = sousPlafond c = ancre:LocalToWorld(o + dirLune * t) end
	local ech = t / 1900 * grosseur            -- même taille apparente partout dans la boîte
	local dir = (c - EyePos()):GetNormalized()
	dessinerHalo(posDevant, dirLune, (1 - 0.7 * voile) * (1 + 1.5 * blanc))
	local droite = dir:Angle():Right()
	local haut = dir:Angle():Up()
	if not maillageLune then maillageLune = construireLune() end
	local repere = Matrix()
	repere:SetForward(droite * ech) repere:SetRight(-haut * ech) repere:SetUp(-dir * ech)
	repere:SetTranslation(c)
	render.SetColorMaterial()
	cam.PushModelMatrix(repere)
	maillageLune:Draw()
	cam.PopModelMatrix()
	render.SetMaterial(MAT_VOILE)
	local temps = CurTime()
	for i = 1, 7 do
		local x = ((temps * (3 + i) + i * 263) % 1500) - 750
		local z = -250 + i * 34 + 30 * math.sin(i * 2.4)
		local bordure = 1 - lisse(500, 750, math.abs(x))
		render.DrawQuadEasy(c - dir * (40 * ech) + droite * (x * ech) + haut * (z * ech), -dir, 620 * ech, 70 * ech, Color(20, 24, 36, 115 * bordure), 180)
	end
	-- voile, blancheur et souvenirs se peignent sur le disque : centre, axes à l'écran et rayon dans le monde
	hook.Run("VarenLuneDessinee", c - dir * (3 * ech), droite, haut, dir, RAYON_LUNE * ech)
end
hook.Add("PostDrawOpaqueRenderables", "varen_p1_boite", garde("boite", function(prof, ciel)
	if prof or ciel or not dedans() then return end
	local nouvelle = tostring(ancre:GetPos()) .. tostring(ancre:GetAngles())
	if not maillageBoite or maillageBoite.cle ~= nouvelle then
		if maillageBoite then maillageBoite.m:Destroy() end
		local debut = SysTime()
		maillageBoite = { cle = nouvelle, m = construireBoite() }
		print(string.format("[varen_decor] boîte construite en %.0f ms", (SysTime() - debut) * 1000))
	end
	render.FogMode(MATERIAL_FOG_NONE)
	render.SetColorMaterial()
	render.CullMode(MATERIAL_CULLMODE_NONE)
	render.OverrideDepthEnable(true, true)      -- les murs écrivent la profondeur : rien de la map au travers
	maillageBoite.m:Draw()
	render.OverrideDepthEnable(false, false)
	render.OverrideDepthEnable(true, false)     -- le ciel se teste contre la scène sans rien masquer
	dessinerCiel()
	render.OverrideDepthEnable(false, false)
	render.CullMode(MATERIAL_CULLMODE_CCW)
end))
hook.Add("PreDrawSkyBox", "varen_p1_ciel", garde("ciel", function()
	if not dedans() then return end
	render.Clear(NUIT.r, NUIT.g, NUIT.b, 255, false, false)
	return true
end))
hook.Add("SetupWorldFog", "varen_p1_brouillard", garde("brouillard", function()
	if not dedans() then return end
	render.FogMode(MATERIAL_FOG_LINEAR)
	render.FogStart(1500) render.FogEnd(3900) render.FogMaxDensity(0.98)
	render.FogColor(HORIZON.r, HORIZON.g, HORIZON.b)
	return true
end))

-- ---------- props de la boîte rééclairés par la lune ----------
local FACES = { { BOX_FRONT, Vector(1, 0, 0) }, { BOX_BACK, Vector(-1, 0, 0) }, { BOX_RIGHT, Vector(0, -1, 0) },
	{ BOX_LEFT, Vector(0, 1, 0) }, { BOX_TOP, Vector(0, 0, 1) }, { BOX_BOTTOM, Vector(0, 0, -1) } }
-- v12 : la dalle et le sable posés sont entièrement recouverts par le script : les dessiner aussi faisait des bandes
-- droites en plongée (deux surfaces à moins d'une unité, que la profondeur ne sépare plus de loin).
local function surfaceRecouverte(e)
	if e == ancre then return true end
	local c = e:GetColor()
	return string.lower(e:GetModel() or "") == "models/hunter/plates/plate32x32.mdl"
		and math.abs(c.r - 87) <= 1 and math.abs(c.g - 86) <= 1 and math.abs(c.b - 93) <= 1
end
local function dessinNuit(self)
	if not dedans() then self:DrawModel() return end
	if self.varen_bord and meshes and not pannes.surfaces then return end
	local lune = ancre:LocalToWorldAngles(LUNE_DIR:Angle()):Forward()
	lune = (lune + Vector(0, 0, 0.55)):GetNormalized()
	render.SuppressEngineLighting(true)
	render.ResetModelLighting(0.07, 0.075, 0.10)
	for _, f in ipairs(FACES) do
		local l = math.max(lune:Dot(f[2]), 0)
		render.SetModelLighting(f[1], 0.07 + 0.55 * l, 0.075 + 0.58 * l, 0.10 + 0.70 * l)
	end
	self:DrawModel()
	render.SuppressEngineLighting(false)
end
local eclaires, prochainTour = {}, 0
local function eteindre()
	for e in pairs(eclaires) do if IsValid(e) then e.RenderOverride = nil end eclaires[e] = nil end
end
hook.Add("Think", "varen_p1_eclairer", garde("eclairage", function()
	if CurTime() < prochainTour then return end
	prochainTour = CurTime() + 1
	if not etat.allume or not majAncre() then eteindre() return end
	for _, e in ipairs(ents.FindByClass("prop_physics")) do
		if IsValid(e) and not eclaires[e] and dansBoite(e:GetPos()) then
			e.RenderOverride = dessinNuit
			e.varen_bord = pieceDuBord(e) or surfaceRecouverte(e)    -- remplacé par le script : on ne le dessine pas
			if e.varen_bord then e:DrawShadow(false) end
			eclaires[e] = true
		end
	end
end))

concommand.Add("varen_decor", function(_, _, args)
	etat.allume = tonumber(args[1] or "") == 1
	if not etat.allume then eteindre() detruire() cle, construction = nil, nil end
	pannes = {}
	print("[varen_decor] décor : " .. tostring(etat.allume))
end)
concommand.Add("varen_diag", function()
	if not majAncre() then
		print("[varen_decor] aucun build, rien d'actif : surfaces " .. tostring(meshes and #meshes) .. ", boîte "
			.. tostring(maillageBoite ~= nil) .. ", props rééclairés " .. table.Count(eclaires))
		return
	end
	if meshes and IsValid(ancre) then mesurerBord() end
	print("[varen_decor] repère " .. tostring(ancre) .. ", surfaces " .. tostring(meshes and #meshes) .. ", appels de dessin " .. appels)
end)

-- porte pour les effets du sol (varen_p1_lignes.lua) : le repère, seulement quand la caméra est dans la boîte allumée
VarenP1 = { repere = function() if dedans() then return ancre end end,
	relief = function() return meshes and { sable = hSable, bord = distanceBord, rocs = ROCS, pierres = PIERRES_POSEES, demiX = DEMI_X, demiY = DEMI_Y } end,
	effacer = function()                      -- effacement total : plus rien chez ce joueur ; un recollage rallume tout
		eteindre() detruire()
		if maillageBoite then maillageBoite.m:Destroy() maillageBoite = nil end
		cle, construction, ancre = nil, nil, nil
		prochaine = CurTime() + 2             -- le retrait des props est différé : ne pas reprendre le repère mourant
		print("[varen_decor] décor effacé")
	end }
print("[varen_decor] chargé v17")
