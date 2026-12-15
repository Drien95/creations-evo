-- Serveur : pose progressive (un morceau à la fois), retrait, TP du MJ.
local CLASSE = SCEAU4B.CLASSE
local PAUSE = 0.12                   -- secondes entre deux morceaux (217 morceaux : environ 26 s)
local MINUTEUR = "sceau4b_pose"
local cv_chambre = CreateConVar("sceau4b_chambre", "0", FCVAR_ARCHIVE, "Poser aussi la chambre secrète (0 ou 1)")
util.AddNetworkString("sceau4b_etat")

local function envoyer(dir, ext)
	for _, f in ipairs((file.Find(dir .. "*." .. ext, "GAME"))) do resource.AddSingleFile(dir .. f) end
end
envoyer("data_static/sceau4b/", "dat")
envoyer("materials/sceau4b/", "vmt")
envoyer("materials/sceau4b/", "vtf")
envoyer("sound/sceau4b/", "wav")

SCEAU4B.etat = SCEAU4B.etat or { pose = false, revele = 0 }
local sale = true

local function diffuser(cible)
	net.Start("sceau4b_etat")
	net.WriteTable(SCEAU4B.etat)
	if cible then net.Send(cible) else net.Broadcast() end
end
timer.Create("sceau4b_diffuse", 0.1, 0, function()
	if sale then
		sale = false
		diffuser()
	end
end)
net.Receive("sceau4b_etat", function(_, p)
	if (p.sceau4b_demande or 0) > CurTime() then return end
	p.sceau4b_demande = CurTime() + 2
	diffuser(p)
end)

-- Confinement : les effets et sons ne sont envoyés qu'aux joueurs présents dans la boîte (marge d'entrée 400 u > fondu client 300 u).
-- sceau4b_zone_sv 0/1 (MJ) coupe le filtre : tout le monde reçoit, comme avant.
local cv_zone = CreateConVar("sceau4b_zone_sv", "1", FCVAR_ARCHIVE, "Confinement serveur des effets de la scène (0 = diffusion à tous)")
concommand.Add("sceau4b_zone_sv", function(p, _, args)
	if not SCEAU4B.autorise(p) then return end
	if args[1] == "0" or args[1] == "1" then cv_zone:SetInt(tonumber(args[1])) end
	SCEAU4B.repond(p, "confinement serveur " .. (cv_zone:GetBool() and "actif" or "coupé") .. ".")
end)

function SCEAU4B.destinataires()
	local e, liste = SCEAU4B.etat, {}
	if not cv_zone:GetBool() then return player.GetAll() end
	if not e.pose or not e.origine then return liste end
	for _, p in ipairs(player.GetAll()) do
		if SCEAU4B.dansBoite(p:GetPos() - e.origine, 400) then liste[#liste + 1] = p end
	end
	return liste
end

local function repond(p, texte)
	print("[sceau4b] " .. texte)
	if IsValid(p) and not p:IsListenServerHost() then p:PrintMessage(HUD_PRINTCONSOLE, "[sceau4b] " .. texte .. "\n") end
end
SCEAU4B.repond = repond

-- MJ : console, hôte, admin, ou SteamID listé (un par ligne) dans data/sceau4b_mj.txt (comme la scène 1)
local function listeMJ(p)
	for ligne in string.gmatch(file.Read("sceau4b_mj.txt", "DATA") or "", "[^\r\n]+") do
		ligne = string.Trim(ligne)
		if ligne == p:SteamID() or ligne == p:SteamID64() then return true end
	end
	return false
end

hook.Add("PlayerInitialSpawn", "sceau4b_mj", function(p)   -- le panneau client lit ce drapeau
	timer.Simple(1, function() if IsValid(p) then p:SetNWBool("sceau4b_mj", listeMJ(p)) end end)
end)

function SCEAU4B.autorise(p)
	if not IsValid(p) or p:IsListenServerHost() or p:IsAdmin() or listeMJ(p) then return true end
	p:PrintMessage(HUD_PRINTCONSOLE, "[sceau4b] réservé au MJ.\n")
	return false
end

local a_retirer = {}
local function retirerSuite()
	for _ = 1, 3 do
		local e = table.remove(a_retirer)
		if e == nil then
			timer.Remove("sceau4b_retrait")
			return print("[sceau4b] retrait terminé.")
		end
		if IsValid(e) then e:Remove() end
	end
end

local function effacer()
	timer.Remove(MINUTEUR)
	local n = 0
	for _, e in ipairs(ents.FindByClass(CLASSE)) do
		if not e.retrait then
			e.retrait = true
			e:SetNotSolid(true)
			a_retirer[#a_retirer + 1] = e
			n = n + 1
		end
	end
	if n > 0 then timer.Create("sceau4b_retrait", 0.05, 0, retirerSuite) end
	SCEAU4B.etat = { pose = false, revele = 0 }
	sale = true
	return n
end
SCEAU4B.effacer = effacer

local function creer(morceau, debut, pos)
	local d = ents.Create(CLASSE)
	if not IsValid(d) then return end
	d:SetPos(pos)
	d:SetMorceau(morceau)
	d:SetDebut(debut)
	d:Spawn()
	return d
end

-- la collision d'un morceau est créée avant qu'il devienne visible : collision = visuel
local function poser(origine, mj)
	SCEAU4B.etat = { pose = true, origine = origine, revele = 0, chambre = cv_chambre:GetBool() }
	sale = true
	local i, total, depart = 0, #SCEAU4B.morceaux, SysTime()
	repond(mj, "pose du décor : " .. total .. " morceaux, environ " .. math.ceil(total * PAUSE) .. " s.")
	timer.Create(MINUTEUR, PAUSE, 0, function()
		i = i + 1
		local m = SCEAU4B.morceaux[i]
		if m then
			local liste = SCEAU4B.retenu(m) and SCEAU4B.coques()[m.nom]
			for debut = 1, liste and #liste or 0, SCEAU4B.PAR_ENTITE do
				if not creer(m.nom, debut, origine) then
					timer.Remove(MINUTEUR)
					return repond(mj, "création impossible (limite d'entités ?) au morceau " .. i)
				end
			end
			SCEAU4B.etat.revele = i
			sale = true
		end
		if i >= total then
			timer.Remove(MINUTEUR)
			repond(mj, string.format("décor posé : %d entités en %.0f s (origine %.0f %.0f %.0f)",
				#ents.FindByClass(CLASSE), SysTime() - depart, origine.x, origine.y, origine.z))
		end
	end)
end

concommand.Add("sceau4b_poser", function(p, _, args)
	if not SCEAU4B.autorise(p) then return end
	if SCEAU4B.etat.pose then return repond(p, "déjà posé : sceau4b_effacer d'abord.") end
	if not IsValid(p) or args[1] ~= "ici" then return repond(p, "usage : sceau4b_poser ici (centre du bassin sous tes pieds).") end
	local tr = util.TraceLine({ start = p:GetPos() + Vector(0, 0, 8), endpos = p:GetPos() - Vector(0, 0, 4000), filter = p })
	if not tr.Hit then return repond(p, "pas de sol sous toi.") end
	poser(tr.HitPos + Vector(0, 0, SCEAU4B.ALT), p)
end)

local confirme = 0
concommand.Add("sceau4b_effacer", function(p)
	if not SCEAU4B.autorise(p) then return end
	if confirme < CurTime() then
		confirme = CurTime() + 10
		return repond(p, "retire TOUT le décor : retape la commande dans les 10 s pour confirmer.")
	end
	confirme = 0
	repond(p, effacer() .. " entités retirées.")
end)

-- reposer au même endroit (après une mise à jour du décor), sans déplacer le MJ
concommand.Add("sceau4b_reposer", function(p)
	if not SCEAU4B.autorise(p) then return end
	if not SCEAU4B.etat.pose then return repond(p, "rien à reposer : sceau4b_poser ici.") end
	local origine = SCEAU4B.etat.origine
	effacer()
	timer.Create("sceau4b_repose", 0.5, 0, function()
		if #ents.FindByClass(CLASSE) > 0 then return end
		timer.Remove("sceau4b_repose")
		poser(origine, p)
	end)
end)

-- repère gravé (dupe.txt) : plaque 1x1 + 3 petites plaques aux écarts et couleurs uniques de « sceau4b-scene2 ».
-- Coller le dupe pose le décor à cet endroit ; retirer la plaque (cleanup, undo) l'efface.
local G = include("sceau4b/sh_gravure.lua")
local PLAQUE_Z = 1.75   -- demi-épaisseur de la plaque 1x1 : le sol est 1,75 u sous son centre
local MARQUES = {   -- gravure d'usine « sceau4b-scene2 » (scene2/jeu/repere.py)
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(-40.1, 51.2, 3.5), lacet = 81.8, couleur = { 92, 41, 36 } },
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(-54.5, -53.4, 3.5), lacet = 26.1, couleur = { 44, 164, 41 } },
	{ modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(79.7, 49.4, 3.5), lacet = 17.3, couleur = { 71, 17, 46 } },
}
function SCEAU4B.estAncre(e)
	return IsValid(e) and e:EntIndex() > 0 and string.lower(e:GetModel() or "") == "models/hunter/plates/plate1x1.mdl"
		and G.lire(e, MARQUES) >= 2
end

local function ancre()
	for _, e in ipairs(ents.FindByClass("prop_physics")) do
		if SCEAU4B.estAncre(e) then return e end
	end
end

local function poserSurAncre(a)
	poser(a:GetPos() - Vector(0, 0, PLAQUE_Z) + Vector(0, 0, SCEAU4B.ALT), nil)
	a:CallOnRemove(CLASSE .. "_ancre", effacer)
end

hook.Add("OnEntityCreated", CLASSE .. "_collage", function(e)
	if not IsValid(e) or e:GetClass() ~= "prop_physics" then return end
	timer.Create(CLASSE .. "_ancre", 2, 1, function()
		local a = ancre()
		if a and not SCEAU4B.etat.pose then poserSurAncre(a) end
	end)
end)

hook.Add("PostCleanupMap", CLASSE, function() effacer() end)
