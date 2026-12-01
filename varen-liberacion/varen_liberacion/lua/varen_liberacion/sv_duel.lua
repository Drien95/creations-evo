-- Liberación de Varen, duel : serveur. Désigne les duellistes, les fige, envoie les phases, et les libère toujours.
-- Commandes du MJ, console seulement :
--   varen_duel_mj [joueur]   le duelliste face à Varen (sans rien : toi, ou le joueur que tu regardes)
--   varen_duel               l'ouverture puis le combat, qui tourne tant qu'aucune autre commande n'arrive
--   varen_duel_arme          la fin, d'un seul tenant : coup final qui désarme Varen, gros plan, le MJ rengaine,
--                            la rapière naît dans sa main, Varen tombe, la lame sur lui
--   varen_duel_geste         le geste, puis la rapière rangée au fourreau
--   varen_duel_stop          tout est rendu : corps, caméras, mouvements

local VS = VarenServeur
local SECURITE = 900                          -- un duel oublié se défait seul après un quart d'heure
local CHUTE = 8.8                             -- après « arme » : Varen tombe quand la rapière est formée
local D = { phase = 0, mj = nil, varen = nil, figes = {}, doublure = nil }

local function rendre()
	for p, avant in pairs(D.figes) do
		if IsValid(p) then
			p:Freeze(false)
			p:SetMoveType(avant)
			p.varenFige = nil
		end
		D.figes[p] = nil
	end
	timer.Remove("varen_duel_securite")
	timer.Remove("varen_duel_chute")
end

local function congedier()                    -- la doublure du mode d'essai s'en va avec le duel
	local bot = D.doublure
	D.doublure = nil
	if IsValid(bot) and bot:IsBot() then bot:Kick("fin de l'essai du duel") end
end

local function arreter(mj, raison)
	if D.phase == 0 then return end
	D.phase = 0
	rendre()
	VS.lancer(mj, "duel", 0)
	if raison then VS.dire(mj, "duel arrêté : " .. raison) end
end

local function figer(p, ou, face)
	D.figes[p] = p:GetMoveType()
	p:SetPos(ou)
	p:SetLocalVelocity(Vector(0, 0, 0))
	p:SetEyeAngles(Angle(0, face, 0))
	p:Freeze(true)
	p:SetMoveType(MOVETYPE_NONE)
	p.varenFige = true
end

local function commande(nom, fn) concommand.Add(nom, VS.reservee(fn)) end

commande("varen_duel_mj", function(mj, _, brut)
	local choisi
	if string.Trim(brut or "") == "" then
		local vu = IsValid(mj) and mj:GetEyeTrace().Entity
		choisi = IsValid(vu) and vu:IsPlayer() and vu or (IsValid(mj) and mj or nil)
	else
		choisi = VS.trouverJoueur(mj, brut)
	end
	if not choisi then VS.dire(mj, "varen_duel_mj <joueur>") return end
	D.mj = choisi
	VS.lancer(mj, "duelmj", 1, choisi)
	VS.dire(mj, "face à Varen : " .. choisi:Nick())
end)

local function demarrer(mj)
	local varen = VS.cibleActuelle()
	local face = IsValid(D.mj) and D.mj or (IsValid(mj) and mj or nil)
	if not IsValid(varen) then VS.dire(mj, "désigne d'abord Varen : varen_cible <joueur>") return end
	if not face or face == varen then VS.dire(mj, "désigne l'adversaire, différent de Varen : varen_duel_mj <joueur>") return end
	if not varen:Alive() or not face:Alive() then VS.dire(mj, "les deux duellistes doivent être en vie") return end
	local repere = VS.reperePres(mj)
	if not repere then VS.dire(mj, "aucun build : rien n'est lancé") return end
	arreter(mj)
	D.varen, D.mj, D.phase = varen, face, 1
	-- au milieu de la dalle, face à face sur l'axe (ils s'y trouvent aussi pour le serveur : sons, vue des témoins)
	local a, b = repere:LocalToWorld(Vector(0, -48, 6)), repere:LocalToWorld(Vector(0, 48, 6))
	local cap = (b - a):Angle().y
	figer(varen, a, cap)
	figer(face, b, cap + 180)
	VS.lancer(mj, "duelmj", 1, face)
	VS.lancer(mj, "duel", 1, varen)
	timer.Create("varen_duel_securite", SECURITE, 1, function() arreter(nil, "délai de sécurité") end)
	VS.dire(mj, "duel : " .. varen:Nick() .. " contre " .. face:Nick() .. ". Le combat tourne ; parle. Ensuite : varen_duel_arme")
end
VS.demarrer = demarrer
commande("varen_duel", demarrer)

commande("varen_duel_arme", function(mj)
	if D.phase ~= 1 then VS.dire(mj, "varen_duel_arme se lance pendant le combat (varen_duel)") return end
	D.phase = 2
	VS.lancer(mj, "duel", 2, D.varen)
	VS.dire(mj, "le coup final, ta rapière, puis Varen à terre : tout s'enchaîne (9 s). Ensuite : varen_duel_geste")
	timer.Create("varen_duel_chute", CHUTE, 1, function()
		if D.phase ~= 2 then return end
		D.phase = 3
		VS.lancer(nil, "duel", 3, D.varen)
	end)
end)
commande("varen_duel_geste", function(mj)
	if D.phase ~= 3 then
		VS.dire(mj, D.phase == 2 and "attends que Varen soit à terre" or "lance d'abord varen_duel_arme")
		return
	end
	D.phase = 4
	VS.lancer(mj, "duel", 4, D.varen)
	VS.dire(mj, "le moulinet, le salut, la lame au fourreau. Parle, puis : varen_duel_stop")
end)
commande("varen_duel_stop", function(mj)
	if D.phase == 0 then VS.dire(mj, "aucun duel en cours") congedier() return end
	arreter(mj, "à ta demande")
	congedier()
end)

-- essai à un seul : un bot prend la place de Varen, avec la même arme que toi ; il part à varen_duel_stop
commande("varen_duel_essai", function(mj)
	if not IsValid(mj) then VS.dire(mj, "varen_duel_essai se tape en jeu") return end
	if not VS.reperePres(mj) then VS.dire(mj, "aucun build : rien n'est lancé") return end
	arreter(mj)
	local bot = IsValid(D.doublure) and D.doublure or player.CreateNextBot("Doublure de Varen")
	if not IsValid(bot) then
		VS.dire(mj, "aucune place pour un bot : il faut une partie avec au moins 2 places (pas le solo), ou un second joueur")
		return
	end
	D.doublure = bot
	VS.dire(mj, "essai : la doublure arrive, le duel part dans 2 s. Vues : varen_duel_vue 1, 2 ou 3")
	timer.Create("varen_duel_essai", 2, 1, function()
		if not IsValid(bot) or not IsValid(mj) then congedier() return end
		local arme = mj:GetActiveWeapon()
		if IsValid(arme) then
			bot:Give(arme:GetClass())
			bot:SelectWeapon(arme:GetClass())
		end
		VS.designer(mj, bot)
		D.mj = mj
		VS.lancer(mj, "duelmj", 1, mj)
		VS.demarrer(mj)
	end)
end)
hook.Add("StartCommand", "varen_duel_doublure", function(p, cmd)
	if p == D.doublure then cmd:ClearMovement() cmd:ClearButtons() end
end)

local function perdu(p, raison)
	if D.phase > 0 and (p == D.varen or p == D.mj) then arreter(nil, raison) end
end
hook.Add("PlayerDisconnected", "varen_duel_depart", function(p) perdu(p, "un duelliste est parti") end)
hook.Add("PlayerDeath", "varen_duel_mort", function(p) perdu(p, "un duelliste est mort") end)
hook.Add("PlayerSpawn", "varen_duel_retour", function(p) perdu(p, "un duelliste est réapparu") end)
hook.Add("ShutDown", "varen_duel_fin", rendre)
local function toutOublier()
	timer.Remove("varen_duel_essai")
	congedier()
end
-- la scène remise à zéro ou le build effacé : personne ne reste figé (le client se défait avec « rien »)
local function oublier()
	D.phase = 0
	rendre()
end
hook.Add("VarenRazServeur", "varen_duel", oublier)
hook.Add("VarenUrgenceServeur", "varen_duel", function() oublier() toutOublier() end)
hook.Add("VarenEffaceServeur", "varen_duel", function() oublier() toutOublier() end)
print("[varen_duel_serveur] chargé v1")
