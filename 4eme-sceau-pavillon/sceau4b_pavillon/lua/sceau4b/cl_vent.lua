-- Client : vent dessiné (étape 1). Fines traînées blanches qui serpentent en zigzag, s'enroulent autour des piliers,
-- pétales en spirale sur les mêmes courbes, quelques traits de vitesse. Aucune entité : tout est calculé à partir du temps.
-- sceau4b_vent 0/1 ; sceau4b_vent_diag. SCEAU4B.rafale() sert aussi aux lanternes (étape 2).
local cv = CreateClientConVar("sceau4b_vent", "1", true, false, "Vent dessiné du Pavillon", 0, 1)
local V = Vector
local TRAIT = Material("trails/laser")

local PILIERS = {                                  -- piliers autour desquels le vent s'enroule (coordonnées du décor)
	{ p = V(0, 0, 0), r = 235, sens = 1 },         -- margelle du bassin
	{ p = V(930, 200, 0), r = 170, sens = -1 },    -- pylône de Kuga
	{ p = V(51, -765, 0), r = 120, sens = 1 },     -- mât du poste de la chaussée
	{ p = V(-790, 150, 0), r = 90, sens = -1 },    -- colonnes de la galerie
	{ p = V(-1230, 150, 0), r = 90, sens = 1 },
}
local N_LIBRES, N_BRINS, N_VITESSE = 10, 2, 4
local LONG, LONG_SPIRALE, QUEUE, PTS = 5200, 2400, 650, 24
local PORTEE = 3600

local function alea(a, b, c)
	local v = math.sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453
	return v - math.floor(v)
end

-- rafale : 0 (calme) à 1 (bourrasque), lente et douce, la même chez tous les joueurs
function SCEAU4B.rafale(t)
	t = t or CurTime()
	return math.Clamp(0.5 + 0.3 * math.sin(t * 0.37) + 0.2 * math.sin(t * 1.1 + 1.7), 0, 1)
end

-- temps propre du vent : avance plus vite dans les rafales, sans saut
local phase, derniere = 0, CurTime()
local function avancer()
	local t = CurTime()
	phase, derniere = phase + math.min(t - derniere, 0.2) * (0.75 + 0.6 * SCEAU4B.rafale(t)), t
end

-- Positions calculees en nombres (aucune allocation). Les points des rubans sont mis en cache et recalcules par lot :
-- un ruban sur 1 (niveau 3, rendu valide), 2 (niveau 2) ou 3 (niveau 1) a chaque image ; le dessin relit toujours le cache.
local sqrt, cos, sin, floor = math.sqrt, math.cos, math.sin, math.floor
local function enrouler(x, y, z)                   -- les courbes tournent autour des piliers et ne les traversent pas
	for k = 1, #PILIERS do
		local c = PILIERS[k]
		local cx, cy = c.p.x, c.p.y
		local dx, dy = x - cx, y - cy
		local d = sqrt(dx * dx + dy * dy)
		local zone = c.r * 3.2
		if d < zone then
			local q = 1 - d / zone
			local a = 2.6 * q * q * c.sens
			local ca, sa = cos(a), sin(a)
			dx, dy = dx * ca - dy * sa, dx * sa + dy * ca
			local n = math.max(sqrt(dx * dx + dy * dy), 1)
			local ray = math.max(n, c.r + 30)
			x, y = cx + dx / n * ray, cy + dy / n * ray
		end
	end
	return x, y, z
end

-- brin libre : ligne vers l'est-nord-est, zigzag latéral, puis enroulé autour des piliers
local LP = {}
local function posLibre(i, s)
	local p = LP[i]
	if not p then
		p = { alea(i, 1, 200), alea(i, 2, 200), alea(i, 3, 200), alea(i, 4, 200) }
		LP[i] = p
	end
	local a, b, c, d = p[1], p[2], p[3], p[4]
	local th = 0.45 + (a - 0.5) * 0.7
	local dx, dy = cos(th), sin(th)
	local lat = sin(s / (260 + 200 * a) + b * 6) * (110 + 90 * d) + sin(s / 700 + c * 5) * 200
	local base = (c - 0.5) * 4200
	return enrouler(-dx * 2600 - dy * base + dx * s - dy * lat, -dy * 2600 + dx * base + dy * s + dx * lat,
		60 + d * 600 + 40 * sin(s / 300 + a * 9))
end

-- brin spiral : tourne autour d'un pilier en montant
local SP = {}
local function posSpirale(j, m, s)
	local c = PILIERS[j]
	local k = j * 10 + m
	local al = SP[k]
	if not al then al = alea(j, m, 210) SP[k] = al end
	local ang = m * math.pi + al * 6.283 + s / (c.r * 0.9) * c.sens
	local ray = c.r + 30 + 22 * sin(s / 150 + m)
	return c.p.x + cos(ang) * ray, c.p.y + sin(ang) * ray, c.p.z + 20 + s * 0.22 + 25 * sin(s / 90)
end

local CR = Color(238, 244, 255, 255)
local CP_ROSE, CP_BLANC = Color(240, 190, 205, 225), Color(235, 235, 245, 200)
local CV_VITESSE = Color(240, 245, 255, 255)
local Q1, Q2, Q3, Q4 = V(), V(), V(), V()

local function posF(f, s)
	if f.spirale then return posSpirale(f.j, f.m, s) end
	return posLibre(f.i, s)
end

-- recalcule le cache d'un ruban (points, tete, petales) ; o = origine du decor, oeil = oeil du rendu
local function rafraichir(f, h, o, oeil, pts, petales)
	local long = f.long or LONG
	f.env = sin(math.pi * math.Clamp(h / long, 0, 1))
	f.h = h
	local x, y, z = posF(f, h)
	local dx, dy, dz = o.x + x - oeil.x, o.y + y - oeil.y, o.z + z - oeil.z
	f.vis = f.env > 0.02 and dx * dx + dy * dy + dz * dz < PORTEE * PORTEE
	f.hx, f.hy, f.hz = o.x + x, o.y + y, o.z + z
	if f.vis then
		local queue = f.spirale and 520 or QUEUE
		for k = 0, pts do
			local u = k / pts                              -- 0 queue, 1 tête
			local px, py, pz = posF(f, math.max(h - queue * (1 - u), 0))
			local v = f.p[k + 1]
			if not v then v = V() f.p[k + 1] = v end
			v:SetUnpacked(o.x + px, o.y + py, o.z + pz)
		end
		f.np = pts + 1
	end
	f.nPet = 0
	if petales and f.env > 0.05 and (f.spirale or f.i <= 4) then
		local nb = f.spirale and 4 or 5
		for k = 1, nb do
			local s = h - 80 - k * 150 - (k % 2) * 40
			if s > 0 then
				local px, py, pz = posF(f, s)
				local v = f.pet[k]
				if not v then v = V() f.pet[k] = v end
				v:SetUnpacked(o.x + px, o.y + py, o.z + pz)
				local ex, ey, ez = v.x - oeil.x, v.y - oeil.y, v.z - oeil.z
				if ex * ex + ey * ey + ez * ez < PORTEE * PORTEE then
					f.nPet = f.nPet + 1
					f.petK[f.nPet] = k
				end
			end
		end
	end
end

local function ruban(f, alpha, largeur)
	local pts = f.np
	render.StartBeam(pts)
	for k = 1, pts do
		local u = (k - 1) / (pts - 1)
		CR.a = alpha * f.env * u
		render.AddBeam(f.p[k], 0.4 + largeur * u * u, u, CR)
	end
	render.EndBeam()
end

local DROITE, HAUT = V(), V()
local function dessinerPetales(f, t)
	local env = f.env
	for n = 1, f.nPet do
		local k = f.petK[n]
		local w = f.pet[k]
		local r = t * (1.1 + k * 0.17) + k * 2.3
		local cr, sr = cos(r), sin(r)
		local lg = 4.2
		local lw = 0.5 + 1.8 * math.abs(sin(t * 2.1 + k * 3.1))
		local lx, ly, lz = (DROITE.x * cr + HAUT.x * sr) * lg, (DROITE.y * cr + HAUT.y * sr) * lg, (DROITE.z * cr + HAUT.z * sr) * lg
		local gx, gy, gz = (HAUT.x * cr - DROITE.x * sr) * lw, (HAUT.y * cr - DROITE.y * sr) * lw, (HAUT.z * cr - DROITE.z * sr) * lw
		local c = k % 3 ~= 0 and CP_ROSE or CP_BLANC
		c.a = (c == CP_ROSE and 225 or 200) * env
		Q1:SetUnpacked(w.x + gx, w.y + gy, w.z + gz)
		Q2:SetUnpacked(w.x + lx, w.y + ly, w.z + lz)
		Q3:SetUnpacked(w.x - gx, w.y - gy, w.z - gz)
		Q4:SetUnpacked(w.x - lx, w.y - ly, w.z - lz)
		render.DrawQuad(Q1, Q2, Q3, Q4, c)
	end
end

-- traits de vitesse : rapides, rares, droits
local VT, VQ, LOEIL = V(), V(), V()
-- (le test de distance compare, comme avant l'optimisation, la tete en repere du monde a l'oeil en repere du decor)
local function vitesse(o, oeil, now, nb)
	for q = 1, nb do
		local periode = 3.5 + 4 * alea(q, 1, 230)
		local cycle = floor((now + q * 1.7) / periode)
		local u = ((now + q * 1.7) % periode) / 0.8
		if u < 1 then
			local a, b = alea(q, cycle, 231), alea(q, cycle, 232)
			local th = 0.4 + (a - 0.5) * 0.5
			local dx, dy = cos(th), sin(th)
			local sx, sy, sz = -2400 - dy * (b - 0.5) * 4000, -2200 + dx * (b - 0.5) * 4000, 80 + a * 500
			local lt, lq = u * 5200, math.max(0, u * 5200 - 520)
			VT:SetUnpacked(o.x + sx + dx * lt, o.y + sy + dy * lt, o.z + sz)
			if VT:DistToSqr(oeil) < (PORTEE * 1.4) ^ 2 then
				VQ:SetUnpacked(o.x + sx + dx * lq, o.y + sy + dy * lq, o.z + sz)
				CV_VITESSE.a = 200 * sin(math.pi * u)
				render.DrawBeam(VQ, VT, 3.2, 0, 1, CV_VITESSE)
			end
		end
	end
end

local FONCTIONS = {}
for i = 1, N_LIBRES do FONCTIONS[#FONCTIONS + 1] = { i = i, libre = true, p = {}, pet = {}, petK = {}, np = 0, nPet = 0, env = 0 } end
for j = 1, #PILIERS do
	for m = 1, N_BRINS do
		FONCTIONS[#FONCTIONS + 1] = { i = j * 10 + m, j = j, m = m, long = LONG_SPIRALE, spirale = true, p = {}, pet = {}, petK = {}, np = 0, nPet = 0, env = 0 }
	end
end
for n, f in ipairs(FONCTIONS) do f.idx = n end

local function brinActif(f, P) return f.spirale and f.m <= P.spirales or (f.libre and f.i <= P.vent) end

SCEAU4B.hookZone("PostDrawTranslucentRenderables", "sceau4b_vent", function(fond, ciel, ciel3d)
	local e = SCEAU4B.etat
	if fond or ciel or ciel3d or not cv:GetBool() or not e.pose or e.revele < 1 then return end
	local oeil = EyePos()
	if oeil:DistToSqr(e.origine) > 6000 * 6000 then return end
	local debut = SysTime()
	avancer()
	local P = SCEAU4B.P
	local lot, pts = P.id >= 3 and 1 or (P.id == 2 and 2 or 3), P.pts
	local o, now, frame = e.origine, CurTime(), FrameNumber()
	SCEAU4B.majVue()
	local av = EyeVector()
	local ex, ey, ez, fx, fy, fz = oeil.x, oeil.y, oeil.z, av.x, av.y, av.z
	render.SetMaterial(TRAIT)
	for _, f in ipairs(FONCTIONS) do
		if brinActif(f, P) then
			if f.np ~= pts + 1 and f.vis or (frame + f.idx) % lot == 0 then
				local long = f.long or LONG
				local vit = f.spirale and 300 or 420 + 300 * alea(f.i, 5, 200)
				rafraichir(f, (phase * vit + alea(f.i, 6, 200) * long) % long, o, oeil, pts, P.petales)
			end
			if f.vis and f.np > 1 and SCEAU4B.sphereVue(f.hx, f.hy, f.hz, 900, ex, ey, ez, fx, fy, fz) then
				ruban(f, f.spirale and 150 or 120, f.spirale and 5 or 4.5)
			end
		end
	end
	LOEIL:SetUnpacked(oeil.x - o.x, oeil.y - o.y, oeil.z - o.z)
	vitesse(o, LOEIL, now, P.id >= 3 and N_VITESSE or 2)
	if P.petales then
		local ang = EyeAngles()
		local d, hh = ang:Right(), ang:Up()
		DROITE:SetUnpacked(d.x, d.y, d.z)
		HAUT:SetUnpacked(hh.x, hh.y, hh.z)
		render.SetColorMaterial()
		for _, f in ipairs(FONCTIONS) do
			if brinActif(f, P) and f.nPet > 0 then dessinerPetales(f, now) end
		end
	end
	SCEAU4B.vent_ms = (SCEAU4B.vent_ms or 0) * 0.95 + (SysTime() - debut) * 50
end)

concommand.Add("sceau4b_vent_diag", function()
	print(string.format("[sceau4b] vent=%s brins=%d rafale=%.2f dessin=%.2f ms", cv:GetString(), #FONCTIONS,
		SCEAU4B.rafale(), SCEAU4B.vent_ms or 0))
end)
