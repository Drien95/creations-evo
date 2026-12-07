-- Passage entre le repère de l'aperçu (x, z) et le monde, relatif au prop repère gravé.
local EM = IKER_EM
local S = EM.S

-- le build se pose sur le sol de la carte sous le repère : les hauteurs de la carte partent de là
local base_de, base_z
local function base(o)
	if base_de ~= o then
		local tr = util.TraceLine({ start = o + Vector(0, 0, 300), endpos = o - Vector(0, 0, 3000), mask = MASK_SOLID_BRUSHONLY })
		base_de, base_z = Vector(o), tr.Hit and tr.HitPos.z or o.z
	end
	return base_z
end

-- « la nuit » : d'où on la regarde (x, z de l'aperçu). Calculé hors jeu sur le relief : 6 points du chemin sur 7 en vue
EM.VUE_NUIT = { 440, -900 }
-- la cinématique : la clairière face au croc où Iker est posé (cherchée hors jeu : aucun rocher à 480 u)
EM.VUE_CROC = { 1000, -240 }

function EM.monde(o, x, z, haut)
	return Vector(o.x + x, o.y - z, base(o) + (haut or 0))
end

function EM.apercu(o, p)
	return p.x - o.x, o.y - p.y
end

-- la boîte de scène : hors d'elle, rien ne se voit ni ne s'entend
function EM.dedans(o, p)
	local x, z = EM.apercu(o, p)
	local h = p.z - base(o)
	return math.abs(x) < 3900 and math.abs(z) < 3900 and h > -300 and h < 2600
end

function EM.lacet(yaw) return math.deg(yaw) end

function EM.sol(o, x, z)
	return base(o) + EM.C.hauteur(x, -z)
end

-- sol exactement affiché sous les objets fixes du parcours (rond cuit hors jeu) ; ailleurs, la grille des loups
local FIN = include("iker_em/sh_sols.lua")
function EM.sol_fin(o, x, z)
	for _, t in ipairs(FIN) do
		local u, v = (x - t.x + FIN.rayon) / FIN.pas, (-z - t.y + FIN.rayon) / FIN.pas
		if u >= 0 and v >= 0 and u < FIN.n - 1 and v < FIN.n - 1 then
			local i, j = math.floor(u), math.floor(v)
			local k, fx, fy = j * FIN.n + i + 1, u - i, v - j
			local bas = t.h[k] + (t.h[k + 1] - t.h[k]) * fx
			local haut = t.h[k + FIN.n] + (t.h[k + FIN.n + 1] - t.h[k + FIN.n]) * fx
			return base(o) + bas + (haut - bas) * fy
		end
	end
	return EM.sol(o, x, z)
end

-- une photo de la scène : écrite par le serveur, lue par les clients
local CHAMPS = { "x", "z", "yaw", "v", "tp", "cendre" }

function EM.ecrire(m)
	net.WriteString(m.phase)
	for _, v in ipairs({ m.t, m.t0, m.tCendres, m.tCendreGuide }) do net.WriteFloat(v) end
	net.WriteUInt(m.etape, 3)
	net.WriteInt(m.guide, 5)
	net.WriteBool(m.actif)
	net.WriteBool(m.O ~= nil)
	if m.O then net.WriteFloat(m.O[1]) net.WriteFloat(m.O[2]) end
	local indices = m.indices or {}
	net.WriteUInt(#indices, 2)
	for _, q in ipairs(indices) do
		net.WriteFloat(q.x) net.WriteFloat(q.z) net.WriteBool(q.vu)
	end
	net.WriteUInt(m.proche or 0, 2)
	net.WriteUInt(m.trouve or 0, 2)
	net.WriteUInt(#m.eclats, 3)
	for _, E in ipairs(m.eclats) do
		net.WriteFloat(E.x) net.WriteFloat(E.z) net.WriteFloat(E.t) net.WriteFloat(E.pris or -1)
	end
	for i = 0, S.NB - 1 do
		local e = m.loups[i]
		net.WriteBool(m.partis[i] == true)
		net.WriteBool(e.vu)
		net.WriteBool(e.posee == true)
		net.WriteFloat(e.nee or 0)
		for _, c in ipairs(CHAMPS) do net.WriteFloat(e[c] or 0) end
	end
end

function EM.lire()
	local p = { phase = net.ReadString(), loups = {}, eclats = {}, partis = {} }
	p.t, p.t0, p.tCendres, p.tCendreGuide = net.ReadFloat(), net.ReadFloat(), net.ReadFloat(), net.ReadFloat()
	p.etape, p.guide, p.actif = net.ReadUInt(3), net.ReadInt(5), net.ReadBool()
	if net.ReadBool() then p.O = { net.ReadFloat(), net.ReadFloat() } end
	p.indices = {}
	for k = 1, net.ReadUInt(2) do
		p.indices[k] = { x = net.ReadFloat(), z = net.ReadFloat(), vu = net.ReadBool() }
	end
	p.proche, p.trouve = net.ReadUInt(2), net.ReadUInt(2)
	for k = 1, net.ReadUInt(3) do
		local E = { x = net.ReadFloat(), z = net.ReadFloat(), t = net.ReadFloat(), pris = net.ReadFloat() }
		if E.pris < 0 then E.pris = nil end
		p.eclats[k] = E
	end
	for i = 0, S.NB - 1 do
		p.partis[i] = net.ReadBool() or nil
		local e = { vu = net.ReadBool(), posee = net.ReadBool(), nee = net.ReadFloat() }
		for _, c in ipairs(CHAMPS) do e[c] = net.ReadFloat() end
		p.loups[i] = e
	end
	return p
end

-- la prise : une boîte invisible sur l'objet à ramasser ; le joueur l'utilise avec sa touche d'usage habituelle
local ENT = { Type = "anim", Base = "base_anim" }
if SERVER then
	function ENT:Initialize()
		self:SetModel("models/hunter/blocks/cube05x05x05.mdl")
		self:SetNoDraw(true)
		self:SetSolid(SOLID_BBOX)
		self:SetCollisionBounds(Vector(-40, -40, 0), Vector(40, 40, 50))
		self:SetCollisionGroup(COLLISION_GROUP_WORLD)
		self:SetUseType(SIMPLE_USE)
	end
	function ENT:Use(qui) EM.utiliser(self, qui) end
else
	function ENT:Draw() end
end
scripted_ents.Register(ENT, "iker_em_prise")
