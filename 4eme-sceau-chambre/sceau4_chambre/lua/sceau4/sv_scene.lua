-- Serveur : pose / retrait, TP, rattrapage de chute, salle du reflet, repère.
local CLASSE = SCEAU4.CLASSE
util.AddNetworkString("sceau4_etat")
util.AddNetworkString("sceau4_evt")
util.AddNetworkString("sceau4_ui")

local function envoyer(dir, ext)
	for _, f in ipairs((file.Find(dir .. "*." .. ext, "GAME"))) do resource.AddSingleFile(dir .. f) end
end
envoyer("data_static/sceau4/", "dat")
envoyer("materials/sceau4/", "vmt")
envoyer("materials/sceau4/", "vtf")
envoyer("sound/sceau4/", "mp3")

-- état partagé : le serveur le tient, chaque joueur le reçoit (arrivés en cours compris)
SCEAU4.etat = SCEAU4.etat or {}
local function neuf()
	return { pose = false, station = { nom = "off", volonte = "off", puissance = "off" }, t = {}, puits = "auto",
		puits_t = 0, visions = {}, objets = {}, manif = {}, fin = nil, ciel = true }
end
local sale = true
function SCEAU4.maj() sale = true end

local function diffuser(cible)
	net.Start("sceau4_etat")
	net.WriteTable(SCEAU4.etat)
	if cible then net.Send(cible) else net.Broadcast() end
end
timer.Create("sceau4_diffuse", 0.1, 0, function()
	if sale then
		sale = false
		diffuser()
	end
end)
net.Receive("sceau4_etat", function(_, p)
	if (p.sceau4_demande or 0) > CurTime() then return end
	p.sceau4_demande = CurTime() + 2
	diffuser(p)
end)

-- événement ponctuel (son, onde...) : joué par les clients présents seulement
function SCEAU4.evt(nom, a, cible)
	net.Start("sceau4_evt")
	net.WriteString(nom)
	net.WriteTable(a or {})
	if cible then net.Send(cible) else net.Broadcast() end
end

function SCEAU4.repond(p, texte)
	print("[sceau4] " .. texte)
	if IsValid(p) and not p:IsListenServerHost() then p:PrintMessage(HUD_PRINTCONSOLE, "[sceau4] " .. texte .. "\n") end
end
local repond = SCEAU4.repond

function SCEAU4.monde(x, y, z)
	return SCEAU4.etat.origine + Vector(x, y, z)
end

------------------------------------------------------------------ pose
local MINUTEUR = "sceau4_pose"
local mobiles = {}

local function creer(piece, debut, pos)
	local d = ents.Create(CLASSE)
	if not IsValid(d) then return end
	d:SetPos(pos)
	d:SetPiece(piece)
	d:SetDebut(debut)
	d:Spawn()
	return d
end

function SCEAU4.creerCoques(piece, pos)     -- pièces mobiles ou à états (fragments)
	return creer(piece, 1, pos or SCEAU4.etat.origine)
end

-- retrait étalé : quelques entités à la fois, jamais tout dans la même image
local a_retirer = {}
local function retirerSuite()
	for _ = 1, 3 do
		local e = table.remove(a_retirer)
		if e == nil then
			timer.Remove("sceau4_retrait")
			print("[sceau4] retrait terminé.")
			return
		end
		if IsValid(e) then e:Remove() end
	end
end

local function effacer()
	if SCEAU4.finVisions then SCEAU4.finVisions() end
	timer.Remove(MINUTEUR)
	timer.Remove("sceau4_vie")
	timer.Remove("sceau4_mobiles")
	if SCEAU4.arreter then SCEAU4.arreter() end
	if SCEAU4.instances then SCEAU4.instances(true) end
	local n = 0
	for _, e in ipairs(ents.FindByClass(CLASSE)) do
		if not e.retrait then
			e.retrait = true
			e:SetNotSolid(true)
			a_retirer[#a_retirer + 1] = e
			n = n + 1
		end
	end
	if n > 0 then timer.Create("sceau4_retrait", 0.05, 0, retirerSuite) end
	mobiles = {}
	SCEAU4.etat = neuf()
	sale = true
	return n
end
SCEAU4.effacer = effacer

local function fileDePose()
	local noms, file_ = {}, {}
	for nom in pairs(SCEAU4.coques()) do noms[#noms + 1] = nom end
	table.sort(noms)
	for _, nom in ipairs(noms) do
		if not string.StartWith(nom, "obj_") and not string.StartWith(nom, "mob") then
			for debut = 1, #SCEAU4.coques()[nom], SCEAU4.PAR_ENTITE do file_[#file_ + 1] = { nom, debut } end
		end
	end
	for k, m in ipairs(SCEAU4.mobiles) do
		file_[#file_ + 1] = { m.nom, 1, centre = Vector(m.centre[1], m.centre[2], m.centre[3]), k = k }
	end
	return file_
end

local function animerMobiles(e, origine)
	timer.Create("sceau4_mobiles", 0.2, 0, function()
		if not e.ciel then return end
		local t = CurTime()
		for k, ent in pairs(mobiles) do
			local c = SCEAU4.mobiles[k].centre
			if IsValid(ent) then
				local pos = origine + Vector(c[1], c[2], c[3]) + SCEAU4.houle(k, t)
				local ang = SCEAU4.roulis(k, t)
				ent:SetPos(pos)
				ent:SetAngles(ang)
				local ph = ent:GetPhysicsObject()
				if IsValid(ph) then
					ph:SetPos(pos)
					ph:SetAngles(ang)
				end
			end
		end
	end)
end

local function poser(origine, mj)
	SCEAU4.etat = neuf()
	local e = SCEAU4.etat
	e.pose, e.origine = true, origine
	e.fait = {}
	SCEAU4.mj = mj
	sale = true
	local file_ = fileDePose()
	local i, total, palier, depart = 0, #file_, 0, SysTime()
	repond(mj, "pose du décor : " .. total .. " petits morceaux, environ " .. math.ceil(total * SCEAU4.PAUSE) .. " s.")
	timer.Create(MINUTEUR, SCEAU4.PAUSE, 0, function()
		i = i + 1
		local f = file_[i]
		if f then
			local ent = creer(f[1], f[2], f.centre and (origine + f.centre) or origine)
			if not ent then
				timer.Remove(MINUTEUR)
				return repond(mj, "création impossible (limite d'entités ?) à " .. i)
			end
			if f.k then mobiles[f.k] = ent end
		end
		if math.floor(i * 10 / total) > palier then
			palier = math.floor(i * 10 / total)
			repond(mj, string.format("pose %d %% (%d/%d, %.0f s)", palier * 10, i, total, SysTime() - depart))
		end
		if i >= total then
			timer.Remove(MINUTEUR)
			if SCEAU4.poserObjets then SCEAU4.poserObjets() end
			repond(mj, string.format("décor posé : %d entités de collision (origine %.0f %.0f %.0f)", total, origine.x, origine.y, origine.z))
		end
	end)
	animerMobiles(e, origine)
	timer.Create("sceau4_vie", 0.2, 0, function() if SCEAU4.vie then SCEAU4.vie() end end)
end

-- repère gravé : 3 petites plaques posées sur la plaque d'ancre, aux écarts et couleurs uniques de « sceau4 scene1 »
local G = include("sh_gravure.lua")
local MARQUES = {   -- gravure d'usine « sceau4-scene1 » (jeu/repere.py)
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(-77.1, 33.8, 3.5), lacet = 65.9, couleur = { 96, 196, 151 } },
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(-14.6, -86.1, 3.5), lacet = 52.5, couleur = { 36, 189, 41 } },
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(53.8, 5.4, 3.5), lacet = 9.5, couleur = { 51, 224, 109 } },
}
function SCEAU4.estAncre(e)
	return IsValid(e) and e:EntIndex() > 0 and string.lower(e:GetModel() or "") == "models/hunter/plates/plate1x1.mdl"
		and G.lire(e, MARQUES) >= 2
end

local function ancre()
	for _, e in ipairs(ents.FindByClass("prop_physics")) do
		if SCEAU4.estAncre(e) then return e end
	end
end

local function poserSurAncre(a, mj)
	poser(a:GetPos() - Vector(0, 0, SCEAU4.ORIGINE_Z), mj)
	a:CallOnRemove(CLASSE, effacer)
end

concommand.Add("sceau4_poser", function(p, _, args)
	if not SCEAU4.autorise(p) then return end
	if SCEAU4.etat.pose then return repond(p, "déjà posée : sceau4_effacer d'abord.") end
	local a = ancre()
	if a and args[1] ~= "ici" then return poserSurAncre(a, p) end
	if not IsValid(p) or args[1] ~= "ici" then return repond(p, "aucun repère collé. Colle la dupe sceau4_repere, ou : sceau4_poser ici (centre sous tes pieds).") end
	local tr = util.TraceLine({ start = p:GetPos() + Vector(0, 0, 8), endpos = p:GetPos() - Vector(0, 0, 4000), filter = p })
	if not tr.Hit then return repond(p, "pas de sol sous toi.") end
	poser(tr.HitPos, p)
end)

local confirme = 0
local function toutEffacer(p)
	if not SCEAU4.autorise(p) then return end
	if confirme < CurTime() then
		confirme = CurTime() + 10
		return repond(p, "retire TOUT le décor : retape la commande dans les 10 s pour confirmer.")
	end
	confirme = 0
	repond(p, effacer() .. " entités retirées.")
end
concommand.Add("sceau4_tout_effacer", toutEffacer)
concommand.Add("sceau4_effacer", toutEffacer)

hook.Add("OnEntityCreated", CLASSE .. "_collage", function(e)
	if not IsValid(e) or e:GetClass() ~= "prop_physics" then return end
	timer.Create(CLASSE .. "_ancre", 2, 1, function()
		local a = ancre()
		if a and not SCEAU4.etat.pose then poserSurAncre(a) end
	end)
end)

hook.Add("PostCleanupMap", CLASSE, function() effacer() end)

------------------------------------------------------------------ téléportations
-- TP de masse : points d'arrivée libres, au sol, en anneaux autour du centre ; jamais derrière un mur ni sur quelqu'un
local ECART, RAYON = 40, 768
local function joueurs() return (SCEAU4.joueurs or player.GetAll)() end
local ANNEAUX = {}
for x = -RAYON, RAYON, ECART do
	for y = -RAYON, RAYON, ECART do ANNEAUX[#ANNEAUX + 1] = { x, y, x * x + y * y } end
end
table.sort(ANNEAUX, function(a, b) return a[3] < b[3] end)

local function decorSeul(e) return not (e:IsPlayer() or e.sceau4_factice) end
local MINS, MAXS = Vector(-16, -16, 0), Vector(16, 16, 72)

local function appui(centre, pos, p)
	local oeil = Vector(0, 0, 40)
	if util.TraceLine({ start = centre + oeil, endpos = pos + oeil, filter = decorSeul, mask = MASK_PLAYERSOLID }).Hit then return end
	local sol = util.TraceHull({ start = pos + oeil, endpos = pos - Vector(0, 0, 90), mins = MINS, maxs = MAXS,
		filter = decorSeul, mask = MASK_PLAYERSOLID })
	if not sol.Hit or sol.StartSolid or sol.HitNormal.z < 0.7 then return end
	local au_sol = sol.HitPos + Vector(0, 0, 1)
	local tr = util.TraceHull({ start = au_sol, endpos = au_sol, mins = MINS, maxs = MAXS, filter = p, mask = MASK_PLAYERSOLID })
	if not tr.Hit and not tr.StartSolid then return au_sol end
end

-- 2 s sans collision entre joueurs, puis écartement de ceux qui se chevauchent encore
local placerMonde
local function separer(p)
	for _, q in ipairs(joueurs()) do
		local d = q:GetPos() - p:GetPos()
		if q ~= p and q:Alive() and d.x * d.x + d.y * d.y < 28 * 28 and math.abs(d.z) < 70 then
			return placerMonde({ p }, p:GetPos())
		end
	end
end
local function fantome(p)
	p.sceau4_groupe = p.sceau4_groupe or p:GetCollisionGroup()
	p:SetCollisionGroup(COLLISION_GROUP_WEAPON)
	timer.Create("sceau4_fantome" .. p:EntIndex(), 2, 1, function()
		if not IsValid(p) then return end
		p:SetCollisionGroup(p.sceau4_groupe or COLLISION_GROUP_PLAYER)
		p.sceau4_groupe = nil
		if SCEAU4.etat.pose and p:GetMoveType() ~= MOVETYPE_NOCLIP then separer(p) end
	end)
end

function placerMonde(liste, centre, lacet)
	local i, poses = 1, 0
	for _, p in ipairs(liste) do
		local pos
		while ANNEAUX[i] and not pos do
			pos = appui(centre, centre + Vector(ANNEAUX[i][1], ANNEAUX[i][2], 0), p)
			i = i + 1
		end
		if not pos then break end
		p:SetVelocity(-p:GetVelocity())
		p:SetPos(pos)
		if lacet then p:SetEyeAngles(Angle(0, lacet, 0)) end
		p.sceau4_tp = CurTime() + 2
		fantome(p)
		poses = poses + 1
	end
	return poses
end

-- même chose depuis un point du plan de la scène
local function placer(liste, centre, lacet)
	return placerMonde(liste, SCEAU4.monde(centre[1], centre[2], centre[3] + 6), lacet)
end
SCEAU4.placer = placer

local TP = {
	rukongai = { salle = { -2900, -2900 }, mj = { -2100, -1750, 760 }, vers = { -3300, -3750, 700 }, demi = { 200, 160 }, lacet = 0 },
	hueco = { salle = { 1500, -2900 }, mj = { 2300, -1750, 760 }, vers = { 3500, -3300, 700 }, demi = { 150, 200 }, lacet = 90 },
}
local SALLE_X, SALLE_Y = 1600, 1300
local PORTES = {
	{ de = { -860, -3350, 700 }, vers = { 0, -3100, 700 }, lacet = 90, camp = "rukongai" },
	{ de = { 2710, -900, 700 }, vers = { 920, 3700, 700 }, lacet = 270, camp = "hueco" },
	-- portes rouge et noire des salles de briefing : sortie vers le départ du couloir de la délégation
	{ de = { -2100, -2875, 700 }, demi = { 130, 90 }, vers = { -3300, -3750, 700 }, lacet = 0, camp = "rukongai" },
	{ de = { 2300, -2875, 700 }, demi = { 130, 90 }, vers = { 3500, -3300, 700 }, lacet = 90, camp = "hueco" },
}
local REFLET = { -3300, 2900, 700 }
local camp = setmetatable({}, { __mode = "k" })

local function dansSalle(p, a)
	local d = p:GetPos() - SCEAU4.etat.origine
	local s = TP[a].salle
	return d.x >= s[1] and d.x <= s[1] + SALLE_X and d.y >= s[2] and d.y <= s[2] + SALLE_Y and d.z > 500 and d.z < 1500
end

function SCEAU4.dedans(pos)
	local d = pos - SCEAU4.etat.origine
	return SCEAU4.etat.pose and math.abs(d.x) < 4047 and math.abs(d.y) < 4146 and d.z > -200 and d.z < 2200
end

local function memoriser(p)
	if not p.sceau4_avant and not SCEAU4.dedans(p:GetPos()) then p.sceau4_avant = p:GetPos() end
end

local function passer(mj, a)
	local liste = {}
	for _, p in ipairs(joueurs()) do
		if p:Alive() and dansSalle(p, a) then liste[#liste + 1] = p end
	end
	local t = TP[a]
	for _, p in ipairs(liste) do camp[p] = a end
	repond(mj, string.format("%s : %d/%d joueurs dans leur couloir.", a, placer(liste, t.vers, t.lacet), #liste))
end

local function briefer(mj, a, rayon)
	local liste = {}
	for _, p in ipairs(joueurs()) do
		if p ~= mj and p:Alive() and p:GetPos():DistToSqr(mj:GetPos()) <= rayon * rayon then liste[#liste + 1] = p end
	end
	local s = TP[a].salle
	for _, p in ipairs(liste) do memoriser(p) end
	memoriser(mj)
	local n = placer(liste, { s[1] + 800, s[2] + 600, 700 }, 90)
	mj:SetPos(SCEAU4.monde(s[1] + 800, s[2] + SALLE_Y - 110, 760))
	mj:SetEyeAngles(Angle(0, 270, 0))
	for _, p in ipairs(liste) do camp[p] = a end
	repond(mj, string.format("briefing %s : %d/%d joueurs amenés (rayon %d).", a, n, #liste, rayon))
end

local function posee(p)
	if SCEAU4.etat.pose then return true end
	repond(p, "décor non posé.")
	return false
end

concommand.Add("sceau4_tp", function(p, _, args)
	if not SCEAU4.autorise(p) or not posee(p) then return end
	if not TP[args[1] or ""] then return repond(p, "usage : sceau4_tp rukongai|hueco") end
	passer(p, args[1])
end)

concommand.Add("sceau4_briefing", function(p, _, args)
	if not SCEAU4.autorise(p) or not posee(p) then return end
	SCEAU4.etat.fait = SCEAU4.etat.fait or {}          -- déroulé du panneau MJ
	SCEAU4.etat.fait.arrivee = true
	SCEAU4.maj()
	if args[1] == "passer" then
		for a in pairs(TP) do passer(p, a) end
		return
	end
	if not TP[args[1] or ""] then return repond(p, "usage : sceau4_briefing rukongai|hueco [rayon] | passer") end
	if not IsValid(p) then return repond(p, "le briefing se lance en jeu, près des joueurs.") end
	briefer(p, args[1], math.Clamp(tonumber(args[2]) or 600, 64, 10000))
end)

-- rattrapage : tombé sous la terrasse, retour à l'arrivée de sa délégation
local function rattraper()
	local o = SCEAU4.etat.origine
	for _, p in ipairs(joueurs()) do
		local d = p:GetPos() - o
		if p:Alive() and p:GetMoveType() ~= MOVETYPE_NOCLIP and d.z < 350 and d.z > -200 and math.abs(d.x) < 4047 and math.abs(d.y) < 4146 then
			local porte = PORTES[(camp[p] == "hueco" or (camp[p] == nil and d.y > 0)) and 2 or 1]
			p:SetVelocity(-p:GetVelocity())
			placer({ p }, porte.vers, porte.lacet)
		end
	end
end

-- sortie de fin de soirée : chacun à sa position d'avant, sinon au spawn
function SCEAU4.sortir(p)
	local pos = p.sceau4_avant
	if not pos then
		local point = hook.Run("PlayerSelectSpawn", p)
		if not IsValid(point) then return false end
		pos = point:GetPos()
	end
	p:SetVelocity(-p:GetVelocity())
	if placerMonde({ p }, pos) == 0 then p:SetPos(pos) end
	p.sceau4_avant = nil
	return true
end

function SCEAU4.retour()
	local n = 0
	for _, p in ipairs(joueurs()) do
		if SCEAU4.dedans(p:GetPos()) and SCEAU4.sortir(p) then n = n + 1 end
	end
	return n
end

-- cercles de sortie : au point d'arrivée de chaque délégation sur la place
local function sorties()
	local o = SCEAU4.etat.origine
	for _, p in ipairs(joueurs()) do
		local d = p:GetPos() - o
		for _, porte in ipairs(PORTES) do
			local dx, dy = d.x - porte.vers[1], d.y - porte.vers[2]
			if not porte.demi and p:Alive() and dx * dx + dy * dy < 90 * 90 and math.abs(d.z - porte.vers[3]) <= 120 then SCEAU4.sortir(p) break end
		end
	end
end

function SCEAU4.portes()
	rattraper()
	if SCEAU4.etat.sortie then sorties() end
	local o = SCEAU4.etat.origine
	for _, porte in ipairs(PORTES) do
		for _, p in ipairs(joueurs()) do
			local d = p:GetPos() - o
			if p:Alive() and (p.sceau4_tp or 0) <= CurTime() and math.abs(d.x - porte.de[1]) <= (porte.demi and porte.demi[1] or 80) and math.abs(d.y - porte.de[2]) <= (porte.demi and porte.demi[2] or 130) and math.abs(d.z - porte.de[3]) <= 100 then
				camp[p] = porte.camp
				placer({ p }, porte.vers, porte.lacet)
			end
		end
	end
end

------------------------------------------------------------------ instances (salles de briefing, reflet)
-- Le décor est un IMesh : il ne cache rien au moteur. Sans ceci, chaque client dessine TOUS les joueurs
-- de la boîte à travers les murs (les deux salles de briefing pleines = lag du 13/12/2026).
-- Un joueur dans une salle ne reçoit que les joueurs de sa salle, et les autres ne le reçoivent plus.
local salleDe = setmetatable({}, { __mode = "k" })
local function salleJoueur(p)
	if not SCEAU4.etat.pose or not p:Alive() then return nil end
	local d = p:GetPos() - SCEAU4.etat.origine
	if d.z < 500 or d.z > 1520 then return nil end
	for a, t in pairs(TP) do
		local s = t.salle
		if d.x >= s[1] - 60 and d.x <= s[1] + SALLE_X + 60 and d.y >= s[2] - 60 and d.y <= s[2] + SALLE_Y + 60 then return a end
	end
	if d.x > -3900 and d.x < -2700 and d.y > 2650 and d.y < 3850 then return "reflet" end
end

local function cacher(vu, pour, oui)
	vu:SetPreventTransmit(pour, oui)
	for _, w in ipairs(vu:GetWeapons()) do w:SetPreventTransmit(pour, oui) end
end

function SCEAU4.instances(tout_rendre)
	local liste, change = player.GetAll(), false
	for _, p in ipairs(liste) do
		local s = (not tout_rendre) and salleJoueur(p) or nil
		if (salleDe[p] or false) ~= (s or false) then change = true end
		salleDe[p] = s or false
	end
	if not change and not tout_rendre then return end
	for _, a in ipairs(liste) do
		for _, b in ipairs(liste) do
			if a ~= b then
				local sa, sb = salleDe[a] or false, salleDe[b] or false
				local separes = (sa or sb) and sa ~= sb and true or false
				if a.sceau4_cache == nil then a.sceau4_cache = {} end
				if (a.sceau4_cache[b] or false) ~= separes then
					a.sceau4_cache[b] = separes
					cacher(a, b, separes)
				end
			end
		end
	end
end
hook.Add("PlayerSpawn", "sceau4_instances", function(p)
	-- armes neuves après une réapparition : on réapplique l'état déjà connu
	timer.Simple(0.5, function()
		if not IsValid(p) then return end
		for _, q in ipairs(player.GetAll()) do
			if q ~= p then
				if p.sceau4_cache and p.sceau4_cache[q] then cacher(p, q, true) end
				if q.sceau4_cache and q.sceau4_cache[p] then cacher(q, p, true) end
			end
		end
	end)
end)

------------------------------------------------------------------ salle du reflet (bonus)
local visions = {}
function SCEAU4.finVisions()
	local n = 0
	for p, pos in pairs(visions) do
		if IsValid(p) then
			if placerMonde({ p }, pos) == 0 then p:SetPos(pos) end
			n = n + 1
		end
		visions[p] = nil
	end
	return n
end

function SCEAU4.reflet(mj, cible)
	local liste = {}
	for _, p in ipairs(joueurs()) do
		local d = p:GetPos() - SCEAU4.etat.origine
		local op = cible == "operateurs" and math.abs(d.z - 700) < 250 and (d.x * d.x + (d.y - 800) ^ 2) < 750 ^ 2
		if p:Alive() and not visions[p] and (op or p == SCEAU4.trouver(cible)) then liste[#liste + 1] = p end
	end
	for _, c in ipairs(liste) do visions[c] = c:GetPos() end
	repond(mj, string.format("reflet : %d/%d joueurs dans la salle.", placer(liste, REFLET, 90), #liste))
end

concommand.Add("sceau4_reflet", function(p, _, args, ligne)
	if not SCEAU4.autorise(p) or not posee(p) then return end
	if args[1] == "fin" then return repond(p, SCEAU4.finVisions() .. " joueurs ramenés.") end
	if (ligne or "") == "" then return repond(p, "usage : sceau4_reflet <nom|SteamID|operateurs|fin>") end
	SCEAU4.reflet(p, string.Trim(string.gsub(ligne, "\"", "")))
end)

-- joueur désigné par SteamID ou morceau de nom (un seul résultat, sinon rien)
function SCEAU4.trouver(arg)
	if not arg or arg == "" then return end
	local bas, trouves = string.lower(arg), {}
	for _, p in ipairs(joueurs()) do
		if p:SteamID() == arg or p:SteamID64() == arg or string.lower(p:Nick()) == bas then return p end
		if string.find(string.lower(p:Nick()), bas, 1, true) then trouves[#trouves + 1] = p end
	end
	if #trouves == 1 then return trouves[1] end
end
