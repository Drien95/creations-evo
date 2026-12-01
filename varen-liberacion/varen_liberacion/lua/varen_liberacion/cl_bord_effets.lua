-- Liberación de Varen, P4 : sable soufflé sur les crêtes de l'anneau et brume rase à son pied. Client seulement, 0 prop.
--   soufflé : lambeaux au fil des crêtes, même texture de grains que le voile de la dune du Hollow (qui défile)
--   brume   : rideaux bas en lumière ajoutée (jamais de noir), éteints en haut et en bas, qui respirent lentement
-- Maillages figés : rien n'est simulé. Console : varen_bord_effets <0|1>   varen_bord_effets_diag

local VERSION = 4
local F = VarenP4.forme
local VENT_X, VENT_Y = 0.94, 0.34
local COUCHES, PAR_COUCHE, TRONCONS = 4, 30, 7
local BRUMES = { { t = 0.04, haut = 90, force = 0.8 }, { t = 0.22, haut = 140, force = 0.6 } }
local PAS_BRUME = 240                          -- colonnes du tour
local TEINTE_BRUME = { 62, 70, 96 }

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function alea(i, k)                      -- suite fixe : le même lambeau chez tous
	local v = math.sin(i * 127.1 + k * 311.7) * 43758.5453
	return v - math.floor(v)
end

-- position t de la crête à l'azimut a, et sa hauteur
local function crete(a)
	local meilleur, haut = 0.6, 0
	for j = 6, 19 do
		local _, _, z = F.point(F.CHOIX, a, j / 20)
		if z > haut then meilleur, haut = j / 20, z end
	end
	return meilleur, haut
end

local function sommet(p, u, v, r, g, b, a)
	mesh.Position(p)
	mesh.TexCoord(0, u, v)
	mesh.Color(r, g, b, a)
	mesh.AdvanceVertex()
end

local function lambeau(L)
	local sens = (-math.sin(L.a) * VENT_X + math.cos(L.a) * VENT_Y) >= 0 and 1 or -1      -- le sable file sous le vent
	local function noeud(k)
		local p = k / TRONCONS
		local a = L.a + sens * L.long / 3300 * p
		local t = crete(a)
		local x, y, z = F.point(F.CHOIX, a, t)
		local base = Vector(x + VENT_X * 14 * p, y + VENT_Y * 14 * p, F.H_BASE + z + 0.5 + L.monte * math.sin(p * math.pi * 0.75))
		return base, 3 + L.large * p, 235 * lisse(0, 0.14, p) * (1 - p) ^ 1.2, L.u + p * L.long / 300
	end
	for k = 0, TRONCONS - 1 do
		local a, al, aa, au = noeud(k)
		local b, bl, ba, bu = noeud(k + 1)
		sommet(a - Vector(0, 0, al * 0.55), au, 0, 176, 182, 206, aa)
		sommet(b - Vector(0, 0, bl * 0.55), bu, 0, 176, 182, 206, ba)
		sommet(b + Vector(0, 0, bl * 0.45), bu, 1, 176, 182, 206, ba)
		sommet(a + Vector(0, 0, al * 0.45), au, 1, 176, 182, 206, aa)
	end
end

local function construireSouffle()
	local couches, i = {}, 0
	for c = 1, COUCHES do
		local liste = {}
		while #liste < PAR_COUCHE and i < 3000 do
			i = i + 1
			local a = alea(i, 1) * math.pi * 2
			local _, haut = crete(a)
			if haut > 70 and alea(i, 2) < haut / 280 then
				liste[#liste + 1] = { a = a, long = 230 + 300 * alea(i, 3), large = 28 + 44 * alea(i, 4),
					monte = 3 + 14 * alea(i, 5) ^ 1.5, u = alea(i, 6) }
			end
		end
		local m = Mesh()
		mesh.Begin(m, MATERIAL_QUADS, #liste * TRONCONS)
		for _, L in ipairs(liste) do lambeau(L) end
		mesh.End()
		couches[c] = m
	end
	return couches
end

-- un rideau : trois lignes (pied éteint, cœur, haut éteint), l'intensité varie autour du tour
local function construireBrume(B, rang)
	local m = Mesh()
	mesh.Begin(m, MATERIAL_QUADS, PAS_BRUME * 2)
	local function colonne(n)
		local a = n / PAS_BRUME * math.pi * 2
		local x, y, z = F.point(F.CHOIX, a, B.t)
		local sol = F.H_BASE + z + 4
		local k = B.force * math.max(0, 0.55 + 0.45 * math.sin(a * 7 + rang * 2.1) * math.sin(a * 3 + 0.8))
			* lisse(0.45, 1.0, math.abs(math.atan2(math.sin(a - math.pi / 2), math.cos(a - math.pi / 2))))
		return { Vector(x, y, sol - 6), Vector(x, y, sol + B.haut * 0.3), Vector(x, y, sol + B.haut) }, { 0, k, 0 }
	end
	local p0, k0 = colonne(0)
	for n = 1, PAS_BRUME do
		local p1, k1 = colonne(n)
		for j = 1, 2 do
			for _, s in ipairs({ { p0[j], k0[j] }, { p1[j], k1[j] }, { p1[j + 1], k1[j + 1] }, { p0[j + 1], k0[j + 1] } }) do
				sommet(s[1], 0.5, 0.5, TEINTE_BRUME[1] * s[2], TEINTE_BRUME[2] * s[2], TEINTE_BRUME[3] * s[2], 255)
			end
		end
		p0, k0 = p1, k1
	end
	mesh.End()
	return m
end

local MAT_BRUME = CreateMaterial("varen_p4_brume", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$additive"] = 1, ["$nocull"] = 1 })
local MAT_SOUFFLE = nil
local function matSouffle()                    -- même image de grains que le voile de la dune, avec son propre défilement
	if MAT_SOUFFLE then return MAT_SOUFFLE end
	local source = VarenP2.filet
	if not source then return nil end
	MAT_SOUFFLE = CreateMaterial("varen_p4_souffle", "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$translucent"] = 1, ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$nocull"] = 1 })
	MAT_SOUFFLE:SetTexture("$basetexture", source:GetTexture("$basetexture"))
	return MAT_SOUFFLE
end

local souffle, brumes, allume, panne = nil, nil, true, false
local mesure = { images = 0, ms = 0 }
local matrice, defile, decale = Matrix(), Matrix(), Vector()

local function dessiner(prof, ciel)
	if prof or ciel or not allume or not VarenP1 then return end
	local ancre = VarenP1.repere()
	if not IsValid(ancre) then return end
	if not brumes then
		local debut = SysTime()
		brumes = {}
		for rang, B in ipairs(BRUMES) do brumes[rang] = construireBrume(B, rang) end
		souffle = construireSouffle()
		print(string.format("[varen_bord_effets] v%d construits en %.0f ms", VERSION, (SysTime() - debut) * 1000))
	end
	local debut, t = SysTime(), CurTime()
	matrice:Identity()
	matrice:SetTranslation(ancre:GetPos())
	matrice:SetAngles(ancre:GetAngles())
	render.FogMode(MATERIAL_FOG_NONE)
	cam.PushModelMatrix(matrice)
	render.OverrideDepthEnable(true, false)    -- se cache derrière le décor sans rien masquer
	render.SetMaterial(MAT_BRUME)
	for _, m in ipairs(brumes) do m:Draw() end
	local mat = matSouffle()
	if mat then
		render.SetMaterial(mat)
		for c, m in ipairs(souffle) do
			mat:SetFloat("$alpha", math.max(0, 0.6 + 0.4 * math.sin(t * 0.55 + c * 1.9) * math.sin(t * 0.19 + c)))
			decale:SetUnpacked((-t * (0.3 + 0.05 * c)) % 1, 0, 0)
			defile:Identity()
			defile:SetTranslation(decale)
			mat:SetMatrix("$basetexturetransform", defile)
			m:Draw()
		end
	end
	render.OverrideDepthEnable(false, false)
	cam.PopModelMatrix()
	mesure.images, mesure.ms = mesure.images + 1, mesure.ms + (SysTime() - debut) * 1000
end

hook.Add("PostDrawTranslucentRenderables", "varen_p4_effets", function(prof, ciel)
	if panne then return end
	local ok, err = pcall(dessiner, prof, ciel)
	if not ok then
		panne = true
		print("[varen_bord_effets] arrêtés après une erreur : " .. tostring(err))
	end
end)

concommand.Add("varen_bord_effets", function(_, _, args)
	local n = tonumber(args[1] or "")
	if n ~= 0 and n ~= 1 then print("varen_bord_effets <0|1>") return end
	allume, panne = n == 1, false
end)
concommand.Add("varen_bord_effets_diag", function()
	print(string.format("[varen_bord_effets] v%d %s, grains %s, dessin %.3f ms par image (%d images)", VERSION,
		panne and "en panne" or (allume and "allumés" or "éteints"), VarenP2.filet and "trouvés" or "ABSENTS",
		mesure.ms / math.max(1, mesure.images), mesure.images))
	mesure.images, mesure.ms = 0, 0
end)
