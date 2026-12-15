-- Serveur : état du bassin, commandes MJ, et les 4 repères de la margelle que l'on « utilise ».
-- sceau4b_bassin identifier <kuga|reiga|charge|tous> | stabiliser | relayer | couper | reset
local CLASSE = "sceau4b_repere"
util.AddNetworkString("sceau4b_pupitre")
util.AddNetworkString("sceau4b_bassin_lu")
local BITS = { kuga = 1, reiga = 2, charge = 4, tous = 7 }

local function regler(mode, vus)
	SetGlobalString("sceau4b_bassin", mode)
	SetGlobalInt("sceau4b_arcs", vus)
	SetGlobalFloat("sceau4b_bassin_t", CurTime())
end

local function etat()
	return GetGlobalString("sceau4b_bassin", "veille"), GetGlobalInt("sceau4b_arcs", 0)
end

local ORDRES = {
	identifier = function(cle)
		local b = BITS[cle or ""]
		if not b then return "usage : sceau4b_bassin identifier kuga|reiga|charge|tous" end
		local mode, vus = etat()
		regler(mode, bit.bor(vus, b))
		SCEAU4B.onde(0, 0, 1.5)
		return "bassin : " .. cle .. " identifié."
	end,
	stabiliser = function()
		regler("stable", 7)
		SCEAU4B.onde(0, 0, 2)
		return "bassin stabilisé."
	end,
	relayer = function()
		regler("relaye", 7)
		SCEAU4B.onde(0, 0, 2)
		return "bassin : relais en place."
	end,
	couper = function()
		regler("coupe", 7)
		SCEAU4B.onde(0, 0, 3)
		return "Kuga coupé."
	end,
	reset = function()
		regler("veille", 0)
		return "bassin remis en veille."
	end,
}

concommand.Add("sceau4b_bassin", function(p, _, args)
	if not SCEAU4B.autorise(p) then return end
	if not SCEAU4B.etat.pose then return SCEAU4B.repond(p, "décor non posé.") end
	local ordre = ORDRES[args[1] or ""]
	if not ordre then return SCEAU4B.repond(p, "usage : sceau4b_bassin identifier <nom|tous>|stabiliser|relayer|couper|reset") end
	SCEAU4B.repond(p, ordre(args[2]))
end)

local ENT = { Type = "anim", Base = "base_anim", PrintName = "Repère du bassin", Spawnable = false, AdminOnly = true }
ENT.PhysgunDisabled = true

function ENT:Initialize()
	self:SetModel("models/hunter/blocks/cube05x05x05.mdl")
	self:SetNoDraw(true)
	self:DrawShadow(false)
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_NONE)
	self:SetCollisionGroup(COLLISION_GROUP_WEAPON)   -- utilisable, mais ne bloque aucun joueur
	self:SetUseType(SIMPLE_USE)
end

-- lecture d'une cible (pupitre ou margelle) : une fois par 3 s et par joueur, quel que soit le chemin (touche E ou +use du moteur)
local function lire(p, type, cle)
	if not IsValid(p) or not p:IsPlayer() or not p:Alive() or (p.sceau4b_lu or 0) > CurTime() then return end
	p.sceau4b_lu = CurTime() + 3
	if type == "pupitre" then
		net.Start("sceau4b_pupitre")
		net.WriteString(cle)
		net.Send(p)
		return SCEAU4B.repond(nil, p:Nick() .. " lit le pupitre " .. cle .. ".")
	end
	-- jamais dans le tchat : un signal vide, le client compose le sous-titre ; onde et son partent de la margelle
	net.Start("sceau4b_bassin_lu")
	net.Send(p)
	SCEAU4B.onde(0, 0, 0.8)
	SCEAU4B.repond(nil, p:Nick() .. " lit le bassin au repère " .. tostring(cle) .. ".")
end

function ENT:Use(p)
	if self.pupitre then return lire(p, "pupitre", self.pupitre) end
	lire(p, "bassin", self.numero or "?")
end

-- touche E : cible par proximité + cône de visée (sh_viser.lua), validée ICI (le client n'est jamais cru) ;
-- hors de la boîte de la scène ou décor non posé : rien
hook.Add("KeyPress", "sceau4b_lire", function(p, touche)
	if touche ~= IN_USE then return end
	local e = SCEAU4B.etat
	if not e.pose or e.revele < 1 or not IsValid(p) or not p:Alive() or not SCEAU4B.dansBoite(p:GetPos() - e.origine, 100) then return end
	local c = SCEAU4B.viser(p:EyePos(), p:GetAimVector(), e.origine)
	if c then lire(p, c.type, c.cle) end
end)
scripted_ents.Register(ENT, CLASSE)

local function retirer()
	for _, e in ipairs(ents.FindByClass(CLASSE)) do e:Remove() end
end

-- les repères suivent le décor : posés avec lui, retirés avec lui
timer.Create("sceau4b_reperes", 1, 0, function()
	local e = SCEAU4B.etat
	local n = #ents.FindByClass(CLASSE)
	if not e.pose then
		if n > 0 then retirer() end
		return
	end
	if n == #SCEAU4B.REPERES + #SCEAU4B.PUPITRES or e.revele < 1 then return end
	retirer()
	for i, r in ipairs(SCEAU4B.REPERES) do
		local d = ents.Create(CLASSE)
		if not IsValid(d) then return end
		d.numero = i
		d:SetPos(e.origine + r)
		d:Spawn()
	end
	for _, r in ipairs(SCEAU4B.PUPITRES) do
		local d = ents.Create(CLASSE)
		if not IsValid(d) then return end
		d.pupitre = r.cle
		d:SetPos(e.origine + r.pos)
		d:Spawn()
	end
end)

hook.Add("PostCleanupMap", "sceau4b_bassin", function() regler("veille", 0) end)
