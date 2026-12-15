-- Serveur : TP d'arrivée des joueurs (comme la scène 1 : points d'arrivée libres dans un rayon, au sol visible, jamais sur quelqu'un).
--   sceau4b_tp rukongai|hueco|plateforme [steamid|nom|tous|boite|equipe]     (sans cible : le MJ lui-même)
--   sceau4b_tp_groupe rukongai|hueco|plateforme <cible>                       (cible obligatoire, groupe serré au même endroit)
-- tous = tous les joueurs vivants ; boite = ceux qui sont dans la boîte de la scène ; equipe = ceux de l'équipe du MJ.
-- Rukongai = parvis de bois (ouest), Hueco = parvis de sable (est), plateforme = autour du bassin. Pas de salle de briefing.
-- Chaque TP active d'abord les coques d'arrivée, puis place chacun sur un point libre, face au bassin.
local ECART, RAYON = 56, 700
local MINS, MAXS = Vector(-16, -16, 0), Vector(16, 16, 72)

local DESTS = {
	rukongai = { piece = "parvis_r", centre = Vector(-2750, -2150, 0) },
	hueco = { piece = "parvis_h", centre = Vector(2750, -2100, 0) },
	plateforme = { piece = "plateforme", centre = Vector(0, 450, 0), rayon = 380 },
}
SCEAU4B.TP_DESTS = DESTS
local ALIAS = { parvis_r = "rukongai", parvis_h = "hueco" }

-- points candidats (coordonnées du décor), triés du centre vers l'extérieur ; calculés une fois par destination
local cache = {}
local function points(nom)
	if cache[nom] then return cache[nom] end
	local d, liste = DESTS[nom], {}
	local r = d.rayon or RAYON
	for x = -r, r, ECART do
		for y = -r, r, ECART do
			if x * x + y * y <= r * r then
				local px, py = d.centre.x + x, d.centre.y + y
				local z, piece = SCEAU4B.solVisible(px, py, 60)
				if z and piece == d.piece then liste[#liste + 1] = { px, py, z, x * x + y * y } end
			end
		end
	end
	table.sort(liste, function(a, b) return a[4] < b[4] end)
	cache[nom] = liste
	return liste
end
SCEAU4B.tpPoints = points

local function libre(pos, p)
	local tr = util.TraceHull({ start = pos, endpos = pos, mins = MINS, maxs = MAXS, filter = p, mask = MASK_PLAYERSOLID })
	return not tr.Hit and not tr.StartSolid
end

local function fantome(p)
	p.sceau4b_groupe = p.sceau4b_groupe or p:GetCollisionGroup()
	p:SetCollisionGroup(COLLISION_GROUP_WEAPON)
	timer.Create("sceau4b_fantome" .. p:EntIndex(), 2, 1, function()
		if not IsValid(p) then return end
		p:SetCollisionGroup(p.sceau4b_groupe or COLLISION_GROUP_PLAYER)
		p.sceau4b_groupe = nil
	end)
end

-- place les joueurs : retourne (placés, demandés)
function SCEAU4B.tpPlacer(liste, nom)
	local e, d = SCEAU4B.etat, DESTS[nom]
	if not (e.pose and d) then return 0, #liste end
	local pts, i, faits, occupes = points(nom), 1, 0, {}
	SCEAU4B.coquesActiverPres(e.origine.x + d.centre.x, e.origine.y + d.centre.y, e.origine.z, 1400)   -- les coques d'arrivée d'abord
	for _, p in ipairs(liste) do
		local pos
		while pts[i] and not pos do
			local q = pts[i]
			i = i + 1
			local w = e.origine + Vector(q[1], q[2], q[3] + 1)
			local ok = libre(w, p)
			for _, o in ipairs(occupes) do
				if (o.x - w.x) ^ 2 + (o.y - w.y) ^ 2 < 48 * 48 then ok = false end
			end
			if ok then pos = w end
		end
		if not pos then break end
		occupes[#occupes + 1] = pos
		p:SetVelocity(-p:GetVelocity())
		p:SetPos(pos)
		local c = e.origine
		p:SetEyeAngles(Angle(0, math.deg(math.atan2(c.y - pos.y, c.x - pos.x)), 0))    -- face au bassin
		p.sceau4b_tp = CurTime() + 2
		fantome(p)
		faits = faits + 1
	end
	return faits, #liste
end

local RAYON_MIN, RAYON_MAX, RAYON_DEFAUT = 100, 8000, 1500

-- cible « rayon » : tous les joueurs vivants à moins de r unités du MJ (lui compris si moi = true)
local function dansRayon(mj, r, moi)
	local liste = {}
	if not IsValid(mj) then return liste end
	local c, r2 = mj:GetPos(), r * r
	for _, p in ipairs(player.GetAll()) do
		if p:Alive() and (moi or p ~= mj) and p:GetPos():DistToSqr(c) <= r2 then liste[#liste + 1] = p end
	end
	return liste
end
SCEAU4B.tpDansRayon = dansRayon

-- args = arguments de la commande après la destination : cible, [rayon], [moi|sans]
local function cibles(mj, args)
	local liste = {}
	local arg = string.lower(args[1] or "")
	if arg == "" then return IsValid(mj) and { mj } or {} end
	if arg == "rayon" then
		local r = math.Clamp(math.floor(tonumber(args[2]) or RAYON_DEFAUT), RAYON_MIN, RAYON_MAX)
		return dansRayon(mj, r, string.lower(args[3] or "moi") ~= "sans"), r
	end
	for _, p in ipairs(player.GetAll()) do
		if p:Alive() then
			local o = SCEAU4B.etat.origine
			if arg == "tous"
				or (arg == "boite" and o and SCEAU4B.dansBoite(p:GetPos() - o, 400))
				or (arg == "equipe" and IsValid(mj) and p:Team() == mj:Team())
				or string.lower(p:SteamID()) == arg or p:SteamID64() == arg or string.find(string.lower(p:Nick()), arg, 1, true) then
				liste[#liste + 1] = p
			end
		end
	end
	return liste
end

-- journal en console seulement (aucun texte à l'écran, ni HUD ni tchat)
local function retour(p, texte) SCEAU4B.repond(p, texte) end

local function commande(groupe)
	return function(p, _, args)
		if not SCEAU4B.autorise(p) then return end
		local nom = ALIAS[args[1] or ""] or args[1] or ""
		local usage = "usage : sceau4b_tp rukongai|hueco|plateforme [steamid|nom|tous|boite|equipe|rayon [u] [moi|sans]]"
		if not DESTS[nom] then return SCEAU4B.repond(p, usage) end
		if not SCEAU4B.etat.pose then return retour(p, "décor non posé.") end
		local reste = { unpack(args, 2) }
		if groupe and (reste[1] or "") == "" then return SCEAU4B.repond(p, "sceau4b_tp_groupe : cible obligatoire (steamid|nom|tous|boite|equipe|rayon).") end
		if (reste[1] or "") == "rayon" and not IsValid(p) then return SCEAU4B.repond(p, "la cible rayon est centrée sur le MJ : à lancer en jeu.") end
		local liste, r = cibles(p, reste)
		if #liste == 0 then return retour(p, "aucun joueur ciblé" .. (r and (" dans " .. r .. " u") or "") .. ".") end
		local ok, n = SCEAU4B.tpPlacer(liste, nom)
		local qui = r and ("rayon " .. r .. " u") or (reste[1] or "moi")
		local txt = string.format("%d joueur(s) téléporté(s) vers %s (%s)", ok, nom, qui)
		if ok < n then txt = txt .. string.format(" : %d non placé(s), plus de point libre", n - ok) end
		retour(p, txt .. ".")
	end
end
concommand.Add("sceau4b_tp", commande(false))
concommand.Add("sceau4b_tp_groupe", commande(true))
