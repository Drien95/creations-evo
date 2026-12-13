-- Client : puits, lueurs, filaments, visions, manifestation, cendres, sons, documents.
local ORDRE = { "nom", "volonte", "puissance" }
local POS = { nom = Vector(-804, 675, 0), volonte = Vector(0, 1050, 0), puissance = Vector(804, 675, 0) }
local R_PUITS, Z = 238, 700
local AXE = {}
for s, v in pairs(POS) do
	local n = -v:GetNormalized()
	AXE[s] = { n = n, t = Vector(-n.y, n.x, 0), face = v + n * 18 }
end

local lueur = Material("sprites/light_glow02_add")
local fumee = Material("particle/particle_smokegrenade")
local faisceau = Material("trails/smoke")
local blanc = Material("models/debug/debugwhite")

local function origine(v) return SCEAU4.etat.origine + v end
local function actif(e) return e == "on" or e == "stable" end
local function couleur(r, g, b, a) return Color(r, g, b, math.Clamp(a, 0, 255)) end

------------------------------------------------------------------ sons
local function son(nom, pos, volume, hauteur)
	if pos then
		sound.Play(nom, pos, 85, hauteur or 100, volume or 1)
	else
		EmitSound(nom, EyePos(), -1, CHAN_AUTO, volume or 1, 75, 0, hauteur or 100)
	end
end

local boucles = {}
local function boucle(cle, nom, volume, hauteur)
	local s = boucles[cle]
	if volume <= 0 then
		if s then s:Stop() boucles[cle] = nil end
		return
	end
	if not s then
		local p = LocalPlayer()
		if not IsValid(p) then return end
		s = CreateSound(p, nom)
		s:PlayEx(0, hauteur)
		boucles[cle] = s
		s:ChangeVolume(volume, 2)
	end
end
local function taire()
	for k, s in pairs(boucles) do s:Stop() boucles[k] = nil end
end

local choc, flash, doc = 0, nil, nil
local EVENEMENTS = {
	pas = function()
		for i = 0, 2 do
			timer.Simple(i * 0.55, function()
				local p = LocalPlayer()
				if IsValid(p) then
					son("player/footsteps/gravel" .. (i % 4 + 1) .. ".wav", p:GetPos() - p:GetForward() * (110 - i * 25), 1, 80)
				end
			end)
		end
	end,
	coup = function(a)
		local s = ORDRE[a.n]
		son("physics/concrete/concrete_impact_hard3.wav", origine(AXE[s].face + Vector(0, 0, 1000)), 1, 55)
	end,
	erreur = function()
		son("ambient/atmosphere/hole_hit2.wav", nil, 1, 70)
		choc = CurTime()
	end,
	coupure = function() son("ambient/energy/power_off1.wav", nil, 0.8, 70) end,
	vision = function() son("ambient/atmosphere/cave_hit2.wav", nil, 0.9, 75) end,
	repete = function()
		for i = 0, 2 do
			timer.Simple(i * 1.1, function() son("ambient/atmosphere/cave_hit1.wav", nil, 0.7 - i * 0.2, 60) end)
		end
	end,
	kuga = function() son("ambient/atmosphere/hole_hit4.wav", nil, 1, 55) end,
	manif = function() son("ambient/atmosphere/cave_hit5.wav", nil, 1, 60) end,
	traction = function() son("ambient/wind/wind_hit2.wav", nil, 0.9, 70) end,
	vent = function(a)
		son("ambient/wind/wind_hit1.wav", origine(Vector(0, 0, Z)), 1, 90)
		SCEAU4.rafale = { t = CurTime(), i = a.i }
	end,
	lame = function() son("physics/metal/metal_solid_strain1.wav", origine(Vector(70, 1250, Z)), 1, 80) end,
	fin = function(a)
		if a.quoi == "decharge" then
			flash = CurTime()
			son("ambient/explosions/explode_9.wav", nil, 0.9, 60)
			son("physics/glass/glass_largesheet_break1.wav", origine(POS.puissance + Vector(0, 0, 900)), 1, 70)
		elseif a.quoi == "evacuer" then
			son("ambient/energy/power_off1.wav", nil, 1, 55)
		else
			son("ambient/atmosphere/cave_hit3.wav", nil, 0.7, 85)
		end
	end,
	doc = function(a)
		if a.d then
			doc = { d = a.d, fin = a.fin, t = CurTime() }
		elseif doc then
			doc.ferme = doc.ferme or CurTime()
		end
	end,
	stop = function()
		taire()
		choc, flash, doc, SCEAU4.rafale = 0, nil, nil, nil
		RunConsoleCommand("stopsound")
	end,
}
local indice
surface.CreateFont("sceau4_indice", { font = "Georgia", size = math.max(22, math.floor(ScrH() * 0.03)), extended = true })
local degrade_h, degrade_b = Material("vgui/gradient-u"), Material("vgui/gradient-d")
local function couper(texte, largeur)
	surface.SetFont("sceau4_indice")
	local lignes, l = {}, ""
	for mot in string.gmatch(texte, "%S+") do
		local essai = l == "" and mot or l .. " " .. mot
		if l ~= "" and surface.GetTextSize(essai) > largeur then
			lignes[#lignes + 1], l = l, mot
		else
			l = essai
		end
	end
	lignes[#lignes + 1] = l
	return lignes
end
EVENEMENTS.indice = function(a)
	local texte = a.texte or ""
	if not string.StartWith(texte, "«") then texte = "« " .. texte .. " »" end
	local lignes = {}
	for morceau in string.gmatch(texte, "[^\n]+") do
		for _, l in ipairs(couper(morceau, ScrW() * 0.55)) do lignes[#lignes + 1] = l end
	end
	indice = { t = RealTime(), lignes = lignes }
end
-- texte ivoire sur voile sombre, dans le tiers bas
local function bandeau(lignes, k, y)
	surface.SetFont("sceau4_indice")
	local _, h = surface.GetTextSize("Ag")
	local haut, bloc = ScrH() * y, #lignes * h * 1.25
	surface.SetDrawColor(0, 0, 0, 165 * k)
	surface.SetMaterial(degrade_b)
	surface.DrawTexturedRect(0, haut - h * 2, ScrW(), h * 2)
	surface.DrawRect(0, haut, ScrW(), bloc)
	surface.SetMaterial(degrade_h)
	surface.DrawTexturedRect(0, haut + bloc, ScrW(), h * 2)
	for i, l in ipairs(lignes) do
		draw.SimpleText(l, "sceau4_indice", ScrW() / 2, haut + (i - 1) * h * 1.25, Color(232, 224, 208, 255 * k), TEXT_ALIGN_CENTER)
	end
end

hook.Add("HUDPaint", "sceau4_indice", function()
	if not indice then return end
	local t = RealTime() - indice.t
	if t > 9.5 then indice = nil return end
	bandeau(indice.lignes, math.min(1, t / 1.5, (9.5 - t) / 2), 0.72)
end)

-- sous-titres des répliques : tirés de l'état de la scène, donc justes aussi pour un joueur arrivé en cours
local REPLIQUES = {
	{ duree = 5.8, "« Ils appellent cela la paix parce qu'ils ont appris à obéir. »" },
	{ duree = 8.0, "« Vous pouvez m'interdire votre monde.", "Vous ne pouvez pas m'obliger à le reconnaître comme le vôtre. »" },
	{ duree = 6.4, "« Le jour où je reviendrai,", "vous comprendrez ce que vos chaînes ont retenu. »" },
}
hook.Add("HUDPaint", "sceau4_soustitre", function()
	local e = SCEAU4.etat
	local v = e.pose and e.vision
	local r = v and REPLIQUES[v.n]
	if not r or not SCEAU4.dedans(EyePos()) then return end
	local t = CurTime() - v.t - (v.n == 3 and 1.1 or 0.2)          -- même départ que le son
	local fin = r.duree + 1.5
	if t < 0 or t > fin + 1.5 then return end
	bandeau(r, math.min(1, t / 0.8, (fin + 1.5 - t) / 1.5), indice and 0.84 or 0.72)
end)

net.Receive("sceau4_evt", function()
	local nom, a = net.ReadString(), net.ReadTable()
	local f = EVENEMENTS[nom]
	if f and (nom == "stop" or nom == "doc" or SCEAU4.dedans(EyePos())) then f(a) end
end)

------------------------------------------------------------------ formes
local function anneau(centre, r, largeur, col)
	local n = 64
	render.SetColorMaterial()
	for i = 0, n - 1 do
		local a, b = i / n * 6.2832, (i + 1) / n * 6.2832
		local u, v = Vector(math.cos(a), math.sin(a), 0), Vector(math.cos(b), math.sin(b), 0)
		render.DrawQuad(centre + u * r, centre + v * r, centre + v * (r + largeur), centre + u * (r + largeur), col)
		render.DrawQuad(centre + u * (r + largeur), centre + v * (r + largeur), centre + v * r, centre + u * r, col)
	end
end

local fil_mat = CreateMaterial("sceau4_fil_add", "UnlitGeneric", { ["$basetexture"] = "sceau4/fil", ["$additive"] = "1",
	["$vertexcolor"] = "1", ["$vertexalpha"] = "1", ["$nocull"] = "1" })
local N_FIL = 30
-- tendu : 0 = courbe haute, 1 = fil droit (erreur) ; k = opacité du fondu
local function filament(a, b, col, largeur, phase, tendu, k)
	local haut = Vector(0, 0, 170 * (1 - (tendu or 0) * 0.85))
	local c1, c2 = LerpVector(0.2, a, b) + haut, b + haut * 1.1
	local function point(f)
		local g = 1 - f
		return a * (g * g * g) + c1 * (3 * g * g * f) + c2 * (3 * g * f * f) + b * (f * f * f)
	end
	col = ColorAlpha(col, col.a * (k or 1))
	render.SetMaterial(fil_mat)
	render.StartBeam(N_FIL + 1)
	for i = 0, N_FIL do
		local f = i / N_FIL
		render.AddBeam(point(f), largeur, f, ColorAlpha(col, col.a * math.min(1, 0.35 + math.sin(f * 3.1416))))
	end
	render.EndBeam()
	render.SetMaterial(lueur)
	for i = 0, 2 do
		local f = (CurTime() * 0.07 + i / 3 + (phase or 0) * 0.13) % 1
		render.DrawSprite(point(f), largeur * 2.4, largeur * 2.4, ColorAlpha(col, col.a * math.sin(f * 3.1416)))
	end
end

local FILS = {}
-- fil qui apparaît et disparaît en fondu ; voulu = faux : il s'éteint là où il était
local function filFondu(cle, voulu, a, b, col, largeur, phase, erreur)
	local f = FILS[cle]
	if not f then
		if not voulu then return end
		f = { k = 0, tendu = 0, t = RealTime() }
		FILS[cle] = f
	end
	local dt = math.min(RealTime() - f.t, 0.1)
	f.t = RealTime()
	f.k = math.Approach(f.k, voulu and 1 or 0, dt / 1.2)
	f.tendu = math.Approach(f.tendu, erreur and 1 or 0, dt / 1.5)
	if voulu then f.a, f.b, f.col = a, b, col end
	if f.k <= 0 then
		FILS[cle] = nil
		return
	end
	filament(f.a, f.b, f.col, largeur, phase, f.tendu, f.k)
end

local function operateurs(s)
	local l, c = {}, origine(POS[s] + Vector(0, 0, Z))
	for _, p in ipairs(player.GetAll()) do
		if p:Alive() and p:GetPos():DistToSqr(c) < 260 * 260 then
			l[#l + 1] = p
			if #l == 3 then break end
		end
	end
	return l
end

-- point de la face du panneau : x = largeur, z = hauteur
local function panneau(s, x, z, avance)
	local a = AXE[s]
	return origine(a.face + a.t * x + a.n * (avance or 0) + Vector(0, 0, z))
end

local function quadPanneau(s, demi, bas, haut, avance, col)
	local a, b = panneau(s, -demi, haut, avance), panneau(s, demi, haut, avance)
	local c, d = panneau(s, demi, bas, avance), panneau(s, -demi, bas, avance)
	render.DrawQuad(a, b, c, d, col)
	render.DrawQuad(d, c, b, a, col)
end

------------------------------------------------------------------ puits
local function etatPuits(e)
	if e.puits and e.puits ~= "auto" then return e.puits end
	if e.fin then return e.fin.quoi end
	if e.manif.sil then return "manif" end
	if actif(e.station.puissance) then return "puissance" end
	if actif(e.station.volonte) then return "volonte" end
	if actif(e.station.nom) then return "nom" end
	return "repos"
end

local FISSURES = {}
for i = 1, 11 do
	local a, p, trait = i * 0.571 + (i % 3) * 0.13, Vector(0, 0, 0), { Vector(0, 0, 0) }
	for k = 1, 6 do
		a = a + math.sin(i * 7 + k * 3.7) * 0.5
		p = p + Vector(math.cos(a), math.sin(a), 0) * 39
		trait[#trait + 1] = p
	end
	FISSURES[i] = trait
end

local function onde(c, periode, decalage, col, largeur)
	local f = ((CurTime() + decalage) % periode) / periode
	anneau(c, 10 + f * (R_PUITS - 20), largeur, ColorAlpha(col, col.a * math.min(1, f * 6) * (1 - f)))
end

-- assombrissement bref : disque noir qui monte et retombe
local function voileNoir(c, k, fort)
	if k < 0 or k > 1 then return end
	anneau(c, 0, R_PUITS - 6, couleur(0, 0, 0, fort * math.sin(k * 3.1416)))
end

local dernierBattement = 0
local function battement(periode, hauteur)
	local n = math.floor(CurTime() / periode)
	if n == dernierBattement then return end
	dernierBattement = n
	son("ambient/machines/thumper_hit.wav", origine(Vector(0, 0, Z)), 0.45, hauteur)
end

local PUITS = {
	nom = function(c, t)
		for i = 0, 2 do anneau(c, 70 + i * 55 + math.sin(t * 2 + i * 2) * 3, 1.2, couleur(120, 124, 134, 55)) end
	end,
	volonte = function(c)
		onde(c, 5, 0, couleur(120, 126, 142, 90), 1.5)
		onde(c, 5, 2.5, couleur(105, 110, 124, 70), 1.2)
	end,
	puissance = function(c)
		voileNoir(c, (CurTime() % 4) / 0.8, 170)
		onde(c, 4, 0, couleur(140, 144, 158, 130), 2)
		battement(4, 60)
	end,
	erreur = function(c, t)
		for i = 0, 5 do onde(c, 1.8, i * 0.3, couleur(140, 130, 138, 85), 1.2) end
		voileNoir(c, (t % 1.8) / 1.8, 110)
	end,
	manif = function(c, t)
		for i = 0, 2 do onde(c, 4.5, i * 1.5, couleur(110, 108, 118, 85), 1.5) end
		anneau(c, R_PUITS - 10 + math.sin(t * 1.4) * 2, 1.5, couleur(90, 88, 98, 90))
	end,
	kuga = function() end,
	signature2 = function() end,
	stabiliser = function(c)
		onde(c, 9, 0, couleur(120, 128, 144, 75), 1.5)
	end,
	evacuer = function(c)
		anneau(c, 90, 1.2, couleur(80, 82, 90, 70))
		anneau(c, 170, 1.2, couleur(70, 72, 80, 60))
	end,
	decharge = function(c)
		render.SetColorMaterial()
		for i, trait in ipairs(FISSURES) do
			for k = 1, #trait - 1 do
				render.DrawBeam(c + trait[k], c + trait[k + 1], 3 - k * 0.4, 0, 1, couleur(105, 100, 104, 170 - (i % 3) * 30))
			end
		end
	end,
}

local function puits(e)
	local c = origine(Vector(0, 0, Z + 0.8))
	local t = CurTime()
	local f = PUITS[etatPuits(e)]
	if f then f(c, t) end
	if e.sig2 then onde(c + Vector(0, 0, 0.4), 2.7, 1.1, couleur(150, 158, 176, 120), 1.5) end
	-- dernière pulsation de la clôture : un seul anneau pâle
	if e.pulse and t - e.pulse < 4 then
		local k = (t - e.pulse) / 4
		anneau(c + Vector(0, 0, 0.6), 10 + k * (R_PUITS - 20), 1.2, couleur(170, 176, 196, 90 * math.sin(k * 3.1416)))
	end
	if e.kuga and t - e.kuga < 3 then
		local k = (t - e.kuga) / 3
		voileNoir(c, k, 235)
		anneau(c, 10 + k * (R_PUITS - 20), 2, couleur(150, 154, 168, 140 * (1 - k)))
	end
end

------------------------------------------------------------------ stations
local function force(e, s, i, t)
	local etat = e.station[s]
	if etat == "stable" then return 1 end
	if etat == "on" then return 0.55 + 0.45 * math.abs(math.sin(t * 5.3) * math.sin(t * 2.1 + i)) end
	if etat == "erreur" then return math.random() < 0.6 and 0.9 or 0.1 end
	if e.indice and e.indice.s == s and t - e.indice.t < 20 then return 0.14 + 0.06 * math.sin(t * 1.5) end
	return 0
end

local TEINTE = { nom = { 222, 210, 182 }, volonte = { 188, 205, 228 }, puissance = { 188, 172, 214 } }
local function filsStation(e, i, s)
	local etat = e.station[s]
	local erreur = etat == "erreur"
	local voulu = actif(etat) or erreur
	local c = TEINTE[s]
	local col = erreur and couleur(105, 80, 92, 220) or couleur(c[1], c[2], c[3], 200)
	local but = origine(Vector(0, 0, Z + 4))
	local ops = voulu and operateurs(s) or {}
	for k = 1, 3 do
		local p = ops[k]
		filFondu(s .. k, p ~= nil, p and p:GetPos() + Vector(0, 0, 44), but, col, 4, k * 2 + i, erreur)
	end
	filFondu(s .. "0", voulu and (#ops == 0 or etat == "stable"), panneau(s, 0, 815, 16), but, col,
		etat == "stable" and 5.5 or 4, i * 4, erreur)
end

local function station(e, i, s, t)
	filsStation(e, i, s)
	local f = force(e, s, i, t)
	if f <= 0 then return end
	local etat = e.station[s]
	local r, g, b = 150, 175, 230
	if etat == "erreur" then r, g, b = 235, 70, 55 end
	render.SetMaterial(lueur)
	render.DrawSprite(panneau(s, 0, 1185, 6), 190 * f, 90 * f, couleur(r, g, b, 220 * f))
	render.DrawSprite(panneau(s, 0, 812, 20), 320, 60, couleur(r, g, b, 150 * f))
	render.DrawQuadEasy(origine(POS[s] + AXE[s].n * 150 + Vector(0, 0, Z + 1.5)), vector_up, 420 * f, 420 * f,
		couleur(r, g, b, 70), 0)
end

------------------------------------------------------------------ visions
local reflet
local function dessinerReflet(t)
	if not reflet then return end
	local age = t - reflet.t
	if age > 1.8 then reflet = nil return end
	local v = math.floor(255 * 0.22 * math.Clamp(math.min(age / 0.35, (1.8 - age) / 0.6), 0, 1))
	local s = ORDRE[reflet.n]
	render.SetMaterial(SCEAU4.materiau("sil_reflet"))
	render.DrawQuad(panneau(s, -86, 1170, 1.8), panneau(s, 86, 1170, 1.8), panneau(s, 86, 826, 1.8),
		panneau(s, -86, 826, 1.8), couleur(v, v, v, 255))
end

local function visions(e, t)
	dessinerReflet(t)
	local vis = e.vision
	if not vis then return end
	local v = math.floor(255 * math.Clamp((t - vis.t) / 3.5, 0, 1))
	render.SetMaterial(SCEAU4.materiau("vision_" .. vis.n))
	for i, s in ipairs(ORDRE) do
		if vis.tous or i == vis.n then
			-- un seul sens de tracé : le matériau est sans envers, un second dessin doublerait l'image à l'envers
			render.DrawQuad(panneau(s, -86, 1170, 1.5), panneau(s, 86, 1170, 1.5), panneau(s, 86, 826, 1.5),
				panneau(s, -86, 826, 1.5), couleur(v, v, v, 255))
		end
	end
end

-- cercles de sortie de fin de soirée, qui montent en 4 s
local SORTIES = { Vector(0, -3100, 700), Vector(920, 3700, 700) }
local debutSortie
local function sortie(e, t)
	if not e.sortie then debutSortie = nil return end
	debutSortie = debutSortie or t
	local k = math.min(1, (t - debutSortie) / 4)
	for _, p in ipairs(SORTIES) do
		local c = origine(p + Vector(0, 0, 3))
		for i = 0, 2 do anneau(c + Vector(0, 0, i * 34), 90 - i * 9, 2, couleur(178, 188, 215, k * (150 - i * 40))) end
	end
end

-- les trois répliques de Kuga (enregistrées par le MJ), audibles sur toute la place
local function voix(n)
	local nom = "sceau4/kuga_v" .. n .. ".mp3"
	if not file.Exists("sound/" .. nom, "GAME") then return end
	local v = SCEAU4.etat.vision
	local pos = origine((v and v.tous) and Vector(0, 0, 900) or (POS[ORDRE[n]] + Vector(0, 0, 1000)))
	local attente = 0.2
	if n == 3 then
		son("physics/concrete/concrete_impact_hard3.wav", pos, 1, 55)
		attente = 1.1
	end
	timer.Create("sceau4_voix", attente, 1, function() sound.Play(nom, pos, 130, 100, 1) end)
end
EVENEMENTS.vision = function(a)
	son("ambient/atmosphere/cave_hit2.wav", nil, 0.9, 75)
	if a.n then voix(a.n) end
end
EVENEMENTS.silhouette = function(a)
	reflet = { n = a.n, t = CurTime() }
end
EVENEMENTS.repete = function()
	local v = SCEAU4.etat.vision
	if v then voix(v.n) end
end

local function reseau(e, t)
	if not e.reseau then return end
	local col = couleur(170, 180, 215, 130 * math.min(1, (t - e.reseau) / 3))
	local pts = {}
	for i, s in ipairs(ORDRE) do pts[i] = panneau(s, 0, 1190, 6) end
	filament(pts[1], pts[2], col, 6, 1)
	filament(pts[2], pts[3], col, 6, 2)
	for i = 1, 3 do filament(pts[i], origine(Vector(0, 0, Z + 4)), col, 5, i + 3) end
end

------------------------------------------------------------------ manifestation
-- corps de cendre : points répartis dans des capsules (bas, haut, rayon, nombre)
local CORPS = {}
do
	local alea = 1
	local function h()
		alea = (alea * 75 + 74) % 65537
		return alea / 65537
	end
	local function capsule(a, b, r, n)
		for i = 1, n do
			local p = LerpVector((i - 0.5) / n, a, b)
			CORPS[#CORPS + 1] = { p = p + Vector(h() - 0.5, h() - 0.5, h() - 0.5) * r, r = r * (0.9 + h() * 0.6), f = h() * 6.28 }
		end
	end
	capsule(Vector(0, -9, 0), Vector(0, -8, 62), 13, 18)
	capsule(Vector(0, 9, 0), Vector(0, 8, 62), 13, 18)
	capsule(Vector(0, 0, 62), Vector(0, 0, 112), 27, 26)
	capsule(Vector(0, -20, 108), Vector(4, -30, 58), 10, 14)
	capsule(Vector(0, 20, 108), Vector(4, 30, 58), 10, 14)
	capsule(Vector(2, 0, 118), Vector(4, 0, 134), 19, 10)
end

local function silhouette(m, cible, t)
	if not m.sil then return end
	local monte = math.Clamp((t - m.sil) / 6, 0, 1)
	local recul = m.recule and math.Clamp((t - m.recule) / 5, 0, 1) or 0
	if recul >= 1 then return end
	local dir = IsValid(cible) and (cible:GetPos() - origine(Vector(0, 0, Z))) or Vector(0, -1, 0)
	dir.z = 0
	dir:Normalize()
	local pied = origine(dir * (R_PUITS - 24 - recul * 190) + Vector(0, 0, Z))
	local ang = dir:Angle()
	local taille = 1.55
	render.SetMaterial(fumee)
	for i, c in ipairs(CORPS) do
		if c.p.z / 135 <= monte * 1.05 then
			local p = c.p * taille
			p:Rotate(ang)
			p = pied + p + Vector(math.sin(t * 1.6 + c.f) * 2.5, math.cos(t * 1.3 + c.f) * 2.5, -recul * 90)
			local g = 34 + (i % 5) * 9
			render.DrawSprite(p, c.r * taille * 1.5, c.r * taille * 1.5, couleur(g, g - 2, g + 3, 235 * (1 - recul)))
		end
	end
	if monte < 1 then return end
	local yeux = Vector(14, 0, 131) * taille
	yeux:Rotate(ang)
	local droite = ang:Right() * 7
	render.SetMaterial(lueur)
	render.DrawSprite(pied + yeux + droite, 12, 8, couleur(190, 200, 235, 200 * (1 - recul)))
	render.DrawSprite(pied + yeux - droite, 12, 8, couleur(190, 200, 235, 200 * (1 - recul)))
end

local function effritement(p, t)
	render.SetMaterial(fumee)
	local base = p:GetPos()
	for i = 1, 34 do
		local f = (t * 0.35 + i * 0.137) % 1
		local a = i * 2.4
		local haut = 8 + (i * 17) % 64
		local pos = base + Vector(math.cos(a) * (13 + f * 26), math.sin(a) * (13 + f * 26), haut - f * f * 44)
		render.DrawSprite(pos, 4 + f * 7, 4 + f * 7, couleur(62, 58, 66, 230 * (1 - f)))
	end
end

-- aplats unis (toujours rendus, sans dépendre d'un matériau de particule)
local function sol(q)
	local tr = util.TraceLine({ start = q + Vector(0, 0, 60), endpos = q - Vector(0, 0, 200),
		filter = player.GetAll() })
	return (tr.Hit and not tr.StartSolid) and tr.HitPos + Vector(0, 0, 2) or q + Vector(0, 0, 2)
end

local function trace(p, t)
	local but = p:GetPos()
	local depart = origine(Vector(0, 0, Z))
	local dir = but - depart
	dir.z = 0
	local long = math.max(dir:Length() - R_PUITS, 0)
	dir:Normalize()
	local cote = Vector(-dir.y, dir.x, 0)
	local debut = depart + dir * R_PUITS
	local n = math.Clamp(math.floor(long / 40), 1, 40)
	local points = {}
	for i = 0, n do
		local f = i / n
		local q = debut + dir * (long * f) + cote * math.sin(i * 1.9) * 9 * (1 - f)
		q.z = Lerp(f, depart.z, but.z)
		points[#points + 1] = i == n and Vector(but.x, but.y, but.z + 2) or sol(q)
	end
	render.SetColorMaterial()
	for i = 1, n do render.DrawBeam(points[i], points[i + 1], 30, 0, 1, couleur(14, 10, 20, 235)) end
	for i = 1, n do
		render.DrawBeam(points[i] + vector_up, points[i + 1] + vector_up, 5, 0, 1,
			couleur(150, 120, 215, 190 + math.sin(t * 3 - i * 0.6) * 60))
	end
	-- anneau sous les pieds de la cible : visible en 1re personne en baissant les yeux
	for i = 0, 23 do
		local a, c = i / 24 * 6.2832, (i + 1) / 24 * 6.2832
		render.DrawBeam(points[n + 1] + Vector(math.cos(a), math.sin(a), 0) * 38,
			points[n + 1] + Vector(math.cos(c), math.sin(c), 0) * 38, 6, 0, 1, couleur(150, 120, 215, 220))
	end
end

local function lignes(cible, t)
	local de = origine(Vector(0, 0, Z + 30))
	local col, deja = couleur(150, 125, 205, 255), false
	for i, s in ipairs(ORDRE) do
		for k, p in ipairs(operateurs(s)) do
			deja = deja or p == cible
			filament(de, p:GetPos() + Vector(0, 0, 30), col, 10, i * 3 + k)
		end
	end
	if IsValid(cible) and not deja then filament(de, cible:GetPos() + Vector(0, 0, 30), col, 10, 1) end
end

local function manif(e, t)
	local m = e.manif
	local cible = m.cible and Entity(m.cible)
	silhouette(m, cible, t)
	if m.lignes then lignes(cible, t) end
	if not IsValid(cible) then return end
	if m.cendre then effritement(cible, t) end
	if m.trace then trace(cible, t) end
end

local enCendre = false
hook.Add("PostPlayerDraw", "sceau4_cendre", function(p)
	local m = SCEAU4.etat.manif
	if not m or not m.cendre or m.cible ~= p:EntIndex() then return end
	if enCendre then return end
	enCendre = true
	render.MaterialOverride(blanc)
	render.SetColorModulation(0.2, 0.19, 0.22)
	render.SetBlend(0.72)
	p:DrawModel()
	enCendre = false
	render.SetBlend(1)
	render.SetColorModulation(1, 1, 1)
	render.MaterialOverride(nil)
end)

------------------------------------------------------------------ ambiance
local function cendres(t)
	render.SetMaterial(fumee)
	local oeil = EyePos()
	for i = 1, 110 do
		local x = ((i * 977 + t * (22 + i % 7 * 6)) % 1600) - 800
		local y = ((i * 1543 + t * 9) % 1600) - 800
		local z = ((i * 733) % 420) - 120 + math.sin(t * 0.5 + i) * 14
		local g = 120 + i % 4 * 20
		local taille = 2 + i % 3
		render.DrawSprite(Vector(oeil.x + x, oeil.y + y, oeil.z + z), taille, taille, couleur(g, g, g + 8, 150))
	end
end

local function rafale(t)
	local r = SCEAU4.rafale
	if not r or t - r.t > 2.5 then return end
	local a = r.i / 7 * 6.28 + 1.57
	local depart = origine(Vector(math.cos(a) * 262, math.sin(a) * 262, Z + 6))
	local k = (t - r.t) / 2.5
	render.SetMaterial(fumee)
	for i = 1, 40 do
		local q = depart + Vector(k * (150 + i * 9), math.sin(i * 3.1) * (20 + k * 90), (i % 9) * 6 * k + 3)
		render.DrawSprite(q, 14 + k * 40, 10 + k * 25, couleur(105, 100, 108, 200 * (1 - k)))
	end
end

hook.Add("PostDrawTranslucentRenderables", "sceau4_effets", function(profondeur, fondCiel, ciel3d)
	if profondeur or fondCiel or ciel3d or not SCEAU4.dedans(EyePos()) then return end
	local e, t = SCEAU4.etat, CurTime()
	render.FogMode(MATERIAL_FOG_NONE)
	puits(e)
	for i, s in ipairs(ORDRE) do station(e, i, s, t) end
	visions(e, t)
	sortie(e, t)
	reseau(e, t)
	manif(e, t)
	rafale(t)
	if e.ambiance then cendres(t) end
end)

timer.Create("sceau4_sons", 0.5, 0, function()
	local e = SCEAU4.etat
	local ici = e.pose and SCEAU4.dedans(EyePos())
	local fondu = e.cloture and math.max(0, 1 - (CurTime() - e.cloture) / 16) or 1
	boucle("vent", "ambient/atmosphere/wind_snippet5.wav", (ici and e.ambiance) and 0.5 * fondu or 0, 75)
	local gronde = ici and (e.manif.sil or e.station.puissance == "erreur")
	boucle("grave", "ambient/atmosphere/tunnel1.wav", gronde and 0.8 or 0, 55)
end)

------------------------------------------------------------------ écran : secousse, éclair, feuilles
-- feuilles K1 et K3 : papier abîmé, écriture à la main (polices livrées avec Windows, repli du jeu ailleurs)
local papier = Material("sceau4/papier.png", "smooth")
local echelle = math.max(ScrH() / 1080, 0.75)
-- police manuscrite, avec repli : une police absente mesure comme un nom inexistant
local function largeur(nom, i)
	surface.CreateFont("sceau4_essai_police" .. i, { font = nom, size = 40, extended = true })
	surface.SetFont("sceau4_essai_police" .. i)
	return (surface.GetTextSize("Relevé de clôture, signature de Kuga 0123"))
end
local MANUSCRITE = "Tahoma"
local vide = largeur("police_inexistante_sceau4", 0)
for i, nom in ipairs({ "Ink Free", "Segoe Print", "Comic Sans MS" }) do
	if largeur(nom, i) ~= vide then MANUSCRITE = nom break end
end
surface.CreateFont("sceau4_titre", { font = MANUSCRITE, size = math.floor(34 * echelle), extended = true, weight = 800 })
surface.CreateFont("sceau4_texte", { font = MANUSCRITE, size = math.floor(29 * echelle), extended = true, weight = 600 })

local FIN_K3 = {
	stabiliser = { releve = "complet", ancrage = "stabilisé", note = "La pression est retombée." },
	evacuer = { releve = "partiel", ancrage = "fermeture", note = "Les projections ont été coupées." },
	decharge = { releve = "partiel", ancrage = "dégradé", note = "La station de puissance a cédé." },
}
-- une ligne : texte, ou case à cocher { texte, cochee }
local function lignesDoc()
	if doc.d == "k3" then
		local f = FIN_K3[doc.fin] or {}
		local function case(texte, cle) return { texte, f[cle] == texte } end
		return { "DOCUMENT K3", "RELEVÉ DE CLÔTURE" }, { "Objet : signature de Kuga", "", "Relevé :",
			case("complet", "releve"), case("partiel", "releve"), "", "Ancrage :", case("stabilisé", "ancrage"),
			case("fermeture", "ancrage"), case("dégradé", "ancrage"), "", f.note or "" }
	end
	return { "DOCUMENT K1", "FEUILLE DE RELEVÉ" }, { "Objet : signature de Kuga", "Lieu : la Chambre des Reflets", "", "",
		"Nom : ....................................", "", "Volonté : ...............................", "",
		"Puissance : .............................." }
end

local function hasard(i, k) return (i * 73 + k * 37) % 17 / 16 end
local function encre(a, i, k) return Color(48, 30, 18, a * (0.85 + 0.15 * hasard(k, i))) end

-- mot à mot : encre inégale, ligne un peu de travers
local function ecrire(texte, police, x, y, a, i)
	surface.SetFont(police)
	local espace = surface.GetTextSize(" ")
	local pente, dx, k = (hasard(i, 3) - 0.5) * 0.012, 0, 0
	for mot in string.gmatch(texte, "%S+") do
		k = k + 1
		draw.SimpleText(mot, police, x + dx, y + dx * pente + (hasard(i, k) - 0.5) * 3, encre(a, i, k))
		dx = dx + surface.GetTextSize(mot) + espace
	end
	return dx
end

-- trait tremblé tracé à la main
local function trait(x1, y1, x2, y2, a, i)
	local n, px, py = 10, x1, y1
	surface.SetDrawColor(48, 30, 18, a * 0.9)
	for k = 1, n do
		local x, y = x1 + (x2 - x1) * k / n, y1 + (y2 - y1) * k / n + (hasard(i, k) - 0.5) * 2.5
		surface.DrawLine(px, py, x, y)
		surface.DrawLine(px, py + 1, x, y + 1)
		px, py = x, y
	end
end

local function fermerDoc()
	if doc then doc.ferme = doc.ferme or CurTime() end
end

local function feuille(t)
	if not doc then return end
	if t - doc.t > 40 then fermerDoc() end
	local k = math.min(1, t - doc.t)
	if doc.ferme then k = math.min(k, 1 - (t - doc.ferme)) end
	if doc.ferme and k <= 0 then doc = nil return end
	local a = 255 * math.max(k, 0)
	local h = math.floor(ScrH() * 0.72)
	local w = math.floor(h * 1024 / 1448)
	local x, y = math.floor((ScrW() - w) / 2), math.floor((ScrH() - h) / 2)
	local centre = Vector(ScrW() / 2, ScrH() / 2, 0)
	local m = Matrix()
	m:Translate(centre)
	m:Rotate(Angle(0, 1.5, 0))
	m:Translate(-centre)
	cam.PushModelMatrix(m)
	surface.SetMaterial(papier)
	for i = 3, 1, -1 do
		surface.SetDrawColor(0, 0, 0, a * 0.16)
		surface.DrawTexturedRect(x + i * 5, y + i * 6, w, h)
	end
	surface.SetDrawColor(255, 255, 255, a)
	surface.DrawTexturedRect(x, y, w, h)
	local marge = math.floor(w * 110 / 1024) + 8
	local pas = math.floor(36 * h / 778)
	local titres, lignes = lignesDoc()
	surface.SetFont("sceau4_titre")
	for i, titre in ipairs(titres) do
		local large, haut = surface.GetTextSize(titre)
		local tx, ty = x + (w - large) / 2, y + marge + (i - 1) * haut
		ecrire(titre, "sceau4_titre", tx, ty, a, i)
		if i == #titres then trait(tx - 6, ty + haut + 2, tx + large + 6, ty + haut - 1, a, 5) end
	end
	local haut = y + marge + math.floor(105 * echelle)
	for i, l in ipairs(lignes) do
		local ly = haut + (i - 1) * pas
		if istable(l) then
			local cx, c = x + marge + 24, math.floor(pas * 0.52)
			local cy = ly + (pas - c) / 2 - 2
			trait(cx, cy, cx + c, cy, a, i) trait(cx + c, cy, cx + c, cy + c, a, i + 1)
			trait(cx + c, cy + c, cx, cy + c, a, i + 2) trait(cx, cy + c, cx, cy, a, i + 3)
			if l[2] then
				trait(cx - 3, cy - 2, cx + c + 5, cy + c + 3, a, i + 4)
				trait(cx + c + 4, cy - 5, cx - 4, cy + c + 4, a, i + 5)
			end
			ecrire(l[1], "sceau4_texte", cx + c + 16, ly, a, i)
		elseif l ~= "" then
			ecrire(l, "sceau4_texte", x + marge, ly, a, i)
		end
	end
	cam.PopModelMatrix()
end
concommand.Add("sceau4_ranger", fermerDoc)
hook.Add("PlayerBindPress", "sceau4_doc", function(_, bind, presse)
	if presse and doc and CurTime() - doc.t > 0.5 and string.find(bind, "+use", 1, true) then fermerDoc() end
end)
hook.Add("OnPauseMenuShow", "sceau4_doc", function()
	if doc and not doc.ferme then
		fermerDoc()
		return false
	end
end)

hook.Add("HUDPaint", "sceau4_ecran", function()
	local t = CurTime()
	if flash and t - flash < 1.2 then
		surface.SetDrawColor(225, 228, 240, 210 * (1 - (t - flash) / 1.2))
		surface.DrawRect(0, 0, ScrW(), ScrH())
	end
	if choc > 0 and t - choc < 1.5 then
		surface.SetDrawColor(0, 0, 0, 150 * (1 - (t - choc) / 1.5))
		surface.DrawRect(0, 0, ScrW(), ScrH())
	end
	feuille(t)
end)

SCEAU4.surEtat = function()
	if not SCEAU4.etat.pose then
		taire()
		doc, SCEAU4.rafale = nil, nil
	end
end
