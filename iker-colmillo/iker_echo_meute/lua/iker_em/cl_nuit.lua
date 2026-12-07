-- « La nuit qu'il refuse de revoir » puis « l'ombre » : la meute dort, le loup gris (Iker) s'en va,
-- les falaises se referment et les loups s'éteignent un à un. Ensuite vient Colmillo.
local EM = IKER_EM
local S = EM.S
local MODELE = "models/evo/iker_em/loup.mdl"
local LEVER, MARCHE, CENDRES, OMBRE, FIN = 5, 6.8, 15.5, 22, 47
local VITESSE_MAX, FONDU_IKER = 70, 4
local PAS_EXTINCTION, DUREE_EXTINCTION = 1, 4 -- les dormeurs s'éteignent un à un, en fondu
local OMB = include("iker_em/cl_ombre.lua")
local CAGE = include("iker_em/cl_cage.lua")
local REPLIQUES = { -- début, fin, texte, enregistrement
	{ 3, 9.5, "Cette nuit-là, tu n’étais pas là.", "n_1" }, { 12, 19, "Tu as rusé pour une proie de plus.", "n_2" },
	{ 23, 29.4, "Une ombre avait faim. Elle voulait devenir plus grande.", "c3_2" },
	{ 30.8, 37.4, "Un à un, les siens ont disparu dans sa gueule.", "c3_4" },
	{ 39.6, 46.6, "Et lui, il est resté. Encore une fois, celui qui reste.", "c3_6" } }
local C -- { o, t0, loups, iker, depart, cap }

local function oter_loups()
	for _, l in ipairs(C.loups) do
		if IsValid(l.m) then l.m:Remove() end
	end
end

function EM.nuit_oter()
	if C then oter_loups() end
	OMB.liberer()
	CAGE.oter()
	C = nil
	for _, nom in ipairs({ "Think", "PostDrawTranslucentRenderables", "RenderScreenspaceEffects", "HUDPaint" }) do
		hook.Remove(nom, "iker_em_nuit")
	end
end

local function creer(echelle)
	local m = ClientsideModel(MODELE, RENDERGROUP_TRANSLUCENT)
	if not IsValid(m) then return end
	m:SetNoDraw(true)
	m:SetModelScale(echelle, 0)
	m:SetBodygroup(1, 0)
	return m
end

local function griser(m)
	for i, nom in ipairs(m:GetMaterials()) do
		if string.EndsWith(nom, "/loup") then m:SetSubMaterial(i - 1, "models/evo/iker_em/loup_gris") end
	end
end

local function pose(m, nom, cycle, allure)
	local n = m:LookupSequence(nom)
	if m:GetSequence() ~= n then m:ResetSequence(n) end
	m:SetPoseParameter("allure", allure or 0)
	m:SetCycle(cycle)
	m:InvalidateBoneCache()
	m:SetupBones()
end

local function poser(m, x, z, lacet)
	local p = EM.monde(C.o, x, z)
	p.z = EM.sol(C.o, x, z)
	m:SetPos(p)
	m:SetRenderOrigin(p)
	m:SetAngles(Angle(0, lacet, 0))
end

EM.aides = { creer = creer, griser = griser, pose = pose } -- repris par la cinématique (cl_cine)

-- les dormeurs : aux places de couchage du parcours ; le premier est Iker
-- le chemin d'Iker : dos au croc, et sinon la direction voisine la plus dégagée (rochers du décor)
local function libre(depart, a)
	local d = 0
	while d < 900 and EM.C.au_repos(depart[1] + math.cos(a) * (d + 40), -(depart[2] + math.sin(a) * (d + 40))) do d = d + 40 end
	return d
end

local function chemin(depart)
	local base = math.atan2(depart[2] - S.CROC[2], depart[1] - S.CROC[1])
	local choisi, long = base, -1
	for k = 0, 24 do
		local a = base + (k % 2 == 0 and 1 or -1) * math.ceil(k / 2) * 0.13
		local d = libre(depart, a)
		if d > long then choisi, long = a, d end
	end
	return { math.cos(choisi), math.sin(choisi) }, long
end

local function installer()
	local depart = S.COUCHES[0]
	local dir, long = chemin(depart)
	C.depart, C.dir, C.cap = depart, dir, EM.lacet(math.atan2(-dir[2], dir[1])) -- couché déjà tourné : jamais de pivot sur place
	C.long = long
	C.vitesse = math.min(VITESSE_MAX, long / (CENDRES + FONDU_IKER - 1 - MARCHE)) -- il marche jusqu'à s'effacer
	print(string.format("[iker_em] nuit : départ %.0f %.0f, cap %.2f %.2f, libre %d", depart[1], depart[2], dir[1], dir[2], long))
	for i = 1, S.NB - 1 do
		local c = S.COUCHES[i]
		local m = creer(S.ECH)
		if m then
			local vers = math.deg(math.atan2(-(S.CROC[2] - c[2]), S.CROC[1] - c[1]))
			C.loups[#C.loups + 1] = { m = m, i = i, x = c[1], z = c[2], lacet = vers + 70 * (i % 3 - 1) }
		end
	end
	C.iker = creer(S.ECH * 1.1)
	if not C.iker then return end
	griser(C.iker)
	C.loups[#C.loups + 1] = { m = C.iker, i = 0, x = depart[1], z = depart[2], lacet = C.cap }
end

-- la cage se referme sur Iker, là où le serveur l'amène pour la nuit
local function dresser()
	OMB.creer(EM.monde(C.o, EM.VUE_NUIT[1], EM.VUE_NUIT[2]), function(p)
		local a, b = EM.apercu(C.o, p)
		return EM.sol(C.o, a, b)
	end)
end

-- la cinématique de la cage : d'Iker vers la place qu'il a quittée, le côté où ses loups se voient
local function filmer()
	local place = S.COUCHES[0]
	CAGE.lancer(C.o, C.t0 + OMBRE, EM.monde(C.o, EM.VUE_NUIT[1], EM.VUE_NUIT[2]), EM.monde(C.o, place[1], place[2]))
end

-- part du loup encore là (1 entier, 0 disparu)
local function reste_de(l, t)
	local debut = l.i == 0 and CENDRES or OMBRE + 6 + l.i * PAS_EXTINCTION
	return 1 - math.Clamp((t - debut) / (l.i == 0 and FONDU_IKER or DUREE_EXTINCTION), 0, 1)
end

local function marcher_iker(t)
	local m = C.iker
	local d = math.min(math.max(0, t - MARCHE) * C.vitesse, C.long)
	local x, z = C.depart[1] + C.dir[1] * d, C.depart[2] + C.dir[2] * d
	poser(m, x, z, C.cap)
	if t < LEVER then return pose(m, "couche", (t * 30 / 120) % 1) end
	if t < MARCHE then return pose(m, "coucher", 1 - (t - LEVER) / (MARCHE - LEVER)) end -- se lever = se coucher à l'envers
	if d >= C.long then return pose(m, "repos", (t * 30 / 120) % 1) end -- arrivé au bout : pas de pas sur place
	pose(m, "allure", (d / (S.foulee(C.vitesse) * 1.1)) % 1, 1)
end

local function penser()
	if not C or not IsValid(C.iker) then return EM.nuit_oter() end
	local t = CurTime() - C.t0
	if t > FIN and not C.finie then -- fondu au noir, la suite se met en place dedans
		C.finie = true
		local suite = C.suite
		EM.voile(2.5, 1.2, 3, function()
			EM.nuit_oter()
			if suite then suite() end
		end)
	end
	for k, r in ipairs(REPLIQUES) do
		if t >= r[1] and t < r[2] and not C.dits[k] then
			C.dits[k] = true
			EM.voix(r[4])
		end
	end
	for _, l in ipairs(C.loups) do
		if l.i > 0 then
			poser(l.m, l.x, l.z, l.lacet)
			pose(l.m, "couche", ((t * 30 + l.i * 37) / 120) % 1)
		end
	end
	marcher_iker(t)
end

-- écriture de profondeur (matériaux translucides) ; disparition en fondu, jamais d'un coup
local function dessiner()
	if not C then return end
	local t = CurTime() - C.t0
	if CAGE.au_ciel() then render.ClearDepth() end
	OMB.dessiner(t - OMBRE)
	for _, l in ipairs(C.loups) do
		local reste = reste_de(l, t)
		if IsValid(l.m) and reste > 0 then
			render.OverrideDepthEnable(true, reste > 0.5)
			render.SetBlend(reste)
			l.m:DrawModel()
			render.SetBlend(1)
			render.OverrideDepthEnable(false, false)
		end
	end
end

local TEINTE = { ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0.015, ["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0, ["$pp_colour_contrast"] = 1.08 }

local function assombrir()
	if not C then return end
	local k = math.Clamp((CurTime() - C.t0) / 2, 0, 1)
	local o = math.Clamp((CurTime() - C.t0 - OMBRE) / 12, 0, 1)
	TEINTE["$pp_colour_brightness"] = -0.04 * k - 0.04 * o
	TEINTE["$pp_colour_colour"] = 1 - 0.35 * k
	DrawColorModify(TEINTE)
end

local function ecrire()
	if not C then return end
	local t = CurTime() - C.t0
	for _, r in ipairs(REPLIQUES) do
		if t >= r[1] and t < r[2] then
			EM.replique(r[3], 255 * math.Clamp(math.min(t - r[1], r[2] - t) / 1.2, 0, 1)) -- la réplique naît et s'efface
		end
	end
end

-- o : position du repère gravé ; suite : appelée à la fin (enchaînement)
function EM.nuit_lancer(o, suite)
	EM.nuit_oter()
	C = { o = o, t0 = CurTime(), loups = {}, suite = suite, dits = {} }
	installer()
	dresser()
	filmer()
	-- le regard va au milieu du chemin du loup gris : on le voit se lever puis s'en aller
	local x = C.depart[1] + C.dir[1] * C.long * 0.5
	local z = C.depart[2] + C.dir[2] * C.long * 0.5
	local vue = EM.monde(o, x, z)
	vue.z = EM.sol(o, x, z) + 40
	local oeil = EM.monde(o, EM.VUE_NUIT[1], EM.VUE_NUIT[2]) -- là où le serveur vient d'amener le joueur
	oeil.z = EM.sol_fin(o, EM.VUE_NUIT[1], EM.VUE_NUIT[2]) + 64
	EM.regarder(vue, oeil)
	hook.Add("Think", "iker_em_nuit", penser)
	hook.Add("PostDrawTranslucentRenderables", "iker_em_nuit", function(profondeur, ciel)
		if not profondeur and not ciel then dessiner() end
	end)
	hook.Add("RenderScreenspaceEffects", "iker_em_nuit", assombrir)
	hook.Add("HUDPaint", "iker_em_nuit", ecrire)
end

-- Colmillo arrive du côté le plus dégagé autour du joueur, en commençant par son regard
local function place_colmillo(o)
	local ply = EM.sujet()
	local ici, regard = ply:GetPos(), ply:EyeAngles().y
	local choisi, long = regard, -1
	for k = 0, 18 do
		local yaw = regard + (k % 2 == 0 and 1 or -1) * math.ceil(k / 2) * 20
		local avant, d = Angle(0, yaw, 0):Forward(), 100
		while d <= 1300 do
			local x, z = EM.apercu(o, ici + avant * d)
			if not EM.C.au_repos(x, -z) then break end
			d = d + 100
		end
		if d > long then choisi, long = yaw, d end
		if d > 1300 then break end
	end
	return ici + Angle(0, choisi, 0):Forward() * 900, choisi + 180
end

net.Receive("iker_em_nuit", function()
	local lancer, o = net.ReadBool(), net.ReadVector()
	EM.iker = net.ReadEntity()
	EM.nuit_oter()
	EM.voile_oter()
	if EM.arrivee_oter then EM.arrivee_oter() end
	if not lancer or o:IsZero() then return end
	EM.voile(2.5, 1.5, 3.5, function()
		EM.nuit_lancer(o, function()
			local p, yaw = place_colmillo(o)
			EM.arrivee_lancer(p, yaw, o)
			EM.regarder(p + Vector(0, 0, 120))
		end)
	end)
end)
