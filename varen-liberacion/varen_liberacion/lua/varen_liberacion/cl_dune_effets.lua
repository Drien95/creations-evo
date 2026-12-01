-- Liberación de Varen, P2 : effets de la Dune du Hollow. Client seulement, 0 prop.
--   voile      : lambeaux de sable arrachés au fil de la crête, grains qui filent sous le vent (permanent)
--   glisse     : des coulées en filets partent de la crête et s'étalent en éventail (MJ : varen_effet glisse)
--   gerbecrete : panaches qui jaillissent de la crête et retombent en rideau (MJ : varen_effet gerbecrete)
--   sable      : panaches au point visé par le MJ quand il est sur la dune (MJ : varen_effet sable)
-- Les grains sont dessinés une fois dans deux textures en mémoire (aucun fichier à envoyer aux joueurs).
-- Toute position se calcule depuis l'âge de l'effet : rien n'est simulé, tous les clients voient la même image.
-- Console, chez soi : varen_dune_effets <0|1>   varen_dune_apercu <glisse|gerbecrete> [âge] | sable <x> <y>   varen_dune_effets_diag

print("[varen_dune] effets, version 13")
local F = VarenP2.forme
local VENT = Vector(0.94, 0.34, 0)         -- le vent traverse la crête : visible de l'arrivée
local SONS = { "physics/surfaces/sand_impact_bullet1.wav", "physics/surfaces/sand_impact_bullet2.wav",
	"physics/surfaces/sand_impact_bullet3.wav", "physics/surfaces/sand_impact_bullet4.wav" }

local actifs, allume, panne = {}, true, false
local mesure = { images = 0, ms = 0, pire = 0, quads = 0 }

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
-- suite fixe de nombres entre 0 et 1 : le même grain chez tous
local function alea(i, k)
	local v = math.sin(i * 127.1 + k * 311.7) * 43758.5453
	return v - math.floor(v)
end
local function creteEn(x)                   -- point de la crête : y et z dans le repère de la dalle
	local _, y, z = F.point(x, 0)
	return y, F.H_BASE + z
end

-- ---------- textures de grains ----------
local LARG, HAUT, HAUT_PANACHE = 512, 128, 512
local MAT_FILET, MAT_PANACHE = nil, nil    -- filet : se répète en longueur ; panache : serré à la base, effiloché au bout
local function enveloppeBords(v) return math.max(0, 1 - math.abs(v - 0.5) * 2) end
local function peindreFilet()
	for i = 1, 150 do                        -- corps : taches très pâles
		local v = 0.5 + (alea(i, 21) - 0.5) * 0.7
		local w, h = 30 + 70 * alea(i, 22), 6 + 14 * alea(i, 23)
		local x = alea(i, 24) * LARG
		surface.SetDrawColor(255, 255, 255, 16 * enveloppeBords(v))
		surface.DrawRect(x, v * HAUT - h / 2, w, h)
		surface.DrawRect(x - LARG, v * HAUT - h / 2, w, h)
	end
	for i = 1, 3600 do                       -- grains, groupés en 9 veines ondulées
		local veine = i % 9
		local x = alea(i, 1) * LARG
		local v = 0.5 + (veine / 8 - 0.5) * 0.72 + (alea(i, 2) - 0.5) * 0.13
			+ 0.035 * math.sin(x / LARG * math.pi * 2 * (1 + veine % 3) + veine * 2.3)
		local w, h = 2 + 11 * alea(i, 3) ^ 2, 1 + math.floor(2.2 * alea(i, 4))
		surface.SetDrawColor(255, 255, 255, (60 + 195 * alea(i, 5)) * math.sqrt(enveloppeBords(v)))
		surface.DrawRect(x, v * HAUT, w, h)
		if x + w > LARG then surface.DrawRect(x - LARG, v * HAUT, w, h) end
	end
end
-- quatre formes empilées dans la même image : doigts, masse, langues, grumeaux
local FORMES = 4
local PANACHES_FORMES = {
	{ doigts = 7, ecart = 0.75, grains = 3200, corps = 90, onde = 0.05, serre = 1.35 },
	{ doigts = 3, ecart = 0.45, grains = 2800, corps = 170, onde = 0.03, serre = 1.1 },
	{ doigts = 4, ecart = 0.80, grains = 2200, corps = 60, onde = 0.10, serre = 1.6 },
	{ doigts = 11, ecart = 0.65, grains = 2600, corps = 120, onde = 0.07, serre = 1.0 },
}
-- tache douce en blanc pur : quatre ovales emboîtés (la tache floue du jeu écrivait du sombre dans l'image)
local function tache(x, y, w, h, alpha)
	surface.SetDrawColor(255, 255, 255, alpha / 3)
	for anneau = 4, 1, -1 do
		local rx, ry, points = w / 2 * anneau / 4, h / 2 * anneau / 4, {}
		for i = 0, 13 do
			local a = i / 14 * math.pi * 2                -- sens horaire à l'écran, exigé par DrawPoly
			points[i + 1] = { x = x + w / 2 + math.cos(a) * rx, y = y + h / 2 + math.sin(a) * ry }
		end
		surface.DrawPoly(points)
	end
end
local function peindrePanache()
	local bande = HAUT_PANACHE / FORMES
	for f, P in ipairs(PANACHES_FORMES) do
		local y0, g = (f - 1) * bande, f * 1000
		local function poser(u, v, w, h)             -- garde une marge transparente autour de chaque bande
			return u * (LARG - w - 4) + 2, y0 + math.Clamp(v * bande - h / 2, 3, bande - h - 3), w, h
		end
		draw.NoTexture()                             -- corps : taches douces, serrées à la base
		for i = 1, P.corps do
			local u = alea(g + i, 31) ^ (P.serre + 0.7)
			local v = 0.5 + (alea(g + i, 32) - 0.5) * (0.10 + 0.55 * u)
			local cote = 14 + (20 + 52 * u) * alea(g + i, 33)
			local x, y, w, h = poser(u, v, cote * (1.2 + alea(g + i, 34)), math.min(cote, bande - 8))
			tache(x, y, w, h, 62 * (1 - u) ^ 1.2 * lisse(0, 0.04, u) * enveloppeBords(v))
		end
		draw.NoTexture()
		for i = 1, P.grains do                       -- grains, en doigts qui s'écartent
			local doigt = i % P.doigts
			local u = alea(g + i, 1) ^ P.serre
			local v = 0.5 + ((doigt / math.max(1, P.doigts - 1) - 0.5) * P.ecart + (alea(g + i, 2) - 0.5) * 0.26)
				* (0.2 + 0.8 * u) + P.onde * u * math.sin(u * 11 + doigt * 1.7 + f)
			local w, h = 2 + 7 * alea(g + i, 3) ^ 2, 1 + math.floor(2.4 * alea(g + i, 4) * (1 - 0.5 * u))
			local fin = (1 - u ^ 1.7) * lisse(0, 0.05, u)
			surface.SetDrawColor(255, 255, 255, (60 + 180 * alea(g + i, 5)) * fin * math.sqrt(enveloppeBords(v)))
			surface.DrawRect(poser(u, v, w, h))
		end
	end
end
local function texture(nom, peindre, haut)
	local rt = GetRenderTargetEx("varen_p2_" .. nom, LARG, haut, RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_NONE, 0, 0, IMAGE_FORMAT_RGBA8888)
	render.PushRenderTarget(rt)
	render.OverrideAlphaWriteEnable(true, true)
	render.Clear(255, 255, 255, 0)
	cam.Start2D()
	-- couleur blanche PARTOUT, même sous les grains presque transparents : seule la transparence dessine. Mélanger la
	-- couleur à un fond noir donnait un sable sombre, qui virait au noir quand le panache s'éclaircissait.
	draw.NoTexture()
	render.OverrideBlend(true, BLEND_ONE, BLEND_ZERO, BLENDFUNC_ADD, BLEND_ONE, BLEND_ZERO, BLENDFUNC_ADD)
	surface.SetDrawColor(255, 255, 255, 0)
	surface.DrawRect(0, 0, LARG, haut)
	render.OverrideBlend(true, BLEND_ONE, BLEND_ZERO, BLENDFUNC_ADD, BLEND_ONE, BLEND_ONE_MINUS_SRC_ALPHA, BLENDFUNC_ADD)
	local ok, err = pcall(peindre)
	render.OverrideBlend(false)
	cam.End2D()
	render.OverrideAlphaWriteEnable(false)
	render.PopRenderTarget()
	if not ok then error(err) end
	local m = CreateMaterial("varen_p2_mat_" .. nom, "UnlitGeneric",
		{ ["$basetexture"] = rt:GetName(), ["$translucent"] = 1, ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$nocull"] = 1 })
	m:SetTexture("$basetexture", rt)
	return m
end
local aPeindre = true
hook.Add("PreRender", "varen_p2_textures", function()
	if not aPeindre then return end
	aPeindre = false
	local ok, err = pcall(function()
		MAT_FILET, MAT_PANACHE = texture("filet3", peindreFilet, HAUT), texture("panache6", peindrePanache, HAUT_PANACHE)
		VarenP2.filet = MAT_FILET          -- la même image de grains sert au sable soufflé des bords
	end)
	if not ok then print("[varen_dune] textures de sable impossibles : " .. tostring(err)) end
end)
hook.Add("OnScreenSizeChanged", "varen_p2_textures", function() aPeindre = true end)   -- le jeu vide alors les images en mémoire

-- ---------- file de quads texturés : 4 sommets (x, y, z, u, v, transparence), dans le repère de la dalle ----------
local function nouvelleFile() return { n = 0 } end
local FILETS, PANACHES = nouvelleFile(), nouvelleFile()
local function quad(file, x1, y1, z1, u1, a1, x2, y2, z2, u2, a2, x3, y3, z3, u3, a3, x4, y4, z4, u4, a4)
	if a1 < 2 and a2 < 2 and a3 < 2 and a4 < 2 then return end
	file.n = file.n + 1
	local q = file[file.n]
	if not q then q = {} file[file.n] = q end
	q[1], q[2], q[3], q[4], q[5] = x1, y1, z1, u1, a1
	q[6], q[7], q[8], q[9], q[10] = x2, y2, z2, u2, a2
	q[11], q[12], q[13], q[14], q[15] = x3, y3, z3, u3, a3
	q[16], q[17], q[18], q[19], q[20] = x4, y4, z4, u4, a4
	q[21], q[22] = file.v0 or 0, file.v1 or 1
end
-- bord d'un ruban face à la caméra : demi-largeur portée à angle droit du trajet et du regard
local oeil = Vector()
local function travers(x, y, z, dx, dy, dz, demi)
	local vx, vy, vz = x - oeil.x, y - oeil.y, z - oeil.z
	local sx, sy, sz = dy * vz - dz * vy, dz * vx - dx * vz, dx * vy - dy * vx
	local l = math.sqrt(sx * sx + sy * sy + sz * sz)
	if l < 1e-4 then return 0, 0, 0 end
	local k = demi / l
	return sx * k, sy * k, sz * k
end

-- ---------- voile de crête : figé en maillages accrochés à la crête ; les grains défilent dans la texture ----------
local COUCHES, PAR_COUCHE, TRONCONS = 5, 11, 6
local voiles = nil
local function construireVoile()
	local couches, i = {}, 0
	for c = 1, COUCHES do
		local lambeaux = {}
		while #lambeaux < PAR_COUCHE and i < 4000 do
			i = i + 1
			local x = Lerp(alea(i, 1), F.XMIN * 0.75, F.XMAX * 0.7)
			if alea(i, 2) < (F.haut(x) / 440) ^ 2 then               -- plus dense là où la crête est haute
				lambeaux[#lambeaux + 1] = { x = x, long = 110 + 150 * alea(i, 5), large = 3 + 6 * alea(i, 6),
					monte = 1 + 6 * alea(i, 7) ^ 1.5, u = alea(i, 8) }
			end
		end
		local m = Mesh()
		mesh.Begin(m, MATERIAL_QUADS, #lambeaux * TRONCONS)
		for _, v in ipairs(lambeaux) do
			-- le lambeau part du fil de la crête et le suit sous le vent, en se soulevant à peine et en s'élargissant
			local function noeud(k)
				local p = k / TRONCONS
				local x = v.x + VENT.x * v.long * p
				local y, z = creteEn(x)
				local souleve = v.monte * math.sin(p * math.pi * 0.75)
				return x, y + VENT.y * 40 * p, z + 0.5 + souleve, 1 + v.large * p, 175 * lisse(0, 0.12, p) * (1 - p) ^ 1.2,
					v.u + p * v.long / 260
			end
			for k = 0, TRONCONS - 1 do
				local ax, ay, az, al, aa, au = noeud(k)
				local bx, by, bz, bl, ba, bu = noeud(k + 1)
				for _, s in ipairs({ { ax, ay, az - al * 0.3, au, 0, aa }, { bx, by, bz - bl * 0.3, bu, 0, ba },
					{ bx, by, bz + bl * 0.7, bu, 1, ba }, { ax, ay, az + al * 0.7, au, 1, aa } }) do
					mesh.Position(Vector(s[1], s[2], s[3]))
					mesh.TexCoord(0, s[4], s[5])
					mesh.Color(188, 192, 210, s[6])
					mesh.AdvanceVertex()
				end
			end
		end
		mesh.End()
		couches[c] = m
	end
	return couches
end
local mVoile, mDefile = Matrix(), Matrix()
local decale = Vector()
local function defiler(du)
	decale:SetUnpacked(du % 1, 0, 0)
	mDefile:Identity()
	mDefile:SetTranslation(decale)
	MAT_FILET:SetMatrix("$basetexturetransform", mDefile)
end
local function dessinerVoile(ancre, t)
	if not voiles then voiles = construireVoile() end
	mVoile:Identity()
	mVoile:SetTranslation(ancre:GetPos())
	mVoile:SetAngles(ancre:GetAngles())
	local x = math.Clamp(oeil.x, F.XMIN * 0.75, F.XMAX * 0.7)
	local y, z = creteEn(x)
	local proche = lisse(220, 800, math.sqrt((oeil.x - x) ^ 2 + (oeil.y - y) ^ 2 + (oeil.z - z) ^ 2))
	if proche <= 0.01 then return end
	render.SetMaterial(MAT_FILET)
	cam.PushModelMatrix(mVoile)
	for c, m in ipairs(voiles) do
		-- rafales lentes, décalées d'une couche à l'autre
		local rafale = math.max(0, 0.6 + 0.4 * math.sin(t * 0.7 + c * 1.9) * math.sin(t * 0.23 + c))
		MAT_FILET:SetFloat("$alpha", rafale * proche)
		defiler(-t * (0.42 + 0.06 * c))
		m:Draw()
	end
	cam.PopModelMatrix()
	MAT_FILET:SetFloat("$alpha", 1)
	defiler(0)
end

-- ---------- coulées : filets de grains posés sur le versant, qui s'écartent et se fondent au pied ----------
local LANGUES = {   -- abscisse (largeur 1), départ, largeur de l'éventail au front
	{ x = -40, t = 0.0, l = 250 }, { x = 190, t = 0.8, l = 190 }, { x = -230, t = 1.5, l = 220 },
	{ x = -520, t = 2.3, l = 260 }, { x = 90, t = 3.0, l = 170 },
}
local FILETS_PAR_LANGUE, SEGMENTS, DUREE_LANGUE = 5, 14, 6.8
local ECH, S_BAS, LAT = 40, -0.92, 0.75      -- points de la surface relevés une fois le long de chaque langue
for _, L in ipairs(LANGUES) do
	L.pts = {}
	for k = 0, ECH do
		local s = S_BAS * k / ECH
		local ligne = {}
		for c = -1, 1 do
			local x = L.x * F.LARGEUR + c * L.l * LAT + 22 * math.sin(s * 11 + L.x)
			local _, y, z = F.point(x, s)
			ligne[c] = { x, y, F.H_BASE + z + 3.5 }     -- au-dessus du sable et de son souffle
		end
		L.pts[k] = ligne
	end
end
-- s : position le long de la pente (0 à S_BAS) ; w : écart à l'axe de la langue, en part de sa largeur (-0,75 à 0,75)
local function pointLangue(L, s, w)
	local f = math.Clamp(s / S_BAS, 0, 1) * ECH
	local k = math.min(math.floor(f), ECH - 1)
	local u, c = f - k, w < 0 and -1 or 1
	local m = math.min(math.abs(w) / LAT, 1)
	local a0, a1, b0, b1 = L.pts[k][0], L.pts[k + 1][0], L.pts[k][c], L.pts[k + 1][c]
	return Lerp(m, Lerp(u, a0[1], a1[1]), Lerp(u, b0[1], b1[1])), Lerp(m, Lerp(u, a0[2], a1[2]), Lerp(u, b0[2], b1[2])),
		Lerp(m, Lerp(u, a0[3], a1[3]), Lerp(u, b0[3], b1[3]))
end
local function filet(L, i, f, a, front, queue, force)
	local j = i * 10 + f
	local ecart = ((f - 1) / (FILETS_PAR_LANGUE - 1) - 0.5) + 0.16 * (alea(j, 1) - 0.5)
	local avance = 0.72 + 0.28 * alea(j, 2)                              -- chaque filet descend à sa vitesse
	local fin = math.min(0, front * avance)
	local debut = queue * avance
	local g1, g2, g3, g4, gu, ga
	for k = 0, SEGMENTS do
		local p = k / SEGMENTS
		local s = Lerp(p, debut, fin)
		local bas = math.min(1, s / S_BAS * 1.2)                           -- l'éventail s'ouvre avec la descente
		local axe = ecart * bas ^ 1.4 + 0.035 * math.sin(s * 19 + j) * bas
		local demi = (0.014 + 0.085 * bas ^ 1.3) * (0.7 + 0.6 * alea(j, 3))
		local x1, y1, z1 = pointLangue(L, s, axe - demi)
		local x2, y2, z2 = pointLangue(L, s, axe + demi)
		local al = 255 * force * lisse(0, 0.2, p) * (1 - lisse(0.55, 1, p)) * (1 - 0.35 * bas)
		local u = -s * 4.2 - a * (1.5 + 0.5 * alea(j, 4))
		if k > 0 then
			quad(FILETS, g1, g2, g3, gu, ga, x1, y1, z1, u, al, x2, y2, z2, u, al, g4[1], g4[2], g4[3], gu, ga)
		end
		g1, g2, g3, gu, ga = x1, y1, z1, u, al
		g4 = L.bord
		g4[1], g4[2], g4[3] = x2, y2, z2
	end
end
for _, L in ipairs(LANGUES) do L.bord = {} end
local function glisse(age)
	for i, L in ipairs(LANGUES) do
		local a = age - L.t
		if a > 0 and a < DUREE_LANGUE then
			local front = -0.9 * (1 - (1 - math.min(a / 4.8, 1)) ^ 2)         -- part vite, ralentit au pied
			local queue = front * lisse(2.8, DUREE_LANGUE, a)                 -- le haut se vide ensuite
			local force = lisse(0, 0.4, a) * (1 - lisse(DUREE_LANGUE - 1.8, DUREE_LANGUE, a))
			for f = 1, FILETS_PAR_LANGUE do filet(L, i, f, a, front, queue, force) end
		end
	end
end

-- ---------- panaches : chaque jet suit la courbe d'un objet lancé ; sa queue quitte la source et il retombe en rideau ----------
local GRAVITE, TRONCONS_JET = 340, 6
local function bandeDe(forme, miroir)                 -- les v de la bande d'une forme, retournée une fois sur deux
	local a, b = (forme - 1) / 4, forme / 4
	if miroir then a, b = b, a end
	PANACHES.v0, PANACHES.v1 = a, b
end
local function jet(g, age, loin)
	if age <= 0 or age >= g.vie then return end
	-- le ruban ne dépasse jamais le sommet : replié sur lui-même, il laissait des coins noirs à bords durs.
	-- La retombée : la forme entière redescend en s'effaçant.
	local tete = math.min(age, g.monte)
	local queue = math.Clamp((age - g.depart) * 0.7, 0, g.monte * 0.7)
	local chute = math.max(0, age - g.monte)
	local cx, cy, cz = g.vx * chute * 0.55, g.vy * chute * 0.55, -GRAVITE * chute * chute * 0.3
	if tete - queue < 0.03 then return end
	local force = g.force * lisse(0, 0.12, age) * (1 - lisse(g.vie * 0.4, g.vie, age)) * (1 - lisse(0.15, 1.1, chute))
	if force * 255 < 2 then return end
	bandeDe(g.forme, g.miroir)
	-- jamais plus large que le trajet parcouru : sinon le ruban se replie en panneaux plats
	local trajet = (math.abs(g.vx) + math.abs(g.vy) + math.abs(g.vz)) * (tete - queue) * 0.6
	local mi, d = (queue + tete) / 2, tete - queue
	local ux, uy, uz = travers(g.x + cx + g.vx * mi, g.y + cy + g.vy * mi, g.z + cz + g.vz * mi - GRAVITE * mi * mi / 2,
		g.vx * d, g.vy * d, g.vz * d - GRAVITE * (tete * tete - queue * queue) / 2, 1)
	local px, py, pz, sx, sy, sz, pa, pu
	for k = 0, TRONCONS_JET do
		local p = k / TRONCONS_JET
		local t = Lerp(p, queue, tete)
		local x, y = g.x + cx + g.vx * t, g.y + cy + g.vy * t
		-- presque droit sur sa corde (un quart de la flèche) : un ruban large et courbe se croise encore
		local z = g.z + cz + g.vz * t - GRAVITE * (t * t + 0.75 * (t - queue) * (tete - t)) / 2
		local large = math.min((g.l0 + g.l1 * p * (0.35 + 0.65 * math.min(1, age / 1.4))) * loin, 30 + trajet * 0.85)
		local ex, ey, ez = ux * large / 2, uy * large / 2, uz * large / 2
		local al = 255 * force * (1 - 0.55 * p * lisse(g.monte * 0.8, g.vie * 0.8, age))     -- la retombée s'éclaircit
		if k > 0 then
			quad(PANACHES, px - sx, py - sy, pz - sz, pu, pa, x - ex, y - ey, z - ez, p, al,
				x + ex, y + ey, z + ez, p, al, px + sx, py + sy, pz + sz, pu, pa)
		end
		px, py, pz, sx, sy, sz, pa, pu = x, y, z, ex, ey, ez, al, p
	end
end
-- pied : une nappe qui reste collée au fil de la crête, dense en bas, effilochée en haut
local function pied(s, age)
	if age <= 0 or age >= s.vie then return end
	local force = 255 * s.force * lisse(0, 0.15, age) * (1 - lisse(s.vie * 0.35, s.vie, age))
	local monte = s.haut * (1 - (1 - math.min(1, age / 0.7)) ^ 2)
	local derive = 70 * age
	bandeDe(s.forme, s.miroir)
	for k = 0, 2 do
		local x = s.x + (k - 1) * s.large / 3 + derive * 0.5
		local y, z = creteEn(x)
		local penche = s.penche + 18 * (k - 1)
		-- la texture va du bas (dense) vers le haut (effiloché) ; la bande court le long de la crête
		local demi = s.large / 5
		local y1, z1 = creteEn(x - demi)
		local y2, z2 = creteEn(x + demi)
		local h = monte * (k == 1 and 1 or 0.7)
		quad(PANACHES, x - demi, y1 - 4, z1 - 8, 0.03, force, x - demi * 1.5 + penche, y + 14, z + h, 0.97, force * 0.7,
			x + demi * 1.5 + penche, y + 14, z + h, 0.97, force * 0.7, x + demi, y2 - 4, z2 - 8, 0.03, force)
	end
end

local CRETE, PIEDS_CRETE = {}, {}
-- foyers irréguliers : abscisse, ampleur, nombre de jets, étalement, penchant, départ
local FOYERS = {
	{ x = -90, amp = 0.92, n = 9, e = 150, vx = -30, t = 0.00 }, { x = 150, amp = 0.72, n = 6, e = 120, vx = 130, t = 0.14 },
	{ x = -330, amp = 0.62, n = 5, e = 110, vx = -90, t = 0.27 }, { x = 330, amp = 0.50, n = 3, e = 90, vx = 190, t = 0.40 },
	-- les deux grands panaches de flanc débordent sur le ciel noir, de chaque côté du disque
	{ x = -800, amp = 1.35, n = 7, e = 130, vx = -230, t = 0.30, flanc = true },
	{ x = 640, amp = 1.3, n = 7, e = 120, vx = 270, t = 0.22, flanc = true },
}
for f, Q in ipairs(FOYERS) do
	for i = 1, Q.n do
		local j = f * 100 + i
		local x = Q.x + (alea(j, 1) - 0.5) * Q.e
		local y, z = creteEn(x)
		local vz = (200 + 300 * alea(j, 4) ^ 0.8) * Q.amp
		local hautMax = vz * vz / (2 * GRAVITE)
		CRETE[#CRETE + 1] = { x = x, y = y - 3, z = z - 6, vx = Q.vx * (0.4 + 1.2 * alea(j, 11)) + (alea(j, 2) - 0.5) * 150,
			vy = 10 + 70 * alea(j, 3), vz = vz, monte = vz / GRAVITE, l0 = 14 + 26 * alea(j, 5),
			l1 = (Q.flanc and 210 or 70) + hautMax * (0.35 + 0.55 * alea(j, 6)), vie = 2.1 + 1.6 * alea(j, 7),
			depart = 0.75 + 0.7 * alea(j, 8), force = 0.6 + 0.4 * alea(j, 9), retard = Q.t + 0.34 * alea(j, 10) ^ 1.5,
			forme = 1 + math.floor(alea(j, 12) * 3.999), miroir = alea(j, 13) < 0.5 }
	end
	for i = 1, (Q.flanc and 2 or 3) do
		local j = f * 300 + i
		PIEDS_CRETE[#PIEDS_CRETE + 1] = { x = Q.x + (alea(j, 1) - 0.5) * Q.e * 1.6, large = 150 + 170 * alea(j, 2),
			haut = (55 + 75 * alea(j, 3)) * Q.amp, penche = Q.vx * 0.25, vie = 1.9 + 0.9 * alea(j, 4),
			force = 0.75 + 0.25 * alea(j, 5), retard = Q.t + 0.18 * alea(j, 6),
			forme = alea(j, 7) < 0.5 and 2 or 4, miroir = alea(j, 8) < 0.5 }
	end
end
-- vue de loin, la gerbe grossit un peu pour rester lisible depuis l'arrivée
local function grossir(x, y)
	local d = math.sqrt((x - oeil.x) ^ 2 + (y - oeil.y) ^ 2)
	return 1 + 0.9 * lisse(1600, 4300, d)
end
local function gerbeCrete(age)
	local loin = grossir(0, F.AXE_Y)
	for _, s in ipairs(PIEDS_CRETE) do pied(s, age - s.retard) end
	for _, g in ipairs(CRETE) do jet(g, age - g.retard, loin) end
end
local function preparerPoint(e)
	e.jets = {}
	for j = 1, 16 do
		local ang, v = alea(j, 11) * math.pi * 2, 25 + 105 * alea(j, 12)
		local vz = 120 + 220 * alea(j, 14)
		e.jets[j] = { x = e.x + math.cos(ang) * 8, y = e.y + math.sin(ang) * 8, z = e.z - 4, vx = math.cos(ang) * v + 35,
			vy = math.sin(ang) * v + 12, vz = vz, monte = vz / GRAVITE, l0 = 10 + 12 * alea(j, 15), l1 = 40 + 90 * alea(j, 16),
			vie = 1.5 + 1.2 * alea(j, 17), depart = 0.5 + 0.5 * alea(j, 18), force = 0.65 + 0.35 * alea(j, 19),
			retard = 0.16 * alea(j, 13), forme = 1 + math.floor(alea(j, 20) * 3.999), miroir = alea(j, 21) < 0.5 }
	end
end
local function gerbePoint(age, e)
	local loin = grossir(e.x, e.y)
	for _, g in ipairs(e.jets) do jet(g, age - g.retard, loin) end
end

-- ---------- lancement ----------
local EFFETS = {
	glisse = { duree = 11, dessin = glisse },
	gerbecrete = { duree = 5, dessin = gerbeCrete },
	sable = { duree = 4, dessin = gerbePoint },
}
local minuteries = 0
local function sonPlus(ancre, delai, x, y, z, volume, hauteur, i)
	minuteries = minuteries + 1
	timer.Create("varen_p2_son_" .. minuteries, delai, 1, function()
		if IsValid(ancre) and IsValid(VarenP1.repere()) then
			sound.Play(SONS[1 + i % #SONS], ancre:LocalToWorld(Vector(x, y, z)), 80, hauteur, volume)
		end
	end)
end
local function eteindre()
	for i = 1, minuteries do timer.Remove("varen_p2_son_" .. i) end
	actifs, minuteries = {}, 0
end
local function lancer(nom, ageDepart, c)
	local E = EFFETS[nom]
	if not E then return end
	local e = { nom = nom, E = E, debut = CurTime() - math.max(ageDepart, 0) }
	if nom == "sable" then                               -- sur la dune seulement : au sol plat, la gerbe de la Dalle suffit
		local z = c and F.surface(c.x, c.y)
		if not z or z < 12 then return end
		e.x, e.y, e.z = c.x, c.y, z
		preparerPoint(e)
	end
	-- un même grand effet relancé remplace le précédent : le coût reste borné
	for i = #actifs, 1, -1 do
		if nom ~= "sable" and actifs[i].nom == nom then table.remove(actifs, i) end
	end
	if #actifs >= 4 then table.remove(actifs, 1) end
	actifs[#actifs + 1] = e
	panne = false
	local ancre = VarenP1 and VarenP1.repere()
	if ageDepart > 1 or not IsValid(ancre) then return end
	if nom == "glisse" then
		for i, L in ipairs(LANGUES) do
			for k = 0, 3 do
				local x, y, z = pointLangue(L, -0.2 * k - 0.05, 0)
				sonPlus(ancre, 0.05 + L.t + k * 0.55, x, y, z, 0.55 - 0.08 * k, 55 + 4 * i, i + k)
			end
		end
	elseif nom == "gerbecrete" then
		for k = -3, 3 do
			local y, z = creteEn(k * 160)
			sonPlus(ancre, 0.05 + math.abs(k) * 0.14, k * 160, y, z, 0.9, 62 + math.abs(k) * 5, k + 4)
		end
	end
end
hook.Add("VarenEffet", "varen_p2_effets", function(nom, age, c)
	if nom == "rien" then eteindre() return end
	lancer(nom, age, c)
end)
hook.Add("VarenTout", "varen_p2_effets", eteindre)

local P = Vector()
local function emettre(file, mat, r, v, b, o, avant, gauche, dessus)
	if file.n == 0 then return end
	render.SetMaterial(mat)
	mesh.Begin(MATERIAL_QUADS, file.n)
	for i = 1, file.n do
		local q = file[i]
		for k = 0, 3 do
			local x, y, z = q[5 * k + 1], q[5 * k + 2], q[5 * k + 3]
			P:SetUnpacked(o.x + avant.x * x + gauche.x * y + dessus.x * z, o.y + avant.y * x + gauche.y * y + dessus.y * z,
				o.z + avant.z * x + gauche.z * y + dessus.z * z)
			mesh.Position(P)
			mesh.TexCoord(0, q[5 * k + 4], (k == 0 or k == 1) and q[21] or q[22])
			mesh.Color(r, v, b, math.min(q[5 * k + 5], 255))
			mesh.AdvanceVertex()
		end
	end
	mesh.End()
end

local function dessiner()
	if not allume or not VarenP1 or not MAT_PANACHE then return end
	local ancre = VarenP1.repere()
	if not IsValid(ancre) then return end
	local debut = SysTime()
	local o, avant, gauche, dessus = ancre:GetPos(), ancre:GetForward(), -ancre:GetRight(), ancre:GetUp()
	local d = EyePos() - o
	oeil:SetUnpacked(d:Dot(avant), d:Dot(gauche), d:Dot(dessus))
	FILETS.n, PANACHES.n = 0, 0
	local t = CurTime()
	dessinerVoile(ancre, t)
	for i = #actifs, 1, -1 do
		local e = actifs[i]
		local a = t - e.debut
		if a > e.E.duree then table.remove(actifs, i) else e.E.dessin(a, e) end
	end
	-- sable éclairé par la lune : plus sombre que le disque, plus clair que le ciel
	emettre(FILETS, MAT_FILET, 212, 215, 230, o, avant, gauche, dessus)
	emettre(PANACHES, MAT_PANACHE, 156, 160, 180, o, avant, gauche, dessus)
	local ms = (SysTime() - debut) * 1000
	mesure.images, mesure.ms, mesure.pire = mesure.images + 1, mesure.ms + ms, math.max(mesure.pire, ms)
	mesure.quads = math.max(mesure.quads, FILETS.n + PANACHES.n)
end

hook.Add("PostDrawTranslucentRenderables", "varen_p2_effets", function(prof, ciel)
	if panne or prof or ciel then return end
	local ok, err = pcall(dessiner)
	if not ok then
		panne = true
		print("[varen_dune] effets arrêtés après une erreur : " .. tostring(err))
	end
end)

concommand.Add("varen_dune_effets", function(_, _, args)
	local v = tonumber(args[1] or "")
	if v ~= 0 and v ~= 1 then print("varen_dune_effets <0|1> : coupe ou rallume les effets de la dune chez toi") return end
	allume, panne = v == 1, false
	if not allume then eteindre() end
end)
concommand.Add("varen_dune_apercu", function(_, _, args)
	if args[1] == "sable" then
		lancer("sable", 0, { x = tonumber(args[2] or "") or 0, y = tonumber(args[3] or "") or 2600 })
		return
	end
	if args[1] ~= "glisse" and args[1] ~= "gerbecrete" then print("varen_dune_apercu <glisse|gerbecrete> [âge en s] | sable <x> <y>") return end
	lancer(args[1], tonumber(args[2] or "") or 0)
end)
concommand.Add("varen_dune_effets_diag", function()
	print(string.format("[varen_dune] effets %s : %.3f ms par image en moyenne, pire %.2f ms, %d quads au plus, %d images",
		panne and "en panne" or (allume and "allumés" or "éteints"), mesure.ms / math.max(1, mesure.images), mesure.pire, mesure.quads, mesure.images))
	mesure.images, mesure.ms, mesure.pire, mesure.quads = 0, 0, 0, 0
end)
