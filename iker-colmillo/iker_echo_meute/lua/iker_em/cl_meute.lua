-- La meute côté client : photo du serveur, simulation entre deux photos, modèles et poses.
local EM = IKER_EM
local S = EM.S

local MODELE = "models/evo/iker_em/loup.mdl"
local modeles = {}
local OS_POSE = { "bassin", "lombes", "thorax", "garrot", "cou1", "cou2", "tete", "oreille_G", "oreille_D" }
local HOCHE = { { 2, 10, 3 }, { 2, 5, 0.8 }, { 1, 18, 1.5 }, { 1, 22, 1 } }   -- par foulée, cou °, latéral °

local function creer(i)
	local c = ClientsideModel(MODELE, RENDERGROUP_TRANSLUCENT)
	if not IsValid(c) then return end
	c:SetNoDraw(true)
	c:SetModelScale(S.ECH * (i == 0 and 1.1 or 1), 0)
	c:SetBodygroup(1, 0)
	local r = { c = c, rg = 0, ph = (i * 0.37) % 1, app = { true, true, true, true }, seq = {}, os = {} }
	for _, nom in ipairs({ "repos", "allure", "couche", "coucher" }) do r.seq[nom] = c:LookupSequence(nom) end
	for _, nom in ipairs(OS_POSE) do r.os[nom] = c:LookupBone(nom) end
	r.pieds = { c:LookupBone("carpe_G"), c:LookupBone("carpe_D"), c:LookupBone("tarse_G"), c:LookupBone("tarse_D") }
	r.racines, r.doigts = {}, {}
	for k, nom in ipairs({ "omoplate_G", "omoplate_D", "cuisse_G", "cuisse_D" }) do r.racines[k] = c:LookupBone(nom) end
	for k, nom in ipairs({ "doigts_av_G", "doigts_av_D", "doigts_ar_G", "doigts_ar_D" }) do r.doigts[k] = c:LookupBone(nom) end
	r.queue = { c:LookupBone("queue3"), c:LookupBone("queue4"), c:LookupBone("queue4") }
	r.dos = { c:LookupBone("garrot"), c:LookupBone("thorax"), c:LookupBone("lombes"), c:LookupBone("cou2") }
	return r
end

function EM.eteindre()
	if EM.voile_oter then EM.voile_oter() end
	if EM.cine_oter then EM.cine_oter() end
	if EM.frere_oter then EM.frere_oter() end
	if EM.nuit_oter then EM.nuit_oter() end -- la fin de scène (nuit, ombre, Colmillo) s'éteint aussi
	if EM.arrivee_oter then EM.arrivee_oter() end
	for _, r in pairs(modeles) do
		if IsValid(r.c) then r.c:Remove() end
	end
	modeles, EM.scene = {}, nil
	if EM.texte_oublier then EM.texte_oublier() end
	if EM.effets_oublier then EM.effets_oublier() end
end

-- le client ne simule pas : il rejoue les photos du serveur avec un léger retard, par interpolation.
local RETARD, GARDE = 0.2, 8
local photos = {}

net.Receive("iker_em_photo", function()
	local origine, qui = net.ReadVector(), net.ReadEntity()
	local p = EM.lire()
	local m = EM.scene
	if not m then
		m = S.nouveau()
		m.t, EM.scene, photos = p.t - RETARD, m, {}
	end
	local avant = m.phase
	m.origine, m.qui, m.recu = origine, qui, p.t
	for _, k in ipairs({ "phase", "t0", "tCendres", "tCendreGuide", "etape", "guide", "actif", "O", "eclats", "partis", "indices", "proche", "trouve" }) do m[k] = p[k] end
	local d = photos[#photos]
	if d and (p.t < d.t or p.t - d.t > 1) then photos = {} end       -- saut de chapitre : on repart
	if math.abs(m.t - (p.t - RETARD)) > 0.5 then m.t = p.t - RETARD end
	photos[#photos + 1] = p
	if #photos > GARDE then table.remove(photos, 1) end
	if EM.texte then EM.texte(m, qui == LocalPlayer()) end
	if EM.evenement and avant ~= m.phase then EM.evenement(m) end
end)

local function melanger(e, a, b, k, dt)
	if math.abs(a.x - b.x) + math.abs(a.z - b.z) > 150 then a = b end
	local yaw = a.yaw + S.ecart(b.yaw, a.yaw) * k
	if dt > 0 and e.vu then
		e.vyaw = (e.vyaw or 0) * 0.9 + 0.1 * math.Clamp(S.ecart(yaw, e.yaw) / dt, -3, 3)
	end
	e.x, e.z, e.yaw = Lerp(k, a.x, b.x), Lerp(k, a.z, b.z), yaw
	e.v, e.tp, e.cendre = Lerp(k, a.v, b.v), Lerp(k, a.tp, b.tp), Lerp(k, a.cendre, b.cendre)
	e.vu, e.posee, e.nee = b.vu, b.posee, b.nee
	e.couche = math.min(1, e.tp / 0.3)
	e.phR = (e.phR or 0) + dt * 30
end

local function interpoler()
	local m = EM.scene
	if not m or #photos == 0 then return end
	local dt = math.min(FrameTime(), 0.1)
	-- l'horloge suit les photos sans à-coup
	m.t = m.t + dt
	m.t = m.t + ((m.recu - RETARD * 0.5) - m.t) * math.min(1, dt * 0.5)
	m.t = math.min(m.t, m.recu)
	local tr = m.t - RETARD * 0.5
	local a, b = photos[1], photos[1]
	for i = #photos, 1, -1 do
		if photos[i].t <= tr then
			a, b = photos[i], photos[i + 1] or photos[i]
			break
		end
		a, b = photos[i], photos[i]
	end
	local k = b.t > a.t and math.Clamp((tr - a.t) / (b.t - a.t), 0, 1) or 0
	for i = 0, S.NB - 1 do melanger(m.loups[i], a.loups[i], b.loups[i], k, dt) end
end

net.Receive("iker_em_stop", EM.eteindre)

local function visible()
	local m = EM.scene
	return m and m.origine and EM.dedans(m.origine, LocalPlayer():GetPos())
end
EM.visible = visible

local function poids_allures(v)
	local somme, total, domine, fort = 0, 0, 1, 0
	for n = 1, 4 do
		local p = S.poids(n, v)
		somme, total = somme + p * n, total + p
		if p > fort then domine, fort = n, p end
	end
	return somme / total, domine
end

local function animer(r, e)
	local c = r.c
	local seq, cycle = r.seq.repos, (e.phR / 120) % 1
	local allure = 0
	if e.tp > 1.5 then
		seq, cycle = r.seq.couche, (((e.tp - 1.5) * 30 + e.i * 37) / 120) % 1
	elseif e.tp > 0 then
		seq, cycle = r.seq.coucher, math.min(e.tp * 30 / 48, 1)
	elseif e.v >= 6 then
		local pose = poids_allures(e.v)
		seq, cycle = r.seq.allure, r.ph
		allure = pose * math.Clamp((e.v - 6) / 30, 0, 1)
	end
	if c:GetSequence() ~= seq then c:ResetSequence(seq) end
	c:SetPoseParameter("allure", allure)
	c:SetCycle(cycle)
end

local function tourner(r, nom, haut, cote, roulis)
	local b = r.os[nom]
	if b then r.c:ManipulateBoneAngles(b, Angle(haut, cote, roulis or 0), false) end
end

-- appuis par image (rig-v5) : av_G, av_D, ar_G, ar_D ; phase du premier poser d'une patte avant, par allure
local APPUIS = {
	{ "0000000011111111111111111111110000", "1111111111111000000000000111111111", "1111111111111111111111100000000000", "1111100000000000001111111111111111" },
	{ "000000001111110", "011111000000000", "111111100000000", "000000001111110" },
	{ "00001111000000", "00000011110000", "11111000000000", "00011111000000" },
	{ "000000111000", "000001100000", "111000000000", "001110000000" },
}
local POSE_AV = {}
for n, A in ipairs(APPUIS) do
	local N, mieux = #A[1], 1
	for k = 1, 2 do
		for f = 0, N - 1 do
			if A[k]:sub(f + 1, f + 1) == "1" and A[k]:sub((f - 1) % N + 1, (f - 1) % N + 1) == "0" then mieux = math.min(mieux, f / N) end
		end
	end
	POSE_AV[n] = mieux
end
EM.APPUIS = APPUIS

-- couche de vie par-dessus les clips : cage thoracique, bassin, dos (portée de vivant() de l'aperçu)
local function respirer(r, e)
	local k = 1 - e.couche
	local wM = math.Clamp((e.v - 6) / 30, 0, 1) * math.Clamp(1 - (e.v - 40) / 60, 0, 1) * k
	local cour = math.Clamp(e.v / 300, 0, 1) * k
	local ph, vir = r.ph * 2 * math.pi, math.Clamp(e.vyaw or 0, -2, 2) * k
	local souffle = math.sin(e.phR / 30 * 2 * math.pi * (0.3 + 0.6 * cour)) * (1.2 + 0.6 * e.couche + 1.2 * cour)
	-- aperçu : rotations locales (x, y, z) -> Angle(y, z, x)
	tourner(r, "bassin", 0, wM * 5 * math.sin(ph + 0.5) + vir * 4, wM * 4 * math.sin(ph))
	tourner(r, "lombes", souffle * 0.4, vir * 7, -wM * 2 * math.sin(ph))
	tourner(r, "thorax", souffle, vir * 6 + wM * 3 * math.sin(ph + math.pi), -wM * 4 * math.sin(ph + 1.6))
	tourner(r, "garrot", -souffle * 0.5, vir * 3, 0)
end

-- hochement à la course, tête vers le joueur, oreilles
local function vivre(r, e, m, joueur, t)
	local cible = 0
	if e.cendre == 0 and IsValid(joueur) then
		local x, z = EM.apercu(m.origine, joueur:GetPos())
		local dx, dz = x - e.x, z - e.z
		local fx, fz, lx, lz = math.cos(e.yaw), -math.sin(e.yaw), -math.sin(e.yaw), -math.cos(e.yaw)
		local ang = math.atan2(dx * lx + dz * lz, dx * fx + dz * fz)
		local wv = e.couche > 0.5 and 1 or math.Clamp(1 - (e.v - 120) / 160, 0, 1)
		local wd = math.Clamp(1 - (S.long(dx, dz) - (e.i == 0 and 900 or 600)) / 300, 0, 1)
		cible = math.Clamp(ang, -1.25, 1.25) * wv * wd
	end
	r.rg = r.rg + (cible - r.rg) * math.min(1, FrameTime() * 4)
	local cou, lat = 0, 0
	local k = math.Clamp((e.v - 6) / 30, 0, 1) * (1 - e.couche)
	if k > 0.01 and e.tp == 0 then
		local _, n = poids_allures(e.v)
		local nb, a, l = HOCHE[n][1], HOCHE[n][2], HOCHE[n][3]
		cou = a * (0.5 + 0.5 * math.cos((r.ph - POSE_AV[n] - 0.12 / nb) * 2 * math.pi * nb)) * k * (0.85 + 0.15 * (e.i % 3))
		lat = l * math.sin(r.ph * 2 * math.pi) * k
	end
	local regard = math.deg(r.rg)
	tourner(r, "cou1", cou * 0.55, regard * 0.25)
	tourner(r, "cou2", cou * 0.45, regard * 0.3 + lat)
	tourner(r, "tete", -cou * 0.35, regard * 0.45)
	local sprint = math.Clamp((e.v - 300) / 200, 0, 1) * (1 - e.couche)
	for n, nom in ipairs({ "oreille_G", "oreille_D" }) do
		local fr = math.max(0, math.sin(t * (0.8 + 0.13 * e.i) + e.i * 1.7 + (n - 1) * 1.9)) ^ 14
		tourner(r, nom, -34 * sprint + (math.abs(r.rg) > 0.15 and 9 or 0) - 22 * fr, 0)
	end
end

local NORMALE_HAUT, NORMALE_BAS = Vector(0, 0, 1), Vector(0, 0, -1)

-- dessine un loup entre le sol et la hauteur haut (apparition et cendres : coupe nette)
local function dessiner(r, haut, opacite)
	local c = r.c
	local coupe = haut ~= nil
	local ancien
	if coupe then
		ancien = render.EnableClipping(true)
		render.PushCustomClipPlane(NORMALE_BAS, NORMALE_BAS:Dot(Vector(0, 0, haut)))
	end
	render.OverrideDepthEnable(true, true)
	render.SetBlend(opacite)
	c:DrawModel()
	render.SetBlend(1)
	render.OverrideDepthEnable(false, false)
	if coupe then
		render.PopCustomClipPlane()
		render.EnableClipping(ancien)
	end
end

-- la phase suit la distance RÉELLEMENT parcourue à l'écran (recalages compris) : les pattes ne glissent pas.
local function phaser(r, e)
	local dx, dz = e.x - (r.x or e.x), e.z - (r.zz or e.z)
	r.x, r.zz = e.x, e.z
	local d = dx * math.cos(e.yaw) - dz * math.sin(e.yaw)
	if math.abs(d) > 100 then return end
	r.ph = (r.ph + d / (S.foulee(math.max(e.v, 8)) * (e.i == 0 and 1.1 or 1))) % 1
end

local DEMI_L, DEMI_l = 30, 14                      -- u : points d'appui du corps (long, large)
local LEVEE_MAX = 16

local function sol_en(o, e, long_, large)
	local c, s = math.cos(e.yaw), math.sin(e.yaw)
	return EM.sol(o, e.x + c * long_ + s * large, e.z - s * long_ + c * large)
end

-- le corps suit la surface affichée : hauteur, tangage et roulis tirés de quatre points
local function poser_au_sol(r, e, o)
	local av, ar = sol_en(o, e, DEMI_L, 0), sol_en(o, e, -DEMI_L, 0)
	local g, d = sol_en(o, e, 0, -DEMI_l), sol_en(o, e, 0, DEMI_l)
	local z = math.max((av + ar) / 2, EM.sol(o, e.x, e.z) - 3)
	local tangage = -math.deg(math.atan((av - ar) / (2 * DEMI_L)))
	local roulis = math.deg(math.atan((g - d) / (2 * DEMI_l)))
	local k = math.min(1, FrameTime() * 12)
	r.z = r.z and math.abs(r.z - z) < 60 and Lerp(k, r.z, z) or z
	r.tangage = Lerp(k, r.tangage or 0, math.Clamp(tangage, -28, 28))
	r.roulis = Lerp(k, r.roulis or 0, math.Clamp(roulis, -14, 14))
	local pos = EM.monde(o, e.x, e.z)
	pos.z = r.z
	r.pos = pos
	r.c:SetPos(pos)
	r.c:SetAngles(Angle(r.tangage, EM.lacet(e.yaw), r.roulis))
	r.c:SetRenderOrigin(pos)
end

-- chaque patte monte ou descend pour retrouver le sol sous ses doigts (décalage de sa racine)
local function pattes_au_sol(r, e, o)
	local angles, origine = r.c:GetAngles(), r.c:GetPos()
	local haut, echelle = angles:Up(), r.c:GetModelScale()
	r.levee = r.levee or { 0, 0, 0, 0 }
	for k = 1, 4 do
		local os_ = r.racines[k]
		local M = r.doigts[k] and r.c:GetBoneMatrix(r.doigts[k])
		local parent = os_ and r.c:GetBoneMatrix(r.c:GetBoneParent(os_))
		if M and parent then
			local p = M:GetTranslation()
			local x, z = EM.apercu(o, p)
			-- écart entre le plan du corps et le sol réel sous cette patte
			local plan = origine.z - ((p.x - origine.x) * haut.x + (p.y - origine.y) * haut.y) / haut.z
			local voulu = e.couche > 0.5 and 0 or math.Clamp(EM.sol(o, x, z) - plan, -LEVEE_MAX, LEVEE_MAX)
			r.levee[k] = Lerp(math.min(1, FrameTime() * 18), r.levee[k], voulu)
			local v = WorldToLocal(Vector(0, 0, r.levee[k] / echelle), angle_zero, vector_origin, parent:GetAngles())
			r.c:ManipulateBonePosition(os_, v, false)
		end
	end
	r.c:InvalidateBoneCache()
	r.c:SetupBones()
end

-- place et anime chaque loup (appelé à chaque image depuis Think ; le dessin ne fait que dessiner)
local function animer_meute()
	local m = EM.scene
	if not m or not m.origine then return end
	interpoler()
	for i = 0, S.NB - 1 do
		local e = m.loups[i]
		if e.vu and e.cendre < 1 then
			local r = modeles[i]
			if not r or not IsValid(r.c) then
				r = creer(i)
				if not r then return end
				modeles[i] = r
			end
			poser_au_sol(r, e, m.origine)
			phaser(r, e)
			animer(r, e)
			local sans = EM.sans or {}                  -- banc : couches coupées une à une
			if sans.tout then
				for _, b in pairs(r.os) do r.c:ManipulateBoneAngles(b, angle_zero, false) end
			end
			if not sans.respirer and not sans.tout then respirer(r, e) end
			if not sans.vivre and not sans.tout then vivre(r, e, m, m.qui, m.t) end
			r.c:InvalidateBoneCache()
			r.c:SetupBones()
			pattes_au_sol(r, e, m.origine)
		end
	end
end
EM.animer_meute, EM.modeles = animer_meute, function() return modeles end
hook.Add("Think", "iker_em_pose", animer_meute)

function EM.dessiner_meute()
	local m = EM.scene
	local t, ici = m.t, 0
	local pales = 0
	for _, E in ipairs(m.eclats) do
		if E.pris then pales = pales + 1 end
	end
	if m.phase == "prologue" or m.phase == "croc" or m.phase == "brise" or m.phase == "fini" then return end
	for i = 0, S.NB - 1 do
		local e, r = m.loups[i], modeles[i]
		if e.vu and e.cendre < 1 and r and IsValid(r.c) and r.pos then
			local pos = r.pos
			local rv = math.min(1, (t - (e.nee or 0)) / S.REV)
			local haut
			if rv < 1 then haut = pos.z + math.max(0, rv - 0.22) / 0.78 * 90 end
			if e.cendre > 0 then haut = pos.z + (1 - e.cendre) * 90 end
			local pale = (m.actif and m.guide == i) and 1 or 1 - 0.15 * pales
			dessiner(r, haut, pale)
			ici = ici + 1
			if EM.effets_loup then EM.effets_loup(r, e, m, pos, rv, haut) end
		end
	end
	EM.loups_dessines = ici
end
