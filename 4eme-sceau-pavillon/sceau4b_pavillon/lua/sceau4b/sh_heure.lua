-- Cycle de la journée. Phase 0..1 : matin 0, midi 0,25, soir 0,5, nuit 0,75. Même calcul des deux côtés.
-- MJ : sceau4b_heure <matin|midi|soir|nuit|auto> ; sceau4b_cycle <secondes>.
local HEURES = { matin = 0, midi = 0.25, soir = 0.5, nuit = 0.75 }
local TRANSITION = 25            -- secondes pour rejoindre une heure demandée

-- avancement (0 à 1) de la fin choisie par le MJ (sceau4b_fin), sur dur secondes ; 0 si aucune
function SCEAU4B.finProgres(dur)
	if GetGlobalString("sceau4b_fin", "") == "" then return 0 end
	return math.Clamp((CurTime() - GetGlobalFloat("sceau4b_fin_t", 0)) / dur, 0, 1)
end

function SCEAU4B.phaseJour()
	local de, t = GetGlobalFloat("sceau4b_h_de", 0.25), GetGlobalFloat("sceau4b_h_t", 0)
	if GetGlobalBool("sceau4b_h_auto", false) then
		return (de + (CurTime() - t) / GetGlobalFloat("sceau4b_h_cycle", 1200)) % 1
	end
	local k = math.Clamp((CurTime() - t) / TRANSITION, 0, 1)
	return (de + (GetGlobalFloat("sceau4b_h_a", 0.25) - de) * k) % 1
end

if SERVER then
	local function partir(de, a, auto)
		SetGlobalFloat("sceau4b_h_de", de)
		SetGlobalFloat("sceau4b_h_a", a)
		SetGlobalFloat("sceau4b_h_t", CurTime())
		SetGlobalBool("sceau4b_h_auto", auto)
	end

	SCEAU4B.heurePartir = partir
	-- glisse vers une phase en n'avançant que dans le temps ; ne fait rien si on y est déjà passé dans la soirée
	function SCEAU4B.heureVers(but)
		local ph = SCEAU4B.phaseJour()
		if GetGlobalBool("sceau4b_h_auto", false) then return end
		if ph >= but - 0.001 and ph < 0.96 then return end
		if but < ph - 0.001 then but = but + 1 end
		partir(ph, but, false)
	end

	-- la soirée du récit commence au crépuscule : le décor est encore clair, les lanternes s'allument une à une
	concommand.Add("sceau4b_soiree", function(p)
		if not SCEAU4B.autorise(p) then return end
		partir(0.4, 0.5, false)
		SCEAU4B.repond(p, "la soirée commence : le crépuscule tombe, les lanternes vont s'allumer une à une.")
	end)

	concommand.Add("sceau4b_heure", function(p, _, args)
		if not SCEAU4B.autorise(p) then return end
		local nom, ph = string.lower(args[1] or ""), SCEAU4B.phaseJour()
		if nom == "auto" then
			partir(ph, ph, true)
			return SCEAU4B.repond(p, "le temps avance seul (un jour : " .. GetGlobalFloat("sceau4b_h_cycle", 1200) .. " s).")
		end
		local but = HEURES[nom]
		if not but then return SCEAU4B.repond(p, "usage : sceau4b_heure <matin|midi|soir|nuit|auto>") end
		if but < ph - 0.001 then but = but + 1 end     -- le temps n'avance que vers l'avant
		partir(ph, but, false)
		SCEAU4B.repond(p, "le jour glisse vers : " .. nom .. ".")
	end)

	concommand.Add("sceau4b_cycle", function(p, _, args)
		if not SCEAU4B.autorise(p) then return end
		local s = tonumber(args[1])
		if not s or s < 60 or s > 86400 then return SCEAU4B.repond(p, "usage : sceau4b_cycle <secondes, 60 à 86400>") end
		local ph = SCEAU4B.phaseJour()
		SetGlobalFloat("sceau4b_h_cycle", s)
		if GetGlobalBool("sceau4b_h_auto", false) then partir(ph, ph, true) end
		SCEAU4B.repond(p, "un jour dure " .. s .. " s en automatique.")
	end)
	return
end

-- couleurs par heure. az et el : soleil, en degrés. az croît toujours d'une heure à la suivante.
local CLES = {
	{ zenith = { 104, 146, 196 }, milieu = { 168, 200, 228 }, horizon = { 236, 232, 232 }, chaud = { 255, 236, 214 },
		ombre = { 220, 228, 240 }, clair = { 255, 250, 244 }, decor = { 0.94, 0.99, 1.08 }, relief = { 0.98, 1, 1.06 },
		az = 20, el = 14, nuit = 0 },
	{ zenith = { 96, 132, 188 }, milieu = { 146, 178, 220 }, horizon = { 208, 216, 230 }, chaud = { 255, 230, 196 },
		ombre = { 214, 222, 238 }, clair = { 255, 252, 246 }, decor = { 1, 1, 1 }, relief = { 1, 1, 1 },
		az = 126, el = 30, nuit = 0 },
	{ zenith = { 74, 70, 128 }, milieu = { 170, 112, 142 }, horizon = { 244, 158, 120 }, chaud = { 255, 150, 90 },
		ombre = { 190, 112, 134 }, clair = { 255, 178, 140 }, decor = { 1.12, 0.74, 0.64 }, relief = { 1.02, 0.72, 0.68 },
		az = 168, el = 9, nuit = 0 },
	{ zenith = { 5, 9, 26 }, milieu = { 13, 23, 52 }, horizon = { 34, 50, 88 }, chaud = { 90, 110, 160 },
		ombre = { 24, 32, 56 }, clair = { 52, 64, 96 }, decor = { 0.27, 0.34, 0.58 }, relief = { 0.17, 0.22, 0.38 },
		az = 200, el = -25, nuit = 1 },
}

local TEINTES = { "zenith", "milieu", "horizon", "chaud", "ombre", "clair", "decor", "relief" }

local function mix(a, b, k)
	if istable(a) then
		return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
	end
	return a + (b - a) * k
end

local image, etat = -1, nil
-- les couleurs de l'heure courante : recalculées 10 fois par seconde au plus (une dizaine de tables par appel, la phase du jour
-- bouge de moins de 0,2 % entre deux calculs ; tous les modules lisent le même état dans l'intervalle)
function SCEAU4B.heure()
	local t = RealTime()
	if etat and t - image < 0.1 and t >= image then return etat end
	image = t
	local ph = SCEAU4B.phaseJour()
	local i = math.floor(ph * 4)
	local a, b = CLES[i + 1], CLES[(i + 1) % 4 + 1]
	local k = ph * 4 - i
	k = k * k * (3 - 2 * k)
	etat = { phase = ph }
	for nom, v in pairs(a) do
		if nom ~= "az" then etat[nom] = mix(v, b[nom], k) end
	end
	local az = a.az + (((b.az - a.az) % 360) * k)
	local ra, re = math.rad(az), math.rad(etat.el)
	etat.soleil = Vector(math.cos(re) * math.cos(ra), math.cos(re) * math.sin(ra), math.sin(re))
	etat.lanternes = ph >= 0.46 and ph < 0.96     -- du coucher du soleil à l'aube
	local fin = GetGlobalString("sceau4b_fin", "")
	if fin ~= "" then
		local k = SCEAU4B.finProgres(fin == "couper" and 12 or 22)
		if fin == "couper" then
			etat.lanternes = false                  -- elles meurent une à une
			for _, nom in ipairs(TEINTES) do
				local c = etat[nom]
				etat[nom] = { c[1] * (1 - 0.96 * k), c[2] * (1 - 0.96 * k), c[3] * (1 - 0.96 * k) }
			end
		elseif fin == "relais" then                 -- aube grise : couleurs vidées, un peu plus sombre
			for _, nom in ipairs(TEINTES) do
				local c = etat[nom]
				local g = (c[1] + c[2] + c[3]) / 3 * (1 - 0.12 * k)
				etat[nom] = { c[1] + (g - c[1]) * 0.8 * k, c[2] + (g - c[2]) * 0.8 * k, c[3] + (g - c[3]) * 0.8 * k }
			end
		end
	end
	return etat
end
