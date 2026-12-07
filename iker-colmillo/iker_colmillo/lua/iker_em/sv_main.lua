-- Serveur autoritaire : phase, temps et loups. Les clients reçoivent des photos et rejouent entre deux.
local EM = IKER_EM
local S, P = EM.S, EM.P

util.AddNetworkString("iker_em_photo")
util.AddNetworkString("iker_em_stop")
util.AddNetworkString("iker_em_lu")

local attend_trou                -- le joueur dont la demande de trou noir est écoutée, une fois
local dans_le_blanc              -- celui qui l'a ouvert : lui seul peut le refermer à la fin
local function refermer_trou()
	attend_trou, dans_le_blanc = nil, nil
	SetGlobalFloat("iker_trou", 0)
end

local scene                      -- { m, qui, origine, reste, envoi, phase, banc, prise }

local function repondre(ply, texte)
	if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, "[écho] " .. texte) end
	print("[iker_em] " .. texte)
end

local function repere()
	return IKER_REPERE_POS and IKER_REPERE_POS() or nil
end

-- admin, ou celui qui a posé le repère gravé
local function autorise(ply)
	if not IsValid(ply) or ply:IsAdmin() then return true end
	local o = repere()
	if not o then return false end
	for _, e in ipairs(ents.FindInSphere(o, 8)) do
		if e.CPPIGetOwner and e:CPPIGetOwner() == ply then return true end
	end
	return false
end

local function envoyer(qui)
	net.Start("iker_em_photo")
	net.WriteVector(scene.origine)
	net.WriteEntity(scene.qui)
	EM.ecrire(scene.m)
	if qui then net.Send(qui) else net.Broadcast() end
	scene.envoi, scene.phase = CurTime() + 0.1, scene.m.phase
end

local function oter_prise()
	if scene and IsValid(scene.prise) then scene.prise:Remove() end
end

local function arreter()
	if not scene then return false end
	oter_prise()
	scene = nil
	net.Start("iker_em_stop")
	net.Broadcast()
	return true
end

local function joueur()
	local x, z = EM.apercu(scene.origine, scene.qui:GetPos())
	return { x = x, z = z, enCourse = scene.qui:GetVelocity():Length2D() > 150 }
end

function EM.utiliser(prise, qui)
	if scene and qui == scene.qui and prise == scene.prise and P.utiliser(scene.m, joueur()) then envoyer() end
end

local function placer_prise()
	local c = P.cible(scene.m)
	if not c then return oter_prise() end
	local pos = EM.monde(scene.origine, c[1], c[2])
	pos.z = EM.sol_fin(scene.origine, c[1], c[2])
	if not IsValid(scene.prise) then
		scene.prise = ents.Create("iker_em_prise")
		if not IsValid(scene.prise) then return end
		scene.prise:SetPos(pos)
		scene.prise:Spawn()
	else
		scene.prise:SetPos(pos)
	end
end

local function nouvelle(qui, origine)
	arreter()
	scene = { qui = qui, origine = origine, reste = 0, envoi = 0, m = P.nouveau() }
end

local function demarrer(ply, chapitre)
	if not IsValid(ply) then return repondre(ply, "à lancer en jeu") end
	if not autorise(ply) then return repondre(ply, "réservé aux admins et au poseur du build") end
	local o = repere()
	if not o then return repondre(ply, "build d'Iker introuvable (repère gravé)") end
	nouvelle(ply, o)
	if chapitre and chapitre > 0 then scene.m = P.chapitre(chapitre, joueur()) end
	envoyer()
end

-- le premier qui passe la dernière paroi de la grotte réveille le parcours : appelé par le serveur de la grotte,
-- pas par un joueur, donc sans la règle « admin ou poseur ». Rend false s'il n'y a rien à faire.
function EM.paroi(ply)
	local o = repere()
	if scene or not o or not IsValid(ply) then return false end
	nouvelle(ply, o)
	envoyer()
	return true
end

hook.Add("Think", "iker_em", function()
	if not scene then return end
	if not IsValid(scene.qui) or not repere() then return arreter() end
	scene.origine = repere()
	scene.reste = math.min(scene.reste + FrameTime(), 0.25)
	local j = joueur()
	while scene.reste >= S.DT do
		scene.reste = scene.reste - S.DT
		P.pas(scene.m, j)
	end
	placer_prise()
	if scene.m.phase == "fini" then
		envoyer()
		local qui = scene.qui
		arreter()
		return EM.finale(qui) -- le parcours fini : la nuit, l'ombre, Colmillo, le choix
	end
	if scene.m.phase ~= scene.phase or CurTime() >= scene.envoi then envoyer() end
end)

net.Receive("iker_em_lu", function(_, ply)
	if not scene or ply ~= scene.qui or net.ReadString() ~= scene.m.phase then return end
	if P.lu(scene.m) then envoyer() end
end)

concommand.Add("iker_em_debut", function(ply) demarrer(ply) end)

concommand.Add("iker_em_chapitre", function(ply, _, args)
	local n = tonumber(args[1])
	if not n or n < 0 or n > 6 or n % 1 ~= 0 then return repondre(ply, "iker_em_chapitre 0 à 6") end
	demarrer(ply, n)
end)

-- la fin de scène : celui qu'elle suit, et tous ceux qui sont dans la boîte quand elle commence (les MJ)
local public = {}
local function presents()
	local l = {}
	for _, p in ipairs(public) do if IsValid(p) then l[#l + 1] = p end end
	return l
end

-- pour le panneau du maître de jeu : ce que joue le récit en ce moment, nil s'il ne joue rien
function EM.etat()
	if scene then return scene.m.phase == "question" and "question" or "parcours" end
	if IsValid(dans_le_blanc) then return "frere" end
	if IsValid(attend_trou) then return CurTime() < (EM.nuit_jusqua or 0) and "nuit" or "choix" end
	if EM.cine_fin then return CurTime() < EM.cine_fin and "cine" or "fin" end
end

-- le maître de jeu continue après une question : iker_em_suite
util.AddNetworkString("iker_em_suite")
local function suite(ply)
	if not autorise(ply) then return repondre(ply, "réservé aux admins") end
	if scene and P.suite(scene.m) then return envoyer() end
	if IsValid(dans_le_blanc or attend_trou) then -- la dernière question, celle de Colmillo
		net.Start("iker_em_suite")
		net.Send(presents())
		return
	end
	repondre(ply, "aucune question en cours")
end
concommand.Add("iker_em_suite", suite)

concommand.Add("iker_em_stop", function(ply)
	if not autorise(ply) and not (scene and scene.qui == ply) then return repondre(ply, "réservé aux admins") end
	EM.cine_fin = nil
	if not arreter() then -- la fin de scène tourne sans parcours : on éteint quand même
		net.Start("iker_em_stop")
		net.Broadcast()
	end
	refermer_trou()
	repondre(ply, "tout est éteint")
end)

-- banc solo : avance la scène sans attendre (secondes), comme si le joueur restait là
concommand.Add("iker_em_avance", function(ply, _, args)
	if not game.SinglePlayer() or not scene then return end
	local j = joueur()
	for _ = 1, math.Clamp(tonumber(args[1]) or 1, 0, 120) * 60 do P.pas(scene.m, j) end
	envoyer()
end)

function EM.monde_courant() return game.SinglePlayer() and scene and scene.m or nil end

-- banc solo : fait ce que ferait le joueur (usage sur l'objet, ou fermeture du texte)
concommand.Add("iker_em_banc_e", function()
	if not game.SinglePlayer() or not scene then return end
	if P.utiliser(scene.m, joueur()) or P.lu(scene.m) or P.suite(scene.m) then envoyer() end
end)

hook.Add("PlayerInitialSpawn", "iker_em", function(ply)
	timer.Simple(8, function() if scene and IsValid(ply) then envoyer(ply) end end)
end)

hook.Add("PostCleanupMap", "iker_em", arreter)

-- ESSAI : arrivée de Colmillo (admin). iker_em_arrivee, iker_em_arrivee stop
util.AddNetworkString("iker_em_arrivee")
concommand.Add("iker_em_arrivee", function(ply, _, args)
	if not IsValid(ply) or not ply:IsAdmin() then return end
	local avant = Angle(0, ply:EyeAngles().y, 0):Forward()
	net.Start("iker_em_arrivee")
	refermer_trou()
	if args[1] ~= "stop" then attend_trou = ply end
	net.WriteBool(args[1] ~= "stop")
	net.WriteVector(ply:GetPos() + avant * 900)
	net.WriteFloat(ply:EyeAngles().y + 180)
	net.WriteVector(IKER_REPERE_POS and IKER_REPERE_POS() or vector_origin)
	net.Send(ply)
end)

-- essai : choisir sans cliquer (banc) : iker_em_choix_test avancer|reculer
util.AddNetworkString("iker_em_choix_test")
concommand.Add("iker_em_choix_test", function(ply, _, args)
	if not IsValid(ply) or not ply:IsAdmin() then return end
	net.Start("iker_em_choix_test")
	net.WriteBool(args[1] ~= "reculer")
	net.Send(ply)
end)

-- la fin de scène, chez le joueur du parcours : nuit, ombre, Colmillo, choix
util.AddNetworkString("iker_em_nuit")

-- son choix, rejoué chez ceux qui regardent
util.AddNetworkString("iker_em_choix")
net.Receive("iker_em_choix", function(_, ply)
	if ply ~= attend_trou then return end
	local avance, autres = net.ReadBool(), {}
	for _, p in ipairs(presents()) do if p ~= ply then autres[#autres + 1] = p end end
	net.Start("iker_em_choix_test")
	net.WriteBool(avance)
	net.Send(autres)
end)

-- après le choix : le trou noir de la mémoire (celui d'iker_colmillo, lancé comme sa commande iker_trou)
util.AddNetworkString("iker_em_trou")
net.Receive("iker_em_trou", function(_, ply)
	if ply ~= attend_trou then return end
	attend_trou, dans_le_blanc = nil, ply
	SetGlobalFloat("iker_trou", CurTime() + 1)
end)

-- après les mots du frère : le monde revient
util.AddNetworkString("iker_em_reveil")
net.Receive("iker_em_reveil", function(_, ply)
	if ply ~= dans_le_blanc then return end
	refermer_trou()
	EM.cine_fin = CurTime() -- la scène s'arrête là : rien après le frère
end)

-- la cinématique de fin : dans le noir du réveil, Iker est posé au pied du croc, face à lui
util.AddNetworkString("iker_em_cine")
function EM.cinema(qui, qui_voit, stop)
	local o = repere()
	if not IsValid(qui) or not o then return end
	EM.cine_fin = not stop and CurTime() + 56 or nil -- durée de cl_cine
	local x, z = EM.VUE_CROC[1], EM.VUE_CROC[2]
	local p = EM.monde(o, x, z)
	p.z = EM.sol_fin(o, x, z)
	if not stop then
		local tr = util.TraceHull({ start = p + Vector(0, 0, 120), endpos = p - Vector(0, 0, 100),
			mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 72), filter = qui, mask = MASK_PLAYERSOLID })
		if tr.Hit and not tr.StartSolid then p = tr.HitPos + Vector(0, 0, 2) end
		-- le décor rend sa place d'avant le trou noir dans la demi-seconde qui suit sa fermeture
		-- (iker_scene/sh_solide) : Iker ne doit pas être rappelé, sa place est désormais ici
		qui.iker_avant = nil
		qui:SetNW2Bool("iker_blanc", false)
		qui:SetPos(p)
		qui:SetLocalVelocity(vector_origin)
	end
	net.Start("iker_em_cine")
	net.WriteBool(not stop)
	net.WriteVector(o)
	net.WriteVector(p)
	net.WriteEntity(qui)
	net.Send(qui_voit)
end

-- admin : la rejouer (sur le joueur marqué, sinon sur soi) ; iker_em_cine stop
concommand.Add("iker_em_cine", function(ply, _, args)
	if IsValid(ply) and not ply:IsAdmin() then return end
	local qui = IKER_CIBLE and IKER_CIBLE() or ply
	local o = repere()
	if not IsValid(qui) or not o then return repondre(ply, "build d'Iker introuvable, ou personne à filmer") end
	local voient = { qui }
	for _, p in ipairs(player.GetAll()) do
		if p ~= qui and EM.dedans(o, p:GetPos()) then voient[#voient + 1] = p end
	end
	EM.cinema(qui, voient, args[1] == "stop")
end)

-- admin, essai : le blanc et le frère sans le reste (avalé en 5 s)
util.AddNetworkString("iker_em_frere")
concommand.Add("iker_em_frere", function(ply)
	if not IsValid(ply) or not ply:IsAdmin() then return end
	refermer_trou()
	dans_le_blanc = ply
	SetGlobalFloat("iker_trou", CurTime() - 27)
	net.Start("iker_em_frere")
	net.Send(ply)
end)

hook.Add("PostCleanupMap", "iker_em_trou", function() refermer_trou() end)

function EM.finale(qui, stop)
	refermer_trou()
	local o = repere()
	if not IsValid(qui) or not o then return end
	net.Start("iker_em_nuit")
	public = { qui }
	for _, p in ipairs(player.GetAll()) do
		if p ~= qui and EM.dedans(o, p:GetPos()) then public[#public + 1] = p end
	end
	net.WriteBool(not stop)
	net.WriteVector(o)
	net.WriteEntity(qui)
	net.Send(public)
	if stop then return end
	attend_trou = qui
	EM.nuit_jusqua = CurTime() + 62 -- la nuit, la cage, puis Colmillo jusqu'à sa question (durées de cl_nuit et cl_choix)
	-- dans le noir du fondu (2,5 s), le joueur est amené d'où l'on voit la meute et le chemin du loup gris
	timer.Simple(2.3, function()
		if attend_trou ~= qui or not IsValid(qui) then return end
		local x, z = EM.VUE_NUIT[1], EM.VUE_NUIT[2]
		local p = EM.monde(o, x, z)
		p.z = EM.sol_fin(o, x, z)
		local tr = util.TraceHull({ start = p + Vector(0, 0, 120), endpos = p - Vector(0, 0, 100),
			mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 72), filter = qui, mask = MASK_PLAYERSOLID })
		qui:SetPos(tr.Hit and not tr.StartSolid and tr.HitPos + Vector(0, 0, 2) or p + Vector(0, 0, 40))
		qui:SetLocalVelocity(vector_origin)
	end)
end

-- admin : rejouer la fin seule. iker_em_nuit, iker_em_nuit stop
concommand.Add("iker_em_nuit", function(ply, _, args)
	if not IsValid(ply) or not ply:IsAdmin() then return end
	if not repere() then return repondre(ply, "build d'Iker introuvable (repère gravé)") end
	EM.finale(ply, args[1] == "stop")
end)
