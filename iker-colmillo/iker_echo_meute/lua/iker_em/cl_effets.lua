-- Effets nets : flammes, braises, sable, cendres, empreintes, ombres, objets du parcours, éclats, anneaux, sons.
local EM = IKER_EM
local S = EM.S

local FL1, FL2, FL3, SOL = Color(0, 112, 255), Color(0, 229, 255), Color(244, 255, 255), Color(0, 168, 255)
local SABLE, CENDRE, CENDRE_C = Color(84, 90, 112), Color(42, 48, 64), Color(93, 106, 130)
local MAT = {}
for _, n in ipairs({ "braise", "flamme", "sable", "cendre", "disque", "patte" }) do MAT[n] = Material("iker_em/" .. n) end
local UNI = CreateMaterial("iker_em_uni", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$vertexcolor"] = "1", ["$vertexalpha"] = "1", ["$nocull"] = "1" })
local AURA = CreateMaterial("iker_em_aura", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$vertexcolor"] = "1", ["$vertexalpha"] = "1", ["$additive"] = "1" })

local parts = { braise = {}, flamme = {}, sable = {}, cendre = {} }
local NMAX = { braise = 700, flamme = 1500, sable = 300, cendre = 500 }
local empreintes, nEmp, NEMP = {}, 0, 500
local pas_son, vent_fait = {}, {}

function EM.effets_oublier()
	for k in pairs(parts) do parts[k] = {} end
	empreintes, nEmp, pas_son, vent_fait = {}, 0, {}, {}
end

local function emettre(sorte, p)
	local liste = parts[sorte]
	if #liste >= NMAX[sorte] then return end
	p.age, p.vx, p.vy, p.vz = 0, p.vx or 0, p.vy or 0, p.vz or 0
	liste[#liste + 1] = p
end

local function bouger(dt)
	for _, liste in pairs(parts) do
		for k = #liste, 1, -1 do
			local q = liste[k]
			q.age = q.age + dt
			if q.age > q.vie then
				liste[k] = liste[#liste]
				liste[#liste] = nil
			else
				local fr = q.frein and math.exp(-q.frein * dt) or 1
				q.vx, q.vy, q.vz = q.vx * fr, q.vy * fr, q.vz * fr - (q.grav or 0) * dt
				if q.flotte then
					q.vx = q.vx + math.sin(q.age * 5 + q.flotte) * 60 * dt
					q.vy = q.vy + math.cos(q.age * 4 + q.flotte) * 40 * dt
				end
				q.pos.x, q.pos.y, q.pos.z = q.pos.x + q.vx * dt, q.pos.y + q.vy * dt, q.pos.z + q.vz * dt
			end
		end
	end
end

local rnd = math.Rand
local function autour(p, r, h) return Vector(p.x + rnd(-r, r), p.y + rnd(-r, r), p.z + (h or 0)) end

local function os_pos(c, b)
	if not b then return end
	local mat = c:GetBoneMatrix(b)
	return mat and mat:GetTranslation()
end

-- appelé pour chaque loup dessiné : flammes de queue et de dos, empreintes, sable, cendres
function EM.effets_loup(r, e, m, pos, rv, haut)
	local dt = math.min(FrameTime(), 0.05)
	if e.cendre > 0 or rv < 1 then
		for _ = 1, 2 do
			local u = rnd(-1, 1)
			local p = EM.monde(m.origine, e.x + math.cos(e.yaw) * u * 50, e.z - math.sin(e.yaw) * u * 50)
			p.z = haut or pos.z
			if e.cendre > 0 then emettre("cendre", { pos = p, vx = rnd(-20, 20), vy = rnd(30, 60), vz = rnd(35, 75), vie = rnd(1.4, 2.2), taille = rnd(5, 9), flotte = rnd(0, 6) }) end
			emettre("braise", { pos = autour(p, 8), vz = rnd(40, 80), vie = rnd(0.5, 0.8), taille = rnd(6, 10) })
		end
	end
	if rv > 0.5 and e.cendre == 0 then
		local nQ, nD = dt * (e.tp > 0 and 8 or 12 + e.v * 0.02), dt * (e.tp > 0 and 5 or 6 + e.v * 0.035)
		-- les flammes avancent avec le corps : elles restent collées à lui
		local cx, cy = math.cos(e.yaw) * e.v, math.sin(e.yaw) * e.v
		for k = 1, math.floor(nQ + math.random()) do
			local p = os_pos(r.c, r.queue[k % 3 + 1])
			if p then emettre("flamme", { pos = autour(p, 3, 3), vx = cx + rnd(-4, 4), vy = cy + rnd(-4, 4), vz = rnd(14, 28), vie = rnd(0.12, 0.18), taille = rnd(18, 26) }) end
		end
		for _ = 1, math.floor(nD + math.random()) do
			local p = os_pos(r.c, r.dos[math.random(4)])
			if p then emettre("flamme", { pos = autour(p, 4, 4), vx = cx + rnd(-3, 3), vy = cy + rnd(-3, 3), vz = rnd(16, 32), vie = rnd(0.12, 0.2), taille = rnd(10, 16) }) end
		end
	end
	if rv < 1 or e.tp > 0 or e.v < 6 then return end
	-- patte posée : elle ne descend plus et touche presque le sol
	for k = 1, 4 do
		local p = os_pos(r.c, r.pieds[k])
		if p then
			local pose = p.z - pos.z < (k <= 2 and 12 or 16)
			if pose and not r.app[k] then
				nEmp = nEmp % NEMP + 1
				empreintes[nEmp] = { pos = Vector(p.x, p.y, pos.z + 0.6), yaw = EM.lacet(e.yaw), t = CurTime(), taille = 17 * (e.i == 0 and 1.1 or 1) }
				pas_son[#pas_son + 1] = { pos = p, force = math.Clamp(e.v / 400, 0.25, 1) }
				if e.v > 330 then
					for _ = 1, 2 do
						emettre("sable", { pos = Vector(p.x, p.y, pos.z + 3), vx = rnd(-50, 50), vy = rnd(-50, 50), vz = rnd(45, 90), frein = 2.8, grav = 40, vie = rnd(0.55, 0.85), taille = rnd(10, 16), croit = 22 })
					end
				end
			end
			r.app[k] = pose
		end
	end
end

-- ---------- sons ----------
local function jouer_pas()
	if #pas_son == 0 then return end
	local yeux = EyePos()
	table.sort(pas_son, function(a, b) return a.pos:DistToSqr(yeux) < b.pos:DistToSqr(yeux) end)
	for k = 1, math.min(2, #pas_son) do
		local s = pas_son[k]
		sound.Play("iker_em/pas" .. math.random(3) .. ".wav", s.pos, 70, 100, 0.8 * s.force)
	end
	pas_son = {}
end

local point, point_fin
local function vent(m, nom)
	if vent_fait[nom] or not EM.visible() then return end
	vent_fait[nom] = true
	sound.Play("iker_em/vent.wav", point(m, S.CROC[1], S.CROC[2], 60), 100, 100, 1)
end

-- ---------- formes ----------
local formes_objets, givre = include("iker_em/cl_formes.lua")

local function tri(liste, a, b, c)
	liste[#liste + 1], liste[#liste + 2], liste[#liste + 3] = a, b, c
end

-- éclats : octaèdres à deux tons
local function octaedre(rayon, haut, clair, sombre)
	local pointes = { Vector(0, 0, -haut), Vector(0, 0, haut) }
	local tour = { Vector(rayon, 0, 0), Vector(0, rayon, 0), Vector(-rayon, 0, 0), Vector(0, -rayon, 0) }
	local liste = {}
	for _, p in ipairs(pointes) do
		for k = 1, 4 do tri(liste, p, tour[k], tour[k % 4 + 1]) end
	end
	local forme = Mesh()
	mesh.Begin(forme, MATERIAL_TRIANGLES, 8)
	for i, p in ipairs(liste) do
		local col = math.floor((i - 1) / 3) % 2 == 0 and clair or sombre
		mesh.Position(p)
		mesh.Color(col.r, col.g, col.b, 255)
		mesh.TexCoord(0, 0, 0)
		mesh.AdvanceVertex()
	end
	mesh.End()
	return forme
end

local formes
local function fabriquer()
	local f = formes_objets()
	formes = { croc = f.croc, corde = f.corde, os = f.os, poil = f.poil,
		eclat = octaedre(4, 12, Color(244, 255, 255), Color(190, 244, 255)),
		aura = octaedre(7, 18, Color(0, 130, 150), Color(0, 100, 130)) }
end

local function poser_forme(m, pos, yaw, taille, mat)
	local mx = Matrix()
	mx:SetTranslation(pos)
	mx:SetAngles(Angle(0, yaw, 0))
	if taille then mx:SetScale(Vector(taille, taille, taille)) end
	render.SetMaterial(mat or UNI)
	cam.PushModelMatrix(mx)
	m:Draw()
	cam.PopModelMatrix()
end

local function au_sol(mat, pos, large, long, yaw, col)
	render.SetMaterial(mat)
	local av, dr = Angle(0, yaw, 0):Forward() * long / 2, Angle(0, yaw, 0):Right() * large / 2
	mesh.Begin(MATERIAL_QUADS, 1)
	for _, c in ipairs({ { -av - dr, 0, 1 }, { av - dr, 1, 1 }, { av + dr, 1, 0 }, { -av + dr, 0, 0 } }) do
		mesh.Position(pos + c[1])
		mesh.TexCoord(0, c[2], c[3])
		mesh.Color(col.r, col.g, col.b, col.a)
		mesh.AdvanceVertex()
	end
	mesh.End()
end

function point(m, x, z, haut)
	local p = EM.monde(m.origine, x, z)
	p.z = EM.sol(m.origine, x, z) + (haut or 0)
	return p
end

function point_fin(m, x, z, haut)
	local p = EM.monde(m.origine, x, z)
	p.z = EM.sol_fin(m.origine, x, z) + (haut or 0)
	return p
end

-- ombres de contact et lueurs, empreintes qui refroidissent
local function dessiner_sol(m)
	if m.phase ~= "prologue" and m.phase ~= "croc" and m.phase ~= "brise" then
		for i = 0, S.NB - 1 do
			local e = m.loups[i]
			if e.vu and e.cendre < 1 then
				local p, s = point(m, e.x, e.z, 0.8), S.ECH * (i == 0 and 1.1 or 1)
				au_sol(MAT.disque, p, 30 * s, 78 * s, EM.lacet(e.yaw), Color(8, 10, 23, 130 * (1 - e.cendre)))
			end
		end
	end
	local t = CurTime()
	for _, q in pairs(empreintes) do
		local age = t - q.t
		if age < 4.6 then
			local col = age < 0.18 and Color(244, 255, 255, 255) or age < 0.9 and Color(0, 229, 255, 242) or age < 2 and Color(0, 112, 255, 204)
				or Color(92, 87, 77, age < 3.6 and 140 or 70)
			au_sol(MAT.patte, q.pos, q.taille * 0.8, q.taille, q.yaw, col)
		end
	end
end

local function surbrillance(m, x, z, rayon)
	local s = rayon * (1 + 0.15 * (math.floor(CurTime() * 2.5) % 2))
	local c = point_fin(m, x, z, 1.5)
	render.SetColorMaterial()
	local ancien
	for k = 0, 48 do
		local a = k / 48 * math.pi * 2
		local p = point_fin(m, x + math.cos(a) * s, z - math.sin(a) * s, 4)
		if ancien then render.DrawBeam(ancien, p, s * 0.12, 0, 1, Color(191, 239, 255, 210)) end
		ancien = p
	end
	if math.random() < FrameTime() * 15 then
		emettre("braise", { pos = autour(c, 20, 3), vz = rnd(40, 70), vie = 0.7, taille = 6 })
	end
end

-- objet posé selon la pente du sol affiché, remonté si une bosse le traverserait
local function poser_au_sol(forme, m, x, z, yaw)
	local c = point_fin(m, x, z)
	local gx = (EM.sol_fin(m.origine, x + 20, z) - EM.sol_fin(m.origine, x - 20, z)) / 40
	local gy = (EM.sol_fin(m.origine, x, z - 20) - EM.sol_fin(m.origine, x, z + 20)) / 40
	local n = Vector(-gx, -gy, 1):GetNormalized()
	local avant = Angle(0, yaw, 0):Forward()
	local levee = 0
	for k = 0, 7 do
		local dx, dy = math.cos(k * math.pi / 4) * 20, math.sin(k * math.pi / 4) * 20
		levee = math.max(levee, EM.sol_fin(m.origine, x + dx, z - dy) - (c.z + gx * dx + gy * dy))
	end
	c.z = c.z + math.min(levee, 9)
	local mx = Matrix()
	mx:SetTranslation(c)
	mx:SetAngles((avant - n * avant:Dot(n)):GetNormalized():AngleEx(n))
	render.SetMaterial(UNI)
	cam.PushModelMatrix(mx)
	forme:Draw()
	cam.PopModelMatrix()
end

local function dessiner_objet(k, m, o)
	if k == 4 then
		poser_forme(formes.poil, point_fin(m, o[1], o[2], 24 + 3 * math.sin(CurTime() * 1.3)), CurTime() * 17)
	elseif k == 3 then
		render.SetMaterial(UNI)
		givre(m, o[1], o[2], 126):Draw()
	else
		poser_au_sol(k == 1 and formes.corde or formes.os, m, o[1], o[2], 34)
	end
end

-- un indice : trois empreintes encrées, discrètes de loin, qui s'éclairent quand on approche
local function dessiner_indices(m)
	if m.phase ~= "fouille" and m.phase ~= "indice_texte" then return end
	local moi = LocalPlayer():GetPos()
	for k, q in ipairs(m.indices or {}) do
		if not q.vu then
			local pres = 1 - math.Clamp((moi:Distance(point_fin(m, q.x, q.z)) - 120) / 380, 0, 1)
			for i = -1, 1 do
				local p, yaw = point_fin(m, q.x + i * 26, q.z + (i % 2) * 18, 2.5), k * 97 + i * 14
				au_sol(MAT.patte, p, 34, 42, yaw, Color(3, 6, 18, 255))
				au_sol(MAT.patte, p + Vector(0, 0, 0.5), 25, 31, yaw,
					Color(26 + 48 * pres, 112 + 76 * pres, 232 + 23 * pres, 130 + 125 * pres))
			end
			if math.random() < FrameTime() * (0.5 + 5 * pres) then
				emettre("braise", { pos = autour(point_fin(m, q.x, q.z, 8), 24, 4), vz = rnd(25, 55), vie = 0.9, taille = 4 })
			end
		end
	end
end

local APRES_PRISE = { texte = true, question = true, cendre = true, eclat = true, eclat_invite = true, eclat_texte = true }
local A_PRENDRE = { mener = true, arrive = true, invite = true }

local function dessiner_objets(m)
	if not formes then fabriquer() end
	if m.phase == "prologue" then
		local c = S.PETIT_CROC
		poser_forme(formes.croc, point_fin(m, c[1], c[2]), 40)
		surbrillance(m, c[1], c[2], 34)
	end
	for k = 1, 4 do
		local o = EM.P.OBJETS[k]
		if k == 4 and m.etape >= 4 then o = m.O end
		local pris = m.etape > k or (m.etape == k and APRES_PRISE[m.phase])
		if o and not pris and m.phase ~= "retour" and m.phase ~= "fin" and m.phase ~= "cendres" and m.phase ~= "brise" then
			dessiner_objet(k, m, o)
			if m.etape == k and A_PRENDRE[m.phase] then surbrillance(m, o[1], o[2], 40) end
		end
	end
end

-- les éclats : montent à la place du guide, puis tournent autour d'Iker une fois pris
local function dessiner_eclats(m)
	if not formes then return end
	if m.phase == "brise" and m.t - m.t0 > 1.5 then return end
	local fin = m.phase == "fin" or m.phase == "cendres" or m.phase == "brise"
	local j = IsValid(m.qui) and m.qui:GetPos() or LocalPlayer():GetPos()
	for k, E in ipairs(m.eclats) do
		local pos, taille = nil, 1
		local t = m.t
		if not E.pris then
			local a = math.min(1, (t - E.t) / 1.2)
			pos = point(m, E.x, E.z, 10 + 50 * a + 4 * math.sin(t * 3))
		else
			local a, an = math.Clamp((t - E.pris) / 0.8, 0, 1), t * (fin and 2.4 or 1.1) + k * math.pi / 2
			local r = fin and 70 + 25 * math.sin((t - m.t0) * 0.8) or 42
			local but = j + Vector(math.cos(an) * r, math.sin(an) * r, fin and 62 + 10 * math.sin(an * 2) or 78)
			pos = LerpVector(a, point(m, E.x, E.z, 60), but)
			taille = 0.7
		end
		if math.floor(t * 2.2 + k) % 2 == 0 then taille = taille * 0.86 end
		poser_forme(formes.eclat, pos, t * 86 + k * 57, taille)
		poser_forme(formes.aura, pos, t * 86 + k * 57, taille, AURA)
	end
end

local function dessiner_anneaux(m)
	if m.phase ~= "meute" then return end
	render.SetColorMaterial()
	local c = point(m, S.CROC[1], S.CROC[2], 30)
	for _, d in ipairs({ 0, 0.35 }) do
		local u = (m.t - 1 - d) / 2.6
		if u > 0 and u < 1 then
			local r, ancien = 50 + u * 5200, nil
			for k = 0, 96 do
				local a = k / 96 * math.pi * 2
				local p = c + Vector(math.cos(a) * r, math.sin(a) * r, 0)
				if ancien then render.DrawBeam(ancien, p, 6, 0, 1, Color(FL2.r, FL2.g, FL2.b, u < 0.75 and 230 or (1 - u) * 920)) end
				ancien = p
			end
		end
	end
end

local function couleur(sorte, q, a)
	if sorte == "braise" then
		local st = a > 0.66 and 1 or a > 0.33 and 0.62 or 0.36
		return FL2.r * st, FL2.g * st, FL2.b * st, 255, q.taille
	elseif sorte == "flamme" then
		local c = a > 0.5 and FL2 or FL1
		return c.r, c.g, c.b, a > 0.55 and 220 or a > 0.25 and 190 or 100, q.taille * (a > 0.55 and 1 or a > 0.25 and 0.7 or 0.45)
	elseif sorte == "sable" then
		return SABLE.r, SABLE.g, SABLE.b, a > 0.6 and 215 or a > 0.3 and 140 or 64, q.taille + (q.croit or 0) * (1 - a)
	end
	local c = a > 0.8 and FL2 or a > 0.5 and CENDRE_C or CENDRE
	return c.r, c.g, c.b, a > 0.3 and 242 or 128, q.taille
end

local function dessiner_particules()
	local droite, haut = EyeAngles():Right(), EyeAngles():Up()
	for _, sorte in ipairs({ "sable", "cendre", "braise", "flamme" }) do
		local liste = parts[sorte]
		if #liste > 0 then
			render.SetMaterial(MAT[sorte])
			mesh.Begin(MATERIAL_QUADS, #liste)
			for _, q in ipairs(liste) do
				local r, g, b, al, taille = couleur(sorte, q, 1 - q.age / q.vie)
				local h, p = taille / 2, q.pos
				local ax, ay, az, bx, by, bz = droite.x * h, droite.y * h, droite.z * h, haut.x * h, haut.y * h, haut.z * h
				mesh.Position(Vector(p.x - ax + bx, p.y - ay + by, p.z - az + bz)) mesh.TexCoord(0, 0, 0) mesh.Color(r, g, b, al) mesh.AdvanceVertex()
				mesh.Position(Vector(p.x + ax + bx, p.y + ay + by, p.z + az + bz)) mesh.TexCoord(0, 1, 0) mesh.Color(r, g, b, al) mesh.AdvanceVertex()
				mesh.Position(Vector(p.x + ax - bx, p.y + ay - by, p.z + az - bz)) mesh.TexCoord(0, 1, 1) mesh.Color(r, g, b, al) mesh.AdvanceVertex()
				mesh.Position(Vector(p.x - ax - bx, p.y - ay - by, p.z - az - bz)) mesh.TexCoord(0, 0, 1) mesh.Color(r, g, b, al) mesh.AdvanceVertex()
			end
			mesh.End()
		end
	end
end

function EM.evenement(m)
	if m.phase == "cendres" then vent(m, "fin") end
end

hook.Add("PostDrawTranslucentRenderables", "iker_em", function(profondeur, ciel, ciel3d)
	if profondeur or ciel or ciel3d or not EM.visible() then return end
	local m = EM.scene
	if m.phase == "meute" and m.t > 1 and m.t < 3 then vent(m, "surgissement") end
	dessiner_sol(m)
	dessiner_indices(m)
	dessiner_objets(m)
	EM.dessiner_meute()
	dessiner_eclats(m)
	dessiner_anneaux(m)
	dessiner_particules()
end)

hook.Add("Think", "iker_em_effets", function()
	if not EM.scene then return end
	bouger(math.min(FrameTime(), 0.05))
	jouer_pas()
end)

hook.Add("PostCleanupMap", "iker_em", function() EM.eteindre() end)

-- mesure du banc : compte les images pendant n secondes et l'écrit dans la console
concommand.Add("iker_em_fps", function(_, _, args)
	local debut, n, duree = SysTime(), 0, math.Clamp(tonumber(args[1]) or 5, 1, 30)
	hook.Add("PostRender", "iker_em_fps", function()
		n = n + 1
		if SysTime() - debut < duree then return end
		hook.Remove("PostRender", "iker_em_fps")
		print(string.format("[iker_em] fps %.1f loups %d", n / (SysTime() - debut), EM.loups_dessines or 0))
	end)
end)
