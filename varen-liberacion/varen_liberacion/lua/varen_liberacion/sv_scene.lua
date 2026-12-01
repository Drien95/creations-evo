-- Liberación de Varen, P1 : serveur. Partage des effets du sol, rattrapage des arrivants, effacement total.
-- Commandes du MJ, console seulement : varen_effet <nom> [n]   varen_cible [nom]   varen_pas [nom|off]
--                                      varen_etat_diag   varen_tout_effacer
-- Le serveur n'a ni timer ni hook périodique : il ne fait rien tant qu'aucune commande n'arrive.

local PLAN = include("sv_plan.lua")
local G = include("sh_gravure.lua")
-- gravure d'usine « Varen P1 v6 » : 3 marques noyées dans la dalle, relatives au repère (outils/gravure.py)
local GRAVURE = {
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(79.2, -16.0, 0), lacet = 65.8, couleur = { 147, 46, 146 } },
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(-1.1, 59.4, 0), lacet = 46.5, couleur = { 196, 71, 142 } },
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(25.5, -40.9, 0), lacet = 38.6, couleur = { 156, 73, 227 } },
}
local MODELE = "models/hunter/plates/plate16x32.mdl"
local TEINTE = { 118, 115, 124 }
local JOURNAL_MAX, TOLERANCE = 128, 4

util.AddNetworkString("varen_p1_effet")      -- serveur vers clients : un effet, avec son âge
util.AddNetworkString("varen_p1_demande")    -- client vers serveur : rends-moi l'état (arrivant)
util.AddNetworkString("varen_p1_tout")       -- serveur vers clients : tout éteindre


-- noms acceptés ; true = gardé au journal (état durable), false = éclair qui ne se rattrape pas
local EFFETS = {
	brisees = true, palir = true, silence = true, raccord = true, piste = true, garde = true, fele = false,
	allonger = true, coupe = true, nom = true, fente = true, fermer = true, cercle = true, grad = true,
	instinct = true, lame = true, traza = true, estoc = false, pas = true, pasdemo = false, sable = false,
	retombee = true, rien = false, glisse = false, gerbecrete = false,
	-- les trois scénarios (conducteur : varen_conduite_sv.lua)
	etat = true, ambiance = true, ouverture = true, dormantes = true, lunegrossit = true, lunevoile = true,
	lunefaim = true, lunedescend = true, luneblanche = false, suspens = true, trait = true, reveil = true,
	fin = true, pulse = false, voile = false, fuite = false, grondement = false, rateliers = true, tombe = true,
	vibre = false, souvenir = false, eclats = true, refermer = true, defait = true, ombre = true, hollow = true,
	pascible = true, duelmj = true, duel = true,
}
local journal, cible, confirme, dernierDemande = {}, nil, {}, {}
local personnages = {}                          -- effet « ombre » ou « hollow » -> joueur choisi

local function estMJ(p)                          -- console du serveur, admins, ou SteamID listés dans sh_config
	if not IsValid(p) then return true end
	if VAREN.ADMINS and p:IsAdmin() then return true end
	return VAREN.AUTORISES[p:SteamID()] == true or VAREN.AUTORISES[p:SteamID64() or ""] == true
end
local function dire(p, texte)
	if IsValid(p) then p:PrintMessage(HUD_PRINTCONSOLE, "[varen] " .. texte .. "\n") else print("[varen] " .. texte) end
end

local function estRepere(e)
	if string.lower(e:GetModel() or "") ~= MODELE then return false end
	local c = e:GetColor()
	return math.abs(c.r - TEINTE[1]) <= 1 and math.abs(c.g - TEINTE[2]) <= 1 and math.abs(c.b - TEINTE[3]) <= 1
end
local function reperes()                        -- par la gravure (2 marques sur 3) ; sinon par le motif (modèle et teinte)
	local l = {}
	for _, r in ipairs(G.chercher(MODELE, GRAVURE, 2)) do l[#l + 1] = r.repere end
	if #l > 0 then return l, "gravure" end
	for _, e in ipairs(ents.FindByClass("prop_physics")) do
		if estRepere(e) then l[#l + 1] = e end
	end
	return l, "motif"
end
local function reperePres(p)                    -- le build du MJ : le repère le plus proche de lui
	local meilleur, dist = nil, math.huge
	for _, e in ipairs(reperes()) do
		local d = IsValid(p) and e:GetPos():DistToSqr(p:GetPos()) or 0
		if d < dist then meilleur, dist = e, d end
	end
	return meilleur
end

local function local2d(repere, pos)
	local l = repere:WorldToLocal(pos)
	return l.x, l.y
end
local function viseur(p) return IsValid(p) and p or nil end
local function joueurCible(mj)
	if IsValid(cible) then return cible, true end
	return viseur(mj), false
end
-- points de l'effet, résolus ici pour que tous les clients dessinent la même chose : x, y (cible) et x2, y2 (visée du MJ)
local function points(nom, mj, repere)
	local moi = joueurCible(mj)
	local x, y = 0, 0
	if moi then x, y = local2d(repere, moi:GetPos()) end
	local x2, y2 = 0, 450
	if viseur(mj) then x2, y2 = local2d(repere, mj:GetEyeTrace().HitPos) end
	if nom == "sable" then x, y = x2, y2 end
	if (nom == "fuite" or nom == "voile") and IsValid(personnages.ombre) then
		local ox, oy = local2d(repere, personnages.ombre:GetPos())
		if nom == "fuite" then x, y = ox, oy else x2, y2 = ox, oy end    -- voile : entre Varen et la silhouette
	end
	if nom == "estoc" and (x2 - x) ^ 2 + (y2 - y) ^ 2 < 6400 then x2, y2 = 0, 450 end   -- visée à ses pieds : depuis la dune
	return { x, y, x2, y2 }, moi
end

local function ecrire(e)
	net.Start("varen_p1_effet")
	net.WriteString(e.nom)
	net.WriteInt(e.n, 8)
	net.WriteFloat(CurTime() - e.t)
	for i = 1, 4 do net.WriteFloat(e.pts[i]) end
	net.WriteEntity(e.cible or NULL)
end

-- porteur : joueur imposé (varen_pas, varen_ombre), sinon la cible de la scène ; age : séquence rejouée, déjà finie
local function lancer(mj, nom, n, porteur, age)
	if nom == "pascible" then                     -- les traces suivent Varen sans que le MJ le redésigne
		local j = joueurCible(mj)
		nom, n, porteur = "pas", 1, j
	end
	local repere = reperePres(mj)
	if not repere then dire(mj, "aucun build : rien n'est lancé") return end
	local pts, moi = points(nom, mj, repere)
	moi = porteur or moi
	local e = { nom = nom, n = n, t = CurTime() - (age or 0), pts = pts, cible = moi }
	if nom == "ombre" or nom == "hollow" then personnages[nom] = n == 1 and porteur or nil end
	if nom == "rien" then
		journal = {}
		hook.Run("VarenRazServeur")
		for effet, j in pairs(personnages) do       -- l'ombre et le Hollow restent d'une séquence à l'autre
			if IsValid(j) then journal[#journal + 1] = { nom = effet, n = 1, t = CurTime(), pts = pts, cible = j } end
		end
	elseif EFFETS[nom] then
		if #journal >= JOURNAL_MAX then table.remove(journal, 1) end
		journal[#journal + 1] = e
	end
	ecrire(e)
	net.Broadcast()
	if nom == "rien" then
		for _, r in ipairs(journal) do ecrire(r) net.Broadcast() end
	end
	if age or nom == "ombre" or nom == "hollow" or nom == "duel" or nom == "duelmj" then return end
	local designee = porteur ~= nil or select(2, joueurCible(mj))
	if nom == "pas" then
		dire(mj, n == 1 and IsValid(moi) and ("traces sous les pas de " .. moi:Nick()) or "traces arrêtées")
		return
	end
	dire(mj, "effet " .. nom .. " envoyé à " .. #player.GetHumans() .. " joueur(s) ; cible : "
		.. (IsValid(moi) and moi:Nick() or "aucune") .. (designee and "" or " (non désignée : toi)"))
end

-- SteamID 32 (STEAM_0:x:y) ou 64 (17 chiffres) reconnu dans le texte (minuscules) ; renvoie le test d'un joueur, ou nil
local function parSteamID(texte)
	local y, z = string.match(texte, "^steam_[01]:([01]):(%d+)$")
	if y then
		local voulu = "STEAM_0:" .. y .. ":" .. z
		return function(j) return j:SteamID() == voulu end
	end
	if #texte == 17 and string.match(texte, "^7656%d+$") then
		return function(j) return j:SteamID64() == texte end
	end
end

-- le joueur donné par SteamID 32 ou 64, par un bout de pseudo unique ou, sans rien, celui que le MJ regarde
local function trouverJoueur(mj, texte)
	texte = string.lower(string.Trim((string.gsub(texte or "", '"', ""))))
	local trouves = {}
	if texte == "" then
		local vu = IsValid(mj) and mj:GetEyeTrace().Entity
		if IsValid(vu) and vu:IsPlayer() then trouves = { vu } end
	else
		local test = parSteamID(texte)               -- un SteamID ne retombe jamais sur la recherche par pseudo
			or function(j) return string.find(string.lower(j:Nick()), texte, 1, true) ~= nil end
		for _, j in ipairs(player.GetAll()) do
			if test(j) then trouves[#trouves + 1] = j end
		end
	end
	if #trouves ~= 1 then dire(mj, #trouves .. " joueur(s) trouvé(s) : regarde-le, donne son SteamID ou un bout de pseudo unique") return nil end
	return trouves[1]
end

local function designer(mj, texte)
	local j = trouverJoueur(mj, texte)
	if not j then return end
	cible = j
	lancer(mj, "cible", 0)
end

local function traces(mj, texte)
	if string.lower(string.Trim(texte or "")) == "off" then lancer(mj, "pas", 0) return end
	local j = trouverJoueur(mj, texte)
	if j then lancer(mj, "pas", 1, j) end
end

local function retirerBuild(repere)
	local restants = {}
	for _, e in ipairs(ents.FindByClass("prop_physics")) do restants[#restants + 1] = e end
	local aRetirer = {}
	for _, ligne in ipairs(PLAN) do                          -- chaque prop pris une fois, à sa place du plan
		local ou = Vector(ligne[2], ligne[3], ligne[4])
		for k, e in ipairs(restants) do
			if e and string.lower(e:GetModel() or "") == ligne[1] and repere:WorldToLocal(e:GetPos()):Distance(ou) < TOLERANCE then
				aRetirer[#aRetirer + 1], restants[k] = e, false
				break
			end
		end
	end
	for _, e in ipairs(aRetirer) do e:Remove() end           -- après la recherche : le repère sert jusqu'au bout
	return #aRetirer
end

local function toutEffacer(mj)
	local qui = IsValid(mj) and mj:SteamID() or "console"
	if (confirme[qui] or 0) < CurTime() then
		confirme[qui] = CurTime() + 10
		dire(mj, "retire le build et éteint tout : retape varen_tout_effacer dans les 10 s")
		return
	end
	confirme[qui] = nil
	local repere = reperePres(mj)
	local retires = repere and retirerBuild(repere) or 0
	journal, cible, personnages = {}, nil, {}
	hook.Run("VarenEffaceServeur")
	net.Start("varen_p1_tout")
	net.Broadcast()
	dire(mj, string.format("tout effacé : %d props retirés sur %d au plan", retires, #PLAN))
end

local function reservee(fn)                     -- toute commande de la scène est revérifiée côté serveur
	return function(p, _, args, brut)
		if not estMJ(p) then dire(p, "réservé au MJ") return end
		fn(p, args, brut)
	end
end
concommand.Add("varen_effet", reservee(function(mj, args)
	local nom, n = args[1] or "", math.Clamp(math.floor(tonumber(args[2] or "") or -1), -1, 100)
	if EFFETS[nom] == nil then
		local noms = table.GetKeys(EFFETS)
		table.sort(noms)
		dire(mj, "effets : " .. table.concat(noms, " "))
		return
	end
	lancer(mj, nom, n)
end))
concommand.Add("varen_cible", reservee(function(mj, _, brut) designer(mj, brut) end))
concommand.Add("varen_pas", reservee(function(mj, _, brut) traces(mj, brut) end))
concommand.Add("varen_etat_diag", reservee(function(mj)
	local noms = {}
	for _, e in ipairs(journal) do noms[#noms + 1] = string.format("%s(%.0f s)", e.nom, CurTime() - e.t) end
	local l, par = reperes()
	local n = #l
	local conduite = hook.Run("VarenEtatServeur")
	if conduite then dire(mj, conduite) end
	dire(mj, (n == 0 and "aucun build" or (n .. " repère(s) par " .. par)) .. " ; journal " .. #journal .. " : "
		.. (#noms > 0 and table.concat(noms, " ") or "vide") .. " ; cible : " .. (IsValid(cible) and cible:Nick() or "non désignée"))
end))
concommand.Add("varen_tout_effacer", reservee(toutEffacer))

net.Receive("varen_p1_demande", function(_, p)               -- requête d'un client : une par seconde au plus
	if (dernierDemande[p] or 0) > CurTime() then return end
	dernierDemande[p] = CurTime() + 1
	if #reperes() == 0 then return end
	for _, e in ipairs(journal) do                           -- dans l'ordre : le client rejoue la scène
		ecrire(e)
		net.Send(p)
	end
	dire(p, "état rattrapé : " .. #journal .. " effet(s)")
end)
-- porte pour le conducteur des scénarios
local SOLIDES = {                               -- classe -> vrai quand elle doit exister (état, séquence atteinte)
	varen_rateliers = function(etat, rang) return etat == 2 and rang >= 3 end,
	varen_eclat = function(etat, rang) return etat == 5 and rang >= 2 and rang < 8 end,
	varen_rapiere = function(etat) return etat ~= 5 end,      -- la rapière brisée n'existe pas dans « La faim »
}
VarenServeur = {
	lancer = lancer, dire = dire, trouverJoueur = trouverJoueur, reperePres = reperePres, reservee = nil,
	designe = function() return IsValid(cible) end,
	cibleActuelle = function() return cible end,
	designer = function(mj, j)                  -- désigner Varen sans passer par un pseudo (doublure du duel)
		cible = j
		lancer(mj, "cible", 0)
	end,
	solides = function(etat, rang)
		for classe, voulu in pairs(SOLIDES) do
			local regler = VarenSolide and VarenSolide.regler and VarenSolide.regler[classe]
			if regler then regler(voulu(etat, rang)) end
		end
	end,
}
VarenServeur.reservee = reservee

hook.Add("PlayerDisconnected", "varen_p1_depart", function(p) dernierDemande[p] = nil end)
print("[varen_serveur] chargé, " .. #PLAN .. " props au plan")
