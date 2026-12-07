-- La meute : simulation partagée serveur / clients, Lua pur (testable hors jeu), portée de parcours.html (v8b).
-- Repère de l'aperçu : x = avancée vers le grand croc, z = droite ; lacet en radians, avant = (cos, -sin).
-- Sur le build d'Iker : x = x du monde, z = -y du monde, relatifs au repère. Le terrain vient de la carte C.
local C = ...
local S = {}

local abs, min, max, floor, sqrt, sin, cos, atan2, exp, pi = math.abs, math.min, math.max, math.floor, math.sqrt, math.sin, math.cos, math.atan2, math.exp, math.pi

S.DT, S.NB, S.ECH, S.T_PARC = 1 / 60, 14, 1.5, 22
S.C = C
-- un point du build (x, y) ramené sur la case dégagée la plus proche
local function pose(x, y)
	local a, b = C.proche(x, y)
	return { a, -b }
end
S.pose = pose
S.CROC = { 380, -1995 }              -- grand croc du build (IKER_ECHO.CROC)
S.PIED = pose(380, 1380)             -- IKER_ECHO.PIED
S.PETIT_CROC = pose(1000, -500)      -- le croc d'Iker, dans la plaine au sud du plateau
S.REV, S.CAP_A, S.CAP_R, S.CAP_JEU = 0.9, 36, 17, 10

local function borne(x, a, b) return max(a, min(b, x)) end
local function long(x, z) return sqrt(x * x + z * z) end
local function ecart(a, b) return atan2(sin(a - b), cos(a - b)) end
S.borne, S.ecart, S.long = borne, ecart, long

-- allures : nom, vitesse du clip à l'échelle 1,5, bornes de fondu, images du cycle d'origine
S.ALLURES = {
	{ "marche", 18.1 * 1.5, -1, 0, 40, 100, 34 },
	{ "trot", 127.4 * 1.5, 40, 100, 175, 215, 15 },
	{ "croisiere", 196.8 * 1.5, 175, 215, 380, 450, 14 },
	{ "sprint", 357.5 * 1.5, 380, 450, 1e9, 1e9, 12 },
}

function S.poids(n, v)
	local A = S.ALLURES[n]
	local a, b, c, d = A[3], A[4], A[5], A[6]
	if v <= a then return 0 end
	if v < b then return (v - a) / (b - a) end
	if v <= c then return 1 end
	if v < d then return 1 - (v - c) / (d - c) end
	return 0
end

-- longueur d'une foulée à la vitesse v (mélange des allures)
function S.foulee(v)
	local somme, total = 0, 0
	for n = 1, 4 do
		local p = S.poids(n, v)
		if p > 0 then
			local A = S.ALLURES[n]
			somme = somme + p * A[2] * A[7] / 30
			total = total + p
		end
	end
	return somme / total
end

local PLACES, COUCHES, PERSO = { [0] = { 470, 30 } }, {}, {}
for i = 1, S.NB - 1 do
	local c, r = i % 2 == 1 and 1 or -1, floor((i - 1) / 2)
	PLACES[i] = { 380 - r * 82 + (r % 2) * 30, c * (110 + r * 52) }
end
-- couchés en arc au pied du grand croc, côté plaine, jamais dans un rocher ni les uns sur les autres
do
	local function prise(p, n)
		for k = 0, n - 1 do
			if long(p[1] - COUCHES[k][1], p[2] - COUCHES[k][2]) < 130 then return true end
		end
		return not C.au_repos(p[1], -p[2])       -- et rien du décor à portée du corps couché
	end
	for i = 0, S.NB - 1 do
		local a = i == 0 and 0 or -1.45 + 2.9 * (i - 1) / (S.NB - 2)
		local rr = i == 0 and 500 or 560 + (i % 3) * 150
		for essai = 0, 59 do
			local r2, a2 = rr + (essai % 5) * 90, a + (floor(essai / 5)) * 0.22 * (a < 0 and -1 or 1)
			COUCHES[i] = pose(380 + sin(a2) * r2, 1995 - cos(a2) * r2)
			if not prise(COUCHES[i], i) then break end
		end
	end
end
do
	local g = 7
	local function r()
		g = (g * 16807) % 2147483647
		return g / 2147483647
	end
	for i = 0, S.NB - 1 do
		local p = {}
		p.v, p.w, p.fa, p.fb = 0.92 + 0.16 * r(), 0.85 + 0.3 * r(), 0.4 + 0.5 * r(), 0.3 + 0.5 * r()
		p.pa, p.pb, p.amp = 6.28 * r(), 6.28 * r(), 25 + 45 * r()
		p.ruee = i == 0 and 0 or 0.15 + 0.5 * r()
		p.fin = i == 0 and 1.1 or 0.8 * r()
		PERSO[i] = p
	end
end
S.PLACES, S.COUCHES, S.PERSO = PLACES, COUCHES, PERSO

function S.naissance(i) return 2 + (i == 0 and 0 or 0.25 + i * 0.15) end

local function etat0(i)
	return { i = i, x = 0, z = 0, yaw = 0, v = 0, w = 0, vyaw = 0, ph = (i * 0.37) % 1, phR = i * 13, couche = 0, tp = 0, rev = 0, vu = false, cendre = 0 }
end

-- monde : meute + ce que le parcours dit à la simulation
function S.nouveau()
	local m = { loups = {}, actif = false, guide = -1, phase = "attente", partis = {}, O = nil, tCendres = 0, tCendreGuide = 0 }
	for i = 0, S.NB - 1 do m.loups[i] = etat0(i) end
	return m
end

local function ok(x, z) return C.libre(x, -z) end

-- le corps entier (museau, centre, croupe) tient-il à cet endroit avec ce cap ?
-- le tronc (croupe, centre, poitrail) ne rentre jamais dans le décor
local function tient(x, z, yaw)
	if not ok(x, z) then return false end
	local c, s = cos(yaw) * 36, sin(yaw) * 36
	return not C.dedans(x + c, -(z - s)) and not C.dedans(x - c, -(z + s))
end
local function capsule(e)
	local c, s = cos(e.yaw) * S.CAP_A, sin(e.yaw) * S.CAP_A
	return e.x + c, e.z - s, e.x - c, e.z + s
end

-- écart entre les axes des deux corps : (dx, dz, distance)
local function proches(e, o)
	local ax, az, bx, bz = capsule(e)
	local cx, cz, dx2, dz2 = capsule(o)
	local ux, uz, vx, vz, wx, wz = bx - ax, bz - az, dx2 - cx, dz2 - cz, ax - cx, az - cz
	local A, B, C, D, E = ux * ux + uz * uz, ux * vx + uz * vz, vx * vx + vz * vz, ux * wx + uz * wz, vx * wx + vz * wz
	local den = A * C - B * B
	local sc = den > 1e-6 and borne((B * E - C * D) / den, 0, 1) or 0
	local tc = (B * sc + E) / C
	if tc < 0 then tc, sc = 0, borne(-D / A, 0, 1) elseif tc > 1 then tc, sc = 1, borne((B - D) / A, 0, 1) end
	local px, pz = ax + sc * ux - (cx + tc * vx), az + sc * uz - (cz + tc * vz)
	return px, pz, long(px, pz)
end

function S.separer(m)
	local mini = 2 * S.CAP_R + S.CAP_JEU
	for _ = 1, 3 do
		for i = 0, S.NB - 1 do
			local e = m.loups[i]
			for j = i + 1, S.NB - 1 do
				local o = m.loups[j]
				if e.vu and o.vu and e.cendre < 1 and o.cendre < 1 and abs(e.x - o.x) < 130 and abs(e.z - o.z) < 130 then
					local dx, dz, d = proches(e, o)
					if d < mini then
						local nx, nz = cos(e.i * 2.4), sin(e.i * 2.4)
						if d > 1e-3 then nx, nz = dx / d, dz / d end
						local k = mini - d
						local we, wo = (e.posee and e.tp > 0) and 0 or 1, (o.posee and o.tp > 0) and 0 or 1
						local w = we + wo
						if w > 0 then
							local x, z = e.x + nx * k * we / w, e.z + nz * k * we / w
							if ok(x, z) or not ok(e.x, e.z) then e.x, e.z = x, z end
							x, z = o.x - nx * k * wo / w, o.z - nz * k * wo / w
							if ok(x, z) or not ok(o.x, o.z) then o.x, o.z = x, z end
						end
					end
				end
			end
		end
	end
end

-- poussée de direction qui écarte des voisins
local function eviter(m, e, ux, uz)
	for i = 0, S.NB - 1 do
		local o = m.loups[i]
		if o ~= e and o.vu and o.cendre < 1 then
			local od = long(e.x - o.x, e.z - o.z)
			if od < 170 and od > 0.1 then
				local cx, cz, cd = proches(e, o)
				local k = max(0, 1 - (cd - 2 * S.CAP_R) / 90)
				if k > 0 and cd > 0.1 then ux, uz = ux + cx / cd * k * 1.8, uz + cz / cd * k * 1.8 end
			end
		end
	end
	return ux, uz
end

local function normer(ux, uz)
	local l = long(ux, uz)
	if l == 0 then l = 1 end
	return ux / l, uz / l
end


-- avance sans jamais entrer dans un obstacle ; bloqué, il cherche en marchant le cap libre le plus proche
local DEVIATIONS = { 0.25, -0.25, 0.5, -0.5, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.4, -2.4, 3.14 }
local function avancer(e, dt)
	local y0 = e.yaw
	e.yaw = e.yaw + e.w * dt
	local pas = e.v * dt
	local x, z = e.x + cos(e.yaw) * pas, e.z - sin(e.yaw) * pas
	if tient(x, z, e.yaw) or (e.suit and ok(x, z)) or not ok(e.x, e.z) then e.x, e.z = x, z
	elseif e.v > 1 then
		e.yaw = y0
		local voulu = (e.sx and atan2(-e.sz, e.sx)) or y0
		e.v, e.w = max(min(e.v, 45), e.v * 0.9), 0
		for _, d in ipairs(DEVIATIONS) do
			local cap = voulu + d
			x, z = e.x + cos(cap) * e.v * dt, e.z - sin(cap) * e.v * dt
			if tient(x, z, e.yaw + borne(ecart(cap, y0), -4 * dt, 4 * dt)) and ok(e.x + cos(cap) * 18, e.z - sin(cap) * 18) then
				-- il pivote vers ce cap en faisant son pas de ce côté
				e.yaw = y0 + borne(ecart(cap, y0), -4 * dt, 4 * dt)
				e.x, e.z = x, z
				break
			end
		end
	end
	-- coincé depuis 1,5 s : il reprend le chemin sûr, point par point
	local ref = e.ref
	if not ref or long(e.x - ref[1], e.z - ref[2]) > 40 then
		e.ref, e.coince = { e.x, e.z }, 0
	elseif e.v > 1 then
		e.coince = e.coince + dt
		local p = e.route and e.route.pts[e.route.n]
		if e.coince > 1.5 and p then
			local dx, dz = p[1] - e.x, -p[2] - e.z
			local l = long(dx, dz)
			if l > 1 then
				e.x, e.z = e.x + dx / l * 60 * dt, e.z + dz / l * 60 * dt
				e.yaw = e.yaw + borne(ecart(atan2(-dz, dx), e.yaw), -4 * dt, 4 * dt)
				e.sx, e.sz = dx / l, dz / l
			end
		end
	end
	e.vyaw = e.vyaw * 0.9 + 0.1 * (e.yaw - y0) / dt
end

-- Blocage : il veut avancer et n'a pas fait 25 u en 1,2 s. L'évitement et le garde-fou se contredisent ;
-- on les coupe et il suit le chemin sûr (centres de cases libres) pendant RAIL secondes.
local FENETRE, PROGRES, RAIL = 0.7, 16, 2.5
local function surveiller(e, tx, tz, veut, dt)
	e.rail = max(0, (e.rail or 0) - dt)
	e.ht = (e.ht or 0) + dt
	if not e.hx or not veut then e.hx, e.hz, e.ht = e.x, e.z, 0 return end
	if e.ht < FENETRE then return end
	if e.rail == 0 and long(e.x - e.hx, e.z - e.hz) < PROGRES then
		local pts = C.chemin(e.x, -e.z, tx, -tz)
		if pts and pts[1] then e.rail, e.voie = RAIL, { pts = pts, n = 1 } end
		e.echecs = (e.echecs or 0) + 1
	end
	e.hx, e.hz, e.ht = e.x, e.z, 0
end

local function sur_rail(e, dt)
	local p = e.voie.pts[e.voie.n]
	while p and long(p[1] - e.x, -p[2] - e.z) < 8 do
		e.voie.n = e.voie.n + 1
		p = e.voie.pts[e.voie.n]
	end
	if not p then e.rail = 0 return end
	local dx, dz = p[1] - e.x, -p[2] - e.z
	local l = long(dx, dz)
	e.v, e.w = borne(e.v, 70, 140), 0
	local y0 = e.yaw
	e.yaw = e.yaw + borne(ecart(atan2(-dz, dx), e.yaw), -4.5 * dt, 4.5 * dt)
	e.x, e.z = e.x + dx / l * e.v * dt, e.z + dz / l * e.v * dt
	e.sx, e.sz = dx / l, dz / l
	e.vyaw = e.vyaw * 0.9 + 0.1 * (e.yaw - y0) / dt
end

-- une autre place saine, proche, en vue et pas sur un voisin (recherche bornée)
local function autre_place(m, e)
	for r = 0, 7 do
		for k = 0, 11 do
			local a = k * pi / 6
			local x, z = e.x + cos(a) * r * 90, e.z + sin(a) * r * 90
			if C.au_repos(x, -z) and (r == 0 or C.droit(e.x, -e.z, x, -z)) then
				local prise = false
				for i = 0, S.NB - 1 do
					local o = m.loups[i]
					if o ~= e and o.vu and long(x - (o.posee and o.x or 1e9), z - (o.posee and o.z or 1e9)) < 90 then prise = true end
				end
				if not prise then return { x, z } end
			end
		end
	end
end

-- point à viser pour aller en (tx, tz) : tout droit si la voie est libre, sinon le long du chemin.
-- Au plus un calcul de chemin par pas pour toute la meute.
local function viser(m, e, tx, tz, t)
	if C.droit(e.x, -e.z, tx, -tz) and (e.coince or 0) < 1 then
		e.route = nil
		return tx, tz
	end
	local r = e.route
	local vieille = not r or long(r.bx - tx, r.bz - tz) > 250 or t - r.t > 4
	if vieille and m.calcul ~= t then
		m.calcul = t
		local pts = C.chemin(e.x, -e.z, tx, -tz)
		r = { pts = pts or {}, n = 1, bx = tx, bz = tz, t = t }
		e.route = r
	end
	if not r then return tx, tz end
	local p = r.pts[r.n]
	-- un point n'est dépassé que si le suivant est en vue (sinon on coupe l'angle dans le décor)
	local function passe(q)
		local d, apres = long(q[1] - e.x, -q[2] - e.z), r.pts[r.n + 1]
		return d < 12 or (d < 55 and (not apres or C.droit(e.x, -e.z, apres[1], apres[2])))
	end
	while p and passe(p) do
		r.n = r.n + 1
		p = r.pts[r.n]
	end
	if not p then return tx, tz end
	return p[1], -p[2]
end

-- direction voulue : celle du point visé ; on garde la distance réelle au but pour la vitesse
local function vers(m, e, tx, tz, t)
	local ax, az = viser(m, e, tx, tz, t)
	local dx, dz = ax - e.x, az - e.z
	local l = long(dx, dz)
	local d = long(tx - e.x, tz - e.z)
	if l <= 1 then return d, 0, 0 end
	return d, dx / l, dz / l
end

-- la tête (jusqu'à 70 u devant le centre) serait-elle dans le décor au cap yaw + d ?
local MOUSTACHES = { 0.5, -0.5, 1, -1, 1.5, -1.5 }
local function museau(e, d)
	local c, s = cos(e.yaw + d), sin(e.yaw + d)
	return C.dedans(e.x + c * 52, -(e.z - s * 52)) or C.dedans(e.x + c * 74, -(e.z - s * 74))
end

-- virage en arc vers la direction voulue, lissée 0,35 s
local function virer(e, ux, uz, dt, facteur, mini_sx)
	local kl = 1 - exp(-dt / 0.35)
	e.sx = (e.sx or ux) + (ux - (e.sx or ux)) * kl
	e.sz = (e.sz or uz) + (uz - (e.sz or uz)) * kl
	local dy = ecart(atan2(-e.sz, e.sx), e.yaw)
	local wmax = min(2.4, 0.9 + e.v / 250) * facteur
	local wv = 0
	if e.v > 8 and long(e.sx, e.sz) > mini_sx then wv = borne(dy * 2.5, -wmax, wmax) end
	if e.v > 8 and museau(e, 0) then
		for _, d in ipairs(MOUSTACHES) do
			if not museau(e, d) then
				wv = (d > 0 and 1 or -1) * 2.4
				break
			end
		end
	end
	e.w = e.w + borne(wv - e.w, -7 * dt, 7 * dt)
end

-- un guide : se lève, vient chercher, mène au pas, attend, revient
local function simule_guide(m, e, j, t, dt)
	e.cendre = m.tCendreGuide > 0 and borne((t - m.tCendreGuide) / 1.3, 0, 1) or 0
	if e.tp > 0 then
		e.tp = max(0, e.tp - dt)
		e.couche, e.v = min(1, e.tp / 0.3), 0
		e.phR = e.phR + dt * 30
		e.yaw = e.yaw + ecart(atan2(-(j.z - e.z), j.x - e.x), e.yaw) * min(1, dt * 0.6)
		return
	end
	e.couche, e.suit = 0, true
	local tx, tz, vmax, stop = e.x, e.z, 0, 0
	local dj = long(e.x - j.x, e.z - j.z)
	if m.phase == "venir" then
		tx, tz, vmax, stop = j.x, j.z, 150, 170
	elseif m.phase == "mener" and m.O then
		if dj > 520 then tx, tz, vmax, stop = j.x, j.z, 130, 200
		elseif dj <= 300 then tx, tz, vmax, stop = m.O[1], m.O[2], 82, 55 end
	end
	local d, ux, uz = vers(m, e, tx, tz, t)
	local vv = d <= stop and 0 or min(vmax, (d - stop) * 1.6 + 10)
	if vv > 0 then ux, uz = eviter(m, e, ux, uz) end
	ux, uz = normer(ux, uz)
	if abs(ecart(atan2(-uz, ux), e.yaw)) > 1.2 then vv = min(vv, 40) end
	local v0 = e.v
	e.v = e.v + borne(vv - e.v, -300 * dt, 120 * dt)
	if vv == 0 and e.v < 25 then
		-- à l'arrêt : demi-tour vers Iker en marchant sur un petit arc, jamais sur place
		local dd = ecart(atan2(-(j.z - e.z), j.x - e.x), e.yaw)
		if abs(dd) > 0.35 then
			e.v = v0 + borne(40 - v0, -120 * dt, 70 * dt)
			local wv = (dd > 0 and 1 or -1) * min(1.15, abs(dd) * 2.2)
			e.w = e.w + borne(wv - e.w, -4 * dt, 4 * dt)
		else
			e.w = e.w * max(0, 1 - dt * 6)
		end
	else
		virer(e, ux, uz, dt, 1, 0)
	end
	surveiller(e, tx, tz, vv > 15, dt)
	if e.rail > 0 then sur_rail(e, dt) else avancer(e, dt) end
	e.ph = (e.ph + dt * e.v / S.foulee(max(e.v, 8))) % 1
	e.phR = e.phR + dt * 30
end

-- j = joueur : { x, z, enCourse }
local function simule(m, i, j, t, dt)
	local e = m.loups[i]
	local naissance = S.naissance(i)
	if t < naissance then e.vu = false return end
	-- axe de la formation : du joueur vers le grand croc (avant), et sa droite
	local fx, fz = normer(S.CROC[1] - j.x, S.CROC[2] - j.z)
	local function place(a, b) return j.x + fx * a - fz * b, j.z + fz * a + fx * b end
	if not e.vu then
		local x, z = place(PLACES[i][1] * 0.7, PLACES[i][2])
		local a, b = C.proche(x, -z)
		e.x, e.z, e.yaw, e.v, e.vu, e.nee = a, -b, atan2(-fz, fx), 0, true, t
	end
	e.rev = min(1, (t - e.nee) / S.REV)
	if m.partis[i] then e.cendre = 1 return end
	if m.actif and m.guide == i then return simule_guide(m, e, j, t, dt) end
	local P = PERSO[i]
	e.cendre = m.tCendres > 0 and borne((t - m.tCendres - P.fin * 0.6) / 1.3, 0, 1) or 0
	local tx, tz, vmax, ruee = 0, 0, 330, 13.2 + P.ruee
	if t < ruee then
		if j.enCourse then
			local a, b = PLACES[i][1], PLACES[i][2]
			tx, tz = place(a + 40 * sin(t * 1.7 + i), b)
			vmax = i == 0 and 320 or 300
			local meneur = m.loups[0]
			if i > 0 and meneur.vu then
				tx = tx * 0.55 + (meneur.x + fx * (a - 470) - fz * (b - 30)) * 0.45
				tz = tz * 0.55 + (meneur.z + fz * (a - 470) + fx * (b - 30)) * 0.45
			end
		else
			local an = t * 0.55 * (i % 2 == 1 and 1 or -1) + i * 0.9
			local r = i == 0 and 230 or 260 + (i % 4) * 60
			tx, tz, vmax = j.x + cos(an) * r, j.z + sin(an) * r, i == 0 and 90 or 120
		end
		tx = tx + P.amp * sin(t * P.fa + P.pa)
		tz = tz + P.amp * 0.8 * sin(t * P.fb + P.pb)
	else
		local k = e.place or COUCHES[i]
		tx, tz, vmax = k[1], k[2], 620
	end
	vmax = vmax * P.v
	local d, ux, uz = vers(m, e, tx, tz, t)
	local vv = e.posee and 0 or min(vmax, d * 1.6)
	if not (t >= ruee and d < 200) then ux, uz = eviter(m, e, ux, uz) end
	local ox, oz = e.x - j.x, e.z - j.z
	local od = long(ox, oz)
	if od < 150 and od > 0.1 and t < 14 then ux, uz = ux + ox / od * 1.5, uz + oz / od * 1.5 end
	ux, uz = normer(ux, uz)
	if d < 300 and abs(ecart(atan2(-uz, ux), e.yaw)) > 1.2 then vv = min(vv, 160) end
	e.v = e.v + borne(vv - e.v, -420 * dt, 170 * dt)
	virer(e, ux, uz, dt, P.w, 0.2)
	surveiller(e, tx, tz, vv > 15 and not e.posee, dt)
	if e.rail > 0 and not e.posee then sur_rail(e, dt) else avancer(e, dt) end
	-- bloqué deux fois ou toujours debout tard : il change de place (ou se couche là si le sol est sain)
	if t >= ruee and not e.posee and ((e.echecs or 0) >= 2 or t > 38 + (e.replace or 0) * 8) then
		local k = autre_place(m, e)
		if k then e.place = k end
		e.echecs, e.replace = 0, (e.replace or 0) + 1
	end
	-- il ne se couche que sur une place saine ; passé 55 s, au moins à l'écart du décor
	if t >= ruee and not e.posee and ((d < 40 and e.v < 60) or (t > 20 and d < 230) or t > 40 or (e.replace and d < 60))
		and (C.au_repos(e.x, -e.z) or (t > 55 and C.degage(e.x, -e.z, 48))) then
		e.posee = true
	end
	if e.posee then
		if e.tp > 0 or e.v < 25 then e.tp = e.tp + dt end
		e.couche, e.w = min(1, e.tp / 0.3), 0
	end
	if e.tp == 0 then
		e.ph = (e.ph + dt * e.v / S.foulee(max(e.v, 8))) % 1
	end
	e.phR = e.phR + dt * 30
end

-- garde-fou : aucun pas ni aucune rotation ne fait entrer le corps dans le décor
local avant = {}
function S.pas(m, j, t)
	for i = 0, S.NB - 1 do
		local e = m.loups[i]
		local a = avant[i] or {}
		a[1], a[2], a[3], a[4] = e.x, e.z, e.yaw, e.vu
		avant[i] = a
		simule(m, i, j, t, S.DT)
	end
	S.separer(m)
	for i = 0, S.NB - 1 do
		local e, a = m.loups[i], avant[i]
		-- coincé depuis 3 s : seul le centre (marge de 30 u autour du décor) compte, le temps de sortir
		local sortie = ((m.actif and m.guide == i) or (e.coince or 0) > 3) and ok(e.x, e.z) or ((e.rail or 0) > 0 and not C.dedans(e.x, -e.z))
		if a[4] and e.vu and not sortie and not tient(e.x, e.z, e.yaw) then
			if tient(a[1], a[2], e.yaw) then
				e.x, e.z = a[1], a[2]
			elseif tient(a[1], a[2], a[3]) then
				e.x, e.z, e.yaw, e.w = a[1], a[2], a[3], 0
			end
		end
	end
end

return S
