-- Liberación de Varen, P2 : surface dessinée de la Dune du Hollow. Client seulement, 0 prop.
-- Même texture, mêmes teintes et même voile que le sable de la Dalle. Forme : varen_p2_forme.lua (commune avec la coque).
-- Le sable « respire » à peine (matrice sur le dessin, 0 au pied) : la collision ne bouge pas.
-- Tout est relatif au repère donné par le décor (VarenP1.repere). Console : varen_dune <0|1>   varen_dune_diag

local F = VarenP2.forme
local COLS, RANGS_AV, RANGS_AR = 128, 44, 26
local COLS_PAR_LOT = 56                     -- 3 920 quads par maillage au plus
local SOUFFLE, PERIODE = 0.0045, 11         -- 2 u à la crête, un cycle en 11 s

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
-- mêmes bruit et lumière que le décor P1 (raccord du pied sans changement de ton)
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

local LUMIERE_FLANC = Vector(-0.55, 0.22, 0.8):GetNormalized()
local function couleurs(x, s)
	local point = F.point
	local px, py, z, hc = point(x, s)
	-- normale par différences finies sur les deux paramètres
	local ax, ay, az = point(x + 6, s)
	local bx, by, bz = point(x - 6, s)
	local cx, cy, cz = point(x, math.min(1, s + 0.02))
	local dx, dy, dz = point(x, math.max(-1, s - 0.02))
	local n = Vector(ax - bx, ay - by, az - bz):Cross(Vector(cx - dx, cy - dy, cz - dz))
	if n:LengthSqr() < 1e-6 then n = Vector(0, 0, 1) end
	n:Normalize()
	if n.z < 0 then n = -n end
	local relief = math.Clamp(1 + 1.15 * (n:Dot(LUMIERE_FLANC) - LUMIERE_FLANC.z), 0.42, 1.34)
	local rides = 0.13 * rideSable(px, py) * (1 - 0.6 * lisse(0.6, 1, 1 - math.abs(s)))
	local k = lumiere(px, py) * (1 + 0.08 * bruit(px * 2.3, py * 2.3) + rides) * relief
	-- liseré de contre-jour : la lune est derrière, la crête s'éclaire sur quelques unités
	local lisere = math.exp(-(s / 0.035) ^ 2) * lisse(40, 260, hc)
	k = k + 0.55 * lisere
	return px, py, z, k
end

local maillages, cle, allumee = nil, nil, true
local panne = false
local mesure = { images = 0, ms = 0 }

local function detruire()
	for _, c in ipairs(maillages or {}) do c.m:Destroy() end
	maillages = nil
end

-- les sommets sont écrits depuis H_BASE (z = 0 au pied) : la matrice de dessin place et fait respirer la dune
local function construire()
	local function rang(j)                  -- s du rang j : serré près de la crête
		if j <= RANGS_AV then return -((1 - j / RANGS_AV) ^ 1.35) end
		return ((j - RANGS_AV) / RANGS_AR) ^ 1.35
	end
	local noeuds, pente, haut = {}, 0, 0
	for i = 0, COLS do
		local x = Lerp(i / COLS, F.XMIN, F.XMAX)
		local col = {}
		for j = 0, RANGS_AV + RANGS_AR do
			local px, py, z, k = couleurs(x, rang(j))
			col[j] = { x = px, y = py, h = z, k = k, u = (px * 0.932 - py * 0.362) / 384, v = (px * 0.362 + py * 0.932) / 384 }
			if j > 0 and j <= RANGS_AV and z > 20 then
				local a = col[j - 1]
				pente = math.max(pente, math.deg(math.atan2(z - a.h, math.max(0.01, py - a.y))))
			end
			haut = math.max(haut, z)
		end
		noeuds[i] = col
	end
	local liste, quads = {}, 0
	local passes = { { mat = "sable", r = 172, g = 173, b = 188, a = 255, dz = 0 }, { mat = "voile", r = 142, g = 145, b = 162, a = 118, dz = 0.35 } }
	for _, P in ipairs(passes) do
		for i0 = 0, COLS - 1, COLS_PAR_LOT do
			local nb = math.min(COLS_PAR_LOT, COLS - i0)
			local m = Mesh()
			mesh.Begin(m, MATERIAL_QUADS, nb * (RANGS_AV + RANGS_AR))
			for i = i0, i0 + nb - 1 do
				for j = 0, RANGS_AV + RANGS_AR - 1 do
					for _, s in ipairs({ noeuds[i][j], noeuds[i + 1][j], noeuds[i + 1][j + 1], noeuds[i][j + 1] }) do
						mesh.Position(Vector(s.x, s.y, s.h + P.dz))
						mesh.TexCoord(0, s.u, s.v)
						mesh.Color(math.Clamp(P.r * s.k, 0, 255), math.Clamp(P.g * s.k, 0, 255), math.Clamp(P.b * s.k, 0, 255), P.a)
						mesh.AdvanceVertex()
					end
				end
			end
			mesh.End()
			quads = quads + nb * (RANGS_AV + RANGS_AR)
			liste[#liste + 1] = { m = m, mat = P.mat }
		end
	end
	print(string.format("[varen_dune] surface : crête %.0f u, pente avant %.1f° au plus, %d maillages, %d quads",
		haut + F.H_BASE, pente, #liste, quads))
	return liste
end

local MAT = nil
local function materiaux()
	if MAT then return MAT end
	local function creer(nom, tex, extra)
		local params = { ["$basetexture"] = tex, ["$vertexcolor"] = 1, ["$nocull"] = 1 }
		for k, v in pairs(extra or {}) do params[k] = v end
		return CreateMaterial("varen_p2_" .. nom, "UnlitGeneric", params)
	end
	MAT = {
		sable = creer("sable", "nature/sandfloor009a"),
		voile = creer("voile", "vgui/white", { ["$translucent"] = 1, ["$vertexalpha"] = 1, ["$decal"] = 1 }),
	}
	return MAT
end

local matrice = Matrix()
local PIED, ECHELLE = Vector(0, 0, 0), Vector(1, 1, 1)
local function dessiner(prof, ciel)
	if prof or ciel or not allumee or not VarenP1 then return end
	local ancre = VarenP1.repere()
	if not IsValid(ancre) then return end
	if not maillages then
		local debut = SysTime()
		maillages = construire()
		print(string.format("[varen_dune] construite en %.0f ms", (SysTime() - debut) * 1000))
	end
	local debut = SysTime()
	local M = materiaux()
	matrice:Identity()
	matrice:SetTranslation(ancre:GetPos())
	matrice:SetAngles(ancre:GetAngles())
	PIED.z = F.H_BASE
	matrice:Translate(PIED)
	ECHELLE.z = 1 + SOUFFLE * math.sin(CurTime() * 2 * math.pi / PERIODE)
	matrice:Scale(ECHELLE)
	render.FogMode(MATERIAL_FOG_NONE)
	cam.PushModelMatrix(matrice)
	for _, c in ipairs(maillages) do
		render.SetMaterial(M[c.mat])
		c.m:Draw()
	end
	cam.PopModelMatrix()
	mesure.images, mesure.ms = mesure.images + 1, mesure.ms + (SysTime() - debut) * 1000
end

hook.Add("PostDrawOpaqueRenderables", "varen_p2_dune", function(prof, ciel)
	if panne then return end
	local ok, err = pcall(dessiner, prof, ciel)
	if not ok then
		panne = true
		print("[varen_dune] arrêtée après une erreur : " .. tostring(err))
	end
end)

concommand.Add("varen_dune", function(_, _, args)
	local n = tonumber(args[1] or "")
	if n ~= 0 and n ~= 1 then
		print("varen_dune <0|1> : éteint ou rallume la surface de la dune chez toi")
		return
	end
	allumee, panne = n == 1, false
	detruire()
end)
concommand.Add("varen_dune_diag", function()
	local coque = #ents.FindByClass("varen_dune")
	print(string.format("[varen_dune] surface %s, coque(s) %d, dessin %.3f ms par image (processeur, %d images)",
		panne and "en panne" or (allumee and "allumée" or "éteinte"), coque, mesure.ms / math.max(1, mesure.images), mesure.images))
	mesure.images, mesure.ms = 0, 0
end)
