-- Liberación de Varen : le décor dessiné rendu solide (dune P2, sable du bord et rochers P1). Commun, 0 prop.
-- 6 entités fixes « varen_dune » (une par bande : le moteur écarte les autres par leur boîte) avec une coque sur mesure ;
-- le dessin est fait par varen_p2_dune.lua.
-- Le serveur la pose quand le build (plaque repère) est collé et la retire avec lui. Aucun hook périodique côté serveur.
-- Console (MJ) : varen_dune_solide <0|1>

local F = VarenP2.forme
local CLASSE = "varen_dune"
local COLONNES, RANGS_AV, RANGS_AR = 44, 11, 4
local BANDES = 6
local PLAT = 2.5                       -- écart au plan sous lequel deux triangles ne font qu'une coque
local PIEDS, PIEDS_MAX = 13, 11        -- la boîte du joueur (32 u) porte par son bord amont : la coque descend avec la pente
local FOND = -24                       -- dessous des prismes, depuis H_BASE : bien sous le sable
local SEUIL = 4                        -- une maille entièrement plus basse reste sous le sable : pas de coque

-- prismes triangulaires (convexes par construction) qui suivent la surface
local function coques()
	local function s(j)
		if j <= RANGS_AV then return -1 + j / RANGS_AV end
		return (j - RANGS_AV) / RANGS_AR
	end
	local n = {}
	for i = 0, COLONNES do
		local x = Lerp(i / COLONNES, F.XMIN, F.XMAX)
		n[i] = {}
		for j = 0, RANGS_AV + RANGS_AR do
			local px, py, z = F.point(x, s(j))
			local pente = 0
			local ici = F.surface(px, py)
			if ici then
				local dx = ((F.surface(px + 12, py) or ici) - (F.surface(px - 12, py) or ici)) / 24
				local dy = ((F.surface(px, py + 12) or ici) - (F.surface(px, py - 12) or ici)) / 24
				pente = math.max(math.abs(dx), math.abs(dy))
			end
			n[i][j] = Vector(px, py, F.H_BASE + z - math.min(PIEDS_MAX, PIEDS * pente))
		end
	end
	local bandes, liste = {}, nil
	for k = 1, BANDES do bandes[k] = {} end
	local function prisme(a, b, c)
		if math.max(a.z, b.z, c.z) < F.H_BASE + SEUIL then return end
		local bas = F.H_BASE + FOND
		liste[#liste + 1] = { a, b, c, Vector(a.x, a.y, bas), Vector(b.x, b.y, bas), Vector(c.x, c.y, bas) }
	end
	local function quatre(a, b, c, d)
		if math.max(a.z, b.z, c.z, d.z) < F.H_BASE + SEUIL then return end
		local bas = F.H_BASE + FOND
		liste[#liste + 1] = { a, b, c, d, Vector(a.x, a.y, bas), Vector(b.x, b.y, bas), Vector(c.x, c.y, bas), Vector(d.x, d.y, bas) }
	end
	for i = 0, COLONNES - 1 do
		liste = bandes[math.floor(i * BANDES / COLONNES) + 1]
		for j = 0, RANGS_AV + RANGS_AR - 1 do
			local a, b, c, d = n[i][j], n[i + 1][j], n[i + 1][j + 1], n[i][j + 1]
			-- quadrilatère presque plan : une seule coque à 8 sommets
			local normale = (c - a):Cross(d - b):GetNormalized()
			if math.abs(normale:Dot(b - a)) < PLAT then quatre(a, b, c, d) else prisme(a, b, c) prisme(a, c, d) end
		end
	end
	return bandes
end

-- sable du bord et rochers : relevés sur le dessin (varen_p1_collision.lua), rangés par pavés
local PAVE = 640
local function decor(bandes)
	local D = VarenP1Collision
	if not D then print("[varen_dune] collision du décor absente : dune seule") return bandes end
	local paves, ordre = {}, {}
	local function ranger(x, y, coque)
		local cle = math.floor(x / PAVE) * 1000 + math.floor(y / PAVE)
		if not paves[cle] then paves[cle] = {} ordre[#ordre + 1] = cle end
		paves[cle][#paves[cle] + 1] = coque
	end
	local z = {}
	for w in string.gmatch(D.hauteurs, "%S+") do z[#z + 1] = tonumber(w) end
	local function sommet(i, j)
		local h = z[j * (D.nx + 1) + i + 1]
		-- la boîte du joueur porte par son bord amont : la coque descend avec la pente, comme sur la dune
		local function voisin(a, b)
			local v = z[math.Clamp(b, 0, D.ny) * (D.nx + 1) + math.Clamp(a, 0, D.nx) + 1]
			return v < -50 and h or v
		end
		local pente = math.max(math.abs(voisin(i + 1, j) - voisin(i - 1, j)), math.abs(voisin(i, j + 1) - voisin(i, j - 1))) / (2 * D.pas)
		return Vector(D.x0 + i * D.pas, D.y0 + j * D.pas, h < -50 and -99 or h - math.min(PIEDS_MAX, PIEDS * pente)), h
	end
	local BAS, UTILE = FOND, 5.5                     -- sous 5,5 u, les pieds s'enfoncent à peine : pas de coque
	local function colonne(pts, cx, cy)
		local coque = {}
		for _, v in ipairs(pts) do coque[#coque + 1] = v end
		for _, v in ipairs(pts) do coque[#coque + 1] = Vector(v.x, v.y, BAS) end
		ranger(cx, cy, coque)
	end
	local function prisme(a, b, c)
		if a.z < -50 or b.z < -50 or c.z < -50 or math.max(a.z, b.z, c.z) < UTILE then return end
		colonne({ a, b, c }, (a.x + b.x + c.x) / 3, (a.y + b.y + c.y) / 3)
	end
	for i = 0, D.nx - 1 do
		for j = 0, D.ny - 1 do
			local a, b, c, d = sommet(i, j), sommet(i + 1, j), sommet(i + 1, j + 1), sommet(i, j + 1)
			local dedans = math.min(a.z, b.z, c.z, d.z) > -50
			if dedans and math.abs((c - a):Cross(d - b):GetNormalized():Dot(b - a)) < PLAT then
				if math.max(a.z, b.z, c.z, d.z) >= UTILE then colonne({ a, b, c, d }, (a.x + c.x) / 2, (a.y + c.y) / 2) end
			else
				prisme(a, b, c)
				prisme(a, c, d)
			end
		end
	end
	for _, texte in ipairs(D.rocs) do
		local coque, sx, sy = {}, 0, 0
		for x, y, hz in string.gmatch(texte, "([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)") do
			local v = Vector(tonumber(x), tonumber(y), tonumber(hz))
			coque[#coque + 1], sx, sy = v, sx + v.x, sy + v.y
		end
		ranger(sx / #coque, sy / #coque, coque)
	end
	table.sort(ordre)                                 -- même ordre au serveur et chez les clients
	for _, cle in ipairs(ordre) do bandes[#bandes + 1] = paves[cle] end
	return bandes
end
local COQUES = nil                     -- calculées une fois par côté
local function toutes()
	COQUES = COQUES or decor(coques())
	return COQUES
end

local ENT = { Type = "anim", Base = "base_anim", PrintName = "Dune de Varen", Spawnable = false, AdminOnly = true }
ENT.PhysgunDisabled = true

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "Bande")
end

function ENT:Batir()                    -- la coque de sa bande, une fois que le numéro est connu
	local bande = self:GetBande()
	if self.batie or bande < 1 then return end
	self.batie = true
	local debut = SysTime()
	local COQUES = toutes()
	if SERVER then
		self:SetModel("models/hunter/plates/plate025x025.mdl")
		self:DrawShadow(false)
	end
	self:PhysicsInitMultiConvex(COQUES[bande])
	local mini, maxi = Vector(1e9, 1e9, 1e9), Vector(-1e9, -1e9, -1e9)
	for _, coque in ipairs(COQUES[bande]) do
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
		phys:SetMaterial("sand")       -- bruits de pas sur le sable
	end
	if CLIENT then self:SetRenderBounds(mini, maxi) end
	if not IsValid(phys) then print("[varen_dune] morceau " .. bande .. " SANS physique") end
	if bande == #COQUES then
		print(string.format("[varen_dune] coques %s prêtes (dernier morceau %.0f ms)", SERVER and "serveur" or "client", (SysTime() - debut) * 1000))
	end
end
ENT.Initialize = function(self) self:Batir() end

if SERVER then
	function ENT:UpdateTransmitState() return TRANSMIT_ALWAYS end
else
	function ENT:Draw() end            -- invisible : la surface est dessinée par varen_p2_dune.lua
	function ENT:Think()               -- la coque du client reste à la place de l'entité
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
hook.Add("PhysgunPickup", "varen_dune", intouchable)
hook.Add("GravGunPickupAllowed", "varen_dune", intouchable)
hook.Add("CanProperty", "varen_dune", function(p, _, e) return intouchable(p, e) end)
hook.Add("CanTool", "varen_dune", function(_, tr) if tr then return intouchable(nil, tr.Entity) end end)

-- ---------- bruits de pas ----------
-- Les plaques du dupe sonnent comme du carrelage (bruit de prop). Dans la scène, les pas sonnent la pierre sur la
-- grande dalle et le sable partout ailleurs. Même règle au serveur et chez le joueur, d'après sa place dans la scène.
local PAS_SABLE = { "player/footsteps/sand1.wav", "player/footsteps/sand2.wav", "player/footsteps/sand3.wav", "player/footsteps/sand4.wav" }
local PAS_PIERRE = { "player/footsteps/concrete1.wav", "player/footsteps/concrete2.wav", "player/footsteps/concrete3.wav",
	"player/footsteps/concrete4.wav" }
local DEMI_X, DEMI_Y = 949, 1898                     -- la grande dalle
local repereSon, prochain = nil, 0
local function repereDesPas()                         -- les coques sont posées à la place et à l'orientation de la dalle
	if IsValid(repereSon) then return repereSon end
	if CurTime() < prochain then return nil end
	prochain = CurTime() + 1
	repereSon = ents.FindByClass(CLASSE)[1]
	return repereSon
end
hook.Add("PlayerFootstep", "varen_dune_pas", function(ply, pos, _, _, volume, filtre)
	local r = repereDesPas()
	if not r then return end
	local l = r:WorldToLocal(pos)
	if math.abs(l.x) > 3920 or math.abs(l.y) > 3960 or l.z < -200 or l.z > 1900 then return end
	local sous = ply:GetGroundEntity()                    -- debout sur une colonne ou un bloc : la pierre
	local classe = IsValid(sous) and sous:GetClass()
	local pierre = classe == "varen_ruine" or classe == "varen_roche"
	local liste = (pierre or math.abs(l.x) <= DEMI_X and math.abs(l.y) <= DEMI_Y and l.z < 30) and PAS_PIERRE or PAS_SABLE
	ply:EmitSound(liste[math.random(#liste)], 70, 100, math.Clamp(volume, 0, 1), CHAN_BODY, 0, 0, SERVER and filtre or nil)
	return true
end)

if not SERVER then return end

local voulue = true

local function retirer(repere)
	for _, d in ipairs(repere.varenDunes or {}) do
		if IsValid(d) then d:Remove() end
	end
	repere.varenDunes = nil
end
local function enPlace(repere)
	local liste = repere.varenDunes
	if not liste or #liste ~= #toutes() then return false end
	for _, d in ipairs(liste) do
		if not IsValid(d) or d:GetPos():DistToSqr(repere:GetPos()) >= 1 or d:GetAngles() ~= repere:GetAngles() then return false end
	end
	return true
end
local function poser(repere)
	if enPlace(repere) then return end
	retirer(repere)
	repere.varenDunes = {}
	for bande = 1, #toutes() do
		local d = ents.Create(CLASSE)
		if not IsValid(d) then print("[varen_dune] création impossible") return end
		d:SetPos(repere:GetPos())
		d:SetAngles(repere:GetAngles())
		d:SetBande(bande)
		d:Spawn()
		d:Batir()
		repere.varenDunes[bande] = d
	end
	repere:CallOnRemove("varen_dune", retirer)
	local total = 0
	for _, b in ipairs(toutes()) do total = total + #b end
	print(string.format("[varen_dune] décor solide posé sur le repère %d : %d entités, %d coques", repere:EntIndex(), #toutes(), total))
end
local function accorder()              -- une dune par build présent
	for _, e in ipairs(ents.FindByClass("prop_physics")) do
		if F.estRepere(e) then
			if voulue then poser(e) else retirer(e) end
		end
	end
end
VarenP2.accorder = accorder

-- la teinte du repère est appliquée après sa création : on regarde 2 s après le dernier prop créé
local function bientot() timer.Create("varen_dune_accorder", 2, 1, accorder) end
hook.Add("OnEntityCreated", "varen_dune_collage", function(e)
	if IsValid(e) and e:GetClass() == "prop_physics" then bientot() end
end)
bientot()

concommand.Add("varen_dune_solide", function(p, _, args)
	if IsValid(p) and not (VAREN.ADMINS and p:IsAdmin()) and not VAREN.AUTORISES[p:SteamID()] and not VAREN.AUTORISES[p:SteamID64() or ""] then
		p:PrintMessage(HUD_PRINTCONSOLE, "[varen] réservé au MJ\n")
		return
	end
	local n = tonumber(args[1] or "")
	if n ~= 0 and n ~= 1 then print("varen_dune_solide <0|1>") return end
	voulue = n == 1
	accorder()
end)
