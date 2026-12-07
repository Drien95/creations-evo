-- après l'écho de la meute : le temps brisé puis le monde plié. Le serveur décide, les clients dessinent.
--   temps brisé : tout est figé ; E devant chaque loup pour le sauver, chacun tombe en poussière
--   monde plié : fuir le ramène au même point ; le chemin s'ouvre quand il revient vers la poussière
-- Globales : iker_brise, iker_plie, iker_ouvert (instants), iker_poussiere (un bit par loup)
local ATTENTE, LIMITE = 18, 150       -- s au pied du croc avant la brisure ; s au plus avant que le reste tombe seul
local PORTEE, VISEE = 260, 0.9        -- u et cosinus : le loup qu'il touche
local FUITE, RETOUR = 900, 220        -- u de la poussière : trop loin (ramené) ; assez près (ouvert)
local depuis, ancre, boucles

local function plat(v) return Vector(v.x, v.y, 0) end

local function distance(ply, o, relatif)
	return plat(ply:GetPos() - o - relatif):Length()
end

local function oublier()
	depuis, ancre, boucles = nil, nil, nil
	for _, nom in ipairs({ "iker_brise", "iker_plie", "iker_ouvert" }) do SetGlobalFloat(nom, 0) end
	SetGlobalInt("iker_poussiere", 0)
end

local tous = bit.lshift(1, IKER_ECHO.NOMBRE) - 1

local function attendre_brisure(ply, o)
	if not depuis then
		if distance(ply, o, IKER_ECHO.PIED) < IKER_ECHO.ARRIVE then depuis = CurTime() end
	elseif CurTime() - depuis > ATTENTE then
		SetGlobalFloat("iker_brise", CurTime())
	end
end

local function plier(ply, o)
	if not ancre then ancre, boucles = ply:GetPos(), 0 end
	if distance(ply, o, IKER_ECHO.PIED) > FUITE then
		boucles = boucles + 1
		ply:ScreenFade(SCREENFADE.IN, color_black, 0.5, 0.1)
		ply:SetPos(ancre)
		ply:SetLocalVelocity(vector_origin)
	elseif boucles > 0 and distance(ply, o, IKER_ECHO.PIED) < RETOUR then
		SetGlobalFloat("iker_ouvert", CurTime())
	end
end

timer.Create("iker_temps", 0.2, 0, function()
	if GetGlobalFloat("iker_echo", 0) == 0 then
		if depuis or GetGlobalFloat("iker_brise", 0) ~= 0 then oublier() end
		return
	end
	local ply, o = GetGlobalEntity("iker_echo_qui"), IKER_REPERE_POS and IKER_REPERE_POS()
	if not IsValid(ply) or not ply:Alive() or not o then return end
	local brise = GetGlobalFloat("iker_brise", 0)
	if brise == 0 then return attendre_brisure(ply, o) end
	if GetGlobalFloat("iker_plie", 0) == 0 then
		if CurTime() - brise > LIMITE then SetGlobalInt("iker_poussiere", tous) end
		if GetGlobalInt("iker_poussiere", 0) == tous then SetGlobalFloat("iker_plie", CurTime() + 4) end
	elseif GetGlobalFloat("iker_ouvert", 0) == 0 and CurTime() > GetGlobalFloat("iker_plie", 0) then
		plier(ply, o)
	end
end)

-- E : le loup devant lui, s'il y en a un à portée (jugé au sol, la hauteur ne compte pas)
hook.Add("KeyPress", "iker_temps", function(ply, touche)
	if touche ~= IN_USE or GetGlobalFloat("iker_brise", 0) == 0 or ply ~= GetGlobalEntity("iker_echo_qui") then return end
	local o = IKER_REPERE_POS and IKER_REPERE_POS()
	if not o then return end
	local regard, masque = plat(ply:GetAimVector()):GetNormalized(), GetGlobalInt("iker_poussiere", 0)
	local choisi, mieux = nil, VISEE
	for k = 1, IKER_ECHO.NOMBRE do
		local vers = plat(o + IKER_ECHO.place(k) - ply:GetPos())
		local face = vers:GetNormalized():Dot(regard)
		if bit.band(masque, bit.lshift(1, k - 1)) == 0 and vers:Length() < PORTEE and face > mieux then
			choisi, mieux = k, face
		end
	end
	if choisi then SetGlobalInt("iker_poussiere", bit.bor(masque, bit.lshift(1, choisi - 1))) end
end)
