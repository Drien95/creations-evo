-- Client : ambiance (lumières des lanternes, vie sur le lac, cendres, brume) et signes des 3 vagues.
-- sceau4b_ambiance 0/1. Tout est calculé à partir de l'heure et de cases fixes : aucune particule à gérer.
local cv = CreateClientConVar("sceau4b_ambiance", "1", true, false, "Ambiance du Pavillon", 0, 1)
local V = Vector
local LUEUR = Material("sprites/light_glow02_add")
local TRAIT = Material("trails/laser")
local BRUME = CreateMaterial("sceau4b_brume_v1", "UnlitGeneric", { ["$basetexture"] = "particle/particle_smokegrenade",
	["$vertexalpha"] = "1", ["$vertexcolor"] = "1", ["$translucent"] = "1" })
local EAU = -326.5
local PYLONE = V(930, 200, 300)          -- pylône de Kuga
local CASE, RAYON = 340, 3               -- cases autour du joueur
local PORTEE = 2600

SCEAU4B.lanternes = SCEAU4B.lanternes or {}
SCEAU4B.vigueur = 1                      -- force des arcs du bassin (vague 3 : ils faiblissent)
SCEAU4B.clarte = 1                       -- lumière du décor (vague 3 : elle baisse)

local function vague()
	local n = GetGlobalInt("sceau4b_vague", 0)
	return n, n == 0 and 0 or CurTime() - GetGlobalFloat("sceau4b_vague_t", 0)
end

local function alea(a, b, c)
	local v = math.sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453
	return v - math.floor(v)
end

------------------------------------------------------------------ lanternes
local generation = 0
function SCEAU4B.lanternesVider()
	SCEAU4B.lanternes, generation = {}, generation + 1
	-- les lampions en papier de la galerie (matière « papier », donc ajoutés à la main)
	local function lampion(x, y)
		local n = #SCEAU4B.lanternes + 1
		SCEAU4B.lanternes[n] = { p = V(x, y, 494), n = 1, f = 1, rang = n, tris = {} }
	end
	for _, y in ipairs({ -344, -100, 150, 400, 649, 879 }) do
		lampion(-790, y)
		lampion(y > 700 and -1206 or -1230, y)
	end
	for _, y in ipairs({ -344, -100, 150, 400 }) do lampion(-1720, y) end
end

-- un triangle de verre de lanterne (ou de papier si seul) : on regroupe par proximité pour trouver le foyer ; rend la lanterne
function SCEAU4B.lanterneTri(s, o, inv, seul)
	local x, y, z = 0, 0, 0
	for k = 0, 2 do
		local i = o + k * 18
		x = x + SCEAU4B.i16(s, i)
		y = y + SCEAU4B.i16(s, i + 2)
		z = z + SCEAU4B.i16(s, i + 4)
	end
	local p = V(x * inv / 3, y * inv / 3, z * inv / 3)
	for _, l in ipairs(SCEAU4B.lanternes) do
		if l.p:DistToSqr(p) < (seul and 45 * 45 or 60 * 60) then
			if not seul then
				l.n = l.n + 1
				l.p = l.p + (p - l.p) / l.n
			end
			return l
		end
	end
	if seul then return nil end         -- le papier ne crée pas de foyer : seuls les lampions connus
	local n = #SCEAU4B.lanternes + 1
	SCEAU4B.lanternes[n] = { p = p, n = 1, f = 1, rang = n, tris = {} }
	generation = generation + 1
	return SCEAU4B.lanternes[n]
end

local ordonnees = -1
local function ordonner()                -- ordre d'extinction de la vague 3, le même chez tous
	if ordonnees == generation then return end
	ordonnees = generation
	local tri = {}
	for i, l in ipairs(SCEAU4B.lanternes) do tri[i] = l end
	table.sort(tri, function(a, b) return alea(a.p.x, a.p.y, 1) < alea(b.p.x, b.p.y, 1) end)
	for i, l in ipairs(tri) do l.rang = i end
end

-- allumage au coucher du soleil, une lanterne après l'autre (20 s) ; extinction à l'aube
local ETALEMENT, SON = 20, "ambient/fire/ignite.wav"
local allumees, depuisQuand
local function allumage(l, total, t)
	local passe = t - depuisQuand - (l.rang - 1) / total * ETALEMENT
	if passe >= 0 and l.bascule ~= depuisQuand then
		l.bascule = depuisQuand
		local e = SCEAU4B.etat
		if allumees and depuisQuand > 0 and e.origine and SCEAU4B.zoneF > 0 and EyePos():DistToSqr(e.origine + l.p) < 1800 * 1800 then
			local perso = SCEAU4B.sonPerso and SCEAU4B.sonPerso("sceau4b/allumage.wav")
			if perso then sound.Play(perso, e.origine + l.p, 62, math.random(92, 108), 0.4 * SCEAU4B.zoneF)      -- hauteur au hasard
			else sound.Play(SON, e.origine + l.p, 62, 165 + (l.rang % 5) * 6, 0.22 * SCEAU4B.zoneF) end
		end
	end
	local k = math.Clamp(passe / 0.6, 0, 1)
	if allumees then return k end
	return 1 - k
end

local image = -1
local function vaciller()
	if image == FrameNumber() then return end
	image = FrameNumber()
	ordonner()
	local t, n, depuis = CurTime(), vague()
	local nerf = (n == 1 or n == 2) and 2.6 or 1
	local pas = math.min(1.6, 36 / math.max(#SCEAU4B.lanternes, 1))
	local veut = SCEAU4B.heure().lanternes
	if veut ~= allumees then
		depuisQuand = allumees == nil and -1e9 or t   -- à l'arrivée : déjà dans le bon état
		allumees = veut
	end
	for i, l in ipairs(SCEAU4B.lanternes) do
		local f = 1 + nerf * (0.09 * math.sin(t * 7.3 * nerf + i * 2.1) + 0.06 * math.sin(t * 13.7 * nerf + i * 5.3))
		if nerf > 1 and alea(i, math.floor(t * 9), 3) > 0.93 then f = f * 0.35 end
		if n == 3 then f = f * math.Clamp(l.rang * pas - depuis, 0, 1) end
		l.f = math.max(f, 0) * allumage(l, math.max(#SCEAU4B.lanternes, 1), t)
	end
	SCEAU4B.vigueur = n == 3 and math.max(0.15, 1 - depuis / 30) or 1
	SCEAU4B.clarte = n == 3 and 1 - 0.45 * math.min(1, depuis / 25) or 1
end

SCEAU4B.vaciller = vaciller   -- appelée une fois par image par cl_decor (état des lanternes à jour même si aucune lumière n'est réglée)

local function prochesDe(m)              -- les 4 lanternes les plus proches d'un morceau du décor
	if m.lampes and m.lampesG == generation then return m.lampes end
	local a, b, cand = m.bornes[1], m.bornes[2], {}
	for _, l in ipairs(SCEAU4B.lanternes) do
		local p = l.p
		local dx, dy = math.max(a[1] - p.x, 0, p.x - b[1]), math.max(a[2] - p.y, 0, p.y - b[2])
		local dz = math.max(a[3] - p.z, 0, p.z - b[3])
		local d = dx * dx + dy * dy + dz * dz
		if d < 260 * 260 then cand[#cand + 1] = { l, d } end
	end
	table.sort(cand, function(x, y) return x[2] < y[2] end)
	m.lampes, m.lampesG = {}, generation
	for i = 1, math.min(4, #cand) do m.lampes[i] = cand[i][1] end
	return m.lampes
end

-- appelée par cl_decor avant de dessiner un morceau : ses vraies lumières (tables réutilisées : rien n'est alloué par image)
local POOL, ARR = {}, { [0] = {} }
for i = 1, 4 do
	POOL[i] = { type = MATERIAL_LIGHT_POINT, color = V(), pos = V(), fiftyPercentDistance = 80, zeroPercentDistance = 320 }
	ARR[i] = {}
	for j = 1, i do ARR[i][j] = POOL[j] end
end
function SCEAU4B.eclairer(m, o)
	if not cv:GetBool() then return render.SetLocalModelLights() end
	vaciller()
	local n, max = 0, SCEAU4B.P.lumieresPiece
	for i, l in ipairs(prochesDe(m)) do
		if i > max then break end
		local k = 3 * l.f
		local lp = SCEAU4B.lanternePos(l)
		local L = POOL[i]
		L.color:SetUnpacked(k, k * 0.58, k * 0.24)
		L.pos:SetUnpacked(o.x + lp.x, o.y + lp.y, o.z + lp.z)
		n = i
	end
	render.SetLocalModelLights(ARR[n])
end

-- lumières locales d'un cluster de lanternes (fusion du décor) : jusqu'à 4 lanternes, tables réutilisées
function SCEAU4B.eclairerListe(lampes, o)
	if not cv:GetBool() then return render.SetLocalModelLights() end
	vaciller()
	local n = 0
	for i = 1, math.min(#lampes, 4) do
		local l = lampes[i]
		local k = 3 * l.f
		local lp = SCEAU4B.lanternePos(l)
		local L = POOL[i]
		L.color:SetUnpacked(k, k * 0.58, k * 0.24)
		L.pos:SetUnpacked(o.x + lp.x, o.y + lp.y, o.z + lp.z)
		n = i
	end
	render.SetLocalModelLights(ARR[n])
end

local function actif()
	local e = SCEAU4B.etat
	if not cv:GetBool() or not e.pose or e.revele < 1 then return end
	if EyePos():DistToSqr(e.origine) > 6000 * 6000 then return end
	return e
end

-- Lanternes proches de l'oeil : triées TOUTES LES 0,3 s (jamais à chaque image) ; seules les P.dlights plus proches ont une lumière dynamique
-- (décroissance courte, jamais hors zone : hookZone), les autres sont de simples halos.
local cvDl = CreateClientConVar("sceau4b_dlights_max", "99", true, false, "Nombre maximum de lumières dynamiques (en plus du plafond du niveau de qualité)", 0, 16)
local proches, prochesT = {}, 0
local slots = {}
local function majProches(oeil)
	local t = SysTime()
	if t < prochesT then return end
	prochesT = t + 0.3
	local pres = {}
	for i, l in ipairs(SCEAU4B.lanternes) do
		local d = l.p:DistToSqr(oeil)
		if d < PORTEE * PORTEE and l.f > 0.05 then pres[#pres + 1] = { i, d } end
	end
	table.sort(pres, function(a, b) return a[2] < b[2] end)
	proches = {}
	for k, x in ipairs(pres) do proches[k] = SCEAU4B.lanternes[x[1]] end
	proches.gen = generation
	-- emplacements STABLES : une lanterne déjà éclairante garde sa lumière tant qu'elle reste parmi les N plus proches
	-- (sinon, à chaque tri, une lumière saute d'une lanterne à l'autre : le moteur réillumine tout le voisinage des deux)
	local n = math.min(SCEAU4B.P.dlights, cvDl:GetInt(), #proches)
	if slots.gen ~= generation then slots = { gen = generation } end
	local top = {}
	for k = 1, n do top[proches[k]] = true end
	for k = 1, n do
		local l = slots[k]
		if l and top[l] then top[l] = nil else slots[k] = false end
	end
	for k = 1, n do
		if not slots[k] then
			for j = 1, n do
				local l = proches[j]
				if top[l] then slots[k], top[l] = l, nil break end
			end
		end
	end
	for k = n + 1, #slots do slots[k] = nil end
end

SCEAU4B.hookZone("Think", "sceau4b_ambiance_lumieres", function()
	local e = actif()
	if not e then return end
	vaciller()
	majProches(EyePos() - e.origine)
	local temps, f0 = CurTime() + 0.1, SCEAU4B.zoneF
	for k = 1, SCEAU4B.coupe.dlights and 0 or #slots do
		local l = slots[k]
		local d = l and l.f > 0.05 and proches.gen == generation and DynamicLight(4200 + k)
		if d then
			local lp = SCEAU4B.lanternePos(l)
			d.pos = e.origine + lp
			d.r, d.g, d.b = 255, 165, 80
			d.brightness, d.Size, d.Decay = 2 * f0, 240 * l.f * f0, 800
			d.DieTime = temps
			SCEAU4B.nd = SCEAU4B.nd + 1
		end
	end
end)

-- diagnostic des lumières : sceau4b_lampes (pourquoi 0 lumière dynamique ?)
concommand.Add("sceau4b_lampes", function()
	local e = SCEAU4B.etat
	local allumees, vigueur = 0, 0
	for _, l in ipairs(SCEAU4B.lanternes) do
		if l.f > 0.05 then allumees = allumees + 1 end
	end
	local rd = GetConVar("r_dynamic")
	local d = DynamicLight(4299)
	print(string.format("[sceau4b] lampes : %d lanternes, %d allumées (f>0,05), %d proches retenues, phase du jour %.2f, nuit %.2f, ambiance %s, pose %s, révélé %s, zone %s (F %.2f), r_dynamic %s, DynamicLight() %s, dlights comptées %d",
		#SCEAU4B.lanternes, allumees, #proches, SCEAU4B.phaseJour and SCEAU4B.phaseJour() or -1, SCEAU4B.heure().nuit or -1, tostring(cv:GetBool()),
		tostring(e.pose), tostring(e.revele), SCEAU4B.dedans and "dedans" or "dehors", SCEAU4B.zoneF or -1, rd and rd:GetString() or "?",
		d and "ok" or "NIL (limite atteinte ou r_dynamic 0)", SCEAU4B.nd))
	if d then d.DieTime = CurTime() end
	print("[sceau4b] lampes : de jour (midi) les lanternes sont éteintes : 0 lumière dynamique est NORMAL ; essayer sceau4b_heure soir ou nuit (MJ).")
end)

-- halos : réutilisent vecteurs et couleur (aucune allocation par image) ; seules les lanternes du cône de vue sont dessinées
local HV, RV, HC = V(), V(), Color(255, 255, 255, 255)
local sqrt = math.sqrt
local function couleur(r, g, b, a) HC.r, HC.g, HC.b, HC.a = r, g, b, a return HC end
local function versOeil(q, ex, ey, ez, k)       -- HV = q + k u vers l'oeil
	local dx, dy, dz = ex - q.x, ey - q.y, ez - q.z
	local l = sqrt(dx * dx + dy * dy + dz * dz)
	if l < 1e-3 then l = 1 end
	HV:SetUnpacked(q.x + dx / l * k, q.y + dy / l * k, q.z + dz / l * k)
	return HV
end

local vus = {}
local function halos(o, oeil)
	SCEAU4B.majVue()
	local fv = EyeVector()
	local nv = 0
	for _, l in ipairs(proches) do
		if l.f > 0.05 and SCEAU4B.sphereVue(l.p.x, l.p.y, l.p.z, 90, oeil.x, oeil.y, oeil.z, fv.x, fv.y, fv.z) then
			nv = nv + 1
			vus[nv] = l
		end
	end
	for i = nv + 1, #vus do vus[i] = nil end
	local eye = EyePos()
	local ex, ey, ez = eye.x, eye.y, eye.z
	-- un cœur chaud translucide : l'additif seul disparaît sur le papier et la pierre clairs, en plein jour
	render.SetMaterial(BRUME)
	for _, l in ipairs(vus) do
		local lp = SCEAU4B.lanternePos(l)
		local k = math.min(l.f, 1)
		RV:SetUnpacked(o.x + lp.x, o.y + lp.y, o.z + lp.z)
		render.DrawSprite(versOeil(RV, ex, ey, ez, 24), 64 * l.f, 72 * l.f, couleur(255, 150, 55, 120 * k))
		render.DrawSprite(HV, 30 * l.f, 36 * l.f, couleur(255, 190, 90, 200 * k))
	end
	render.SetMaterial(LUEUR)
	for _, l in ipairs(vus) do
		local lp = SCEAU4B.lanternePos(l)
		local k = math.min(l.f, 1)
		RV:SetUnpacked(o.x + lp.x, o.y + lp.y, o.z + lp.z)
		local p = versOeil(RV, ex, ey, ez, 26)
		render.DrawSprite(p, 74 * l.f, 74 * l.f, couleur(255, 165, 75, 215 * k))
		render.DrawSprite(p, 26 * l.f, 26 * l.f, couleur(255, 220, 160, 255 * k))
		local h, q = ez - (o.z + EAU), lp.z - EAU
		if h > 0 and q > 0 then      -- son reflet : point où le regard touche l'eau
			local c = h / (h + q)
			RV:SetUnpacked(ex + (p.x - ex) * c, ey + (p.y - ey) * c, ez + ((o.z + EAU - q) - ez) * c + 4)
			render.DrawSprite(RV, 34 * l.f, 12 * l.f, couleur(255, 165, 80, 130 * k))
			SCEAU4B.ns = SCEAU4B.ns + 1
		end
	end
	SCEAU4B.ns = SCEAU4B.ns + nv * 4
end

------------------------------------------------------------------ vie sur le lac
-- vague 2 : tout ce qui flotte file vers le pylône de Kuga (nombres seulement : aucun Vector créé)
local function aspirer(px, py, pz, t, h, tire)
	if tire <= 0 then return px, py, pz, 1 end
	local k = (t * 0.22 + h) % 1
	local m = k * k * tire
	return px + (PYLONE.x - px) * m, py + (PYLONE.y - py) * m, pz + (PYLONE.z - pz) * m, 1 - k * k * k * tire
end

local SV, SV2 = V(), V()      -- points de dessin réutilisés (les sprites sont immédiats)
local sin, cos, floor = math.sin, math.cos, math.floor
local nuitImage = 0            -- part de nuit, lue UNE fois par image (hook principal)
local function lucioles(o, cx, cy, t, tire)
	for j = 1, 2 do
		local a, b, c = alea(cx, cy, j), alea(cx, cy, j + 10), alea(cx, cy, j + 20)
		local px, py, pz = (cx + a) * CASE + sin(t * 0.3 + b * 9) * 40, (cy + b) * CASE + cos(t * 0.23 + a * 9) * 40,
			(j == 1 and EAU + 10 or 14) + c * 130 + sin(t * 0.9 + c * 20) * 9
		local qx, qy, qz, f = aspirer(px, py, pz, t, c, tire)
		local eclat = (0.55 + 0.45 * sin(t * (1.3 + a) + b * 30)) * f * (0.35 + 0.65 * nuitImage)
		local col = c > 0.5 and couleur(255, 214, 130, 230 * eclat) or couleur(160, 225, 255, 230 * eclat)
		SV:SetUnpacked(o.x + qx, o.y + qy, o.z + qz)
		render.DrawSprite(SV, 13, 13, col)
		if eclat > 0.45 and SCEAU4B.etoile then SCEAU4B.etoile(SV, 11 * eclat, col) end
	end
end

local function montantes(o, cx, cy, t)
	local a, b = alea(cx, cy, 31), alea(cx, cy, 32)
	local u = (t * (0.05 + 0.04 * a) + b) % 1
	SV:SetUnpacked(o.x + (cx + b) * CASE, o.y + (cy + a) * CASE, o.z + EAU + 4 + u * 240)
	render.DrawSprite(SV, 9, 15, couleur(205, 232, 255, 220 * sin(math.pi * u)))
end

local function scintillements(o, cx, cy, t)
	for j = 1, 2 do
		local a, b = alea(cx, cy, 40 + j), alea(cx, cy, 50 + j)
		local s = math.max(0, sin(t * (1 + a) + b * 40))
		s = s * s
		s = s * s * s
		if s > 0.02 then
			SV:SetUnpacked(o.x + (cx + a) * CASE, o.y + (cy + b) * CASE, o.z + EAU + 3)
			render.DrawSprite(SV, 30 * s, 5, couleur(225, 240, 255, 255 * s))
		end
	end
end

-- cendres et pétales : petits éclats plats qui tournent en dérivant (droite/haut de la caméra lus une fois par image)
local DRX, DRY, DRZ, HAX, HAY, HAZ = 0, 1, 0, 0, 0, 1
local QA, QB, QC, QD = V(), V(), V(), V()
local function cendres(o, cx, cy, t, tire)
	render.SetColorMaterial()
	for j = 1, 2 do
		local a, b, c = alea(cx, cy, 60 + j), alea(cx, cy, 70 + j), alea(cx, cy, 80 + j)
		local u = (a + t * 0.018) % 1
		local px, py, pz = (cx + u) * CASE, (cy + b) * CASE + sin(t * 0.7 + c * 9) * 25, EAU + 30 + ((c - t * 0.012) % 1) * 620
		local qx, qy, qz, f = aspirer(px, py, pz, t, c, tire)
		local wx, wy, wz = o.x + qx, o.y + qy, o.z + qz
		local alpha = 215 * math.min(1, sin(math.pi * u) * 4) * f
		local col = c > 0.6 and couleur(235, 190, 200, alpha) or couleur(190, 188, 192, alpha)
		local r = t * (0.7 + a) + b * 6.28
		local cr, sr = cos(r), sin(r)
		local k = (0.3 + 1.3 * math.abs(sin(t * 2.3 + a * 30)))
		local lx, ly, lz = (DRX * cr + HAX * sr) * 3.2, (DRY * cr + HAY * sr) * 3.2, (DRZ * cr + HAZ * sr) * 3.2
		local gx, gy, gz = (HAX * cr - DRX * sr) * k, (HAY * cr - DRY * sr) * k, (HAZ * cr - DRZ * sr) * k
		QA:SetUnpacked(wx + gx, wy + gy, wz + gz)
		QB:SetUnpacked(wx + lx, wy + ly, wz + lz)
		QC:SetUnpacked(wx - gx, wy - gy, wz - gz)
		QD:SetUnpacked(wx - lx, wy - ly, wz - lz)
		render.DrawQuad(QA, QB, QC, QD, col)
	end
end

local function brume(o, cx, cy, t, n, tire, dense, h)
	render.SetMaterial(BRUME)
	local rel = h.relief
	for j = 1, dense > 1.5 and 2 or 1 do
		local a, b = alea(cx, cy, 90 + j), alea(cx, cy, 95 + j)
		local px, py, pz = (cx + a) * CASE + sin(t * 0.07 + b * 9) * 110, (cy + b) * CASE + cos(t * 0.05 + a * 9) * 110,
			EAU + 30 + 40 * (j - 1)
		local qx, qy, qz, f = aspirer(px, py, pz, t * 0.5, a, tire)
		local taille = 270 + 130 * b
		SV:SetUnpacked(o.x + qx, o.y + qy, o.z + qz)
		render.DrawSprite(SV, taille * 1.5, taille * 0.45, couleur(196 * rel[1], 208 * rel[2], 232 * rel[3],
			34 * dense * f * (h.phase < 0.12 and 1.8 or 1)))
	end
	if dense <= 1.5 then return end
	local a, b = alea(cx, cy, 130), alea(cx, cy, 131)
	SV:SetUnpacked(o.x + (cx + a) * CASE + sin(t * 0.09 + b * 9) * 90, o.y + (cy + b) * CASE + cos(t * 0.06 + a * 9) * 90, o.z + 38)
	render.DrawSprite(SV, 520, 120 + 60 * b, couleur(150, 160, 188, 30 * (dense - 1)))
end

-- vague 1 : des anneaux de lumière partent du bassin sur le dallage (l'onde de l'eau est sous la plateforme)
local function battements(o, t)
	render.SetMaterial(TRAIT)
	for k = 0, 2 do
		local u = (t / 2.4 + k / 3) % 1
		local r = 130 + 900 * u
		local al = 255 * (1 - u * u)
		render.StartBeam(49)
		for i = 0, 48 do
			local a = i / 48 * math.pi * 2
			SV:SetUnpacked(o.x + cos(a) * r, o.y + sin(a) * r, o.z + 5)
			render.AddBeam(SV, 34, i / 48, couleur(185, 215, 255, al))
		end
		render.EndBeam()
	end
end

-- vague 2 : des traînées de poussière filent vers le pylône de Kuga
local function trainees(o, t)
	render.SetMaterial(TRAIT)
	local PX, PY, PZ = PYLONE.x, PYLONE.y, PYLONE.z
	for i = 1, 110 do
		local a, r = alea(i, 1, 140) * 6.283, 250 + 800 * alea(i, 2, 140)
		local dx, dy, dz = PX + cos(a) * r, PY + sin(a) * r, PZ - 290 + 320 * alea(i, 3, 140)
		local u = (t * (0.3 + 0.2 * alea(i, 4, 140)) + alea(i, 5, 140)) % 1
		local ut, uq = u * u, math.max(0, u - 0.09) ^ 2
		SV:SetUnpacked(o.x + dx + (PX - dx) * uq, o.y + dy + (PY - dy) * uq, o.z + dz + (PZ - dz) * uq)       -- queue
		SV2:SetUnpacked(o.x + dx + (PX - dx) * ut, o.y + dy + (PY - dy) * ut, o.z + dz + (PZ - dz) * ut)      -- tête
		local alpha = 255 * math.min(1, sin(math.pi * u) * 2)
		render.DrawBeam(SV, SV2, 11 + 8 * u, 0, 1, couleur(175, 105, 255, alpha))
		render.DrawBeam(SV, SV2, 3, 0, 1, couleur(235, 220, 255, alpha))
	end
end

-- cases autour du joueur : celles hors du cône horizontal de vue (78 deg + rayon de la case) et celles que la qualité retire (hasard fixe
-- par case) ne sont pas calculées du tout
local HCOS, HSIN = math.cos(math.rad(78)), math.sin(math.rad(78))
local function lac(o, oeil, t, h)
	local n, depuis = vague()
	local tire = n == 2 and math.min(1, depuis / 4) or 0
	local dense = n == 3 and 1 + 2.2 * math.min(1, depuis / 12) or (n == 2 and 1.5 or 1)
	local ix, iy, avant = math.floor(oeil.x / CASE), math.floor(oeil.y / CASE), EyeVector()
	local fx, fy = avant.x, avant.y
	local fl = sqrt(fx * fx + fy * fy)
	local part, nc = SCEAU4B.P.lacCase, 0
	for cx = ix - RAYON, ix + RAYON do
		for cy = iy - RAYON, iy + RAYON do
			local dx, dy = (cx + 0.5) * CASE - oeil.x, (cy + 0.5) * CASE - oeil.y
			local ok = dx * fx + dy * fy > -CASE
			if ok and fl > 0.5 and not SCEAU4B.photo then       -- regard pas presque vertical : cône horizontal
				local dd = sqrt(dx * dx + dy * dy)
				if dd > CASE then
					local sr = CASE / dd
					ok = (dx * fx + dy * fy) / (dd * fl) >= HCOS * sqrt(1 - sr * sr) - HSIN * sr
				end
			end
			if ok and part < 1 and alea(cx, cy, 99) > part then ok = false end
			if ok then
				nc = nc + 1
				render.SetMaterial(LUEUR)
				lucioles(o, cx, cy, t, tire)
				montantes(o, cx, cy, t)
				if SCEAU4B.P.scint then scintillements(o, cx, cy, t) end
				cendres(o, cx, cy, t, tire)
				if (cx + cy * 2) % 3 == 0 or dense > 1.5 then brume(o, cx, cy, t, n, tire, dense, h) end
			end
		end
	end
	SCEAU4B.ns = SCEAU4B.ns + nc * 11
end

SCEAU4B.hookZone("PostDrawTranslucentRenderables", "sceau4b_ambiance", function(fond, ciel, ciel3d)
	local e = actif()
	if fond or ciel or ciel3d or not e then return end
	vaciller()
	local debut = SysTime()
	local oeil = EyePos() - e.origine
	local t12 = SCEAU4B.t12()
	local h = SCEAU4B.heure()
	nuitImage = h.nuit
	local ang = EyeAngles()
	local dr, ha = ang:Right(), ang:Up()
	DRX, DRY, DRZ, HAX, HAY, HAZ = dr.x, dr.y, dr.z, ha.x, ha.y, ha.z
	lac(e.origine, oeil, t12, h)
	local n = vague()
	if n == 1 then battements(e.origine, t12) end
	if n == 2 then trainees(e.origine, t12) end
	halos(e.origine, oeil)
	SCEAU4B.amb_ms = (SCEAU4B.amb_ms or 0) * 0.95 + (SysTime() - debut) * 50   -- moyenne glissante, en ms
end)

-- vague 3 : la lumière baisse
SCEAU4B.hookZone("RenderScreenspaceEffects", "sceau4b_ambiance", function()
	local n, depuis = vague()
	if n ~= 3 or not actif() then return end
	local k = math.min(1, depuis / 25)
	DrawColorModify({ ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0.02 * k,
		["$pp_colour_brightness"] = -0.07 * k, ["$pp_colour_contrast"] = 1 - 0.08 * k,
		["$pp_colour_colour"] = 1 - 0.45 * k, ["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0 })
end)

concommand.Add("sceau4b_ambiance_diag", function()
	print(string.format("[sceau4b] lanternes=%d ambiance=%s vague=%d dessin=%.2f ms", #SCEAU4B.lanternes, cv:GetString(),
		GetGlobalInt("sceau4b_vague", 0), SCEAU4B.amb_ms or 0))
	for i, l in ipairs(SCEAU4B.lanternes) do print(string.format("  %2d %s (%d tri)", i, tostring(l.p), l.n)) end
end)

-- mesure des images par seconde sur 6 s (écrit dans la console et dans data/sceau4b_fps.txt)
concommand.Add("sceau4b_fps", function(_, _, a)
	local nom, n, somme, pire, fin = a[1] or "fps", 0, 0, 0, SysTime() + 6
	hook.Add("Think", "sceau4b_fps_mesure", function()
		local dt = FrameTime()
		n, somme, pire = n + 1, somme + dt, math.max(pire, dt)
		if SysTime() < fin then return end
		hook.Remove("Think", "sceau4b_fps_mesure")
		local ligne = string.format("%s : %.1f i/s moyenne, pire image %.0f ms, ambiance=%s, lanternes allumees=%d, dlights<=%d qualite=%d\n", nom,
			n / math.max(somme, 1e-3), pire * 1000, cv:GetString(), (function() local c = 0 for _, l in ipairs(SCEAU4B.lanternes) do if l.f > 0.05 then c = c + 1 end end return c end)(), SCEAU4B.P.dlights, SCEAU4B.P.id)
		file.Append("sceau4b_fps.txt", ligne)
		print("[sceau4b] " .. ligne)
	end)
end)
