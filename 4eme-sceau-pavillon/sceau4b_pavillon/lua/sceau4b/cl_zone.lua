-- Confinement (mécanique de la scène 1, sceau4 : cl_decor.lua `dedans(EyePos())`) : on ne saute que le DESSIN et les sons.
-- Le décor (IMesh), la pose et les chargements ne dépendent JAMAIS de la zone : ils restent en mémoire tout le temps.
--  * SCEAU4B.zoneDistance(pos) : distance (u) de pos à la boîte, 0 dedans. Sans mémoire, sans minuteur.
--  * SCEAU4B.zoneMaj(pos)      : met à jour SCEAU4B.zoneF (volume 0..1, fondu sur MARGE u) et SCEAU4B.dedans
--                                (dessin permis : entre à MARGE u, sort à SORTIE u = hystérésis, aucun clignotement).
--  * SCEAU4B.hookZone(evt, nom, fn) : hook.Add dont la fonction ne tourne que si dedans ; la zone est recalculée À CHAQUE appel
--    avec la position de la caméra du rendu en cours (EyePos() dans un hook de dessin, comme la scène 1), donc un retour dans
--    la boîte se voit dès l'image suivante, sans rien reconstruire.
--  * hors rendu (Think) : la position du joueur, jamais l'œil d'un RenderView (photos du banc, miroirs).
-- sceau4b_zone : diagnostic ; sceau4b_zone 0/1 : interrupteur d'urgence (client + filtre serveur des ondes/voix).
local cv = CreateClientConVar("sceau4b_zone_actif", "1", true, false, "Confinement de la scène à sa boîte (0 = tout visible partout)", 0, 1)
local MARGE, SORTIE = 300, 450
SCEAU4B.zoneF, SCEAU4B.dedans = SCEAU4B.zoneF or 0, SCEAU4B.dedans or false
local derniere = { d = -1, appels = 0, refuses = 0 }

function SCEAU4B.zoneDistance(pos)
	local e = SCEAU4B.etat
	if not e or not e.pose or not e.origine then return math.huge end
	local B, p = SCEAU4B.BOITE, pos - e.origine
	local dx = math.max(B.x0 - p.x, 0, p.x - B.x1)
	local dy = math.max(B.y0 - p.y, 0, p.y - B.y1)
	local dz = math.max(B.bas - p.z, 0, p.z - B.haut)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local cvDebug = CreateClientConVar("sceau4b_zone_debug", "0", false, false, "Imprime les transitions dedans/dehors (1 message max / 2 s)", 0, 1)
cvars.AddChangeCallback("sceau4b_zone_actif", function() SCEAU4B.zoneImage = nil end, "sceau4b_zone_cache")
local dernierMsg = 0
-- Position du JOUEUR (jamais la caméra du rendu en cours : reflets, ciel 3D, RenderView donnent des yeux décalés).
-- Calculé une seule fois par image (FrameNumber) ; `pos` est ignoré, gardé pour compatibilité des appelants.
function SCEAU4B.zoneMaj()
	local f = FrameNumber()
	if SCEAU4B.zoneImage == f then return SCEAU4B.dedans end
	SCEAU4B.zoneImage = f
	local p = LocalPlayer()
	if not IsValid(p) then return SCEAU4B.dedans end
	local d = cv:GetBool() and SCEAU4B.zoneDistance(p:EyePos()) or 0
	local avant = SCEAU4B.dedans
	if d <= MARGE then SCEAU4B.dedans = true elseif d > SORTIE then SCEAU4B.dedans = false end
	SCEAU4B.zoneF = math.Clamp(1 - d / MARGE, 0, 1)
	derniere.d = d
	if avant ~= SCEAU4B.dedans and cvDebug:GetBool() and not SCEAU4B.photo and RealTime() - dernierMsg > 2 then
		dernierMsg = RealTime()
		print(string.format("[sceau4b] zone : %s (distance %.0f u)", SCEAU4B.dedans and "DEDANS, le décor se redessine" or "dehors, dessin coupé", d))
	end
	return SCEAU4B.dedans
end

hook.Add("Think", "sceau4b_zone", function()
	SCEAU4B.zoneMaj()
end)

function SCEAU4B.hookZone(evt, nom, fn)
	local module = SCEAU4B.moduleDe(nom)
	hook.Add(evt, nom, function(...)
		derniere.appels = derniere.appels + 1
		local pe, px = SCEAU4B.pe, SCEAU4B.px
		pe("zone")
		local dedans = SCEAU4B.zoneMaj()
		px()
		if not dedans then
			derniere.refuses = derniere.refuses + 1
			return
		end
		pe(module)
		local r = fn(...)
		px()
		return r
	end)
end

concommand.Add("sceau4b_zone", function(_, _, args)
	local a = args[1]
	if a == "0" or a == "1" then
		cv:SetInt(tonumber(a))
		RunConsoleCommand("sceau4b_zone_sv", a)            -- filtre serveur (MJ seulement)
		print("[sceau4b] confinement " .. (a == "1" and "ACTIF" or "COUPÉ (tout visible partout)"))
		return
	end
	local e = SCEAU4B.etat
	local construits, dessines, charge = 0, 0, 0
	if SCEAU4B.decorStat then construits, dessines, charge = SCEAU4B.decorStat() end
	local oeil = IsValid(LocalPlayer()) and SCEAU4B.zoneDistance(LocalPlayer():EyePos()) or -1
	print(string.format("[sceau4b] zone : %s | facteur %.2f | distance du joueur à la boîte %s u | confinement %s | posé %s",
		SCEAU4B.dedans and "DEDANS" or "dehors", SCEAU4B.zoneF, oeil == math.huge and "?" or string.format("%.0f", oeil),
		cv:GetBool() and "actif" or "coupé", tostring(e and e.pose)))
	print(string.format("[sceau4b] décor : %d maillages construits en mémoire (chargé %d%%), %d dessinés à la dernière image ; hooks de zone : %d appels, %d refusés (dehors)",
		construits, charge * 100, dessines, derniere.appels, derniere.refuses))
	if SCEAU4B.dedans and construits > 0 and dessines == 0 then
		print("[sceau4b] ATTENTION : dedans, décor construit, mais 0 dessiné (voir sceau4b_diag)")
	end
	derniere.appels, derniere.refuses = 0, 0
end)
