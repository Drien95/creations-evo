-- Console (admin) : iker_solide      rend la scène solide autour du prop repère (le premier prop posé)
--                   iker_solide 0    retire les collisions
return function(D, FACES)
	local CLASSE = "iker_solide"
	-- le jeu a gelé vers 15 900 coques (8 400 par côté) : rester dessous, et poser en petits morceaux
	local pas = 2 * D.demi / (D.m - 1)

	local function haut(i, j) return D.haut[j * D.m + i + 1] end

	local function boite(coques, x0, y0, x1, y1, z0, z1)
		local c = {}
		for _, x in ipairs({ x0, x1 }) do
			for _, y in ipairs({ y0, y1 }) do c[#c + 1] = Vector(x, y, z0) c[#c + 1] = Vector(x, y, z1) end
		end
		coques[#coques + 1] = c
	end

	-- une face du sol (3 ou 4 points de la grille, calculées hors jeu) devient un prisme jusque sous le sol
	local function face(coques, indices)
		local v = {}
		for _, k in ipairs(indices) do
			local x, y = -D.demi + (k % D.m) * pas, -D.demi + math.floor(k / D.m) * pas
			v[#v + 1] = Vector(x, y, D.haut[k + 1])
			v[#v + 1] = Vector(x, y, -20)
		end
		coques[#coques + 1] = v
	end

	-- toutes les coques dans l'ordre (sol tuile par tuile, puis colonnes, puis pièces), posées ensuite par PETITS
	-- paquets égaux : le jeu gèle si on pose trop d'un coup. Même ordre côté serveur et côté client.
	local PAQUET = 40
	local toutes
	local function toutes_les_coques()
		if toutes then return toutes end
		local coques = {}
		for _, indices in ipairs(FACES) do face(coques, indices) end
		for _, q in ipairs(D.rochers) do boite(coques, q[1], q[2], q[4], q[5], q[3], q[6]) end
		for _, p in ipairs(D.pieces) do -- tranche : z bas, z haut, puis les points x, y du contour
			local c = {}
			for k = 3, #p - 1, 2 do
				c[#c + 1] = Vector(p[k], p[k + 1], p[1])
				c[#c + 1] = Vector(p[k], p[k + 1], p[2])
			end
			coques[#coques + 1] = c
		end
		toutes = coques
		return coques
	end
	local NB_BLOCS = math.ceil(#toutes_les_coques() / PAQUET)
	local function coques_du_bloc(bloc)
		local coques = {}
		if bloc == NB_BLOCS then -- la dalle plate du blanc
			boite(coques, -D.demi, -D.demi, D.demi, D.demi, -16, 0)
			return coques
		end
		local liste = toutes_les_coques()
		for k = bloc * PAQUET + 1, math.min(#liste, (bloc + 1) * PAQUET) do coques[#coques + 1] = liste[k] end
		return coques
	end

	local derniere_image = -1
	local solide_client = CreateConVar("iker_solide_client", "1", FCVAR_REPLICATED, "collisions aussi côté client")
	local ENT = { Type = "anim", Base = "base_anim", PrintName = "Décor solide d'Iker", Spawnable = false }
	function ENT:SetupDataTables()
		self:NetworkVar("Int", 0, "Bloc")
		self:NetworkVar("Bool", 0, "Prete")
	end
	function ENT:Batir()
		if self.batie or not self:GetPrete() then return end
		self.batie = true
		-- traces des deux côtés (serveur SV, client CL) : après un gel, la dernière ligne désigne l'étape
		local cote, n = SERVER and "SV" or "CL", self:GetBloc() + 1
		self.essais = (self.essais or 0) + 1
		if CLIENT and not solide_client:GetBool() then print("[iker_solide] CL bloc " .. n .. " ignoré") return end
		local coques = coques_du_bloc(self:GetBloc())
		local mini, maxi = Vector(1e9, 1e9, 1e9), Vector(-1e9, -1e9, -1e9)
		for _, c in ipairs(coques) do
			for _, p in ipairs(c) do
				mini.x, mini.y, mini.z = math.min(mini.x, p.x), math.min(mini.y, p.y), math.min(mini.z, p.z)
				maxi.x, maxi.y, maxi.z = math.max(maxi.x, p.x), math.max(maxi.y, p.y), math.max(maxi.z, p.z)
			end
		end
		print(string.format("[iker_solide] %s bloc %d : %d coques, physique", cote, n, #coques))
		self:PhysicsInitMultiConvex(coques)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_NONE)
		self:EnableCustomCollisions(true)
		local phys = self:GetPhysicsObject()
		if IsValid(phys) then phys:EnableMotion(false) phys:SetMaterial("dirt") else print("[iker_solide] bloc " .. self:GetBloc() .. " SANS physique") end
		self:SetCollisionBounds(mini, maxi)
		if CLIENT then self:SetRenderBounds(mini, maxi) end
		print(string.format("[iker_solide] %s bloc %d : fini", cote, n))
	end
	function ENT:Initialize()
		if SERVER then
			self:SetModel("models/hunter/plates/plate025x025.mdl")
			self:DrawShadow(false)
		end
	end
	function ENT:Draw() end
	function ENT:Think()
		if self.batie and CLIENT and not IsValid(self:GetPhysicsObject()) then self.batie = false end
		-- côté client, UN seul bloc par image : un joueur qui arrive reçoit tous les blocs d'un coup
		if not self.batie and self:GetPrete() and (SERVER or derniere_image ~= FrameNumber()) then
			if CLIENT then derniere_image = FrameNumber() end
			self:Batir()
		end
		if CLIENT then
			local phys = self:GetPhysicsObject()
			if IsValid(phys) then phys:SetPos(self:GetPos()) phys:SetAngles(angle_zero) phys:EnableMotion(false) end
		end
	end
	function ENT:UpdateTransmitState() return TRANSMIT_ALWAYS end
	scripted_ents.Register(ENT, CLASSE)

	hook.Add("PhysgunPickup", CLASSE, function(_, e) if IsValid(e) and e:GetClass() == CLASSE then return false end end)
	hook.Add("CanTool", CLASSE, function(_, tr) if tr and IsValid(tr.Entity) and tr.Entity:GetClass() == CLASSE then return false end end)
	if CLIENT then return end

	local function retirer()
		timer.Remove("iker_solide_pose")
		for _, e in ipairs(ents.FindByClass(CLASSE)) do e:Remove() end
	end
	local function hauteur(x, y)
		local i = math.Clamp(math.Round((x + D.demi) / pas), 0, D.m - 1)
		local j = math.Clamp(math.Round((y + D.demi) / pas), 0, D.m - 1)
		return haut(i, j)
	end
	-- les joueurs pris sous le nouveau sol sont reposés dessus, sinon ils restent coincés
	local function remonter(origine)
		for _, p in ipairs(player.GetAll()) do
			local d = p:GetPos() - origine
			if math.abs(d.x) < D.demi and math.abs(d.y) < D.demi then
				local z = hauteur(d.x, d.y)
				if d.z < z + 40 then p:SetPos(Vector(origine.x + d.x, origine.y + d.y, origine.z + z + 40)) end
			end
		end
	end

	-- contrôle en jeu : 400 points du sol sondés contre les seuls blocs solides, écrit en console
	local function controler(origine)
		local touches, ecarts, total = 0, {}, 0
		for i = 0, 19 do
			for j = 0, 19 do
				local x, y = (i / 19 - 0.5) * 1.8 * D.demi, (j / 19 - 0.5) * 1.8 * D.demi
				local tr = util.TraceLine({ start = origine + Vector(x, y, 3000), endpos = origine + Vector(x, y, -60),
					filter = function(e) return e:GetClass() == CLASSE end, ignoreworld = true })
				total = total + 1
				if tr.Hit then
					touches = touches + 1
					ecarts[#ecarts + 1] = math.abs(tr.HitPos.z - origine.z - hauteur(x, y))
				end
			end
		end
		table.sort(ecarts)
		print(string.format("[iker_solide] contrôle : %d/%d points solides, écart médian au sol dessiné %.0f u",
			touches, total, ecarts[math.ceil(#ecarts / 2)] or -1))
	end

	local pose                                                -- origine du décor solide en place
	local function repere_au_sol()
		local c = IKER_REPERE_POS()
		if not c then return end
		local z = util.TraceLine({ start = c + Vector(0, 0, 300), endpos = c - Vector(0, 0, 3000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
		return Vector(c.x, c.y, z)
	end
	local function poser(origine)
		retirer()
		pose = origine
		remonter(origine)
		local bloc = 0
		timer.Create("iker_solide_pose", 0.1, NB_BLOCS, function()
			local e = ents.Create(CLASSE)
			if not IsValid(e) then print("[iker_solide] création impossible") retirer() return end
			e:SetPos(origine)
			e:SetAngles(Angle(0, 0, 0))
			e:Spawn()
			e:SetBloc(bloc)
			e:SetPrete(true)
			e:Batir()
			bloc = bloc + 1
			if math.floor(bloc * 10 / NB_BLOCS) > math.floor((bloc - 1) * 10 / NB_BLOCS) then
				print(string.format("[iker_solide] %d %%", math.floor(bloc * 10 / NB_BLOCS) * 10))
			end
			if bloc == NB_BLOCS then
				print(string.format("[iker_solide] %d morceaux posés", NB_BLOCS))
				timer.Simple(1, function() controler(origine) end)
			end
		end)
	end

	-- le blanc du trou noir : une fois tout le monde avalé, un sol PLAT invisible au-dessus du relief ; chacun y est
	-- monté (caché par le blanc), puis reposé à sa place quand le trou se referme
	local AVALES = 33.5                                      -- s après iker_trou : sphère entière + blanc complet
	local plat
	local function hauteur_plat(origine)
		local haut_max = 0
		for _, q in ipairs(D.rochers) do haut_max = math.max(haut_max, q[6]) end
		for k = 1, D.m * D.m do haut_max = math.max(haut_max, D.haut[k]) end
		-- les pièces (croc, arbres) dépassent le relief : sans elles, la dalle les coupait et le joueur restait pris dedans
		for _, p in ipairs(D.pieces) do haut_max = math.max(haut_max, p[2]) end
		local depart = origine + Vector(0, 0, 100)
		local plafond = util.TraceLine({ start = depart, endpos = depart + Vector(0, 0, 16000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
		return math.min(origine.z + haut_max + 128, plafond - 200)
	end
	local function rendre()
		for _, p in ipairs(player.GetAll()) do
			if p.iker_avant then
				p:SetPos(p.iker_avant)
				p:SetLocalVelocity(vector_origin)
				p:SetNW2Bool("iker_blanc", false)
				p.iker_avant = nil
			end
		end
		if IsValid(plat) then plat:Remove() end
		plat = nil
	end
	local function monter(origine)
		if not IsValid(plat) then
			plat = ents.Create(CLASSE)
			if not IsValid(plat) then return end
			plat:SetPos(Vector(origine.x, origine.y, hauteur_plat(origine)))
			plat:Spawn()
			plat:SetBloc(NB_BLOCS)                          -- bloc en plus : la dalle plate
			plat:SetPrete(true)
			plat:Batir()
		end
		local z = plat:GetPos().z
		for _, p in ipairs(player.GetAll()) do
			local d = p:GetPos() - origine
			local dedans = math.abs(d.x) < D.demi and math.abs(d.y) < D.demi
			if p:Alive() and dedans and (not p.iker_avant or p:GetPos().z < z - 40) then
				p.iker_avant = p.iker_avant or p:GetPos()
				p:SetPos(Vector(p:GetPos().x, p:GetPos().y, z + 2))
				p:SetLocalVelocity(vector_origin)
				p:SetNW2Bool("iker_blanc", true)
				-- trace : joueur coincé (ou retombé, donc reposé en boucle) = visible en console
				local tr = util.TraceHull({ start = p:GetPos(), endpos = p:GetPos(), mins = p:OBBMins(), maxs = p:OBBMaxs(), filter = p, mask = MASK_PLAYERSOLID })
				print(string.format("[iker_blanc] %s posé à z=%.0f (dalle %.0f, plafond libre : %s, coincé : %s %s)", p:Nick(), p:GetPos().z, z,
					tostring(z - origine.z), tostring(tr.StartSolid), tr.StartSolid and tostring(tr.Entity) or ""))
			end
		end
	end
	hook.Add("PlayerSpawn", "iker_blanc", function(p) p.iker_avant = nil p:SetNW2Bool("iker_blanc", false) end)
	timer.Create("iker_blanc_sol", 0.5, 0, function()
		local debut = GetGlobalFloat("iker_trou", 0)
		local origine = debut ~= 0 and CurTime() > debut + AVALES and repere_au_sol()
		if origine then monter(origine) elseif debut == 0 then rendre() end
	end)

	-- iker_solide_auto 1 : solide dès le prop repère. Coupé par défaut depuis le gel du 04/12
	local auto = CreateConVar("iker_solide_auto", "0", FCVAR_NONE, "décor solide dès le prop posé")
	local coupe = false
	timer.Create("iker_solide_auto", 1, 0, function()
		if not auto:GetBool() or coupe then return end
		local origine = #ents.FindByClass("iker_grotte") == 0 and repere_au_sol()
		if timer.Exists("iker_solide_pose") then return end
		local en_place = #ents.FindByClass(CLASSE) == NB_BLOCS
		if not origine then
			if en_place then retirer() pose = nil end
		elseif not en_place or not pose or pose:DistToSqr(origine) > 64 * 64 then
			poser(origine)
		end
	end)

	concommand.Add("iker_solide", function(ply, _, args)
		if IsValid(ply) and not ply:IsAdmin() then ply:PrintMessage(HUD_PRINTCONSOLE, "[iker_solide] réservé aux admins") return end
		retirer()
		pose, coupe = nil, args[1] == "0"
		if coupe then return end
		local origine = repere_au_sol()
		if not origine then print("[iker_solide] aucun prop repère") return end
		poser(origine)
	end)
end
