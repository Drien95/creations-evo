-- Sons d'ambiance : vent, eau, grondement par vague, carillon d'identification (WAV customs, repli sur le jeu de base).
-- sceau4b_sons 0/1 pour couper, sceau4b_sons_volume (0 à 1).
local cv = CreateClientConVar("sceau4b_sons", "1", true, false, "Sons d'ambiance du Pavillon", 0, 1)
local cvVol = CreateClientConVar("sceau4b_sons_volume", "0.4", true, false, "Volume des sons d'ambiance", 0, 1)

-- Sons customs (sound/sceau4b/*.wav, à envoyer aux clients) ; repli sur les sons du jeu si un fichier est absent.
local PERSO = {
	vent = { f = "sceau4b/vent.wav", d = 24 }, eau = { f = "sceau4b/eau.wav", d = 22 },
	grondement_1 = { f = "sceau4b/grondement_1.wav", d = 16 }, grondement_2 = { f = "sceau4b/grondement_2.wav", d = 16 },
	grondement_3 = { f = "sceau4b/grondement_3.wav", d = 16 },
}
local CANDIDATS = {
	vent = { "ambient/wind/wind_med1.wav", "ambient/wind/wind_med2.wav", "ambient/wind/wind_snippet2.wav" },
	eau = { "ambient/water/water_flow_loop1.wav", "ambient/water/underwater.wav" },
	grondement = { "ambient/atmosphere/tunnel1.wav", "ambient/atmosphere/undercity_loop1.wav", "ambient/energy/force_field_loop1.wav" },
	carillon = { "ambient/levels/canals/windchime2.wav", "ambient/levels/citadel/strange_talk1.wav", "buttons/button17.wav" },
	vaguelette = { "ambient/water/water_splash1.wav", "ambient/water/water_splash2.wav", "ambient/water/water_splash3.wav" },
}
local REPLI = { grondement_1 = "grondement", grondement_2 = "grondement", grondement_3 = "grondement" }
local VOL = { vent = 0.45, eau = 0.3, grondement_1 = 0.8, grondement_2 = 0.8, grondement_3 = 0.8 }
local FONDU = 1.5                                   -- recouvrement entre deux tours d'une boucle perso (les WAV ne bouclent pas seuls)

-- Son perso présent ? (chemin relatif à sound/)
local existe = {}        -- file.Exists coute cher : une seule fois par fichier
local function perso(f)
	local v = existe[f]
	if v == true then return true end
	local t = SysTime()
	if v == nil or t - v > 5 then              -- absent : on revérifie toutes les 5 s (un WAV peut arriver du serveur)
		if file.Exists("sound/" .. f, "GAME") then existe[f] = true return true end
		existe[f] = t
	end
	return false
end
function SCEAU4B.sonPerso(f) return perso(f) and f or nil end

local trouves = {}
local function choisir(nom)
	nom = REPLI[nom] or nom
	if trouves[nom] ~= nil then return trouves[nom] or nil end
	for _, f in ipairs(CANDIDATS[nom]) do
		if file.Exists("sound/" .. f, "GAME") then trouves[nom] = f return f end
	end
	trouves[nom] = false
	print("[sceau4b] son absent du jeu : " .. nom)
end

local boucles = {}
local function arreter(b)
	for _, v in ipairs(b.voies or {}) do v.snd:Stop() end
	if b.snd then b.snd:Stop() end
	b.voies, b.cur, b.suiv, b.vol = nil, nil, nil, 0
end

function SCEAU4B.sonsInfo()       -- (voix de boucle en cours, boucles actives)
	local voix, actives = 0, 0
	for _, b in pairs(boucles) do
		local n = b.voies and #b.voies or ((b.snd and b.snd:IsPlaying()) and 1 or 0)
		voix = voix + n
		if n > 0 then actives = actives + 1 end
	end
	return voix, actives
end

local function lancer(b, f, vol)
	SCEAU4B.evt("son démarré " .. f)
	local snd = CreateSound(LocalPlayer(), f)
	snd:PlayEx(vol, 100)
	return { snd = snd, debut = CurTime() }
end

-- boucle perso : deux voix en fondu enchaîné (cos / sin) pendant FONDU secondes avant la fin du fichier
local function jouerPerso(b, p, vol)
	local t = CurTime()
	b.voies = b.voies or {}
	if not b.cur then b.cur = lancer(b, p.f, vol) b.voies[1] = b.cur end
	local reste = p.d - (t - b.cur.debut)
	if reste <= FONDU and not b.suiv then
		b.suiv = lancer(b, p.f, 0)
		b.voies[2] = b.suiv
	end
	if b.suiv then
		local k = math.Clamp(1 - reste / FONDU, 0, 1)
		b.cur.snd:ChangeVolume(vol * math.cos(k * math.pi / 2), 0)
		b.suiv.snd:ChangeVolume(vol * math.sin(k * math.pi / 2), 0)
		if reste <= 0 then
			b.cur.snd:Stop()
			b.cur, b.suiv, b.voies = b.suiv, nil, { b.suiv }
		end
	else
		b.cur.snd:ChangeVolume(vol, 0)
	end
end

local function boucle(nom, gain)
	local b = boucles[nom]
	if not b then b = { vol = 0 } boucles[nom] = b end
	local cible = gain * VOL[nom] * cvVol:GetFloat()
	b.vol = b.vol + (cible - b.vol) * math.min(1, (SCEAU4B.dtSons or FrameTime()) * 1.5)     -- montée et descente douces
	if b.vol < 0.01 and cible < 0.01 then return arreter(b) end
	local p = PERSO[nom]
	if p and perso(p.f) then return jouerPerso(b, p, b.vol) end
	local f = choisir(nom)                                                 -- repli : son du jeu, qui boucle seul
	if not f then return end
	b.snd = b.snd or CreateSound(LocalPlayer(), f)
	if not b.snd:IsPlaying() then b.snd:PlayEx(b.vol, 100) else b.snd:ChangeVolume(b.vol, 0) end
end

local function actif()
	local e = SCEAU4B.etat
	return cv:GetBool() and e and e.pose and (e.revele or 0) > 0 and IsValid(LocalPlayer()) and SCEAU4B.zoneF > 0
end

local prochaine, arcs, dernierTick = 0, 0, 0
hook.Add("Think", "sceau4b_sons", function()
	local maintenant = SysTime()
	if maintenant - dernierTick < 0.1 then return end      -- 10 Hz suffisent pour des volumes qui glissent
	SCEAU4B.dtSons = math.min(maintenant - dernierTick, 0.5)
	dernierTick = maintenant
	if not actif() then
		for _, b in pairs(boucles) do arreter(b) end
		return
	end
	local f = SCEAU4B.zoneF                      -- confinement : tous les volumes suivent le fondu de la zone
	boucle("vent", f)
	boucle("eau", f)
	local vague = GetGlobalInt("sceau4b_vague", 0)                       -- un grondement par vague, fondu de l'un à l'autre
	for k = 1, 3 do boucle("grondement_" .. k, vague == k and f or 0) end
	local t = CurTime()
	if t >= prochaine then                      -- petite vague contre la pierre, quelque part autour de la plateforme
		prochaine = t + 2.5 + math.random() * 5
		local snd = CANDIDATS.vaguelette[math.random(#CANDIDATS.vaguelette)]
		if perso(snd) then
			local a, r = math.random() * math.pi * 2, 700 + math.random() * 900
			local o = SCEAU4B.etat.origine
			sound.Play(snd, Vector(o.x + math.cos(a) * r, o.y + math.sin(a) * r, o.z - 320), 60, 90 + math.random(20), 0.18 * f * cvVol:GetFloat() / 0.4)
		end
	end
	local n = GetGlobalInt("sceau4b_arcs", 0)       -- un lien de plus identifié : carillon, note différente à chaque lien
	for i = arcs + 1, math.min(n, arcs + 3) do
		local k = (i - 1) % 3 + 1
		local c = SCEAU4B.sonPerso("sceau4b/carillon_" .. k .. ".wav")
		local vol = (c and 0.6 or 0.35) * f * cvVol:GetFloat() / 0.4
		c = c or choisir("carillon")
		if c then timer.Simple((i - arcs - 1) * 0.9, function() if SCEAU4B.zoneF > 0 then sound.Play(c, EyePos(), 60, 100, vol) end end) end
	end
	arcs = n
end)

-- retour sonore d'une lecture à la margelle (touche E) : une note de carillon, volume du réglage
function SCEAU4B.sonLecture()
	if not cv:GetBool() then return end
	local c = SCEAU4B.sonPerso("sceau4b/carillon_1.wav")
	local vol = (c and 0.6 or 0.35) * cvVol:GetFloat() / 0.4
	c = c or choisir("carillon")
	if c then sound.Play(c, EyePos(), 60, 100, vol) end
end

hook.Add("ShutDown", "sceau4b_sons_fin", function()
	for _, b in pairs(boucles) do arreter(b) end
end)
