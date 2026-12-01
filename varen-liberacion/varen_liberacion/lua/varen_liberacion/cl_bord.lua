-- Liberación de Varen, P4 : surface dessinée des dunes et rochers de bord. Client seulement, 0 prop.
-- Forme : varen_p4_forme.lua (commune avec la collision). Même sable et même roche que la Dalle.
-- Console : varen_bord <0|1|2|3>   varen_bord_diag

local F = VarenP4.forme
local VERSION = 2
local COLS, RANGS = 420, 22
local QUADS_PAR_LOT = 3900
local ECHELLE_SABLE, ECHELLE_ROC = 384, 260
local MUR_X, MUR_Y = 3920, 3960
local HORIZON = { 22, 23, 30 }              -- couleur du pied du ciel peint (décor de la Dalle)
local LUMIERE_FLANC = Vector(-0.55, 0.22, 0.8):GetNormalized()

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
-- mêmes bruit, lumière, rides et fondu que le décor de la Dalle (raccord du pied sans changement de ton)
local function bruit(x, y)
	return 0.5 * math.sin(x / 233 + 1.7 * math.sin(y / 311)) + 0.3 * math.sin(y / 127 + 2.1 * math.sin(x / 173 + 0.8))
		+ 0.2 * math.sin((x + y) / 71 + 1.3 * math.sin((x - y) / 97))
end
local function lumiere(x, y)
	local d = math.sqrt(x * x + y * y)
	local k = 0.78 + 0.22 * lisse(-1900, 1900, y) + 0.18 * math.exp(-(d / 700) ^ 2)
	return k * (1 - 0.75 * lisse(2100, 3900, d))
end
local function rideSable(x, y)
	local u = (x * 0.82 + y * 0.57) / 32 + 1.5 * math.sin(y / 190 + 0.7 * math.sin(x / 260))
	local f = math.sin(u) + 0.35 * math.sin(2 * u)
	return f * math.max(0, math.min(1, 0.55 + bruit(x * 0.9, y * 0.9)))
end
local function fonduBoite(x, y)
	return lisse(0.76, 0.93, ((math.abs(x) / MUR_X) ^ 5 + (math.abs(y) / MUR_Y) ^ 5) ^ 0.2)
end

-- au-dessus du sable plat, l'anneau a sa propre lumière : un gris de lointain (comme le premier rang peint) au lieu du
-- fondu au noir de la Dalle ; seul le dernier pas avant le mur s'éteint
local function loinBord(x, y)
	return lisse(0.93, 1.0, ((math.abs(x) / MUR_X) ^ 5 + (math.abs(y) / MUR_Y) ^ 5) ^ 0.2)
end
local function lumiereBord(x, y) return math.max(lumiere(x, y), 0.66) end

-- relief d'un nœud : mêmes gains que la dune du Hollow, plus un liseré de contre-jour sur les crêtes
local function noeud(n, a, t)
	local x, y, z = F.point(n, a, t)
	local function s(px, py) return F.surface(n, px, py) or F.H_BASE end
	local gx = (s(x + 10, y) - s(x - 10, y)) / 20
	local gy = (s(x, y + 10) - s(x, y - 10)) / 20
	local nl = Vector(-gx, -gy, 1)
	nl:Normalize()
	local relief = math.Clamp(1 + 1.15 * (nl:Dot(LUMIERE_FLANC) - LUMIERE_FLANC.z), 0.42, 1.34)
	local creux = lisse(2, 40, z)                              -- au pied, le sable plat de la Dalle sans aucun écart
	local haut = lisse(2, 70, z)
	local lum = Lerp(haut, lumiere(x, y), lumiereBord(x, y))
	local f = Lerp(haut, fonduBoite(x, y), loinBord(x, y))
	local k = lum * (1 + 0.08 * bruit(x * 2.3, y * 2.3) + 0.15 * rideSable(x, y)) * Lerp(creux, 1, relief)
	-- la crête haute prend un filet de lune : c'est elle qui se découpe sur le ciel peint
	local _, _, avant = F.point(n, a, t - 0.045)
	local _, _, apres = F.point(n, a, t + 0.045)
	if z > 40 and z >= avant and z >= apres then k = k * 1.28 end
	return { x = x, y = y, z = F.H_BASE + z, k = k * (1 - 0.8 * f), f = f,
		u = (x * 0.932 - y * 0.362) / ECHELLE_SABLE, v = (x * 0.362 + y * 0.932) / ECHELLE_SABLE }
end

local MAT = nil
local function materiaux()
	if MAT then return MAT end
	local function creer(nom, tex, extra)
		local params = { ["$basetexture"] = tex, ["$vertexcolor"] = 1, ["$nocull"] = 1 }
		for k, v in pairs(extra or {}) do params[k] = v end
		return CreateMaterial("varen_p4_" .. nom, "UnlitGeneric", params)
	end
	local VOILE = { ["$translucent"] = 1, ["$vertexalpha"] = 1, ["$decal"] = 1 }
	MAT = {
		sable = creer("sable", "nature/sandfloor009a"),
		voile = creer("voile", "vgui/white", VOILE),
		roc = creer("roc", "nature/rockfloor005a"),
	}
	return MAT
end

local function maillage(nb, ecrire)           -- nb primitives par lots ; ecrire(i) pose les sommets de la primitive i
	local liste = {}
	for debut = 1, nb, QUADS_PAR_LOT do
		local lot = math.min(QUADS_PAR_LOT, nb - debut + 1)
		local m = Mesh()
		mesh.Begin(m, MATERIAL_QUADS, lot)
		for i = debut, debut + lot - 1 do ecrire(i) end
		mesh.End()
		liste[#liste + 1] = m
	end
	return liste
end
local function sommet(p, u, v, r, g, b, a)
	mesh.Position(p)
	mesh.TexCoord(0, u, v)
	mesh.Color(math.Clamp(r, 0, 255), math.Clamp(g, 0, 255), math.Clamp(b, 0, 255), a)
	mesh.AdvanceVertex()
end

local function construireSable(n)
	local grille = {}
	for i = 0, COLS do
		grille[i] = {}
		for j = 0, RANGS do grille[i][j] = noeud(n, i / COLS * math.pi * 2, j / RANGS) end
	end
	local quads = {}
	for i = 0, COLS - 1 do
		for j = 0, RANGS - 1 do
			local q = { grille[i][j], grille[i + 1][j], grille[i + 1][j + 1], grille[i][j + 1] }
			if math.max(q[1].z, q[2].z, q[3].z, q[4].z) > F.H_BASE + 3 then quads[#quads + 1] = q end
		end
	end
	local sable = maillage(#quads, function(i)
		for _, s in ipairs(quads[i]) do sommet(Vector(s.x, s.y, s.z), s.u, s.v, 172 * s.k, 173 * s.k, 188 * s.k, 255) end
	end)
	local voile = maillage(#quads, function(i)
		for _, s in ipairs(quads[i]) do
			local k, f = s.k, s.f
			sommet(Vector(s.x, s.y, s.z + 0.35), s.u, s.v, Lerp(f, 142 * k, HORIZON[1]), Lerp(f, 145 * k, HORIZON[2]),
				Lerp(f, 162 * k, HORIZON[3]), Lerp(f, 118, 255))
		end
	end)
	return sable, voile, #quads
end

local function construireRochers(n)
	local faces = F.rochers(n).faces
	local function passe(teinte, alpha, ecart)
		return maillage(#faces, function(i)
			local f = faces[i]
			local plat = math.abs(f.n.z) > 0.7
			for j = 1, 4 do
				local p = f[j] or f[3]                         -- un triangle est un quad au dernier point répété
				local u, v = p.x / ECHELLE_ROC, p.y / ECHELLE_ROC
				if not plat then
					u = (math.abs(f.n.x) > math.abs(f.n.y) and p.y or p.x) / ECHELLE_ROC
					v = -p.z / ECHELLE_ROC
				end
				local loin = 0.8 * loinBord(p.x, p.y)
				local k = f.k * lumiereBord(p.x, p.y) * (0.66 + 0.34 * lisse(-4, 50, p.z))
				sommet(p + f.n * ecart, u, v, Lerp(loin, teinte[1] * k, HORIZON[1]), Lerp(loin, teinte[2] * k, HORIZON[2]),
					Lerp(loin, teinte[3] * k, HORIZON[3]), alpha)
			end
		end)
	end
	return passe({ 176, 178, 198 }, 255, 0), passe({ 88, 92, 108 }, 138, 0.25), #faces
end

local choix, maillages, mini, maxi = F.CHOIX, nil, nil, nil
local panne = false
local mesure = { images = 0, ms = 0 }
local function detruire()
	for _, c in ipairs(maillages or {}) do
		for _, m in ipairs(c.parts) do m:Destroy() end
	end
	maillages = nil
end

local function construire()
	local debut = SysTime()
	local sable, voile, nb = construireSable(choix)
	local roc, voileRoc, faces = construireRochers(choix)
	mini, maxi = Vector(-MUR_X, -MUR_Y, -20), Vector(MUR_X, MUR_Y, 700)
	print(string.format("[varen_bord] v" .. VERSION .. " silhouette %d : %d quads de sable, %d faces de roche, %.0f ms",
		choix, nb, faces, (SysTime() - debut) * 1000))
	return { { mat = "sable", parts = sable }, { mat = "voile", parts = voile }, { mat = "roc", parts = roc }, { mat = "voile", parts = voileRoc } }
end

local matrice = Matrix()
local function dessiner(prof, ciel)
	if prof or ciel or choix == 0 or not VarenP1 then return end
	local ancre = VarenP1.repere()
	if not IsValid(ancre) then return end
	if not maillages then maillages = construire() end
	local debut = SysTime()
	local M = materiaux()
	matrice:Identity()
	matrice:SetTranslation(ancre:GetPos())
	matrice:SetAngles(ancre:GetAngles())
	render.FogMode(MATERIAL_FOG_NONE)
	cam.PushModelMatrix(matrice)
	for _, c in ipairs(maillages) do
		render.SetMaterial(M[c.mat])
		for _, m in ipairs(c.parts) do m:Draw() end
	end
	cam.PopModelMatrix()
	mesure.images, mesure.ms = mesure.images + 1, mesure.ms + (SysTime() - debut) * 1000
end

hook.Add("PostDrawOpaqueRenderables", "varen_p4_bord", function(prof, ciel)
	if panne then return end
	local ok, err = pcall(dessiner, prof, ciel)
	if not ok then
		panne = true
		print("[varen_bord] arrêté après une erreur : " .. tostring(err))
	end
end)

concommand.Add("varen_bord", function(_, _, args)
	local n = tonumber(args[1] or "")
	if n ~= 0 and n ~= 1 and n ~= 2 and n ~= 3 then print("varen_bord <0|1|2|3>") return end
	choix, panne = n, false
	detruire()
end)
concommand.Add("varen_bord_diag", function()
	print(string.format("[varen_bord] silhouette %d, %s, entités sable %d et roche %d, dessin %.3f ms par image (%d images)",
		choix, panne and "en panne" or "dessin actif", #ents.FindByClass("varen_bord"), #ents.FindByClass("varen_roche"),
		mesure.ms / math.max(1, mesure.images), mesure.images))
	mesure.images, mesure.ms = 0, 0
end)
