-- Liberación de Varen : fabrique des décors dessinés rendus solides (Ruines, Bords). Commun serveur et clients, 0 prop.
-- Une entité invisible à coques convexes par pavé. Le serveur les pose quand le build (plaque repère) est collé et les
-- retire avec lui. Aucun hook périodique côté serveur.
-- opt = { classe, titre, matiere (physique : sons d'impact), pave (u), choix, nombre, coques = function(n), commande }

VarenSolide = VarenSolide or {}

function VarenSolide.declarer(opt)
	local FP2 = VarenP2.forme
	local CLASSE, PAVE = opt.classe, opt.pave
	local PAVES = {}                       -- coques par silhouette, calculées une fois par côté

	local function paves(n)
		if PAVES[n] then return PAVES[n] end
		local ranges, ordre = {}, {}
		for _, coque in ipairs(opt.coques(n)) do
			if #coque > 0 then
				local sx, sy = 0, 0
				for _, v in ipairs(coque) do sx, sy = sx + v.x, sy + v.y end
				local cle = math.floor(sx / #coque / PAVE) * 1000 + math.floor(sy / #coque / PAVE)
				if not ranges[cle] then ranges[cle] = {} ordre[#ordre + 1] = cle end
				ranges[cle][#ranges[cle] + 1] = coque
			end
		end
		table.sort(ordre)                  -- même ordre au serveur et chez les clients
		local liste = {}
		for _, cle in ipairs(ordre) do liste[#liste + 1] = ranges[cle] end
		PAVES[n] = liste
		return liste
	end

	local ENT = { Type = "anim", Base = "base_anim", PrintName = opt.titre, Spawnable = false, AdminOnly = true }
	ENT.PhysgunDisabled = true

	function ENT:SetupDataTables()
		self:NetworkVar("Int", 0, "Pave")
		self:NetworkVar("Int", 1, "Plan")
	end

	function ENT:Batir()                    -- la coque de son pavé, une fois que les numéros sont connus
		local pave, plan = self:GetPave(), self:GetPlan()
		if self.batie or pave < 1 or plan < 1 then return end
		local coques = paves(plan)[pave]
		if not coques then return end
		self.batie = true
		if SERVER then
			self:SetModel("models/hunter/plates/plate025x025.mdl")
			self:DrawShadow(false)
		end
		self:PhysicsInitMultiConvex(coques)
		local mini, maxi = Vector(1e9, 1e9, 1e9), Vector(-1e9, -1e9, -1e9)
		for _, coque in ipairs(coques) do
			for _, v in ipairs(coque) do
				mini.x, mini.y, mini.z = math.min(mini.x, v.x), math.min(mini.y, v.y), math.min(mini.z, v.z)
				maxi.x, maxi.y, maxi.z = math.max(maxi.x, v.x), math.max(maxi.y, v.y), math.max(maxi.z, v.z)
			end
		end
		self:SetCollisionBounds(mini, maxi)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_NONE)
		self:EnableCustomCollisions(true)
		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:EnableMotion(false)
			phys:SetMaterial(opt.matiere)
		else
			print("[" .. CLASSE .. "] pavé " .. pave .. " SANS physique")
		end
		if CLIENT then self:SetRenderBounds(mini, maxi) end
	end
	ENT.Initialize = function(self) self:Batir() end

	if SERVER then
		function ENT:UpdateTransmitState() return TRANSMIT_ALWAYS end
	else
		function ENT:Draw() end             -- invisible : la surface est dessinée par le script client de la pièce
		function ENT:Think()                -- la coque du client reste à la place de l'entité
			self:Batir()
			local phys = self:GetPhysicsObject()
			if IsValid(phys) and phys:GetPos():DistToSqr(self:GetPos()) > 1 then
				phys:SetPos(self:GetPos())
				phys:SetAngles(self:GetAngles())
				phys:EnableMotion(false)
			end
			self:SetNextClientThink(CurTime() + 1)
			return true
		end
	end
	scripted_ents.Register(ENT, CLASSE)

	local function intouchable(_, e) if IsValid(e) and e:GetClass() == CLASSE then return false end end
	hook.Add("PhysgunPickup", CLASSE, intouchable)
	hook.Add("GravGunPickupAllowed", CLASSE, intouchable)
	hook.Add("CanProperty", CLASSE, function(p, _, e) return intouchable(p, e) end)
	hook.Add("CanTool", CLASSE, function(_, tr) if tr then return intouchable(nil, tr.Entity) end end)

	if not SERVER then return end

	local voulue = opt.choix

	local function retirer(repere)
		local liste = repere.varenSolides and repere.varenSolides[CLASSE]
		for _, d in ipairs(liste or {}) do
			if IsValid(d) then d:Remove() end
		end
		if repere.varenSolides then repere.varenSolides[CLASSE] = nil end
	end
	local function enPlace(repere)
		local liste = repere.varenSolides and repere.varenSolides[CLASSE]
		if not liste or #liste ~= #paves(voulue) then return false end
		for _, d in ipairs(liste) do
			if not IsValid(d) or d:GetPlan() ~= voulue or d:GetPos():DistToSqr(repere:GetPos()) >= 1
				or d:GetAngles() ~= repere:GetAngles() then return false end
		end
		return true
	end
	local function poser(repere)
		if enPlace(repere) then return end
		retirer(repere)
		repere.varenSolides = repere.varenSolides or {}
		local liste = {}
		repere.varenSolides[CLASSE] = liste
		local total = 0
		for i, coques in ipairs(paves(voulue)) do
			local d = ents.Create(CLASSE)
			if not IsValid(d) then print("[" .. CLASSE .. "] création impossible") return end
			d:SetPos(repere:GetPos())
			d:SetAngles(repere:GetAngles())
			d:SetPave(i)
			d:SetPlan(voulue)
			d:Spawn()
			d:Batir()
			liste[i] = d
			total = total + #coques
		end
		repere:CallOnRemove(CLASSE, retirer)
		print(string.format("[%s] solides sur le repère %d : silhouette %d, %d entités, %d coques",
			CLASSE, repere:EntIndex(), voulue, #liste, total))
	end
	local function accorder()
		for _, e in ipairs(ents.FindByClass("prop_physics")) do
			if FP2.estRepere(e) then
				if voulue > 0 then poser(e) else retirer(e) end
			end
		end
	end

	-- la teinte du repère est appliquée après sa création : on regarde 2 s après le dernier prop créé
	local function bientot() timer.Create(CLASSE .. "_accorder", 2, 1, accorder) end
	hook.Add("OnEntityCreated", CLASSE .. "_collage", function(e)
		if IsValid(e) and e:GetClass() == "prop_physics" then bientot() end
	end)
	bientot()

	VarenSolide.regler = VarenSolide.regler or {}
	VarenSolide.regler[CLASSE] = function(actif)  -- le conducteur des scénarios pose (la forme retenue) ou retire
		local n = actif and math.max(opt.choix, 1) or 0
		if voulue == n then return end
		voulue = n
		accorder()
	end

	concommand.Add(opt.commande, function(p, _, args)
		if IsValid(p) and not (VAREN.ADMINS and p:IsAdmin()) and not VAREN.AUTORISES[p:SteamID()] and not VAREN.AUTORISES[p:SteamID64() or ""] then
			p:PrintMessage(HUD_PRINTCONSOLE, "[varen] réservé au MJ\n")
			return
		end
		local n = tonumber(args[1] or "")
		if not n or n % 1 ~= 0 or n < 0 or n > opt.nombre then print(opt.commande .. " <0 à " .. opt.nombre .. ">") return end
		voulue = n
		accorder()
	end)
end
