-- Partagé : lecture des données, coques de collision, entité de collision invisible, mouvement des rochers.
local CLASSE = "sceau4_coques"
SCEAU4.CLASSE = CLASSE
SCEAU4.PAR_ENTITE = 32          -- coques par entité physique (petits morceaux)
SCEAU4.PAUSE = 0.1              -- secondes entre deux morceaux

function SCEAU4.lire(nom)
	local brut = file.Read("data_static/sceau4/" .. nom .. ".dat", "GAME")
	brut = brut and util.Decompress(brut)
	if not brut then print("[sceau4] donnée absente ou abîmée : " .. nom) end
	return brut
end

local byte = string.byte
local function u16(s, i)
	local a, b = byte(s, i, i + 1)
	return a + b * 256
end
local function i16(s, i)
	local v = u16(s, i)
	if v >= 32768 then v = v - 65536 end
	return v
end
SCEAU4.u16, SCEAU4.i16 = u16, i16

local coques
function SCEAU4.coques()
	if coques then return coques end
	local s = SCEAU4.lire("coques")
	if not s then return {} end
	coques = {}
	local i = 3
	for _ = 1, u16(s, 1) do
		local n = byte(s, i)
		local nom = string.sub(s, i + 1, i + n)
		i = i + 1 + n
		local liste = {}
		local nh = u16(s, i)
		i = i + 2
		for h = 1, nh do
			local np = u16(s, i)
			i = i + 2
			local pts = {}
			for p = 1, np do
				pts[p] = Vector(i16(s, i) / 4, i16(s, i + 2) / 4, i16(s, i + 4) / 4)
				i = i + 6
			end
			liste[h] = pts
		end
		coques[nom] = liste
	end
	return coques
end

-- mouvement lent des rochers (même formule des deux côtés : la collision suit ce qu'on voit)
function SCEAU4.houle(i, t)
	return Vector(math.sin(t * 0.035 + i * 1.7) * 90, math.cos(t * 0.027 + i * 2.3) * 90, math.sin(t * 0.06 + i * 0.9) * 45)
end

function SCEAU4.roulis(i, t)
	local sens = i % 2 == 0 and 1 or -1
	return Angle(math.sin(t * 0.09 + i) * 9, (t * 1.5 * sens) % 360, math.cos(t * 0.07 + i * 2) * 9)
end

-- boîte hermétique : limite de l'origine d'un joueur, au ras des parois : on s'y arrête, sans rebond
SCEAU4.LIMITE = { x = 4015, y = 4114, bas = -100, haut = 1860 }
hook.Add("FinishMove", "sceau4_boite", function(ply, mv)
	local e = SCEAU4.etat
	if not e or not e.pose then return end
	if ply:GetMoveType() == MOVETYPE_NOCLIP then return end      -- le noclip traverse la boîte
	local L, o = SCEAU4.LIMITE, e.origine
	local a = ply:GetPos() - o
	if math.abs(a.x) > L.x + 1 or math.abs(a.y) > L.y + 1 or a.z > L.haut + 1 or a.z < L.bas - 1 then return end
	local p, v, touche = mv:GetOrigin() - o, mv:GetVelocity(), false
	for _, k in ipairs({ "x", "y" }) do
		if math.abs(p[k]) > L[k] then
			local s = p[k] > 0 and 1 or -1
			p[k], v[k], touche = s * L[k], 0, true
		end
	end
	if p.z > L.haut then p.z, v.z, touche = L.haut, 0, true end
	if p.z < L.bas then p.z, v.z, touche = L.bas, math.max(v.z, 0), true end
	if touche then
		mv:SetOrigin(o + p)
		mv:SetVelocity(v)
	end
end)

-- aucune marche de la chambre ne demande un saut (la plus haute fait 20 u). Posée dans SetupMove, des DEUX
-- côtés : changée par le serveur seul, la prédiction du client garde 18 u et le joueur se voit flotter (14/12/2026).
hook.Add("SetupMove", "sceau4_pas", function(ply)
	local e = SCEAU4.etat
	local ici = false
	if e and e.pose and e.origine and ply:GetMoveType() ~= MOVETYPE_NOCLIP then
		local a = ply:GetPos() - e.origine
		ici = math.abs(a.x) < 4047 and math.abs(a.y) < 4146 and a.z > -200 and a.z < 2200
	end
	if ici then
		if not ply.sceau4_pas then ply.sceau4_pas = ply:GetStepSize() end
		if ply:GetStepSize() ~= 22 then ply:SetStepSize(22) end
	elseif ply.sceau4_pas then
		ply:SetStepSize(ply.sceau4_pas)
		ply.sceau4_pas = nil
	end
end)

local ENT = { Type = "anim", Base = "base_anim", PrintName = "Coques sceau 4", Spawnable = false, AdminOnly = true }
ENT.PhysgunDisabled = true

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "Piece")
	self:NetworkVar("Int", 0, "Debut")
end

function ENT:Batir()
	if self.batie then return end
	local liste = SCEAU4.coques()[self:GetPiece()]
	if not liste or self:GetDebut() < 1 then return end
	self.batie = true
	local lot = {}
	local mini, maxi = Vector(1e9, 1e9, 1e9), Vector(-1e9, -1e9, -1e9)
	for k = self:GetDebut(), math.min(#liste, self:GetDebut() + SCEAU4.PAR_ENTITE - 1) do
		lot[#lot + 1] = liste[k]
		for _, v in ipairs(liste[k]) do
			mini.x, mini.y, mini.z = math.min(mini.x, v.x), math.min(mini.y, v.y), math.min(mini.z, v.z)
			maxi.x, maxi.y, maxi.z = math.max(maxi.x, v.x), math.max(maxi.y, v.y), math.max(maxi.z, v.z)
		end
	end
	self:PhysicsInitMultiConvex(lot)
	self:SetSolid(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_NONE)
	self:EnableCustomCollisions(true)
	local phys = self:GetPhysicsObject()
	if IsValid(phys) then
		phys:EnableMotion(false)
		phys:SetMaterial("concrete")
	else
		print("[sceau4] sans physique : " .. self:GetPiece() .. " " .. self:GetDebut())
	end
	self:SetCollisionBounds(mini, maxi)
end

function ENT:Initialize()
	if SERVER then
		self:SetModel("models/hunter/plates/plate025x025.mdl")
		self:DrawShadow(false)
		self:SetUseType(SIMPLE_USE)
	else
		self:SetRenderBounds(Vector(-1, -1, -1), Vector(1, 1, 1))
	end
	self:Batir()
end

if SERVER then
	function ENT:UpdateTransmitState() return TRANSMIT_ALWAYS end
	function ENT:Use(qui) if SCEAU4.utiliser then SCEAU4.utiliser(qui) end end
else
	function ENT:Draw() end
	function ENT:Think()
		self:Batir()
		local phys = self:GetPhysicsObject()
		if IsValid(phys) and phys:GetPos():DistToSqr(self:GetPos()) > 0.25 then
			phys:SetPos(self:GetPos())
			phys:EnableMotion(false)
		end
		self:SetNextClientThink(CurTime() + 0.25)
		return true
	end
end
scripted_ents.Register(ENT, CLASSE)

-- diagnostic : collisions telles que CE realm les voit (sceau4_diag_sol en console, client et serveur)
local function diagSol(p)
	local n, sans = 0, 0
	for _, e in ipairs(ents.FindByClass(CLASSE)) do
		n = n + 1
		if not IsValid(e:GetPhysicsObject()) then sans = sans + 1 end
	end
	local tr = util.TraceHull({ start = p:GetPos() + Vector(0, 0, 40), endpos = p:GetPos() - Vector(0, 0, 200),
		mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 72), filter = p, mask = MASK_PLAYERSOLID })
	local o = SCEAU4.etat and SCEAU4.etat.origine or Vector()
	return string.format("[sceau4] %s : %d coques, %d sans physique ; pieds z %.1f, sol trouvé z %.1f (%s), pas %d",
		SERVER and "serveur" or "client", n, sans, p:GetPos().z - o.z, tr.HitPos.z - o.z,
		IsValid(tr.Entity) and tr.Entity:GetClass() or "monde", p:GetStepSize())
end
if CLIENT then
	concommand.Add("sceau4_diag_sol", function() print(diagSol(LocalPlayer())) end)
else
	concommand.Add("sceau4_diag_sol_sv", function(p) if IsValid(p) then p:PrintMessage(HUD_PRINTCONSOLE, diagSol(p) .. "\n") end end)
end

local function intouchable(e)
	if IsValid(e) and e:GetClass() == CLASSE then return false end
end
hook.Add("PhysgunPickup", CLASSE, function(_, e) return intouchable(e) end)
hook.Add("GravGunPickupAllowed", CLASSE, function(_, e) return intouchable(e) end)
hook.Add("CanProperty", CLASSE, function(_, _, e) return intouchable(e) end)
hook.Add("CanTool", CLASSE, function(_, tr) if tr then return intouchable(tr.Entity) end end)
