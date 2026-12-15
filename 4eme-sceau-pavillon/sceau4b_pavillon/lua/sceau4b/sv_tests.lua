-- Serveur : outils de test de la lévitation et des props qui traversent (MJ seulement, rien dans le tchat).
--   sceau4b_lev_tp <x> <y> <z> [cap]   (interne au test client sceau4b_levitation) : pose le MJ sur le sol visible, coques actives
--   sceau4b_props_test [par_zone|stop] : lâche des cubes physiques au-dessus de chaque zone et rapporte ceux qui traversent
--       Régimes : « témoin » (règle des props COUPÉE, cellules forcées non solides : DOIT traverser, prouve la cause),
--       « repos » (règle active, cube lâché de 150 u), « rapide » (règle active, cube lancé à 1500 u/s depuis 500 u),
--       « rayon » (cellules laissées telles quelles, cube lâché près d'un joueur).
--   Rapport : console + data/sceau4b_props_test.txt. Aucun cube ne reste posé.
local CUBE = "models/hunter/blocks/cube05x05x05.mdl"
local PAR_ZONE_DEFAUT, ATTENTE = 3, 2.5

local function numeros(args, n)
	local v = {}
	for i = 1, n do
		v[i] = tonumber(args[i])
		if not v[i] or v[i] ~= v[i] or math.abs(v[i]) > 50000 then return nil end
	end
	return v
end

concommand.Add("sceau4b_lev_tp", function(p, _, args)
	if not IsValid(p) or not SCEAU4B.autorise(p) then return end
	if not (SCEAU4B.etat and SCEAU4B.etat.pose) then return end
	if p:GetMoveType() == MOVETYPE_NOCLIP then return SCEAU4B.repond(p, "sors du noclip pour le test.") end
	local v = numeros(args, 3)
	if not v then return end
	local o = SCEAU4B.etat.origine
	local w = o + Vector(v[1], v[2], v[3] + 2)
	SCEAU4B.coquesActiverPres(w.x, w.y, w.z, 1400)
	p:SetPos(w)
	p:SetLocalVelocity(vector_origin)
	p:SetEyeAngles(Angle(0, tonumber(args[4]) or 0, 0))
	p.sceau4b_tp = CurTime() + 2
end)

-- ------------------------------------------------------------------------------------------------ props_test
local REGIMES = {
	{ id = "temoin", nom = "TÉMOIN règle des props coupée (doit traverser)", props = 0, force = true, haut = 150, vit = 0, attendu = "traverse" },
	{ id = "repos", nom = "règle active, cube lâché de 150 u", props = 1, force = true, haut = 150, vit = 0, attendu = "tient" },
	{ id = "rapide", nom = "règle active, cube lancé à 1500 u/s depuis 500 u", props = 1, force = true, haut = 500, vit = 1500, attendu = "tient" },
	{ id = "rayon", nom = "dans le rayon d'un joueur (cellules non forcées)", props = 1, force = false, haut = 150, vit = 0, attendu = "tient", pres = true },
}
local T                  -- test en cours : { file, res, detail, cube }
local GARDE_JOUEUR = 520   -- une cellule à moins de 520 u d'un joueur n'est JAMAIS rendue non solide par le test
local DIST_TEST = 700      -- un point d'essai « forcé » est à 700 u au moins de tout joueur

-- distance d'un point à la boîte de collision d'une cellule
local function distBoite(e, pos)
	local mn, mx = e:WorldSpaceAABB()
	local dx = math.max(mn.x - pos.x, pos.x - mx.x, 0)
	local dy = math.max(mn.y - pos.y, pos.y - mx.y, 0)
	local dz = math.max(mn.z - pos.z, pos.z - mx.z, 0)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function toutSolide()
	for _, e in ipairs(ents.FindByClass(SCEAU4B.CLASSE)) do
		if IsValid(e) and not e.retrait then e:SetNotSolid(false) end
	end
end

local function restaurer()
	timer.Remove("sceau4b_props_test")
	timer.Remove("sceau4b_props_test_garde")
	SCEAU4B.coquesTestSansJoueurs = false
	SCEAU4B.testProps = nil              -- retour au convar (jamais modifié par le test)
	if T and IsValid(T.cube) then T.cube:Remove() end
	if T then toutSolide() end           -- tout le décor redevient solide à la fin, quoi qu'il arrive
	T = nil
end

-- GARDE-FOU : si un joueur passe sous le sol visible, tout redevient solide, le joueur est remis dessus et le test s'arrête
local function gardeSol()
	if not T or not (SCEAU4B.etat and SCEAU4B.etat.pose) then return end
	local o = SCEAU4B.etat.origine
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and ply:GetMoveType() ~= MOVETYPE_NOCLIP then
			local p = ply:GetPos() - o
			local sol = SCEAU4B.solVisible(p.x, p.y, p.z + 40)
			if sol and p.z < sol - 60 then
				local nom = ply:Nick()
				restaurer()
				ply:SetPos(o + Vector(p.x, p.y, sol + 4))
				ply:SetLocalVelocity(vector_origin)
				print(string.format("[sceau4b] props_test ARRÊTÉ : %s est passé sous le sol (z %.0f, sol %.0f). Tout est solide, joueur remis dessus.", nom, p.z, sol))
				return
			end
		end
	end
end

-- points d'essai : n centres de triangles bien répartis par zone (et, pour « rayon », proches d'un joueur)
local function choisir(zone, n, pres, forces)
	local pts, o = SCEAU4B.solPoints(zone), SCEAU4B.etat.origine
	local retenus = {}
	local pas = math.max(1, math.floor(#pts / (n * 3)))
	for i = 1, #pts, pas do
		local c = pts[i]
		local ok = true
		if pres then
			ok = false
			for _, ply in ipairs(player.GetAll()) do
				if ply:GetPos():Distance(o + Vector(c[1], c[2], c[3])) < 500 then ok = true end
			end
		elseif forces then
			for _, ply in ipairs(player.GetAll()) do
				if ply:GetPos():Distance(o + Vector(c[1], c[2], c[3])) < DIST_TEST then ok = false end
			end
		end
		if ok then retenus[#retenus + 1] = c end
	end
	local res = {}
	for i = 1, math.min(n, #retenus) do res[i] = retenus[math.floor((i - 0.5) * #retenus / n) + 1] end
	return res
end

local function forcerVide(centre)
	for _, e in ipairs(ents.FindInSphere(centre, 900)) do
		if IsValid(e) and e:GetClass() == SCEAU4B.CLASSE then
			local proche = false
			for _, ply in ipairs(player.GetAll()) do
				if distBoite(e, ply:GetPos()) < GARDE_JOUEUR then proche = true end
			end
			if not proche then e:SetNotSolid(true) end
		end
	end
end

local function verdictCube(c, e, depart)
	local o = SCEAU4B.etat.origine
	if not IsValid(e) then return "perdu" end
	local p = e:GetPos() - o
	local sol = SCEAU4B.solVisible(p.x, p.y, depart + 40)
	if not sol then return "hors decor" end
	if p.z < sol - 24 then return "TRAVERSE" end
	return "tient"
end

local function lacher(r, zone, c)
	local o = SCEAU4B.etat.origine
	if r.force then forcerVide(o + Vector(c[1], c[2], c[3])) end
	SCEAU4B.coquesTestSansJoueurs = r.force
	SCEAU4B.testProps = r.props == 1
	local e = ents.Create("prop_physics")
	e:SetModel(CUBE)
	e:SetPos(o + Vector(c[1], c[2], c[3] + r.haut))
	e:Spawn()
	e:Activate()
	local ph = e:GetPhysicsObject()
	if IsValid(ph) then
		ph:Wake()
		ph:SetVelocity(Vector(0, 0, -r.vit))
	end
	T.cube = e
	return e
end

local function ecrireRapport()
	local lignes = { "[sceau4b] props_test : rapport" }
	local erreurs = 0
	for _, r in ipairs(REGIMES) do
		local pour = T.res[r.id] or {}
		local ligne = "  " .. r.nom .. " :"
		for _, zone in ipairs(SCEAU4B.ZONES_ORDRE) do
			local z = pour[zone]
			if z then
				ligne = ligne .. string.format(" %s %d/%d", zone, z.trav, z.n)
				if r.attendu == "tient" then erreurs = erreurs + z.trav end
			end
		end
		lignes[#lignes + 1] = ligne
	end
	lignes[#lignes + 1] = erreurs == 0 and "  VERDICT : OK, aucun cube ne traverse avec la règle active (le témoin montre la cause)."
		or ("  VERDICT : " .. erreurs .. " cube(s) TRAVERSENT avec la règle active : voir les détails ci-dessus.")
	for _, l in ipairs(lignes) do print(l) end
	file.Write("sceau4b_props_test.txt", os.date("%d/%m/%Y %H:%M:%S\n") .. table.concat(lignes, "\n") .. "\n" .. table.concat(T.detail, "\n") .. "\n")
end

local function suivant()
	if not T then return end
	local t = table.remove(T.file, 1)
	if not t then
		ecrireRapport()
		return restaurer()
	end
	local e = lacher(t.r, t.zone, t.c)
	local depart = t.c[3]
	timer.Create("sceau4b_props_test", ATTENTE, 1, function()
		if not T then return end
		local v = verdictCube(t.c, e, depart)
		local pour = T.res[t.r.id] or {}
		T.res[t.r.id] = pour
		local z = pour[t.zone] or { n = 0, trav = 0 }
		pour[t.zone] = z
		if v ~= "hors decor" and v ~= "perdu" then z.n = z.n + 1 end
		if v == "TRAVERSE" then z.trav = z.trav + 1 end
		T.detail[#T.detail + 1] = string.format("  %s | %s | point %.0f %.0f %.0f : %s", t.r.id, t.zone, t.c[1], t.c[2], t.c[3], v)
		if IsValid(e) then e:Remove() end
		suivant()
	end)
end

concommand.Add("sceau4b_props_test", function(p, _, args)
	if IsValid(p) and not SCEAU4B.autorise(p) then return end
	if args[1] == "stop" then
		restaurer()
		return SCEAU4B.repond(p, "props_test arrêté, règles remises.")
	end
	if T then return SCEAU4B.repond(p, "props_test déjà en cours (sceau4b_props_test stop).") end
	if not (SCEAU4B.etat and SCEAU4B.etat.pose) then return SCEAU4B.repond(p, "décor non posé.") end
	local n = math.Clamp(math.floor(tonumber(args[1]) or PAR_ZONE_DEFAUT), 1, 8)
	T = { file = {}, res = {}, detail = {} }
	timer.Create("sceau4b_props_test_garde", 0.2, 0, gardeSol)
	SCEAU4B.solConstruire()
	for _, r in ipairs(REGIMES) do
		for _, zone in ipairs(SCEAU4B.ZONES_ORDRE) do
			for _, c in ipairs(choisir(zone, n, r.pres, r.force)) do T.file[#T.file + 1] = { r = r, zone = zone, c = c } end
		end
	end
	SCEAU4B.repond(p, string.format("props_test : %d cubes à lâcher, environ %d s (sceau4b_props_test stop pour arrêter).", #T.file, math.ceil(#T.file * ATTENTE)))
	suivant()
end)

hook.Add("ShutDown", "sceau4b_props_test", restaurer)
