-- serveur : pose la grotte, fait avancer les chapitres pour tout le monde. Réservé aux admins.
-- Console : iker_grotte [chapitre] [tous] (place fixe dans la zone de build)   iker_grotte 5 (reprendre au chapitre 5)   iker_grotte 0 (retirer)
return function(G)
	local grotte
	local reveille = false -- scène 2 : l'écho ne se réveille qu'une fois
	local rejeter
	local en_rejet = function() return false end
	local FIN_INTRO = 6 -- dernier chapitre de la scène 1

	local function retirer()
		if IsValid(grotte) then grotte:Remove() end
		grotte = nil
	end

	local function repondre(ply, texte)
		if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, "[iker_grotte] " .. texte) else print("[iker_grotte] " .. texte) end
	end

	concommand.Add("iker_grotte", function(ply, _, args)
		if IsValid(ply) and not ply:IsAdmin() then repondre(ply, "réservé aux admins") return end
		retirer()
		if args[1] == "0" then repondre(ply, "retirée") return end
		if not IsValid(ply) then repondre(ply, "à lancer depuis un joueur") return end
		local premier = math.Clamp(math.floor(tonumber(args[1]) or 1), 1, 7)
		-- toujours à la même place dans la zone de build, quel que soit l'endroit d'où l'on tape la commande
		local scene = G.origine_scene()
		if not scene then repondre(ply, "aucun prop repère : colle le dupe de la scène d'abord") return end
		local cap, origine = G.GROTTE_CAP, scene + G.GROTTE
		local g = G.repere(origine, cap)
		local e = ents.Create(G.CLASSE)
		if not IsValid(e) then repondre(ply, "création impossible") return end
		e:SetPos(origine)
		e:SetAngles(Angle(0, 0, 0))
		e:Spawn()
		e:SetCap(cap)
		e:SetSortie(scene + G.SORTIE)
		for n = 1, 7 do e["SetFeu" .. n](e, n < premier and CurTime() - 100 or (n == premier and CurTime() or 0)) end
		e:SetPrete(true)
		e:Batir()
		grotte = e
		-- l'admin est emmené à l'entrée du chapitre ; « iker_grotte 1 tous » emmène tout le monde
		local entree = G.centre(g, (premier - 1) * G.PAS + 60) + Vector(0, 0, G.SOL + 4)
		for i, p in ipairs(args[2] == "tous" and player.GetAll() or { ply }) do
			p:SetPos(entree + g.F * (((i - 1) % 6) * 40) + g.R * ((math.floor((i - 1) / 6) % 5 - 2) * 40))
			p:SetEyeAngles(Angle(0, cap, 0))
		end
		repondre(ply, "posée au chapitre " .. premier)
	end)

	local function lancer_echo(ply)
		SetGlobalEntity("iker_echo_qui", ply)
		SetGlobalFloat("iker_echo", CurTime())
	end
	concommand.Add("iker_echo", function(ply, _, args)
		if IsValid(ply) and not ply:IsAdmin() then repondre(ply, "réservé aux admins") return end
		if args[1] == "0" then SetGlobalFloat("iker_echo", 0) repondre(ply, "écho coupé") return end
		local qui = IsValid(ply) and ply or player.GetAll()[1]
		if not qui then repondre(ply, "personne à suivre") return end
		lancer_echo(qui)
		repondre(ply, "écho de la meute lancé")
	end)

	-- traversée de la dernière paroi : même mouvement que la vue montrée dans la porte
	local function traverser(ply, g, p)
		local pos = ply:GetPos()
		local arrivee = G.vers_taniere(p, pos) + Vector(0, 0, 4)
		arrivee = arrivee + Angle(0, G.SORTIE_CAP, 0):Forward() * 12
		-- posé sur le sol solide de la tanière, qui peut passer un peu au-dessus ou en dessous du sol dessiné
		local sol = util.TraceHull({ start = arrivee + Vector(0, 0, 120), endpos = arrivee - Vector(0, 0, 100),
			mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 72), filter = ply, mask = MASK_PLAYERSOLID })
		if sol.Hit and not sol.StartSolid then arrivee = sol.HitPos + Vector(0, 0, 2) end
		local angles, vitesse = ply:EyeAngles(), ply:GetVelocity()
		ply:SetPos(arrivee)
		-- les crocs ne sortent PAS tout seuls à la sortie : le MJ les lance avec iker_machoire
		ply:SetEyeAngles(Angle(angles.p, angles.y + p.delta, 0))
		ply:SetVelocity(G.tourner(vitesse, p.delta) - vitesse)
		-- scène 2 : le premier qui passe la paroi réveille l'écho de la meute
		if GetGlobalInt("iker_scene", 0) ~= 2 or reveille then return end
		reveille = true
		-- le parcours de iker_echo_meute s'il est là, sinon l'ancien écho seul
		if IKER_EM and IKER_EM.paroi then IKER_EM.paroi(ply) else lancer_echo(ply) end
	end

	hook.Add("Think", "iker_grotte_passage", function()
		if not IsValid(grotte) or grotte:GetSortie():IsZero() or GetGlobalInt("iker_scene", 0) == 1 then return end
		local g = G.repere(grotte:GetPos(), grotte:GetCap())
		local p = G.passage(g, grotte:GetCap(), grotte:GetSortie())
		for _, ply in ipairs(player.GetAll()) do
			local pos = ply:GetPos()
			local s = G.abscisse(g, pos)
			if s > G.FOND - 24 and G.dedans(g, pos) and math.abs((pos - G.centre(g, s)):Dot(g.R)) < G.PORTE_L then
				traverser(ply, g, p)
			end
		end
	end)

	-- le feu suivant s'allume quand le chapitre est fini et que quelqu'un avance
	timer.Create("iker_grotte_chapitres", 0.5, 0, function()
		if not IsValid(grotte) or en_rejet() then return end
		local courant = 0
		for n = 1, 7 do if grotte["GetFeu" .. n](grotte) ~= 0 then courant = n end end
		if courant == 0 or courant == 7 then return end
		if CurTime() - grotte["GetFeu" .. courant](grotte) < G.peintures.duree[courant] then return end
		if GetGlobalInt("iker_scene", 0) == 1 and courant >= FIN_INTRO then
			for _, p in ipairs(player.GetAll()) do rejeter(p) end -- seuls ceux venus par le genjutsu
			return
		end
		local g = G.repere(grotte:GetPos(), grotte:GetCap())
		for _, p in ipairs(player.GetAll()) do
			if G.dedans(g, p:GetPos()) and G.abscisse(g, p:GetPos()) > courant * G.PAS - 170 then
				grotte["SetFeu" .. (courant + 1)](grotte, CurTime())
				return
			end
		end
	end)
	-- fin du genjutsu d'entrée : le joueur est emmené au début de la caverne pendant que l'effet le cache.
	-- Désarmé par défaut. Console admin : iker_genjutsu_grotte [1|0]
	util.AddNetworkString("iker_genjutsu")
	local DELAI, PORTEE, REPOS = 19.5, 8000, 40

	local function armer(ply)
		local scene = G.origine_scene()
		if not scene then repondre(ply, "aucun prop repère : colle le dupe de la scène d'abord") return end
		if not IsValid(grotte) then
			local e = ents.Create(G.CLASSE)
			if not IsValid(e) then repondre(ply, "création impossible") return end
			e:SetPos(scene + G.GROTTE)
			e:SetAngles(Angle(0, 0, 0))
			e:Spawn()
			e:SetCap(G.GROTTE_CAP)
			e:SetSortie(scene + G.SORTIE)
			for n = 1, 7 do e["SetFeu" .. n](e, n == 1 and CurTime() or 0) end
			e:SetPrete(true)
			e:Batir()
			grotte = e
		end
		SetGlobalBool("iker_genjutsu_grotte", true)
		repondre(ply, "genjutsu relié à la caverne")
	end

	concommand.Add("iker_genjutsu_grotte", function(ply, _, args)
		if IsValid(ply) and not ply:IsAdmin() then repondre(ply, "réservé aux admins") return end
		if args[1] == "0" then SetGlobalBool("iker_genjutsu_grotte", false) repondre(ply, "genjutsu sans caverne") return end
		armer(ply)
	end)

	-- les deux scènes du scénario. Console admin : iker_scene 1|2|0
	--   1 : introduction, la grotte seule, coupée après le chapitre 6 ; un hurlement, et il est rejeté d'où il venait
	--   2 : scène finale, il reprend à l'entrée du chapitre 7 (1 à 6 déjà peints), puis passe la dernière paroi
	--   0 : récit complet depuis le début (comme avant)
	FONDU = 3.5
	local NOMS = { [0] = "récit complet", [1] = "scène 1 (introduction)", [2] = "scène 2 (finale)" }
	local function choisir_scene(ply, valeur)
		if IsValid(ply) and not ply:IsAdmin() then repondre(ply, "réservé aux admins") return end
		local n = tonumber(valeur)
		if not NOMS[n] then repondre(ply, "iker_scene 1, 2 ou 0") return end
		SetGlobalInt("iker_scene", n)
		reveille = false
		SetGlobalFloat("iker_echo", 0)
		repondre(ply, NOMS[n])
	end
	concommand.Add("iker_scene", function(ply, _, args) choisir_scene(ply, args[1]) end)

	-- fin de l'introduction : le hurlement, la rafale venue du fond qui éteint les peintures une à une et projette
	-- le joueur vers l'entrée, le noir, puis le retour là où le genjutsu l'a pris
	local HURLE, VENT, NOIR = "iker/hurle.wav", "ambient/wind/windgust.wav", 3.0 -- NOIR : s avant l'écran noir
	local rejet_fin = 0
	en_rejet = function() return CurTime() < rejet_fin end

	local function souffler(ply)
		if not IsValid(ply) or not ply.iker_rejet or not IsValid(grotte) then return end
		local g = G.repere(grotte:GetPos(), grotte:GetCap())
		ply:SetGroundEntity(NULL)
		ply:SetLocalVelocity(g.F * -ply.iker_rejet + Vector(0, 0, 90))
		ply.iker_rejet = ply.iker_rejet + 55 -- la rafale monte
		ply:ViewPunch(Angle(-1.5, math.Rand(-1, 1), math.Rand(-2, 2)))
	end

	local function rendre(ply, retour)
		if not IsValid(ply) then return end
		ply.iker_rejet = nil
		ply:SetPos(retour.pos)
		ply:SetEyeAngles(retour.angles)
		ply:SetLocalVelocity(vector_origin)
		ply:ScreenFade(SCREENFADE.IN, color_black, 2.5, 0.6)
	end

	function rejeter(ply)
		local retour = ply.iker_retour
		if not retour then return end
		ply.iker_retour = nil
		rejet_fin = CurTime() + NOIR + 1.5
		ply:EmitSound(HURLE, 100, 100, 1)
		util.ScreenShake(ply:GetPos(), 12, 30, NOIR + 0.5, 600)
		-- 0,8 s : le hurlement seul ; puis la rafale, et les peintures s'éteignent du fond vers l'entrée
		timer.Simple(0.8, function()
			if not IsValid(ply) then return end
			ply:EmitSound(VENT, 100, 70, 1)
			ply.iker_rejet = 150
			timer.Create("iker_rafale_" .. ply:EntIndex(), 0.05, 44, function() souffler(ply) end)
		end)
		for i, n in ipairs({ FIN_INTRO, FIN_INTRO - 1 }) do
			timer.Simple(0.8 + i * 0.6, function() if IsValid(grotte) then grotte["SetFeu" .. n](grotte, 0) end end)
		end
		timer.Simple(NOIR - 0.8, function() if IsValid(ply) then ply:ScreenFade(SCREENFADE.OUT, color_black, 0.8, 1.5) end end)
		timer.Simple(NOIR + 0.8, function() rendre(ply, retour) end)
	end

	local function emmener(ply)
		local g = G.repere(grotte:GetPos(), grotte:GetCap())
		local seul = true
		for _, p in ipairs(player.GetAll()) do
			if p ~= ply and G.dedans(g, p:GetPos()) then seul = false end
		end
		local finale = GetGlobalInt("iker_scene", 0) == 2
		ply.iker_retour = GetGlobalInt("iker_scene", 0) == 1 and { pos = ply:GetPos(), angles = ply:EyeAngles() } or nil
		if finale then
			-- 1 à 6 déjà peints ; le chapitre 7 s'allume à l'arrivée et se raconte en entier
			for n = 1, 7 do grotte["SetFeu" .. n](grotte, n == 7 and CurTime() + 1.5 or CurTime() - 1000) end
		elseif seul then
			-- personne dedans : le premier chapitre repart, la voix avec
			for n = 1, 7 do grotte["SetFeu" .. n](grotte, n == 1 and CurTime() + 1.5 or 0) end
		end
		local rang = ply:EntIndex() % 5
		local s = finale and 6 * G.PAS + 60 or 60
		ply:SetPos(G.centre(g, s) + Vector(0, 0, G.SOL + 4) + g.R * ((rang - 2) * 40))
		ply:SetEyeAngles(Angle(0, grotte:GetCap(), 0))
		ply:SetLocalVelocity(vector_origin)
		print("[iker_genjutsu] " .. ply:Nick() .. " emmené dans la caverne en " .. tostring(ply:GetPos()))
	end

	-- envoie le joueur marqué dans la grotte, où qu'il soit : son genjutsu se joue, puis il est emmené
	concommand.Add("iker_lancer", function(ply)
		if IsValid(ply) and not ply:IsAdmin() then repondre(ply, "réservé aux admins") return end
		local qui = IKER_CIBLE and IKER_CIBLE()
		if not IsValid(qui) then repondre(ply, "marque d'abord Iker (iker_cible)") return end
		armer(ply)
		if not IsValid(grotte) then return end
		qui.iker_force = true
		qui.IkerGenjutsu = nil
		IKER_GENJUTSU_JUSQUA = CurTime() + 22 -- pour le panneau (iker_etape)
		if IKER_EM then IKER_EM.cine_fin = nil end
		-- le temps que le réglage « relié à la caverne » arrive chez lui
		timer.Simple(0.5, function() if IsValid(qui) then qui:ConCommand("iker_genjutsu") end end)
		repondre(ply, "genjutsu lancé sur " .. qui:Nick() .. " : dans la grotte dans 20 s")
	end)

	-- le client dit seulement « mon genjutsu commence / s'arrête » : il ne peut emmener que lui-même
	net.Receive("iker_genjutsu", function(_, ply)
		local commence = net.ReadBool()
		local nom = "iker_genjutsu_" .. ply:EntIndex()
		if not commence then timer.Remove(nom) ply.IkerGenjutsu = nil return end
		if not GetGlobalBool("iker_genjutsu_grotte", false) or not IsValid(grotte) then return end
		if (ply.IkerGenjutsu or 0) > CurTime() then return end
		local scene = G.origine_scene()
		-- iker_force : lancé par le maître de jeu, la distance à la scène ne compte pas
		if not scene or (not ply.iker_force and ply:GetPos():DistToSqr(scene) > PORTEE * PORTEE) then return end
		ply.iker_force = nil
		ply.IkerGenjutsu = CurTime() + REPOS
		timer.Create(nom, DELAI, 1, function()
			if IsValid(ply) and ply:Alive() and IsValid(grotte) and GetGlobalBool("iker_genjutsu_grotte", false) then emmener(ply) end
		end)
	end)
end
