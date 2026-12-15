-- Partagé : activation des coques de collision PAR RAYON autour des joueurs (15/12).
-- Mesure d'Adrien : le temps d'image double avec le nombre de coques proches et les pics > 40 ms disparaissent en noclip.
-- Règle (identique côté serveur et côté client, qui lit les mêmes entités et le même convar répliqué) :
--   une entité de coques (<= 32 convexes, boîte connue) est SOLIDE si un joueur est à moins de R u de sa boîte ;
--   elle devient non solide au-delà de 1,36 R (hystérésis : 1100 -> active à 1100, désactive à 1500).
--   Activer est immédiat et sans limite ; désactiver est étalé (12 entités au plus par passe de 4 Hz).
-- Joueur qui saute de plus de 250 u d'un coup (sceau4b_tp, réapparition, noclip rapide) : les entités autour de
-- l'arrivée sont activées DANS SetupMove, avant que le mouvement ne soit calculé.
-- sceau4b_coques_rayon 0 = tout solide en permanence (comportement d'avant).
-- 15/12 (lévitation / props) : désactivation différée de 2 s, jamais sous les pieds, props et NPC activent aussi (serveur) : voir les gardes plus bas.
local CLASSE = SCEAU4B.CLASSE
local cv = CreateConVar("sceau4b_coques_rayon", "1100", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY),
	"Rayon (u) d'activation des coques de collision autour des joueurs ; 0 = toutes solides en permanence", 0, 6000)
local RATIO_OFF = 1500 / 1100
local DESACT_MAX = 12
local SAUT2 = 250 * 250
local PERIODE = 0.25

local liste, prochain = {}, 0
local ST = { act = 0, desact = 0, sauts = 0, passes = 0, ms = 0, pire = 0 }
SCEAU4B.coquesStats = ST

local function repertorier()
	local t = CurTime()
	if t < prochain then return end
	prochain = t + 2
	liste = ents.FindByClass(CLASSE)
end

-- boîte monde de l'entité (nombres seuls), nombre de coques de son lot ; recalculée si l'entité a bougé
local function bornes(e)
	local b = e.sc_b
	local p = e:GetPos()
	if b and b[7] == p.x and b[8] == p.y and b[9] == p.z then return b end
	if not e.batie then return nil end
	local mn, mx = e:GetCollisionBounds()
	local l = SCEAU4B.coques()[e:GetMorceau()]
	local n = l and math.max(0, math.min(#l - e:GetDebut() + 1, SCEAU4B.PAR_ENTITE)) or 0
	b = { p.x + mn.x, p.y + mn.y, p.z + mn.z, p.x + mx.x, p.y + mx.y, p.z + mx.z, p.x, p.y, p.z, n }
	e.sc_b = b
	return b
end

local function distCarre(b, x, y, z)
	local dx = math.max(b[1] - x, x - b[4], 0)
	local dy = math.max(b[2] - y, y - b[5], 0)
	local dz = math.max(b[3] - z, z - b[6], 0)
	return dx * dx + dy * dy + dz * dz
end

-- vérité = le drapeau réel de l'entité (le serveur peut réécrire celui du client : la passe suivante le corrige)
local function nonSolide(e) return bit.band(e:GetSolidFlags(), FSOLID_NOT_SOLID) ~= 0 end

local function activer(e)
	e:SetNotSolid(false)
	ST.act = ST.act + 1
end

local function desactiver(e)
	e:SetNotSolid(true)
	ST.desact = ST.desact + 1
end

-- active tout ce qui est à moins de r u de (x, y, z), sans condition de joueur (arrivées, traces du décor)
function SCEAU4B.coquesActiverPres(x, y, z, r)
	repertorier()
	local r2 = r * r
	for _, e in ipairs(liste) do
		if IsValid(e) and not e.retrait and nonSolide(e) then
			local b = bornes(e)
			if b and distCarre(b, x, y, z) < r2 then activer(e) end
		end
	end
end

local function joueurs()
	if SERVER then return player.GetAll() end
	local p = LocalPlayer()
	return IsValid(p) and { p } or {}
end

-- GARDES contre la désynchro client / serveur (15/12, lévitation vue en multi sur la scène 1) :
--   * la désactivation n'a lieu qu'après DELAI_OFF s d'éloignement continu (jamais sur un passage rapide) ;
--   * une cellule à moins de GARDE u d'un joueur n'est JAMAIS désactivée, quel que soit le rayon réglé ;
--   * le rayon d'activation ne descend jamais sous RAYON_MIN (même si le MJ règle sceau4b_coques_rayon plus bas, sauf 0 = tout solide).
local DELAI_OFF = 2
local GARDE2 = 400 * 400
local RAYON_MIN = 700

-- PROPS (serveur seulement) : une entité physique non statique (prop_physics, NPC, véhicule) rend solides les cellules à moins de
-- RAYON_PROP u (+ vitesse x 0,3 s) ; elles ne redeviennent non solides qu'à 1,5 x ce rayon. Sans cela, un prop posé ou lancé loin
-- de tout joueur traversait le sol (cellules non solides) -- cause des « props qui traversent » en multi sur la scène 1.
local RAYON_PROP = 600
local cvProps = CreateConVar("sceau4b_coques_props", "1", bit.bor(FCVAR_ARCHIVE, FCVAR_NOTIFY),
	"1 = les props, NPC et véhicules rendent solides les coques proches (serveur) ; 0 = seulement les joueurs", 0, 1)
-- règle des props : le test (sv_tests) la force par SCEAU4B.testProps (nil = convar) ; jamais de SetInt sur un convar natif/archivé
local function propsActif()
	if SCEAU4B.testProps ~= nil then return SCEAU4B.testProps end
	return cvProps:GetBool()
end
local CLASSES_MOBILES = { "prop_physics", "prop_physics_multiplayer", "prop_ragdoll", "prop_vehicle_jeep", "prop_vehicle_airboat", "prop_vehicle_prisoner_pod" }
local function estMobile(e)
	if not IsValid(e) or e:GetClass() == CLASSE then return false end
	local c = e:GetClass()
	if string.sub(c, 1, 4) == "npc_" or string.sub(c, 1, 8) == "prop_veh" or c == "prop_physics" or c == "prop_physics_multiplayer" or c == "prop_ragdoll" or c == "sent_ball" then return true end
	return false
end
SCEAU4B.coquesEstMobile = estMobile

local function mobiles()
	local liste = {}
	for _, c in ipairs(CLASSES_MOBILES) do
		for _, e in ipairs(ents.FindByClass(c)) do liste[#liste + 1] = e end
	end
	for _, e in ipairs(ents.FindByClass("npc_*")) do liste[#liste + 1] = e end
	return liste
end

-- test : 'sceau4b_props_test' coupe l'effet des joueurs (SCEAU4B.coquesTestSansJoueurs) pour voir ce que feraient les seules règles de props
local function maj()
	local etat = SCEAU4B.etat
	if not (etat and etat.pose) then return end
	local ps = joueurs()
	local test = SERVER and SCEAU4B.coquesTestSansJoueurs
	local ms = (SERVER and propsActif()) and mobiles() or {}
	if test then ps = player.GetAll() end
	if #ps == 0 and #ms == 0 and not test then return end
	local t0 = SysTime()
	repertorier()
	local R = cv:GetFloat()
	if R > 0 then R = math.max(R, RAYON_MIN) end
	local on2 = R * R
	local off2 = on2 * RATIO_OFF * RATIO_OFF
	-- test des props : les joueurs ne comptent QUE par leur garde (450 u), jamais par le rayon complet,
	-- mais le sol sous eux ne devient JAMAIS non solide (cause du « props_test me fait passer dans le sol »)
	if test then on2, off2 = 450 * 450, 520 * 520 end
	local pon2 = RAYON_PROP * RAYON_PROP
	local poff2 = pon2 * RATIO_OFF * RATIO_OFF
	local pts = {}
	for _, e in ipairs(ms) do
		local o, v = e:GetPos(), e:GetVelocity()
		local marge = v:Length() * 0.3
		pts[#pts + 1] = { o.x, o.y, o.z, (RAYON_PROP + marge) ^ 2, ((RAYON_PROP + marge) * RATIO_OFF) ^ 2 }
	end
	local t, desact = CurTime(), 0
	for _, e in ipairs(liste) do
		if IsValid(e) and not e.retrait then
			local b = bornes(e)
			if b then
				local inactive = nonSolide(e)
				if R <= 0 then
					if inactive then activer(e) end
				else
					local m, veut_on, garde = 1e18, false, false
					for _, p in ipairs(ps) do
						local o = p:GetPos()
						local d = distCarre(b, o.x, o.y, o.z)
						if d < m then m = d end
					end
					veut_on = m < on2
					garde = m < off2
					for i = 1, #pts do
						local q = pts[i]
						local d = distCarre(b, q[1], q[2], q[3])
						if d < q[4] then veut_on = true end
						if d < q[5] then garde = true end
					end
					if inactive then
						if veut_on then activer(e) end
						e.sc_hors = nil
					elseif garde then
						e.sc_hors = nil           -- encore près : on repart de zéro
					else
						e.sc_hors = e.sc_hors or t
						if t - e.sc_hors >= DELAI_OFF and m > GARDE2 and desact < DESACT_MAX then
							desactiver(e)
							desact = desact + 1
							e.sc_hors = nil
						end
					end
				end
			end
		end
	end
	for _, p in ipairs(ps) do
		local o = p:GetPos()
		p.sc_lx, p.sc_ly, p.sc_lz = o.x, o.y, o.z
	end
	local d = (SysTime() - t0) * 1000
	ST.passes, ST.ms, ST.pire = ST.passes + 1, ST.ms + d, math.max(ST.pire, d)
end
timer.Create("sceau4b_coques_act", PERIODE, 0, maj)

-- un prop qui apparaît (ou est lancé) : activation IMMEDIATE autour de lui, sans attendre la passe à 4 Hz
if SERVER then
	hook.Add("OnEntityCreated", "sceau4b_coques_props", function(e)
		timer.Simple(0, function()
			if not IsValid(e) or not propsActif() or not estMobile(e) or not (SCEAU4B.etat and SCEAU4B.etat.pose) then return end
			local p = e:GetPos()
			SCEAU4B.coquesActiverPres(p.x, p.y, p.z, RAYON_PROP)
		end)
	end)
end

-- saut de position : activer l'arrivée AVANT le mouvement (prédiction client comprise)
hook.Add("SetupMove", "sceau4b_coques_saut", function(ply)
	local etat = SCEAU4B.etat
	if not (etat and etat.pose) then return end
	if CLIENT and ply ~= LocalPlayer() then return end
	local p = ply:GetPos()
	local lx = ply.sc_lx
	if lx then
		local dx, dy, dz = p.x - lx, p.y - ply.sc_ly, p.z - ply.sc_lz
		if dx * dx + dy * dy + dz * dz < SAUT2 then return end
	end
	ply.sc_lx, ply.sc_ly, ply.sc_lz = p.x, p.y, p.z
	ST.sauts = ST.sauts + 1
	local R = cv:GetFloat()
	if R > 0 then SCEAU4B.coquesActiverPres(p.x, p.y, p.z, math.max(R, RAYON_MIN)) end
end)

-- diagnostic : entités actives / inactives, coques solides
local function diag()
	repertorier()
	local act, inact, hs, ht = 0, 0, 0, 0
	for _, e in ipairs(liste) do
		if IsValid(e) then
			local b = bornes(e)
			local n = b and b[10] or 0
			ht = ht + n
			if nonSolide(e) then inact = inact + 1 else act, hs = act + 1, hs + n end
		end
	end
	return string.format("[sceau4b] %s : rayon %.0f u (0 = tout solide) ; cellules (entités de <= %d coques) solides %d, inactives %d ; coques solides %d sur %d ; activations %d, désactivations %d, sauts %d ; passe 4 Hz : %.3f ms moy., %.3f ms pire",
		SERVER and "serveur" or "client", cv:GetFloat(), SCEAU4B.PAR_ENTITE, act, inact, hs, ht, ST.act, ST.desact, ST.sauts,
		ST.ms / math.max(ST.passes, 1), ST.pire)
end
function SCEAU4B.coquesDiag() return diag() end

if CLIENT then
	concommand.Add("sceau4b_coques_actives", function()
		print(diag())
		RunConsoleCommand("sceau4b_coques_actives_sv")
	end)
else
	concommand.Add("sceau4b_coques_actives_sv", function(p)
		if IsValid(p) and not SCEAU4B.autorise(p) then return end
		print(diag())
	end)
end
