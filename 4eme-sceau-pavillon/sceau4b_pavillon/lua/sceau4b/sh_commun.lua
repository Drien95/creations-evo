-- Partagé : lecture des coques, entité de collision invisible, hauteur de marche, boîte, diagnostic.
local CLASSE = "sceau4b_coques"
SCEAU4B.CLASSE = CLASSE
-- Coupures du banc sceau4b_bench (client) : coupe.<module> = true coupe le module ; jamais mises hors du banc.
SCEAU4B.coupe = SCEAU4B.coupe or {}
SCEAU4B.PAR_ENTITE = 32          -- coques par entité physique
SCEAU4B.PAS_MARCHE = 18          -- marches de la scène : 18 u au plus, aucun saut obligatoire

function SCEAU4B.lire(nom)
	local brut = file.Read("data_static/sceau4b/" .. nom .. ".dat", "GAME")
	brut = brut and util.Decompress(brut)
	if not brut then print("[sceau4b] donnée absente ou abîmée : " .. nom) end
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
SCEAU4B.u16, SCEAU4B.i16 = u16, i16

-- la chambre secrète est optionnelle : posée seulement si le MJ met sceau4b_chambre 1 avant la pose
function SCEAU4B.retenu(m)
	return SCEAU4B.etat.chambre == true or string.sub(m.piece, 1, 7) ~= "chambre"
end

local coques
function SCEAU4B.coques()
	if coques then return coques end
	local s = SCEAU4B.lire("coques")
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
		-- les anneaux bougent et éclatent : aucune collision
		if string.sub(nom, 1, 13) == "anneau_pylone" then
			local garde = {}
			for _, pts in ipairs(liste) do
				local c = Vector()
				for _, v in ipairs(pts) do c:Add(v) end
				c:Div(#pts)
				if not SCEAU4B.estAnneau(c.x, c.y, c.z) then garde[#garde + 1] = pts end
			end
			liste = garde
		end
		coques[nom] = liste
	end
	return coques
end

SCEAU4B.BOITE = { x0 = -3954, x1 = 3954, y0 = -4204, y1 = 3704, bas = -354, haut = 1528 }

-- joueur (position relative au repère) dans la boîte élargie de `marge` u (le confinement des effets, côté serveur et client)
function SCEAU4B.dansBoite(o, marge)
	local B = SCEAU4B.BOITE
	return o.x > B.x0 - marge and o.x < B.x1 + marge and o.y > B.y0 - marge and o.y < B.y1 + marge
		and o.z > B.bas - marge and o.z < B.haut + marge
end

-- (x, y, z) relatifs au repère : dans la boîte, marge de 16 u (nombres seuls : ce test tourne pour CHAQUE joueur à CHAQUE tick)
local function dansBoiteXYZ(x, y, z)
	local B = SCEAU4B.BOITE
	return x > B.x0 - 16 and x < B.x1 + 16 and y > B.y0 - 16 and y < B.y1 + 16 and z > B.bas - 40 and z < B.haut + 100
end

-- aucune marche ne demande un saut. Posée dans SetupMove, des DEUX côtés : changée par le serveur seul,
-- la prédiction du client garde une autre valeur et le joueur se voit flotter (leçon du sceau 4).
-- Coût par joueur : un GetPos (pas de Vector créé), 6 comparaisons ; rien du tout tant que la scène n'est pas posée.
local function pasMarche(ply)
	local e = SCEAU4B.etat
	if not e or not e.pose or not e.origine then
		if ply.sceau4b_pas then
			ply:SetStepSize(ply.sceau4b_pas)
			ply.sceau4b_pas = nil
		end
		return
	end
	local o, p = e.origine, ply:GetPos()
	local ici = ply:GetMoveType() ~= MOVETYPE_NOCLIP and dansBoiteXYZ(p.x - o.x, p.y - o.y, p.z - o.z)
	if ici then
		if not ply.sceau4b_pas then ply.sceau4b_pas = ply:GetStepSize() end
		if ply:GetStepSize() ~= SCEAU4B.PAS_MARCHE then ply:SetStepSize(SCEAU4B.PAS_MARCHE) end
	elseif ply.sceau4b_pas then
		ply:SetStepSize(ply.sceau4b_pas)
		ply.sceau4b_pas = nil
	end
end

-- Mesure (sceau4b_pics seulement) : temps passé dans NOS hooks de mouvement, par realm. Hors mesure : un test de booléen.
local MV = { setup = 0, finish = 0, nS = 0, nF = 0, pireS = 0, pireF = 0 }
SCEAU4B.mv = MV
function SCEAU4B.mvRaz() for k in pairs(MV) do MV[k] = 0 end end
hook.Add("SetupMove", "sceau4b_pas", function(ply)
	if not SCEAU4B.mesureMv then return pasMarche(ply) end
	local t = SysTime()
	pasMarche(ply)
	local d = SysTime() - t
	MV.setup, MV.nS, MV.pireS = MV.setup + d, MV.nS + 1, math.max(MV.pireS, d)
end)

local ENT = { Type = "anim", Base = "base_anim", PrintName = "Coques sceau 4b", Spawnable = false, AdminOnly = true }
ENT.PhysgunDisabled = true

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "Morceau")
	self:NetworkVar("Int", 0, "Debut")
end

function ENT:Batir()
	if self.batie then return end
	local liste = SCEAU4B.coques()[self:GetMorceau()]
	if not liste or self:GetDebut() < 1 then return end
	self.batie = true
	local lot = {}
	local mini, maxi = Vector(1e9, 1e9, 1e9), Vector(-1e9, -1e9, -1e9)
	for k = self:GetDebut(), math.min(#liste, self:GetDebut() + SCEAU4B.PAR_ENTITE - 1) do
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
		print("[sceau4b] sans physique : " .. self:GetMorceau() .. " " .. self:GetDebut())
	end
	self:SetCollisionBounds(mini, maxi)
	-- figer à la création ne suffit pas : la physique dérive et bascule, les objets traversent le sol
	-- (les traces et les joueurs ne le voient pas). Vu le 15/12 : la remettre en place au tick suivant.
	timer.Simple(0.1, function() if IsValid(self) then self:Figer() end end)
end

function ENT:Figer()
	local phys = self:GetPhysicsObject()
	if not IsValid(phys) then return end
	phys:EnableMotion(true)
	phys:SetPos(self:GetPos(), true)
	phys:SetAngles(angle_zero)
	phys:EnableMotion(false)
end

function ENT:Initialize()
	if SERVER then
		self:SetModel("models/hunter/plates/plate025x025.mdl")
		self:DrawShadow(false)
	else
		self:SetRenderBounds(Vector(-1, -1, -1), Vector(1, 1, 1))
		self:SetNoDraw(true)          -- Draw est vide : l'entité sort de la liste de rendu (212 entités en moins à trier par image)
		self:DrawShadow(false)
	end
	self:Batir()
end

if SERVER then
	function ENT:UpdateTransmitState() return TRANSMIT_ALWAYS end
	function ENT:Think()
		local phys = self:GetPhysicsObject()
		if IsValid(phys) and (phys:GetPos():DistToSqr(self:GetPos()) > 0.25 or math.abs(phys:GetAngles().p) + math.abs(phys:GetAngles().r) > 0.1) then self:Figer() end
		self:NextThink(CurTime() + 0.5)
		return true
	end
else
	function ENT:Draw() end
	function ENT:Think()
		self:Batir()
		local phys = self:GetPhysicsObject()
		if IsValid(phys) and phys:GetPos():DistToSqr(self:GetPos()) > 0.25 then self:Figer() end
		self:SetNextClientThink(CurTime() + 0.25)
		return true
	end
end
scripted_ents.Register(ENT, CLASSE)

local function intouchable(e)
	if IsValid(e) and e:GetClass() == CLASSE then return false end
end
hook.Add("PhysgunPickup", CLASSE, function(_, e) return intouchable(e) end)
hook.Add("GravGunPickupAllowed", CLASSE, function(_, e) return intouchable(e) end)
hook.Add("CanProperty", CLASSE, function(_, _, e) return intouchable(e) end)
hook.Add("CanTool", CLASSE, function(_, tr) if tr then return intouchable(tr.Entity) end end)

-- diagnostic : ce que CE realm voit sous les pieds (sceau4b_diag_sol côté client, _sv côté serveur)
function SCEAU4B.diagSol(p)
	local n, sans = 0, 0
	for _, e in ipairs(ents.FindByClass(CLASSE)) do
		n = n + 1
		if not IsValid(e:GetPhysicsObject()) then sans = sans + 1 end
	end
	local tr = util.TraceHull({ start = p:GetPos() + Vector(0, 0, 40), endpos = p:GetPos() - Vector(0, 0, 200),
		mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 72), filter = p, mask = MASK_PLAYERSOLID })
	local o = SCEAU4B.etat and SCEAU4B.etat.origine or Vector()
	return string.format("[sceau4b] %s : %d entités, %d sans physique ; pieds z %.1f, sol z %.1f (%s), pas %d, au sol %s",
		SERVER and "serveur" or "client", n, sans, p:GetPos().z - o.z, tr.HitPos.z - o.z,
		IsValid(tr.Entity) and tr.Entity:GetClass() or "monde", p:GetStepSize(), tostring(p:OnGround()))
end
-- les commandes sceau4b_diag_sol, _suivi et _sv sont dans sh_diag.lua

-- boîte hermétique : l'origine d'un joueur s'arrête au ras des parois (le noclip traverse)
local function boiteMove(ply, mv)
	local e = SCEAU4B.etat
	if not e or not e.pose or ply:GetMoveType() == MOVETYPE_NOCLIP then return end
	local B, o = SCEAU4B.BOITE, e.origine
	local g = ply:GetPos()
	if not dansBoiteXYZ(g.x - o.x, g.y - o.y, g.z - o.z) then return end
	local p, v, touche = mv:GetOrigin() - o, mv:GetVelocity(), false
	if p.x < B.x0 then p.x, v.x, touche = B.x0, 0, true elseif p.x > B.x1 then p.x, v.x, touche = B.x1, 0, true end
	if p.y < B.y0 then p.y, v.y, touche = B.y0, 0, true elseif p.y > B.y1 then p.y, v.y, touche = B.y1, 0, true end
	if p.z > B.haut then p.z, v.z, touche = B.haut, 0, true end
	if touche then
		mv:SetOrigin(o + p)
		mv:SetVelocity(v)
	end
end

hook.Add("FinishMove", "sceau4b_boite", function(ply, mv)
	if not SCEAU4B.mesureMv then return boiteMove(ply, mv) end
	local t = SysTime()
	boiteMove(ply, mv)
	local d = SysTime() - t
	MV.finish, MV.nF, MV.pireF = MV.finish + d, MV.nF + 1, math.max(MV.pireF, d)
end)

-- Nombre de coques de collision (AABB en coordonnées monde) à moins de r u d'un point : grille de 256 u, construite à la demande.
local grille
function SCEAU4B.coquesPres(pos, r)
	local e = SCEAU4B.etat
	if not (e and e.pose and e.origine) then return 0 end
	if not grille or grille.o ~= e.origine then
		grille = { o = e.origine, c = {}, n = 0 }
		for nom, liste in pairs(SCEAU4B.coques()) do
			for _, pts in ipairs(liste) do
				local x0, y0, z0, x1, y1, z1 = 1e9, 1e9, 1e9, -1e9, -1e9, -1e9
				for _, v in ipairs(pts) do
					x0, y0, z0 = math.min(x0, v.x), math.min(y0, v.y), math.min(z0, v.z)
					x1, y1, z1 = math.max(x1, v.x), math.max(y1, v.y), math.max(z1, v.z)
				end
				local box = { x0 + e.origine.x, y0 + e.origine.y, z0 + e.origine.z, x1 + e.origine.x, y1 + e.origine.y, z1 + e.origine.z }
				grille.n = grille.n + 1
				for gx = math.floor(box[1] / 256), math.floor(box[4] / 256) do
					for gy = math.floor(box[2] / 256), math.floor(box[5] / 256) do
						local k = gx * 65536 + gy
						local l = grille.c[k]
						if not l then l = {} grille.c[k] = l end
						l[#l + 1] = box
					end
				end
			end
		end
	end
	local vus, n = {}, 0
	local px, py, pz = pos.x, pos.y, pos.z
	for gx = math.floor((px - r) / 256), math.floor((px + r) / 256) do
		for gy = math.floor((py - r) / 256), math.floor((py + r) / 256) do
			for _, b in ipairs(grille.c[gx * 65536 + gy] or {}) do
				if not vus[b] and b[1] <= px + r and b[4] >= px - r and b[2] <= py + r and b[5] >= py - r and b[3] <= pz + r and b[6] >= pz - r then
					vus[b] = true
					n = n + 1
				end
			end
		end
	end
	return n, grille.n
end

if SERVER then
	-- côté serveur (le solo = serveur d'écoute : même processus, temps d'image partagé) : lancé par sceau4b_pics via la console
	concommand.Add("sceau4b_mouv_sv", function(p, _, args)
		if IsValid(p) and not SCEAU4B.autorise(p) then return end
		if args[1] == "1" then
			SCEAU4B.mvRaz()
			SCEAU4B.mesureMv = true
		else
			SCEAU4B.mesureMv = false
			print(string.format("[sceau4b] SERVEUR : SetupMove %.3f ms/appel moyen (pire %.3f, %d appels) ; FinishMove %.3f ms/appel moyen (pire %.3f, %d appels) ; total %.1f ms sur la mesure",
				MV.setup / math.max(MV.nS, 1) * 1000, MV.pireS * 1000, MV.nS, MV.finish / math.max(MV.nF, 1) * 1000, MV.pireF * 1000, MV.nF, (MV.setup + MV.finish) * 1000))
		end
	end)
end
