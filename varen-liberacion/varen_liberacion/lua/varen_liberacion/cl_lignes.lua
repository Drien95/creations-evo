-- Liberación de Varen, P1 : effets du sol (lignes d'argent, piste, fente, cercle, Traza, traces de pas). Client seulement.
-- Tout est en script (0 posé), relatif au repère donné par le décor (VarenP1.repere). Son sans musique.
-- Les effets joués arrivent du serveur (varen_p1_sv.lua, commande varen_effet du MJ) : même sol chez tous.
-- Console, aucune touche : varen_apercu <séquence> (chez soi seulement)   varen_lignes_resync   varen_lignes_diag

local VERSION = "v8"
local Z = 3.75 + 2.0                 -- 2 u au-dessus de la pierre peinte par le décor : ni flottement ni clignotement
local ARRIVEE_Y = -1400
local ARGENT_R, ARGENT_V, ARGENT_B = 214, 226, 245

-- ---------- état ----------
local S = {}                          -- instant de départ de chaque couche (nil = éteinte)
local Q = { grad = 0, gradMax = 8, allonge = 0, pas = false, cible = nil, fele = nil, estoc = nil }
local traces, grains, minuteries = {}, {}, {}
local pannes, chrono = {}, { images = 0, ms = 0, pire = 0, segments = 0 }

local function age(nom) return S[nom] and (CurTime() - S[nom]) end
local decalage = 0                    -- rattrapage : âge de l'effet rejoué, en secondes (0 en direct)
local function maintenant() return CurTime() - decalage end
local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function prog(nom, duree) local a = age(nom) return a and lisse(0, duree, a) or 0 end

local function garde(nom, f)
	return function(...)
		if pannes[nom] then return end
		local ok, res = pcall(f, ...)
		if not ok then
			pannes[nom] = true
			print("[varen_lignes] " .. nom .. " arrêté après une erreur : " .. tostring(res))
		end
	end
end
local function repere() return VarenP1 and VarenP1.repere() or nil end

-- ---------- sons (jeu de base, jamais de musique) ; entendus seulement par qui est dans la boîte ----------
local SONS = {
	bourdon = "ambient/energy/force_field_loop1.wav",
	pierre = "physics/concrete/boulder_impact_hard1.wav",
	craque = "physics/concrete/concrete_break2.wav",
	roule = "physics/concrete/concrete_break3.wav",
	note = "physics/metal/metal_solid_impact_bullet1.wav",
	compas = "physics/glass/glass_impact_bullet1.wav",
	siffle = "weapons/fx/nearmiss/bulletltor03.wav",
	pas1 = "player/footsteps/sand1.wav",
	pas2 = "player/footsteps/sand2.wav",
	sable = "physics/surfaces/sand_impact_bullet1.wav",
}
local function son(nom, volume, hauteur)
	if decalage > 1 then return end             -- un arrivant ne réentend pas la scène
	if not repere() or not IsValid(LocalPlayer()) then return end
	LocalPlayer():EmitSound(SONS[nom], 75, hauteur or 100, volume or 1, CHAN_STATIC)
end
local boucle, boucleVolume = nil, -1
local function bourdonner(volume)
	if volume <= 0.01 then
		if boucle then boucle:Stop() boucle, boucleVolume = nil, -1 end
		return
	end
	if not IsValid(LocalPlayer()) then return end
	if not boucle then boucle = CreateSound(LocalPlayer(), SONS.bourdon) boucle:PlayEx(0, 160) end
	if math.abs(volume - boucleVolume) > 0.01 then boucleVolume = volume boucle:ChangeVolume(volume, 0.2) end
end
local function plusTard(delai, f)
	if delai > decalage then
		minuteries[#minuteries + 1] = { t = maintenant() + delai, f = f }
		return
	end
	local avant = decalage                      -- déjà passé au moment du rattrapage : joué tout de suite, à son âge
	decalage = avant - delai
	f()
	decalage = avant
end

-- ---------- géométrie, en coordonnées du repère : { x1, y1, x2, y2, demi-largeur, distance d'onde, autres } ----------
local function seg(l, x1, y1, x2, y2, larg, d, plus)
	local s = plus or {}
	s[1], s[2], s[3], s[4], s[5], s[6] = x1, y1, x2, y2, larg, d
	l[#l + 1] = s
	return s
end
local function distArrivee(x, y) return math.sqrt(x * x + (y - ARRIVEE_Y) ^ 2) end
local function suite(graine)                       -- suite fixe : la même image chez tous
	local g = graine
	return function() g = (g * 9301 + 0.49297) % 1 return g end
end
local function arc(l, r, a0, a1, larg, pas, plus)
	local n = math.max(2, math.ceil((a1 - a0) * r / pas))
	for i = 0, n - 1 do
		local a, b = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
		local x1, y1, x2, y2 = r * math.cos(a), r * math.sin(a), r * math.cos(b), r * math.sin(b)
		seg(l, x1, y1, x2, y2, larg, distArrivee((x1 + x2) / 2, (y1 + y2) / 2), plus and plus((a + b) / 2, a, b))
	end
end

-- raccords en onglet : deux segments qui se suivent partagent la même coupe et la même largeur (ni marche ni point)
local function perpendiculaire(s)
	local dx, dy = s[3] - s[1], s[4] - s[2]
	local long = math.max(math.sqrt(dx * dx + dy * dy), 0.01)
	return -dy / long, dx / long
end
local function jointer(l)
	local debuts = {}
	local function cle(x, y) return math.floor(x * 4 + 0.5) .. ":" .. math.floor(y * 4 + 0.5) end
	for _, s in ipairs(l) do
		local px, py = perpendiculaire(s)
		s.m1x, s.m1y, s.m2x, s.m2y, s.k1, s.k2 = px, py, px, py, 1, 1
		if not s.brin then debuts[cle(s[1], s[2])] = s end
	end
	for _, s in ipairs(l) do
		local n = not s.brin and debuts[cle(s[3], s[4])]
		if n and n ~= s then
			local mx, my = s.m2x + n.m1x, s.m2y + n.m1y
			local long2 = mx * mx + my * my
			if long2 > 1 then                                 -- angle trop fermé : on laisse les coupes droites
				mx, my = mx * 2 / long2, my * 2 / long2
				local larg = (s[5] + n[5]) / 2
				s.m2x, s.m2y, n.m1x, n.m1y = mx, my, mx, my
				s.k2, n.k1 = larg / s[5], larg / n[5]
			end
		end
	end
	return l
end

-- coupures : la gravure s'interrompt par endroits (éclat de pierre manquant), toujours aux mêmes places
local function morceau(s, a, b)
	local m = {}
	for k, v in pairs(s) do m[k] = v end
	m[1], m[2], m[3], m[4] = Lerp(a, s[1], s[3]), Lerp(a, s[2], s[4]), Lerp(b, s[1], s[3]), Lerp(b, s[2], s[4])
	local r = s.rail
	if r then m.rail = { Lerp(a, r[1], r[3]), Lerp(a, r[2], r[4]), Lerp(b, r[1], r[3]), Lerp(b, r[2], r[4]) } end
	return m
end
local function entailler(l, graine, rare)
	local sortie, alea = {}, suite(graine)
	for _, s in ipairs(l) do
		local long = math.sqrt((s[3] - s[1]) ^ 2 + (s[4] - s[2]) ^ 2)
		if alea() > rare and long > 24 then
			local milieu, demi = 0.3 + alea() * 0.4, math.min((5 + alea() * 9) / long, 0.22)
			local a, b = morceau(s, 0, milieu - demi), morceau(s, milieu + demi, 1)
			a.pointeFin, b.pointeDebut = true, true
			sortie[#sortie + 1], sortie[#sortie + 2] = a, b
		else
			sortie[#sortie + 1] = s
		end
	end
	return sortie
end
local function effilerCoupures(l)                    -- après jointer : les bords d'une coupure finissent en pointe
	for _, s in ipairs(l) do
		if s.pointeDebut then s.k1 = 0.2 end
		if s.pointeFin then s.k2 = 0.2 end
	end
	return l
end

-- lignes brisées de l'écho ; chacune connaît la place qu'elle prend dans la piste (champ vers)
local function lignesBrisees()
	local l, alea = {}, suite(0.113)
	for y = -1600, 1620, 112 do
		if alea() > 0.28 then
			local x = (alea() - 0.5) * 26
			local long = 56 + alea() * 40
			seg(l, x, y, x + (alea() - 0.5) * 14, y + long, 6, distArrivee(0, y), { vers = { 0, y, 0, y + 112 } })
		end
	end
	for _, r in ipairs({ 380, 690, 900 }) do
		local a = 0
		while a < 6.2 do
			local b = a + 0.13 + alea() * 0.15
			local x, y = r * math.cos(a), r * math.sin(a)
			if alea() > 0.46 and math.abs(x) < 900 then
				local vx, vy = 380 * math.cos(a), 380 * math.sin(a)
				local wx, wy = 380 * math.cos(b), 380 * math.sin(b)
				arc(l, r, a, b, 4.5, 70)
				l[#l].vers = { vx, vy, wx, wy }
			end
			a = a + 0.33
		end
	end
	for _, y in ipairs({ -900, 40, 960 }) do
		for x = -820, 700, 150 do
			if alea() > 0.42 then
				local cote = x < 0 and -140 or 140
				seg(l, x, y + (alea() - 0.5) * 22, x + 62 + alea() * 40, y + (alea() - 0.5) * 22, 4.5, distArrivee(x, y),
					{ vers = { cote, y - 55, cote, y + 55 } })
			end
		end
	end
	return l
end

local function droite(l, x1, y1, x2, y2, larg, pas, d)
	local n = math.max(1, math.ceil(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / pas))
	for i = 0, n - 1 do
		local ax, ay = x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n
		local bx, by = x1 + (x2 - x1) * (i + 1) / n, y1 + (y2 - y1) * (i + 1) / n
		seg(l, ax, ay, bx, by, larg, d and d((ax + bx) / 2, (ay + by) / 2) or distArrivee((ax + bx) / 2, (ay + by) / 2))
	end
end
local function lignesPiste()
	local l = {}
	for _, x in ipairs({ -140, 140 }) do droite(l, x, -1550, x, 1550, 5.5, 100) end
	local debutAxe = #l + 1
	droite(l, 0, -1550, 0, 1550, 3.5, 100)
	for i = debutAxe, #l do l[i].axe = true end
	for _, y in ipairs({ -1550, -300, 300, 1550 }) do droite(l, -140, y, 140, y, 5.5, 70) end
	for _, y in ipairs({ -1100, -700, 700, 1100 }) do droite(l, -60, y, 60, y, 3.5, 60) end
	arc(l, 380, 0, math.pi * 2, 4, 55)
	return l
end

-- la fente : marche au hasard de la dune vers les pieds, ramifiée, plus fine vers sa pointe.
-- Chaque sommet a ses deux bords indépendants (gauche, droit) : aucune bande parallèle, donc pas de « tuyau ».
local FENTE_Y0, FENTE_Y1 = 1880, -1360
local function sommetFente(alea, x, y)
	local base = 15 * (0.25 + 0.75 * lisse(0, 380, y - FENTE_Y1))
	return {
		x = x, y = y,
		g = base * (0.2 + 1.25 * alea()), d = base * (0.2 + 1.25 * alea()),
		fg = 0.15 + 0.75 * alea(), fd = 0.15 + 0.75 * alea(),   -- part de paroi visible de chaque côté
		eclat = alea(), lueur = alea(),
	}
end
local function lignesFente()
	local l, alea = {}, suite(0.731)
	local x, y = 0, FENTE_Y0
	local avant = sommetFente(alea, x, y)
	local function ajouter(sx, sy)                           -- un tronçon entre le sommet d'avant et le suivant
		local apres = sommetFente(alea, sx, sy)
		seg(l, avant.x, avant.y, sx, sy, (avant.g + avant.d) / 2, FENTE_Y0 - avant.y, { p = avant, q = apres })
		avant = apres
	end
	while y > FENTE_Y1 do
		local nx = math.Clamp(x + (alea() - 0.5) * 38 - x * 0.12, -70, 70)
		local ny = y - (18 + alea() * 24)
		ajouter((x + nx) / 2 + (alea() - 0.5) * 17, (y + ny) / 2 + (alea() - 0.5) * 6)
		ajouter(nx, ny)
		if alea() > 0.84 then                                    -- fourche, en trois brins qui s'affinent
			local fx, fy, cote, larg = nx, ny, alea() > 0.5 and 1 or -1, (avant.g + avant.d) / 2
			for k = 1, 3 do
				local gx, gy = fx + cote * (18 + alea() * 36), fy - (4 + alea() * 40)
				seg(l, fx, fy, gx, gy, larg * (0.46 - 0.12 * k), FENTE_Y0 - ny + k * 40, { brin = true })
				fx, fy = gx, gy
			end
		end
		x, y = nx, ny
	end
	return l
end

-- double anneau : chaque point part d'un rail de la piste et se courbe jusqu'au cercle
local function lignesAnneau()
	local l = {}
	for _, c in ipairs({ { 600, 8.5 }, { 680, 6 } }) do
		arc(l, c[1], 0, math.pi * 2, c[2], 34, function(milieu, a, b)
			local ecart = math.abs(math.atan2(math.sin(milieu + math.pi / 2), math.cos(milieu + math.pi / 2)))
			local rail = math.cos(milieu) >= 0 and 140 or -140
			return { ouverture = ecart / math.pi, rail = { rail, c[1] * math.sin(a), rail, c[1] * math.sin(b) } }
		end)
	end
	return l
end
local function lignesGraduations()
	local l = {}
	for k = 0, 7 do
		local a = -math.pi / 2 + math.pi / 8 + k * math.pi / 4
		seg(l, 566 * math.cos(a), 566 * math.sin(a), 718 * math.cos(a), 718 * math.sin(a), 15, 0, { k = k })
	end
	return l
end

local BRISE, FENTE = lignesBrisees(), jointer(lignesFente())

-- vrai si le point est dans la cassure (avec une marge de pierre éclatée)
local function dansFente(x, y)
	for _, s in ipairs(FENTE) do
		if not s.brin and y <= s[2] and y >= s[4] then
			local k = (s[2] - y) / math.max(s[2] - s[4], 0.01)
			local ecart = x - Lerp(k, s[1], s[3])
			return ecart > -Lerp(k, s.p.g, s.q.g) - 7 and ecart < Lerp(k, s.p.d, s.q.d) + 7
		end
	end
	return false
end
-- découpe chaque trait qui traverse la cassure ; le morceau pris dedans porte « sousFente » et s'efface avec elle
local function trancher(l)
	local sortie = {}
	for _, s in ipairs(l) do
		local long = math.sqrt((s[3] - s[1]) ^ 2 + (s[4] - s[2]) ^ 2)
		local n = math.max(1, math.ceil(long / 4))
		local debut, etat = 0, nil
		local bouts = {}
		for i = 0, n - 1 do
			local k = (i + 0.5) / n
			local dedans = not s.axe and dansFente(Lerp(k, s[1], s[3]), Lerp(k, s[2], s[4]))
			if etat ~= nil and dedans ~= etat then
				bouts[#bouts + 1] = { debut, i / n, etat }
				debut = i / n
			end
			etat = dedans
		end
		bouts[#bouts + 1] = { debut, 1, etat }
		if #bouts == 1 and not bouts[1][3] then
			sortie[#sortie + 1] = s
		else
			for j, b in ipairs(bouts) do
				local m = morceau(s, b[1], b[2])
				if b[3] then m.sousFente = (m[2] + m[4]) / 2 end
				if j > 1 then m.pointeDebut = nil end
				if j < #bouts then m.pointeFin = nil end
				sortie[#sortie + 1] = m
			end
		end
	end
	return sortie
end
local PISTE = effilerCoupures(jointer(trancher(entailler(lignesPiste(), 0.417, 0.74))))
local ANNEAU = effilerCoupures(jointer(trancher(entailler(lignesAnneau(), 0.263, 0.86))))
local GRAD = lignesGraduations()

-- ---------- dessin : une file de segments visibles, puis un maillage par couche ----------
local aPeindre, nFile = {}, 0
local function enfiler(x1, y1, x2, y2, larg, alpha, onglet, k1, k2)
	if alpha <= 0.01 then return end
	nFile = nFile + 1
	local f = aPeindre[nFile]
	if not f then f = {} aPeindre[nFile] = f end
	f[1], f[2], f[3], f[4], f[5], f[6] = x1, y1, x2, y2, larg, math.min(alpha, 1)
	f.onglet, f.k1, f.k2 = onglet, k1 or (onglet and onglet.k1) or 1, k2 or (onglet and onglet.k2) or 1
end
local base = { 0, 0, 0, 1, 0, 0, 1 }                      -- origine (3), axe x (2), axe y (2) du repère
local viderCaches                                         -- défini avec le cache des couches immobiles
local function poserBase(e)
	local o = e:LocalToWorld(Vector(0, 0, 0))
	local x = e:LocalToWorld(Vector(1, 0, 0)) - o
	local y = e:LocalToWorld(Vector(0, 1, 0)) - o
	if base[1] ~= o.x or base[2] ~= o.y or base[3] ~= o.z or base[4] ~= x.x or base[5] ~= x.y
		or base[6] ~= y.x or base[7] ~= y.y then viderCaches() end
	base[1], base[2], base[3], base[4], base[5], base[6], base[7] = o.x, o.y, o.z, x.x, x.y, y.x, y.y
end
local point = Vector()
local function sommet(x, y, z, r, v, b, a)
	point:SetUnpacked(base[1] + base[4] * x + base[6] * y, base[2] + base[5] * x + base[7] * y, base[3] + z)
	mesh.Position(point)
	mesh.Color(r, v, b, a)
	mesh.AdvanceVertex()
end
-- un ruban : trois quads (bord, cœur plein d'un côté à l'autre de l'axe, bord), éteint sur les deux bords (aucune arête dure)
local function ruban(f, mult, z, r, v, b, force, centre)
	local x1, y1, x2, y2 = f[1], f[2], f[3], f[4]
	local dx, dy = x2 - x1, y2 - y1
	local long = math.sqrt(dx * dx + dy * dy)
	if long < 0.01 then dx, dy, long = 0, 1, 1 end
	local ux, uy = dx / long, dy / long
	local w1, w2 = f[5] * mult * f.k1, f[5] * mult * f.k2
	local ax, ay, bx, by = -uy * w1, ux * w1, -uy * w2, ux * w2
	local o = f.onglet
	if o then ax, ay, bx, by = o.m1x * w1, o.m1y * w1, o.m2x * w2, o.m2y * w2 end
	local a = 255 * f[6] * force
	local cx1, cy1, cx2, cy2 = ax * centre, ay * centre, bx * centre, by * centre
	sommet(x1 + ax, y1 + ay, z, r, v, b, 0)
	sommet(x2 + bx, y2 + by, z, r, v, b, 0)
	sommet(x2 + cx2, y2 + cy2, z, r, v, b, a)
	sommet(x1 + cx1, y1 + cy1, z, r, v, b, a)
	sommet(x1 + cx1, y1 + cy1, z, r, v, b, a)
	sommet(x2 + cx2, y2 + cy2, z, r, v, b, a)
	sommet(x2 - cx2, y2 - cy2, z, r, v, b, a)
	sommet(x1 - cx1, y1 - cy1, z, r, v, b, a)
	sommet(x1 - ax, y1 - ay, z, r, v, b, 0)                  -- même ordre que le premier bord : la diagonale du
	sommet(x2 - bx, y2 - by, z, r, v, b, 0)                  -- quad part du 1er sommet, et sur un trait effilé
	sommet(x2 - cx2, y2 - cy2, z, r, v, b, a)                -- elle change le dégradé
	sommet(x1 - cx1, y1 - cy1, z, r, v, b, a)
end

local MAT = nil
local function materiaux()
	if MAT then return MAT end
	local function creer(nom, tex, extra)
		local p = { ["$basetexture"] = tex, ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$nocull"] = 1 }
		for k, v in pairs(extra) do p[k] = v end
		return CreateMaterial("varen_lignes_" .. VERSION .. "_" .. nom, "UnlitGeneric", p)
	end
	MAT = {
		lumiere = creer("lumiere", "color/white", { ["$additive"] = 1 }),
		noir = creer("noir", "color/white", { ["$translucent"] = 1 }),
		grain = creer("grain", "particle/particle_glow_04", { ["$translucent"] = 1 }),
		lueur = Material("sprites/light_glow02_add"),
	}
	return MAT
end
local LOT = 480                                            -- segments par lot : 3 quads chacun, bien sous 4 000 quads
local function remplir(debut, fin, mult, z, r, v, b, force, centre)
	for i = debut, fin do ruban(aPeindre[i], mult, z, r, v, b, force, centre) end
end
-- fige : liste de maillages gardés pour cette passe (vide = à construire) ; nil = couche qui bouge, redessinée à chaque image
local function peindre(mat, mult, z, r, v, b, force, centre, fige)
	if nFile == 0 then return end
	render.SetMaterial(mat)
	if not fige or #fige == 0 then
		for debut = 1, nFile, LOT do
			local fin = math.min(debut + LOT - 1, nFile)
			if fige then
				local m = Mesh()
				mesh.Begin(m, MATERIAL_QUADS, (fin - debut + 1) * 3)
				remplir(debut, fin, mult, z, r, v, b, force, centre)
				mesh.End()
				fige[#fige + 1] = m
			else
				mesh.Begin(MATERIAL_QUADS, (fin - debut + 1) * 3)
				remplir(debut, fin, mult, z, r, v, b, force, centre)
				mesh.End()
			end
		end
	end
	if fige then for _, m in ipairs(fige) do m:Draw() end end
end
-- ---------- couches immobiles : la file elle-même est comparée à celle de l'image d'avant ----------
local caches = {}
local function jeter(c)
	for _, liste in ipairs({ c.a, c.b, c.g }) do
		for i = #liste, 1, -1 do liste[i]:Destroy() liste[i] = nil end
	end
end
function viderCaches()
	for _, c in pairs(caches) do jeter(c) end
	caches = {}
end
local function releve(vu, k, valeur)                        -- note la valeur ; vrai si elle a changé
	if vu[k] == valeur then return false end
	vu[k] = valeur
	return true
end
-- rend le cache de la couche si sa file n'a pas bougé depuis l'image précédente, sinon nil
local function figee(nom)
	local c = caches[nom]
	if not c then c = { vu = {}, n = -1, a = {}, b = {}, g = {} } caches[nom] = c end
	local vu, change, k = c.vu, c.n ~= nFile, 0
	c.n = nFile
	for i = 1, nFile do
		local f = aPeindre[i]
		for j = 1, 5 do if releve(vu, k + j, f[j]) then change = true end end
		if releve(vu, k + 6, math.floor(f[6] * 255 + 0.5)) then change = true end
		if releve(vu, k + 7, f.k1) then change = true end
		if releve(vu, k + 8, f.k2) then change = true end
		if releve(vu, k + 9, f.onglet or false) then change = true end
		k = k + 9
	end
	if change then jeter(c) return nil end
	return c
end
local function peindreNoir(nom, mult, z, r, v, b, centre)
	local c = figee(nom)
	peindre(MAT.noir, mult, z, r, v, b, 1, centre, c and c.a)
	nFile = 0
end
-- une ligne d'argent : sillon sombre creusé, halo faible, cœur fin au fond
-- grave = faux pour les effets passagers (onde, estoc, pas) : ils ne creusent pas la pierre
local function peindreArgent(nom, grave)
	chrono.segments = chrono.segments + nFile
	local c = nom and nFile > 0 and figee(nom) or nil
	if grave then peindre(MAT.noir, 1.75, Z - 0.2, 16, 15, 19, 0.85, 0.55, c and c.g) end
	peindre(MAT.lumiere, 1.5, Z, 110, 130, 172, grave and 0.10 or 0.22, 0.18, c and c.a)
	peindre(MAT.lumiere, grave and 0.36 or 0.62, Z + 0.15, ARGENT_R, ARGENT_V, ARGENT_B, grave and 0.82 or 0.9, 0.35, c and c.b)
	nFile = 0
end

-- trait isolé : deux moitiés effilées (un coup de lame, pas un rectangle)
local function enPointe(x1, y1, x2, y2, larg, alpha)
	local mx, my = (x1 + x2) / 2, (y1 + y2) / 2
	local ax, ay = Lerp(0.3, x1, x2), Lerp(0.3, y1, y2)
	local bx, by = Lerp(0.7, x1, x2), Lerp(0.7, y1, y2)
	enfiler(x1, y1, ax, ay, larg, alpha, nil, 0.1, 1)
	enfiler(ax, ay, bx, by, larg, alpha, nil, 1, 1)
	enfiler(bx, by, x2, y2, larg, alpha, nil, 1, 0.1)
end

-- ---------- ce que chaque couche met dans la file ----------
local function front(nom, duree, portee) return S[nom] and (math.Clamp(age(nom) / duree, 0, 1) * (portee + 240)) or 0 end
local function parOnde(f, d) return math.Clamp((f - d) / 220, 0, 1) end
local function tete(f, d) return math.max(0, 1 - math.abs(f - d - 130) / 150) end   -- éclat au passage de l'onde

local function couchesBrisees()
	if not S.brise then return end
	local f, glisse = front("brise", 8, 3500), prog("raccord", 5)
	local fondu = 1 - prog("raccordFin", 2.5)
	for i, s in ipairs(BRISE) do
		local niveau = parOnde(f, s[6]) * (0.72 + 0.8 * tete(f, s[6])) * fondu
		if S.palir then niveau = niveau * (1 - 0.6 * lisse(0, 1.2, age("palir") - ((i * 37) % 60) / 7)) end
		if S.silence and i ~= 4 then niveau = niveau * (1 - lisse(0, 0.8, age("silence") - (i % 9) / 8)) end
		if S.silence and i == 4 then niveau = 1 end
		if S.eteint then niveau = niveau * (1 - prog("eteint", 3)) end
		if S.dormant then niveau = niveau * (S.raccord and (0.28 + 0.72 * prog("raccord", 2)) or 0.28) end
		local v = s.vers
		if glisse > 0 and v then
			enPointe(Lerp(glisse, s[1], v[1]), Lerp(glisse, s[2], v[2]), Lerp(glisse, s[3], v[3]), Lerp(glisse, s[4], v[4]), s[5], niveau)
		else
			enPointe(s[1], s[2], s[3], s[4], s[5], niveau)
		end
	end
end
-- part d'axe encore entière à la hauteur y : la fente le remplace au passage de son front
local function axeEntier(y)
	if not S.fente or y > FENTE_Y0 or y < FENTE_Y1 then return 1 end
	return 1 - parOnde(front("fente", 8, 3300), FENTE_Y0 - y)
end
local function couchePiste()
	if not S.piste then return end
	local f = front("piste", 6, 3300)
	local pale = (1 - 0.62 * prog("faible", 1)) * (1 - 0.85 * prog("anneau", 5))   -- état 5 : à peine, puis elle devient le cercle
	local nom = age("nom")
	local fNom = nom and (nom / 0.9 * 3300) or 0
	for i, s in ipairs(PISTE) do
		local n = parOnde(f, s[6]) * (0.7 + 0.7 * tete(f, s[6])) * pale
		if S.coupe then n = n * (s.axe and 0.5 or (1 - prog("coupe", 0.8))) end
		if nom then                                          -- sommet : tout s'allume de l'escrimeur vers Varen
			local allume = math.Clamp((fNom - (1550 - s[2])) / 200, 0, 1)
			n = n + allume * (1.3 - 0.35 * lisse(1, 6, nom))
		end
		if s.axe then n = math.min(n, 1) * axeEntier((s[2] + s[4]) / 2) end
		if s.sousFente then n = math.min(n, 1) * axeEntier(s.sousFente) end
		enfiler(s[1], s[2], s[3], s[4], s[5] * (nom and 1.35 or 1), n, s)
	end
	if Q.allonge > 0 then                                    -- l'orgueil : les rails s'allongent vers la dune
		local fin = 1550 + Q.allonge
		for _, x in ipairs({ -140, 140 }) do enfiler(x, 1550, x, fin, 5.5, 0.7 * pale) end
		enfiler(0, 1550, 0, fin, 3.5, 0.7 * pale * axeEntier(1550 + Q.allonge / 2))
	end
end
local function couchesGardeEtFelure()
	if S.garde and not S.coupe then
		local n = prog("garde", 0.5) * (0.85 + 0.15 * math.sin(CurTime() * 3))
		for _, y in ipairs({ -300, 300 }) do enPointe(-86, y, 86, y, 10, n) end
	end
	local f = Q.fele
	if not f then return end
	local a = CurTime() - f.t
	local ouvre = lisse(0, 0.35, a)
	for _, s in ipairs(f.traits) do
		if s[6] <= ouvre then enfiler(s[1], s[2], s[3], s[4], s[5], 0.9 - 0.45 * lisse(1, 4, a)) end
	end
end
local function couchesAnneau()
	if not S.anneau then return end
	local p = prog("anneau", 8)
	local courbe = lisse(0, 0.75, p)
	local eclat = S.eclat and 0.25 or 0
	local reste = 1 - prog("eteint", 3)
	for _, s in ipairs(ANNEAU) do
		local n = math.Clamp((lisse(0, 1, p) * 1.15 - s.ouverture) / 0.12, 0, 1) * (0.78 + eclat) * reste
		if s.sousFente and courbe > 0.999 then n = n * axeEntier(s.sousFente) end
		local r = s.rail
		enfiler(Lerp(courbe, r[1], s[1]), Lerp(courbe, r[2], s[2]), Lerp(courbe, r[3], s[3]), Lerp(courbe, r[4], s[4]), s[5], n, courbe > 0.999 and s or nil)
	end
	if p < 0.98 then return end
	for _, s in ipairs(GRAD) do
		local allumee = s.k < math.min(Q.grad, Q.gradMax)
		local neuve = allumee and s.k == Q.grad - 1 and math.max(0, 1 - (age("grad") or 9) / 1.2) or 0
		if allumee then enPointe(s[1], s[2], s[3], s[4], s[5] * (1 + neuve * 0.9), reste)
		else enfiler(Lerp(0.3, s[1], s[3]), Lerp(0.3, s[2], s[4]), Lerp(0.7, s[1], s[3]), Lerp(0.7, s[2], s[4]), 3, 0.22 * reste) end
	end
end
local function coucheTraza()
	if not S.traza then return end
	local a = age("traza")
	if a > 10 then S.traza = nil return end
	local cible = IsValid(Q.cible) and Q.cible or LocalPlayer()
	local e = repere()
	if not e or not IsValid(cible) then return end
	local c = e:WorldToLocal(cible:GetPos())
	local reste = 1 - lisse(7, 10, a)
	local function cercle(r, larg, alpha)
		local n = math.Clamp(math.floor(r / 14), 24, 110)
		for i = 0, n - 1 do
			local u, v = i / n * math.pi * 2, (i + 1) / n * math.pi * 2
			enfiler(c.x + r * math.cos(u), c.y + r * math.sin(u), c.x + r * math.cos(v), c.y + r * math.sin(v), larg, alpha)
		end
	end
	for i = 0, 3 do
		local ph = (a * 0.42 + i / 4) % 1
		cercle(36 + ph * 560, 3.2, (1 - ph) * lisse(0, 0.12, ph) * reste)
	end
	for _, r in ipairs({ 26, 34 }) do cercle(r, 2, 0.8 * reste * lisse(0, 1, a)) end
	if a > 1.2 and a < 6 then                                -- l'onde qui parcourt tout le désert
		local r = 60 + (a - 1.2) / 4.8 * 3700
		cercle(r, 16, (1 - lisse(3.8, 6, a)))
		cercle(r * 0.93, 5, 0.6 * (1 - lisse(3.8, 6, a)))
	end
end
local function coucheEstoc()
	local q = Q.estoc
	if not q then return end
	local a = CurTime() - q.t
	if a > 1.6 then Q.estoc = nil return end
	local k, fond = lisse(0, 0.5, a), 1 - lisse(1.0, 1.6, a)
	local x, y = Lerp(k, q.x1, q.x2), Lerp(k, q.y1, q.y2)
	enfiler(q.x1, q.y1, x, y, 4, 0.8 * fond)
	enfiler(Lerp(math.max(0, k - 0.18), q.x1, q.x2), Lerp(math.max(0, k - 0.18), q.y1, q.y2), x, y, 7, fond)
end
local function couchePas()
	for i = #traces, 1, -1 do
		local t = traces[i]
		local a = CurTime() - t.t
		if a > 6 then
			table.remove(traces, i)
		else
			local n = lisse(0, 0.15, a) * (1 - lisse(1.5, 6, a))
			-- semelle (large) et talon (court), dans le sens de la marche
			enPointe(t.x - t.dx * 3, t.y - t.dy * 3, t.x + t.dx * 13, t.y + t.dy * 13, 5.5, n)
			enPointe(t.x - t.dx * 13, t.y - t.dy * 13, t.x - t.dx * 4, t.y - t.dy * 4, 4.5, n * 0.85)
		end
	end
end

-- la fente : lèvres de pierre cassée, vide noir, deux arêtes d'argent
local function ouvertureFente(s)
	local f = front("fente", 8, 3300)
	local n = parOnde(f, s[6])
	if S.fermeture then n = n * (1 - math.Clamp((front("fermeture", 8, 3600) - (3600 - s[6])) / 260, 0, 1)) end
	if S.eteint then n = n * (1 - prog("eteint", 3)) end
	return n, f
end
local function ouvertureSommet(y) return (ouvertureFente({ [6] = FENTE_Y0 - y })) end

-- bande en travers : ecarts(s, v, n) donne les bords gauche et droit du sommet v ; frange = fondu hors des bords
local function polygoneFente(mat, z, r, v, b, force, frange, ecarts)
	local nb = 0
	for _, s in ipairs(FENTE) do if not s.brin then nb = nb + 1 end end
	render.SetMaterial(mat)
	mesh.Begin(MATERIAL_QUADS, nb * 3)
	for _, s in ipairs(FENTE) do
		if not s.brin then
			local n1, n2 = ouvertureSommet(s[2]), ouvertureSommet(s[4])
			local g1, d1 = ecarts(s.p)
			local g2, d2 = ecarts(s.q)
			local a1, a2 = s[1] - g1 * n1, s[1] + d1 * n1
			local c1, c2 = s[3] - g2 * n2, s[3] + d2 * n2
			local o1, o2 = 255 * force * n1, 255 * force * n2
			sommet(a1 - frange * n1, s[2], z, r, v, b, 0) sommet(c1 - frange * n2, s[4], z, r, v, b, 0)
			sommet(c1, s[4], z, r, v, b, o2) sommet(a1, s[2], z, r, v, b, o1)
			sommet(a1, s[2], z, r, v, b, o1) sommet(c1, s[4], z, r, v, b, o2)
			sommet(c2, s[4], z, r, v, b, o2) sommet(a2, s[2], z, r, v, b, o1)
			sommet(a2 + frange * n1, s[2], z, r, v, b, 0) sommet(c2 + frange * n2, s[4], z, r, v, b, 0)
			sommet(c2, s[4], z, r, v, b, o2) sommet(a2, s[2], z, r, v, b, o1)
		end
	end
	mesh.End()
end
local function levres(v) return v.g, v.d end
local function trou(v) return v.g * (1 - v.fg), v.d * (1 - v.fd) end     -- plus étroit que les lèvres, décentré
local function eclats()                                  -- arêtes cassées : courtes, rares, tantôt d'un bord tantôt de l'autre
	for _, s in ipairs(FENTE) do
		local v, w = s.p, s.q
		if not s.brin and v and v.eclat > 0.72 then
			local n = ouvertureSommet(s[2])
			local c = v.eclat > 0.86 and 1 or -1
			local e1 = c * (c > 0 and v.d or v.g)
			local e2 = c * (c > 0 and w.d or w.g)
			enPointe(s[1] + e1 * n, s[2], Lerp(0.75, s[1] + e1 * n, s[3] + e2 * n), Lerp(0.75, s[2], s[4]), 2.2, 0.7 * n)
		end
	end
end
local function pochesDeLueur(f)                          -- au fond du trou, par endroits seulement
	for _, s in ipairs(FENTE) do
		local v, w = s.p, s.q
		if not s.brin then
			local n, passage = ouvertureSommet(s[2]), tete(f, s[6])
			local vie = math.max(0, v.lueur - 0.7) / 0.3
			vie = vie * (0.75 + 0.25 * math.sin(CurTime() * 1.4 + s[6] * 0.037)) + 0.7 * passage
			if vie > 0.02 then
				local g1, d1 = trou(v)
				local g2, d2 = trou(w)
				enPointe(s[1] + (d1 - g1) / 2 * n, s[2], s[3] + (d2 - g2) / 2 * n, s[4], math.min(d1 + g1, d2 + g2) * 0.22 * n, n * math.min(vie, 1))
			end
		end
	end
end
local function dessinerFente()
	if not S.fente then return end
	local f = front("fente", 8, 3300)
	polygoneFente(MAT.noir, Z - 0.5, 22, 21, 25, 0.5, 15, levres)      -- pierre meurtrie autour
	polygoneFente(MAT.noir, Z - 0.4, 33, 31, 37, 1, 1.5, levres)       -- parois
	polygoneFente(MAT.noir, Z - 0.25, 2, 2, 3, 1, 3.5, trou)           -- le vide, qui laisse voir les parois inégalement
	for _, s in ipairs(FENTE) do                                      -- fourches : fissures sombres
		if s.brin then local n = ouvertureFente(s) enfiler(s[1], s[2], s[3], s[4], s[5] * n * 1.3, n, s) end
	end
	peindreNoir("fourches", 1, Z - 0.3, 6, 6, 8, 0.45)
	eclats()
	peindreNoir("eclats", 1, Z - 0.1, 118, 113, 120, 0.35)
	pochesDeLueur(f)
	peindre(MAT.lumiere, 2.6, Z, 60, 80, 140, 0.16, 0.05)
	peindre(MAT.lumiere, 0.7, Z + 0.1, 140, 165, 225, 0.5, 0.15)
	nFile = 0
end

-- ---------- gerbes de sable : grains ronds, suspendus pendant le silence ----------
local function gerbe(x, y, combien, force)
	if decalage > 1 then return end
	for _ = 1, combien do
		if #grains >= 320 then table.remove(grains, 1) end
		grains[#grains + 1] = { x = x + math.Rand(-14, 14), y = y + math.Rand(-14, 14), z = Z, vx = math.Rand(-55, 55),
			vy = math.Rand(-55, 55), vz = math.Rand(60, 230) * force, t = 0, vie = math.Rand(1.2, 2.6), r = math.Rand(2.5, 9) }
	end
end
local function bougerGrains(dt)
	for i = #grains, 1, -1 do
		local g = grains[i]
		g.t = g.t + dt
		g.vz = g.vz - 300 * dt
		g.x, g.y, g.z = g.x + g.vx * dt, g.y + g.vy * dt, math.max(Z, g.z + g.vz * dt)
		if g.z <= Z then g.vx, g.vy = g.vx * 0.9, g.vy * 0.9 end
		if g.t > g.vie then table.remove(grains, i) end
	end
end
local teinteGrain = Color(150, 150, 158, 255)
local function dessinerGrains()
	if #grains == 0 then return end
	render.SetMaterial(MAT.grain)
	for _, g in ipairs(grains) do
		point:SetUnpacked(base[1] + base[4] * g.x + base[6] * g.y, base[2] + base[5] * g.x + base[7] * g.y, base[3] + g.z)
		teinteGrain.a = 150 * (1 - g.t / g.vie)
		local d = g.r * (1 + g.t)
		render.DrawSprite(point, d, d * 0.85, teinteGrain)
	end
end
local function teteDeFente()
	local a = age("fente")
	if not a or a > 8 then return end
	local f = front("fente", 8, 3300) - 150
	for _, s in ipairs(FENTE) do
		if not s.brin and s[6] >= f then
			point:SetUnpacked(base[1] + base[4] * s[1] + base[6] * s[2], base[2] + base[5] * s[1] + base[7] * s[2], base[3] + Z + 6)
			render.SetMaterial(MAT.lueur)
			render.DrawSprite(point, 90, 40, color_white)
			return
		end
	end
end

local compterImage = nil                                  -- posé plus bas par le banc de coût
local function dessiner(e)
	materiaux()
	poserBase(e)
	nFile, chrono.segments = 0, 0
	render.FogMode(MATERIAL_FOG_NONE)
	render.CullMode(MATERIAL_CULLMODE_NONE)
	render.OverrideDepthEnable(true, false)
	dessinerFente()
	couchesBrisees()
	peindreArgent("brisees", true)
	couchePiste()
	peindreArgent("piste", true)
	couchesAnneau()
	peindreArgent("anneau", true)
	couchesGardeEtFelure()
	coucheTraza()
	coucheEstoc()
	couchePas()
	peindreArgent()
	teteDeFente()
	dessinerGrains()
	render.OverrideDepthEnable(false, false)
	render.CullMode(MATERIAL_CULLMODE_CCW)
end
hook.Add("PostDrawTranslucentRenderables", "varen_p1_lignes_dessin", garde("dessin", function(prof, ciel)
	if prof or ciel or next(S) == nil and #traces == 0 and not Q.fele and not Q.estoc then return end
	local e = repere()
	if not e then return end
	local debut = SysTime()
	dessiner(e)
	local ms = (SysTime() - debut) * 1000
	chrono.images, chrono.ms, chrono.pire = chrono.images + 1, chrono.ms + ms, math.max(chrono.pire, ms)
	if compterImage then compterImage(ms) end
end))

-- ---------- pas de Varen : une trace tous les 34 u parcourus au sol ----------
local function poserTrace(x, y, dx, dy, cote, quand)
	if #traces >= 60 then table.remove(traces, 1) end
	traces[#traces + 1] = { x = x - dy * 7 * cote, y = y + dx * 7 * cote, dx = dx, dy = dy, t = quand }
end
local dernierPas, cotePas = nil, 1
local function suivrePas(e)
	if not Q.pas then dernierPas = nil return end
	local cible = Q.porteur                              -- le joueur choisi pour les traces ; parti : plus de traces
	if not IsValid(cible) or not cible:IsOnGround() then return end
	local p = e:WorldToLocal(cible:GetPos())
	if not dernierPas then dernierPas = { p.x, p.y } return end
	local dx, dy = p.x - dernierPas[1], p.y - dernierPas[2]
	local long = math.sqrt(dx * dx + dy * dy)
	if long < 34 then return end
	dernierPas = { p.x, p.y }
	if long > 200 then gerbe(p.x, p.y, 40, 0.8) return end       -- pas éclair : pas de trace, une gerbe
	cotePas = -cotePas
	poserTrace(p.x, p.y, dx / long, dy / long, cotePas, CurTime())
	son(cotePas > 0 and "pas1" or "pas2", 0.55, 90)
end

local avant = CurTime()
local function volumeBourdon()
	if S.silence or S.coupe or S.eteint then return 0 end
	if S.brise and age("brise") < 9 then return 0.22 end
	if S.piste and age("piste") < 7 then return 0.25 end
	if S.anneau then return 0.16 end
	return 0
end
hook.Add("Think", "varen_p1_lignes_temps", garde("temps", function()
	local dt = math.min(CurTime() - avant, 0.05)
	avant = CurTime()
	for i = #minuteries, 1, -1 do
		if CurTime() >= minuteries[i].t then table.remove(minuteries, i).f() end
	end
	if not (S.silence or S.coupe) then bougerGrains(dt) end
	local e = repere()
	bourdonner(e and volumeBourdon() or 0)
	if e then suivrePas(e) end
end))

-- ---------- les effets, un par nom (le conducteur du MJ appellera cette table) ----------
local function toutEteindre()
	S, Q.grad, Q.gradMax, Q.allonge, Q.pas, Q.fele, Q.estoc, Q.porteur = {}, 0, 8, 0, false, nil, nil, nil
	traces, grains, minuteries = {}, {}, {}
	viderCaches()
	bourdonner(0)
end
local function partir(nom) S[nom] = maintenant() end
local function pointLocal(p)
	local e = repere()
	if not e then return 0, 0 end
	local l = e:WorldToLocal(p)
	return l.x, l.y
end

local EFFETS = {}
EFFETS.brisees = function() S.silence, S.palir, S.eteint, S.dormant = nil, nil, nil, nil partir("brise") end
EFFETS.dormantes = function() S.brise, S.dormant = maintenant() - 20, maintenant() end   -- l'écho, éteint (état 2)
EFFETS.palir = function() partir("palir") end
EFFETS.silence = function() partir("silence") end
EFFETS.raccord = function()
	if not S.brise then S.brise = maintenant() - 20 end
	S.silence, S.palir = nil, nil
	partir("raccord")
	son("pierre", 0.5, 70)
	plusTard(2.5, function() son("pierre", 0.4, 60) end)
	plusTard(4.5, function() partir("piste") partir("raccordFin") end)
end
EFFETS.piste = function() partir("piste") end
EFFETS.garde = function() partir("garde") son("note", 0.8, 165) end
EFFETS.fele = function(_, c)
	local x, y = c.x, c.y
	local h = suite((math.floor(x * 7 + y * 13) % 97) / 97)      -- même fêlure chez tous
	local function entre(a, b) return a + (b - a) * h() end
	local traits = {}
	for k = 0, 6 do
		local a, cx, cy = k * 0.9 + entre(-0.25, 0.25), x, y
		for j = 1, 3 do
			local nx, ny = cx + math.cos(a) * entre(18, 38), cy + math.sin(a) * entre(18, 38)
			traits[#traits + 1] = { cx, cy, nx, ny, 3.2 - j * 0.8, (j - 1) / 3 }
			cx, cy, a = nx, ny, a + entre(-0.6, 0.6)
		end
	end
	Q.fele = { t = maintenant(), traits = traits }
	son("craque", 0.55, 135)
end
EFFETS.allonger = function() Q.allonge = math.min(Q.allonge + 110, 330) son("roule", 0.3, 60) end
EFFETS.coupe = function() partir("coupe") end               -- silence avant le nom : seul l'axe reste
EFFETS.nom = function()
	S.coupe = nil
	if not S.piste then S.piste = maintenant() - 20 end
	partir("nom")
	for i, h in ipairs({ 150, 188, 225 }) do plusTard(0.7 + i * 0.04, function() son("note", 0.9, h) end) end
end
EFFETS.fente = function()
	S.fermeture = nil
	partir("fente")
	son("craque", 1, 75)
	for i = 1, 8 do
		plusTard(i * 0.9, function()
			local d = i * 0.9 / 8 * 3540 - 150
			for _, s in ipairs(FENTE) do
				if not s.brin and s[6] >= d then gerbe(s[1], s[2], 26, 1) break end
			end
			son(i % 2 == 0 and "roule" or "sable", 0.6, 70 + i * 4)
		end)
	end
end
EFFETS.fermer = function() partir("fermeture") son("roule", 0.5, 55) end
EFFETS.cercle = function()
	Q.grad, Q.gradMax = 0, 8
	partir("anneau")
	if S.piste and not S.faible then partir("faible") end
	plusTard(1, function() son("compas", 0.5, 60) end)
	plusTard(7.8, function() son("note", 0.9, 120) end)
end
EFFETS.grad = function(n)
	Q.grad = math.Clamp(n or (Q.grad + 1), 0, 8)
	partir("grad")
	son("compas", 0.8, 80 + Q.grad * 9)
end
EFFETS.instinct = function() Q.grad = 0 partir("grad") son("roule", 0.7, 45) end
EFFETS.lame = function() S.silence = nil Q.grad, Q.gradMax = 8, 7 partir("eclat") son("note", 1, 100) end
EFFETS.traza = function()
	partir("traza")
	son("pierre", 0.7, 45)
	plusTard(1.2, function() son("sable", 0.9, 55) end)
	plusTard(0.8, function() EFFETS.fermer() end)
end
EFFETS.estoc = function(_, c)                                -- du point visé par le MJ vers la cible
	Q.estoc = { t = maintenant(), x1 = c.x2, y1 = c.y2, x2 = c.x, y2 = c.y }
	son("siffle", 1, 80)
end
EFFETS.pas = function(n) Q.pas = n == 1 end
EFFETS.cible = function() end                                -- la cible elle-même est posée à la réception
EFFETS.pasdemo = function()                                  -- essai du MJ seul : une marche le long de l'axe
	for i = 0, 18 do poserTrace(70, -1100 + i * 36, 0, 1, i % 2 == 0 and 1 or -1, CurTime() - (18 - i) * 0.22) end
end
EFFETS.sable = function(_, c) gerbe(c.x, c.y, 70, 1) son("sable", 0.9, 80) end
EFFETS.retombee = function() partir("eteint") S.silence, S.coupe = nil, nil end
EFFETS.rien = toutEteindre
EFFETS.refermer = EFFETS.fermer                             -- 5.8 rejouée : la fente reste refermée
EFFETS.fuite = function(_, c) gerbe(c.x, c.y, 90, 1.5) son("sable", 1, 65) end   -- là où était la silhouette
EFFETS.suspens = function()                                  -- le sable part en l'air, puis tout se fige
	for k = 0, 7 do
		local a = k * math.pi / 4 + 0.3
		gerbe(420 * math.cos(a), 420 * math.sin(a), 22, 1.1)
	end
	plusTard(0.55, function() partir("silence") end)
end

-- état du sol à chaque séquence de sequence.md : ce qui est déjà là (posé fini), puis l'effet de la séquence
local APERCUS = {
	["1.2"] = { {}, "brisees" }, ["1.4c"] = { { "brise" }, "palir" }, ["1.5"] = { { "brise" }, "silence" },
	["2.1"] = { {} }, ["2.2"] = { { "brise" }, "raccord" }, ["2.5"] = { { "piste" }, "garde" },
	["2.6b"] = { { "piste", "garde" }, "fele" }, ["2.6c"] = { { "piste", "garde" }, "allonger" },
	["2.7"] = { { "piste", "garde" }, "coupe" }, ["2.8"] = { { "piste" }, "nom" },
	["5.1"] = { { "piste", "faible" } }, ["5.2"] = { { "piste", "faible" }, "fente" },
	["5.4"] = { { "piste", "faible", "fente" }, "cercle" }, ["5.5"] = { { "fente", "anneau" }, "grad" },
	["5.7"] = { { "fente", "anneau" }, "lame" }, ["5.8"] = { { "fente", "anneau" }, "traza" },
	["5.9"] = { { "anneau" }, "retombee" },
}
local function contexteLocal()                              -- aperçu chez soi : les points viennent de ce joueur
	local x, y = pointLocal(LocalPlayer():GetPos())
	local x2, y2 = pointLocal(LocalPlayer():GetEyeTrace().HitPos)
	if (x2 - x) ^ 2 + (y2 - y) ^ 2 < 6400 then x2, y2 = 0, 450 end
	return { x = x, y = y, x2 = x2, y2 = y2 }
end
local function apercu(id)
	local a = APERCUS[id]
	if not a then print("[varen_lignes] séquence inconnue : " .. tostring(id)) return end
	toutEteindre()
	for _, couche in ipairs(a[1]) do S[couche] = CurTime() - 30 end
	if id == "5.7" or id == "5.8" then Q.grad = 8 end
	if id == "5.5" then Q.grad = 4 end
	if a[2] then EFFETS[a[2]](nil, contexteLocal()) end
end

-- ---------- banc de coût : chaque état du sol sur de vraies images (20 de chauffe, 90 mesurées) ----------
local mesure = nil
local function etatSuivant()
	mesure.i, mesure.n, mesure.ms, mesure.pire = mesure.i + 1, -20, 0, 0
	local id = mesure.ids[mesure.i]
	if not id then
		print(string.format("[varen_cout] fin : moyenne des %d états %.2f ms", #mesure.ids, mesure.somme / #mesure.ids))
		mesure = nil
		toutEteindre()
		return
	end
	apercu(id)
	local t = CurTime()
	for couche, debut in pairs(S) do if debut > t - 0.5 then S[couche] = t - 4 end end   -- l'effet de la séquence, à mi-course
	minuteries = {}
end
local function compter(ms)
	mesure.n = mesure.n + 1
	if mesure.n <= 0 then return end
	mesure.ms, mesure.pire = mesure.ms + ms, math.max(mesure.pire, ms)
	if mesure.n < 90 then return end
	mesure.somme = mesure.somme + mesure.ms / 90
	print(string.format("[varen_cout] %s : %.2f ms, pire %.1f ms, segments %d", mesure.ids[mesure.i], mesure.ms / 90, mesure.pire, chrono.segments))
	etatSuivant()
end
concommand.Add("varen_lignes_banc", function(_, _, args)             -- [premier] [nombre] : par tranches au banc
	pannes = {}
	compterImage = function(ms) if mesure then compter(ms) end end
	local ids = table.GetKeys(APERCUS)
	table.sort(ids)
	table.RemoveByValue(ids, "2.1")                      -- aucune couche allumée : rien à chronométrer
	local premier, nombre = tonumber(args[1] or "") or 1, tonumber(args[2] or "") or #ids
	local tranche = {}
	for i = premier, math.min(premier + nombre - 1, #ids) do tranche[#tranche + 1] = ids[i] end
	if #tranche == 0 then return end
	mesure = { ids = tranche, i = 0, somme = 0 }
	etatSuivant()
end)

-- ---------- partage : ce que le serveur envoie (le MJ tape varen_effet) ----------
net.Receive("varen_p1_effet", function()
	local nom, n, ageEffet = net.ReadString(), net.ReadInt(8), net.ReadFloat()
	local c = { x = net.ReadFloat(), y = net.ReadFloat(), x2 = net.ReadFloat(), y2 = net.ReadFloat() }
	local cible = net.ReadEntity()
	-- les autres pièces écoutent ici : dune (3e argument), puis scène, acteurs et objets (points, nombre, joueur)
	hook.Run("VarenEffet", nom, math.max(ageEffet, 0), { x = c.x2, y = c.y2 }, c, n, cible)
	local f = EFFETS[nom]
	if not f then return end
	pannes = {}
	decalage = math.max(ageEffet, 0)
	local ok, err = pcall(function()
		f(n >= 0 and n or nil, c)
		local joueur = IsValid(cible) and cible or nil   -- après l'effet : « rien » remet tout à zéro
		if nom == "pas" then
			Q.porteur, dernierPas = joueur, nil            -- propre aux traces : les autres effets ne le déplacent pas
			print("[varen_lignes] traces : " .. (Q.pas and joueur and joueur:Nick() or "arrêtées"))
		elseif nom ~= "ombre" and nom ~= "hollow" and nom ~= "duelmj" then    -- ceux-là désignent un autre joueur que Varen
			Q.cible = joueur
		end
	end)
	local rattrape = decalage > 1
	decalage = 0                                       -- toujours remis, même après une erreur
	if not ok then print("[varen_lignes] effet " .. nom .. " en erreur : " .. tostring(err)) return end
	if nom == "cible" then print("[varen_lignes] cible : " .. (IsValid(Q.cible) and Q.cible:Nick() or "aucune")) end
	print("[varen_lignes] effet " .. nom .. (rattrape and string.format(" rattrapé (%.0f s)", ageEffet) or ""))
end)
net.Receive("varen_p1_tout", function()
	toutEteindre()
	hook.Run("VarenTout")
	if VarenP1 and VarenP1.effacer then VarenP1.effacer() end
	print("[varen_lignes] tout éteint par le serveur")
end)
local function demanderEtat()
	if util.NetworkStringToID("varen_p1_demande") == 0 then
		print("[varen_lignes] serveur absent : aperçus seulement")
		return
	end
	net.Start("varen_p1_demande")
	net.SendToServer()
end
concommand.Add("varen_lignes_resync", function()
	toutEteindre()
	demanderEtat()
end)
hook.Add("InitPostEntity", "varen_p1_lignes_arrivee", function() timer.Simple(5, demanderEtat) end)
concommand.Add("varen_apercu_sol", function(_, _, args)
	pannes = {}
	apercu(args[1])
	print("[varen_lignes] aperçu " .. tostring(args[1]))
end)
concommand.Add("varen_lignes_diag", function()
	local manquants = {}
	for nom, chemin in pairs(SONS) do
		if not file.Exists("sound/" .. chemin, "GAME") then manquants[#manquants + 1] = nom end
	end
	materiaux()
	print(string.format("[varen_lignes] %s repère %s, segments %d, brisées %d, piste %d, fente %d, anneau %d",
		VERSION, tostring(repere()), chrono.segments, #BRISE, #PISTE, #FENTE, #ANNEAU))
	local allumees = table.GetKeys(S)
	table.sort(allumees)
	print(string.format("[varen_lignes] couches : %s ; minuteries %d, grains %d, traces %d",
		#allumees > 0 and table.concat(allumees, " ") or "aucune", #minuteries, #grains, #traces))
	print(string.format("[varen_lignes] dessin : %.2f ms par image (processeur), pire %.1f ms, %d images ; sons absents : %s ; grain %s",
		chrono.ms / math.max(chrono.images, 1), chrono.pire, chrono.images,
		#manquants > 0 and table.concat(manquants, " ") or "aucun", MAT.grain:GetTexture("$basetexture"):IsError() and "ABSENT" or "ok"))
	chrono.images, chrono.ms, chrono.pire = 0, 0, 0
end)

hook.Add("ShutDown", "varen_p1_lignes_fin", function() bourdonner(0) end)
print("[varen_lignes] chargé " .. VERSION)
