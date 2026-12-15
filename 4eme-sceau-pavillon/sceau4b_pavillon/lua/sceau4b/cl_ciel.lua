-- Ciel ouvert : dôme peint dont les nuages tournent lentement, soleil selon l'heure, montagnes peintes fixes, îles, éclats.
-- Coordonnées du décor (est = +x côté Hueco, ouest = -x côté Rukongai, nord = +y). sceau4b_ciel 0 pour couper.
local cv_ciel = CreateClientConVar("sceau4b_ciel", "1", true, false, "Ciel, crêtes et îles", 0, 1)
local sous = {}
for _, n in ipairs({ "dome", "nuages", "brume", "iles", "soleil", "montagnes" }) do
	sous[n] = CreateClientConVar("sceau4b_ciel_" .. n, "1", true, false, "Ciel : sous-element " .. n .. " (voir sceau4b_isoler)", 0, 1)
end
local ZEAU = -326.5
local RD = 4000                       -- rayon du dôme : sans profondeur, centré sur l'œil
local V, floor, min, max, sqrt = Vector, math.floor, math.min, math.max, math.sqrt
local cos, sin, pi = math.cos, math.sin, math.pi

local SOLEIL = V(-0.55, 0.76, 0.34)   -- celui du panorama peint (azimut 126)
SOLEIL:Normalize()
local ZENITH, MILIEU, HORIZON, CHAUD = { 96, 132, 188 }, { 146, 178, 220 }, { 208, 216, 230 }, { 255, 230, 196 }

local function melange(a, b, k)
	return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
end

local function matiere(nom, shader, cles)
	cles["$vertexcolor"] = 1
	cles["$nocull"] = 1
	return CreateMaterial(nom, shader, cles)
end
local UNI = matiere("sceau4b_ciel_uni_v1", "UnlitGeneric", { ["$basetexture"] = "color/white", ["$vertexalpha"] = 1 })
local function peinte(nom, alpha)
	return matiere("sceau4b_ciel_" .. nom, "UnlitGeneric",
		{ ["$basetexture"] = "sceau4b/ciel/" .. nom, ["$vertexalpha"] = alpha, ["$translucent"] = alpha })
end
local MONTAGNES = peinte("montagnes_v4", 1)
-- nuages translucides : fondus en haut (pole de l'equirectangulaire, ou les lignes se pincent en cercles) et a l'horizon
local CIEL = matiere("sceau4b_ciel_nuages_v4", "UnlitGeneric",
	{ ["$basetexture"] = "sceau4b/ciel/ciel_v3", ["$vertexalpha"] = 1, ["$translucent"] = 1 })
local TOUR_CIEL = 1500          -- secondes pour un tour complet des nuages
local HALO = matiere("sceau4b_ciel_halo_v1", "UnlitGeneric",
	{ ["$basetexture"] = "sprites/light_glow02", ["$vertexalpha"] = 1, ["$additive"] = 1 })
local TEXTURES_ILE = { marbre_blanc = "sceau4b/marbre_blanc", mousse = "sceau4b/mousse" }
local matsIle = {}
local function matIle(nom)
	matsIle[nom] = matsIle[nom] or matiere("sceau4b_ile_" .. nom .. "_v1", "UnlitGeneric",
		{ ["$basetexture"] = TEXTURES_ILE[nom] or "color/white" })
	return matsIle[nom]
end

-- hasard reproductible, sans toucher à math.random
local graine = 7208
local function alea(a, b)
	graine = (graine * 16807) % 2147483647
	return a + (b - a) * graine / 2147483647
end

local P = V()
local function sommet(x, y, z, r, g, b, a, u, v)
	P:SetUnpacked(x, y, z)
	mesh.Position(P)
	mesh.Color(r, g, b, a or 255)
	if u then mesh.TexCoord(0, u, v) end
	mesh.AdvanceVertex()
end

local function direction(az, el)
	return cos(el) * cos(az), cos(el) * sin(az), sin(el)
end

local ETOILE = matiere("sceau4b_ciel_etoile_v1", "UnlitGeneric",
	{ ["$basetexture"] = "sprites/light_glow02", ["$vertexalpha"] = 1, ["$additive"] = 1 })
local MIDI = { zenith = ZENITH, milieu = MILIEU, horizon = HORIZON, chaud = CHAUD, soleil = SOLEIL }

-- couleur du ciel dans une direction (dégradé + lueur chaude du soleil) pour les couleurs h d'une heure
local function couleurCiel(x, y, z, p)
	local h = max(0, z)
	local r, g, b
	if h < 0.22 then r, g, b = melange(p.horizon, p.milieu, h / 0.22)
	else r, g, b = melange(p.milieu, p.zenith, min(1, (h - 0.22) / 0.7)) end
	local s = max(0, x * p.soleil.x + y * p.soleil.y + z * p.soleil.z) ^ 6 * 0.85 * (1 - (p.nuit or 0))
	local c = p.chaud
	return r + (c[1] - r) * s, g + (c[2] - g) * s, b + (c[3] - b) * s       -- (15/12) mélange en nombres : aucune table par sommet
end

local AZ = 96                      -- secteurs de la sphere (96 x 45 anneaux de 2 deg)
local PAS_EL = 2
local N_EL = 90 / PAS_EL
local BASE_EL = { 0, 6, 14, 25, 40, 60, 80, 90 }

-- couleur de la brume d'horizon : celle du panorama à midi, teintée selon l'heure (l'eau la rejoint au loin)
local function brume(h)
	h = h or SCEAU4B.heure()
	return { min(255, 214 * h.horizon[1] / HORIZON[1]), min(255, 227 * h.horizon[2] / HORIZON[2]),
		min(255, 240 * h.horizon[3] / HORIZON[3]) }
end

-- maillages en cours d'usage ; remplacés TOUS ENSEMBLE, jamais l'un après l'autre (aucun mélange de deux heures)
local dome, fondBase, voute, horizon, iles
local brumeCourante, phaseBatie, generation = nil, nil, 0
local PAS_RECONSTRUCTION = 0.025      -- écart de phase du jour avant de rebâtir (30 s pour un jour de 1200 s)
local function detruireMaillages()
	if dome then dome:Destroy() end
	if fondBase then fondBase:Destroy() end
	if voute then voute:Destroy() end
	dome, fondBase, voute = nil, nil, nil
end
function SCEAU4B.brume(h) return brumeCourante or brume(h) end     -- la même teinte que le ciel bâti (cl_eau)

-- sous l'horizon : brume jusqu'au pied des montagnes (-6 deg), puis eau noire (jamais de blanc plein)
local BANDES_BRUME = { { 0, 0 }, { -6, 0 }, { -16, 0.85 }, { -90, 1 } }   -- { élévation, part d'eau noire }
local EAU_BRUME = { 4, 7, 15 }
local function batirBrume(b)
	local dome = Mesh(UNI)
	local BANDES, eau = BANDES_BRUME, EAU_BRUME
	mesh.Begin(dome, MATERIAL_QUADS, AZ * (#BANDES - 1))
	local function pt(k, a)
		local el = math.rad(BANDES[k][1])
		local r, g, bl = melange(b, eau, BANDES[k][2])
		sommet(cos(a) * cos(el) * RD, sin(a) * cos(el) * RD, sin(el) * RD, r, g, bl)
	end
	for i = 1, #BANDES - 1 do
		for j = 0, AZ - 1 do
			local a1, a2 = j / AZ * pi * 2, (j + 1) / AZ * pi * 2
			pt(i, a1) pt(i, a2) pt(i + 1, a2) pt(i + 1, a1)
		end
	end
	mesh.End()
	return dome
end

-- fond du ciel au-dessus de l'horizon : couleur unie par sommet (dégradé + lueur du soleil), sans texture
local function batirBase(h, b)
	local fondBase = Mesh(UNI)
	mesh.Begin(fondBase, MATERIAL_QUADS, (#BASE_EL - 1) * AZ)
	local function point(i, j)
		local x, y, z = direction(j / AZ * pi * 2, math.rad(BASE_EL[i]))
		local r, g, bl = couleurCiel(x, y, z, h)
		local k = math.Clamp(1 - z / 0.12, 0, 1)        -- au ras de l'horizon : même teinte que la brume
		r, g, bl = r + (b[1] - r) * k, g + (b[2] - g) * k, bl + (b[3] - bl) * k
		sommet(x * RD, y * RD, z * RD, min(255, r), min(255, g), min(255, bl))
	end
	for i = 1, #BASE_EL - 1 do
		for j = 0, AZ - 1 do
			point(i, j) point(i, j + 1) point(i + 1, j + 1) point(i + 1, j)
		end
	end
	mesh.End()
	return fondBase
end

-- nuages : sphere dense (96 x 45), UV équirectangulaires, alpha nul à l'horizon et au pôle
local function batirNuages(h)
	local ref = { zenith = ZENITH, milieu = MILIEU, horizon = HORIZON, chaud = CHAUD, soleil = h.soleil, nuit = h.nuit }
	local ref_chaud = { zenith = ZENITH, milieu = MILIEU, horizon = HORIZON, chaud = h.chaud, soleil = h.soleil, nuit = h.nuit }
	local voute = Mesh(CIEL)
	mesh.Begin(voute, MATERIAL_QUADS, N_EL * AZ)
	local function point(i, j)
		local el = i * PAS_EL
		local x, y, z = direction(j / AZ * pi * 2, math.rad(el))
		local r, g, bl = couleurCiel(x, y, z, h)
		local rr, rg, rb = couleurCiel(x, y, z, h.phase == 0.25 and ref_chaud or ref)
		local k = math.Clamp(1 - z / 0.12, 0, 1)
		local hz = h.horizon
		local qr, qg, qb = r / rr, g / rg, bl / rb
		local tr, tg, tb = qr + (hz[1] / HORIZON[1] - qr) * k, qg + (hz[2] / HORIZON[2] - qg) * k, qb + (hz[3] / HORIZON[3] - qb) * k
		local alpha = 255 * math.Clamp(el / 4, 0, 1) * math.Clamp((88 - el) / 14, 0, 1)
		sommet(x * RD, y * RD, z * RD, min(255, 255 * tr), min(255, 255 * tg), min(255, 255 * tb), alpha, j / AZ, 1 - el / 90)
	end
	for i = 0, N_EL - 1 do
		for j = 0, AZ - 1 do
			point(i, j) point(i, j + 1) point(i + 1, j + 1) point(i + 1, j)
		end
	end
	mesh.End()
	return voute
end

local defile, defileV = Matrix(), V()
local function tournerNuages()
	defileV:SetUnpacked((SCEAU4B.t12() / TOUR_CIEL) % 1, 0, 0)
	defile:SetTranslation(defileV)
	CIEL:SetMatrix("$basetexturetransform", defile)
end

-- montagnes peintes : bande équirectangulaire (élévation -6 à 32), teintée selon l'heure
local EL_HAUT, EL_BAS, M_AZ, M_EL = 32, -6, 96, 19
local function batirHorizon(h)
	local pied = { h.horizon[1] / HORIZON[1], h.horizon[2] / HORIZON[2], h.horizon[3] / HORIZON[3] }
	local horizon = Mesh(MONTAGNES)
	mesh.Begin(horizon, MATERIAL_QUADS, M_AZ * M_EL)
	local function point(i, j)
		local v = i / M_EL
		local el = EL_HAUT + (EL_BAS - EL_HAUT) * v
		local x, y, z = direction(j / M_AZ * pi * 2, math.rad(el))
		local r, g, b = melange(pied, h.relief, math.Clamp(el / 9, 0, 1))
		sommet(x * RD, y * RD, z * RD, min(255, 255 * r), min(255, 255 * g), min(255, 255 * b), 255, j / M_AZ, v)
	end
	for i = 0, M_EL - 1 do
		for j = 0, M_AZ - 1 do
			point(i, j) point(i, j + 1) point(i + 1, j + 1) point(i + 1, j)
		end
	end
	mesh.End()
	return horizon
end

-- tout est construit d'abord, puis échangé d'un bloc : aucun état mélangé entre deux heures
local function batirTout(h)
	local t0, k0 = SysTime(), collectgarbage("count")
	local b = brume(h)
	local d, f, v, hz = batirBrume(b), batirBase(h, b), batirNuages(h), batirHorizon(h)
	local ancien = { dome, fondBase, voute, horizon }
	dome, fondBase, voute, horizon = d, f, v, hz
	brumeCourante, phaseBatie, generation = b, h.phase, generation + 1
	SCEAU4B.cielGen = generation
	for _, m in pairs(ancien) do m:Destroy() end
	if SCEAU4B.reconNote then SCEAU4B.reconNote("ciel", (SysTime() - t0) * 1000, collectgarbage("count") - k0) end
end

-- îles : trois formes reçues, lumière cuite dans la couleur des sommets
local byte = string.byte
local function i16(a, b)
	local v = a + b * 256
	return v >= 32768 and v - 65536 or v
end
local function i8(a) return a > 127 and a - 256 or a end

local function batirIle(k)
	local s = SCEAU4B.lire("ile_" .. k)
	if not s then return {} end
	local i, liste = 2, {}
	for _ = 1, byte(s, 1) do
		local n = byte(s, i)
		local mat = matIle(string.sub(s, i + 1, i + n))
		i = i + 1 + n
		local a, b, c, d = byte(s, i, i + 3)
		local nv = a + b * 256 + c * 65536 + d * 16777216
		i = i + 4
		local m = Mesh(mat)
		mesh.Begin(m, MATERIAL_TRIANGLES, nv / 3)
		for v = 0, nv - 1 do
			local x1, x2, y1, y2, z1, z2, nx, ny, nz, u1, u2, v1, v2 = byte(s, i + v * 13, i + v * 13 + 12)
			nx, ny, nz = i8(nx) / 127, i8(ny) / 127, i8(nz) / 127
			local sol = max(0, nx * SOLEIL.x + ny * SOLEIL.y + nz * SOLEIL.z)
			local lum = 0.5 + 0.55 * sol + 0.14 * max(0, nz)
			sommet(i16(x1, x2), i16(y1, y2), i16(z1, z2), min(255, 214 * lum + 14), min(255, 216 * lum + 18),
				min(255, 222 * lum + 30), 255, i16(u1, u2) / 400, i16(v1, v2) / 400)
		end
		mesh.End()
		liste[#liste + 1] = { m, mat }
		i = i + nv * 13
	end
	return liste
end

-- azimut (degrés), distance, hauteur, échelle, forme
local ILES = {
	{ 118, 7200, 2500, 1.15, 0 }, { 58, 9000, 3300, 0.8, 1 }, { 2, 6400, 1500, 0.62, 2 }, { 322, 8600, 2700, 1.0, 0 },
	{ 250, 7000, 2100, 0.85, 1 }, { 196, 9200, 3600, 1.3, 2 }, { 160, 6000, 1200, 0.45, 0 },
}
local function placeIle(o, k, t, sortie)
	local d = ILES[k]
	local az = math.rad(d[1] + t * 0.3)
	local x, y, z = o.x + cos(az) * d[2], o.y + sin(az) * d[2], o.z + d[3] + sin(t * 0.2 + k * 1.7) * 90
	if sortie then sortie:SetUnpacked(x, y, z) return sortie, d end     -- vecteur réutilisé (dessin)
	return V(x, y, z), d
end

-- carré face à l'œil dans la direction (dx, dy, dz) unitaire (soleil, lune, étoiles). (15/12) en nombres : aucune allocation
-- (la version à Vector créait ~25 objets par astre et par image, ~10 000 par image la nuit avec les 420 étoiles)
local function astre(dx, dy, dz, taille, r, g, b, a)
	local l = sqrt(dy * dy + dx * dx)
	local rx, ry = 0, 0
	if l > 0 then rx, ry = dy / l, -dx / l end
	local ux, uy, uz = ry * dz, -rx * dz, rx * dy - ry * dx
	local cx, cy, cz = dx * RD, dy * RD, dz * RD
	local tr, tu = taille * rx, taille * ry
	sommet(cx - tr + ux * taille, cy - tu + uy * taille, cz + uz * taille, r, g, b, a, 0, 0)
	sommet(cx + tr + ux * taille, cy + tu + uy * taille, cz + uz * taille, r, g, b, a, 1, 0)
	sommet(cx + tr - ux * taille, cy + tu - uy * taille, cz - uz * taille, r, g, b, a, 1, 1)
	sommet(cx - tr - ux * taille, cy - tu - uy * taille, cz - uz * taille, r, g, b, a, 0, 1)
end

local function dessinerSoleil()
	local h = SCEAU4B.heure()
	local k = math.Clamp((h.soleil.z + 0.07) / 0.14, 0, 1)
	if k <= 0 then return end
	local r, g, b = h.chaud[1], h.chaud[2], h.chaud[3]
	render.SetMaterial(HALO)
	mesh.Begin(MATERIAL_QUADS, 3)
	local so = h.soleil
	local sx, sy, sz = so.x, so.y, so.z
	astre(sx, sy, sz, 1500, r, g * 0.9, b * 0.8, 90 * k)
	astre(sx, sy, sz, 520, r, g, b, 200 * k)
	astre(sx, sy, sz, 170, 255, min(255, g + 20), min(255, b + 40), 255 * k)
	mesh.End()
end

local LUNE = V(0.66, 0.55, 0.51)
LUNE:Normalize()
local etoiles, disqueLune
local function dessinerNuit()
	local n = SCEAU4B.heure().nuit
	if n <= 0.02 then return end
	if not etoiles then
		etoiles = {}
		for i = 1, 420 do
			local x, y, z = direction(alea(0, pi * 2), math.asin(alea(0.03, 1)))
			etoiles[i] = { dir = V(x, y, z), t = alea(5, 16) * (i % 17 == 0 and 2 or 1), a = alea(90, 255) }
		end
	end
	local t = CurTime()
	render.SetMaterial(ETOILE)
	mesh.Begin(MATERIAL_QUADS, #etoiles + 2)
	for i, e in ipairs(etoiles) do
		local d = e.dir
		astre(d.x, d.y, d.z, e.t, 214, 226, 255, e.a * n * (0.75 + 0.25 * sin(t * (0.6 + i % 5 * 0.3) + i)))
	end
	astre(LUNE.x, LUNE.y, LUNE.z, 620, 120, 150, 215, 130 * n)
	astre(LUNE.x, LUNE.y, LUNE.z, 210, 215, 228, 255, 230 * n)
	mesh.End()
	render.SetColorMaterial()      -- disque net de la lune
	if not disqueLune then          -- disque net de la lune : sommets constants, calculés une fois (nombres seulement)
		local droite = LUNE:Cross(V(0, 0, 1))
		droite:Normalize()
		local dessus, c = droite:Cross(LUNE), LUNE * RD
		disqueLune = {}
		local function pt(q) disqueLune[#disqueLune + 1] = { q.x, q.y, q.z } end
		for i = 0, 31 do
			local a, b = i / 32 * pi * 2, (i + 1) / 32 * pi * 2
			pt(c)
			pt(c + (droite * cos(b) + dessus * sin(b)) * 80)
			pt(c + (droite * cos(a) + dessus * sin(a)) * 80)
		end
	end
	mesh.Begin(MATERIAL_TRIANGLES, 32)
	for i = 1, #disqueLune do
		local q = disqueLune[i]
		sommet(q[1], q[2], q[3], 236, 242, 255, 255 * n)
	end
	mesh.End()
end

-- fond à l'infini : suit l'œil, sans profondeur. sz = -1 pour le reflet.
local echelle = 1
local FOND_M, FOND_S = Matrix(), V()
local function dessinerFond(sz)
	local vue = render.GetViewSetup()
	local m = FOND_M
	m:Identity()
	m:SetTranslation(vue and vue.origin or EyePos())     -- l'œil de la vue EN COURS (jamais celui d'une autre vue)
	local zfar = vue and vue.zfar or 0
	echelle = (zfar > 1000 and zfar * 0.8 < RD) and zfar * 0.8 / RD or 1
	FOND_S:SetUnpacked(echelle, echelle, sz * echelle)
	m:SetScale(FOND_S)
	cam.IgnoreZ(true)
	cam.PushModelMatrix(m)
	render.SetMaterial(UNI)
	if sous.brume:GetBool() then dome:Draw() end
	if sous.dome:GetBool() then fondBase:Draw() end
	if sous.nuages:GetBool() then
		tournerNuages()
		render.SetMaterial(CIEL)
		voute:Draw()
	end
	if sous.soleil:GetBool() then
		dessinerNuit()
		dessinerSoleil()
	end
	if sous.montagnes:GetBool() then
		render.SetMaterial(MONTAGNES)      -- le soleil se couche derrière les cimes
		horizon:Draw()
	end
	cam.PopModelMatrix()
	cam.IgnoreZ(false)
end

local eclats, prochain = {}, 0

-- (15/12) matrices, vecteurs et angle réutilisés : rien n'est alloué par image
local MM, MR, MS, MT, MF = Matrix(), Matrix(), V(), V(), V(1, 1, -1)
local MUL = FindMetaTable("VMatrix").Mul
local function dessinerMorceau(liste, pos, ang, ech, o, sz)
	local m = MM
	m:Identity()
	m:SetTranslation(pos)
	m:SetAngles(ang)
	MS:SetUnpacked(ech, ech, ech)
	m:SetScale(MS)
	if sz < 0 then
		local r = MR
		r:Identity()
		MT:SetUnpacked(0, 0, 2 * (o.z + ZEAU))
		r:SetTranslation(MT)
		r:SetScale(MF)
		if MUL then MUL(r, m) m = r else m = r * m end      -- r * m
	end
	cam.PushModelMatrix(m)
	for _, x in ipairs(liste) do
		render.SetMaterial(x[2])
		x[1]:Draw()
	end
	cam.PopModelMatrix()
end

-- îles et éclats, avec profondeur ; sz = -1 : à l'envers sous le plan de l'eau
local TEINTE, PIV, ANG_I = V(), V(), Angle()
local function dessinerRelief(o, sz)
	if not sous.iles:GetBool() then return end
	local t = SCEAU4B.t12()
	local h = SCEAU4B.heure()
	local teinte = TEINTE
	teinte:SetUnpacked(h.relief[1], h.relief[2], h.relief[3])
	for _, x in pairs(matsIle) do x:SetVector("$color2", teinte) end
	render.FogMode(MATERIAL_FOG_LINEAR)
	render.FogStart(2500)
	render.FogEnd(22000)
	render.FogMaxDensity(0.75)
	local b = brumeCourante or brume(h)
	render.FogColor(b[1], b[2], b[3])
	for k = 1, #ILES do
		local pos, d = placeIle(o, k, t, PIV)
		ANG_I:SetUnpacked(0, k * 67 + t * 0.8, 0)
		dessinerMorceau(iles[d[5]], pos, ANG_I, d[4], o, sz)
	end
	for _, e in ipairs(eclats) do
		ANG_I:SetUnpacked(e.tour * t, e.tour * 0.7 * t, 0)
		dessinerMorceau(iles[e.forme], e.pos, ANG_I, e.ech, o, sz)
	end
	render.FogMode(MATERIAL_FOG_NONE)
end

local function preparer()
	local h = SCEAU4B.heure()
	if dome then
		local d = math.abs(h.phase - phaseBatie)
		if math.min(d, 1 - d) >= PAS_RECONSTRUCTION then batirTout(h) end     -- seulement après un pas large
		return
	end
	graine = 7208
	batirTout(h)
	iles = { [0] = batirIle(0), [1] = batirIle(1), [2] = batirIle(2) }
end

local function actif()
	local e = SCEAU4B.etat
	if not cv_ciel:GetBool() or not e or not e.pose or (e.revele or 0) <= 0 then return end
	if not SCEAU4B.dedans then return end          -- état de zone lu (cl_zone), jamais recalculé ici
	return e
end

-- chute des éclats : ils se détachent sous une île et font une onde en touchant l'eau
SCEAU4B.hookZone("Think", "sceau4b_eclats", function()
	local e = actif()
	if not e or not iles then return end
	local t, dt = CurTime(), FrameTime()
	if t >= prochain and #eclats < 14 then
		prochain = t + alea(1.2, 3.5)
		local pos, d = placeIle(e.origine, 1 + floor(alea(0, #ILES - 0.001)), t)
		local r = 500 * d[4]
		eclats[#eclats + 1] = { pos = pos + V(alea(-r, r), alea(-r, r), -alea(500, 1100) * d[4]), v = 0,
			ech = alea(0.02, 0.06) * d[4], forme = d[5], tour = alea(25, 70) }
	end
	for i = #eclats, 1, -1 do
		local c = eclats[i]
		c.v = c.v + 420 * dt
		c.pos.z = c.pos.z - c.v * dt
		if c.pos.z <= e.origine.z + ZEAU then
			table.remove(eclats, i)
			if SCEAU4B.onde_locale then
				SCEAU4B.onde_locale(c.pos.x - e.origine.x, c.pos.y - e.origine.y, 1, 7, 900)
			end
		end
	end
end)

SCEAU4B.hookZone("PreDrawOpaqueRenderables", "sceau4b_ciel", function(profondeur, fondCiel, ciel3d)
	if profondeur or fondCiel or ciel3d then return end
	local e = actif()
	if not e then return end
	preparer()
	render.FogMode(MATERIAL_FOG_NONE)
	dessinerFond(1)
	render.ClearDepth()              -- le ciel remplace celui de la carte ; l'eau couvre ensuite le sol
	dessinerRelief(e.origine, 1)
end)

-- appelé par cl_eau dans le miroir (pochoir actif, profondeur effacée)
local BAS = V(0, 0, -1)
function SCEAU4B.ciel_reflet(o)
	if not actif() or not dome then return end
	dessinerFond(-1)
	local coupe = render.EnableClipping(true)
	render.PushCustomClipPlane(BAS, -(o.z + ZEAU))
	dessinerRelief(o, -1)
	render.PopCustomClipPlane()
	render.EnableClipping(coupe)
end

concommand.Add("sceau4b_ciel_diag", function()
	local vue = render.GetViewSetup()
	print(string.format("[sceau4b] ciel : zfar %s | échelle du dôme %.2f | bâti %d fois (phase %s) | dedans %s",
		vue and tostring(vue.zfar) or "?", echelle, generation, phaseBatie and string.format("%.3f", phaseBatie) or "-",
		tostring(SCEAU4B.dedans)))
end)

local function detruire()
	detruireMaillages()
	if horizon then horizon:Destroy() end
	for _, liste in pairs(iles or {}) do
		for _, x in ipairs(liste) do x[1]:Destroy() end
	end
	horizon, iles, eclats = nil, nil, {}
end
hook.Add("ShutDown", "sceau4b_ciel_fin", detruire)
if SCEAU4B.ciel_detruire then SCEAU4B.ciel_detruire() end
SCEAU4B.ciel_detruire = detruire
