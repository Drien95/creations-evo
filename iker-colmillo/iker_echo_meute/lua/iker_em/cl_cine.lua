-- La cinématique de fin (5 plans validés le 07/12) : il est parti, il n'a retrouvé que des traces, la meute se relève,
-- le chef face à lui, puis la chasse reprend vers le croc. Jouée quand le monde revient après le frère.
local EM = IKER_EM
local S = EM.S
-- places et trajets des loups, tenus hors des rochers, des parois et du croc
local T = assert(CompileFile("iker_em/sh_cine.lua"))(EM.C, EM.S)
local FIN = 56
local PLAN2, PLAN3, PLAN4, PLAN5, NOMS = 11, 21, 33, 42, 49.5
local REPLIQUES = { -- début, fin, texte, enregistrement
	{ 3, 10, "Cette nuit-là, c’est lui qui est parti.", "x_1" },
	{ 13, 20, "Il a dit qu’on l’avait abandonné. C’était moins lourd.", "x_2" },
	{ 24, 31, "Eux n’ont jamais cessé d’attendre.", "x_3" },
	{ 35, 40.5, "Cette fois, reste.", "x_4" },
	{ 43.5, 48.5, "Caza, Colmillo.", "c7_7" } }
local CENDRE, PATTE = Material("iker_em/disque"), Material("iker_em/patte")
local C -- { o, t0, iker (point), croc, vers, P (trajets), meute, dormeurs, gris, chef, dits }

surface.CreateFont("iker_em_nom", { font = "Trajan Pro", size = math.floor(ScrH() * 0.085), weight = 700, extended = true })

local function adoucir(k) k = math.Clamp(k, 0, 1) return k * k * (3 - 2 * k) end

-- point du monde à « haut » au-dessus du sol, en coordonnées de l'aperçu
local function point(x, z, haut)
	local p = EM.monde(C.o, x, z)
	p.z = EM.sol(C.o, x, z) + (haut or 0)
	return p
end

local function lacet_vers(ux, uz) return math.deg(math.atan2(-uz, ux)) end

function EM.cine_oter()
	if C then
		for _, m in ipairs(C.modeles) do
			if IsValid(m) then m:Remove() end
		end
	end
	C = nil
	for _, nom in ipairs({ "Think", "PostDrawTranslucentRenderables", "HUDPaint", "CalcView", "HUDShouldDraw" }) do
		hook.Remove(nom, "iker_em_cine")
	end
end

local function loup(echelle)
	local m = EM.aides.creer(echelle)
	if m then C.modeles[#C.modeles + 1] = m end
	return m
end

local function poser(m, p, lacet)
	m:SetPos(p)
	m:SetRenderOrigin(p)
	m:SetAngles(Angle(0, lacet, 0))
end

-- les dormeurs de la nuit et le loup gris
local function installer_nuit()
	C.dormeurs = {}
	for i = 1, S.NB - 1 do
		local m = loup(S.ECH)
		if m then
			local q = S.COUCHES[i]
			C.dormeurs[#C.dormeurs + 1] = { m = m, x = q[1], z = q[2], i = i,
				lacet = math.deg(math.atan2(-(S.CROC[2] - q[2]), S.CROC[1] - q[1])) + 70 * (i % 3 - 1) }
		end
	end
	C.gris = loup(S.ECH * 1.1)
	if C.gris then EM.aides.griser(C.gris) end
end

-- la meute relevée autour d'Iker, et le chef entre lui et le croc
local function installer_cercle()
	C.meute = {}
	for _, l in ipairs(C.P.meute) do
		local m = loup(S.ECH)
		if m then C.meute[#C.meute + 1] = { m = m, p = point(l.place[1], l.place[2]), l = l } end
	end
	C.chef = loup(S.ECH * 3.1)
	C.chef_ici = point(C.P.chef_stop[1], C.P.chef_stop[2])
end

local function animer_nuit(t)
	local long = C.P.gris_long
	local retour = t >= PLAN2
	local d = retour and math.max(0, long - (t - PLAN2) * 60) or math.Clamp((t - 5.5) * 80, 0, long)
	local x, z, ux, uz = T.sur(C.P.gris, d) -- en travers de la vue : on le voit de profil
	local cap = lacet_vers(ux, uz) + (retour and 180 or 0)
	if C.gris then
		poser(C.gris, point(x, z), cap)
		local marche = (retour and d > 0) or (not retour and t > 5.5 and d < long)
		if t < 3.7 then EM.aides.pose(C.gris, "couche", (t / 4) % 1)
		elseif t < 5.5 then EM.aides.pose(C.gris, "coucher", 1 - (t - 3.7) / 1.8)
		elseif marche then EM.aides.pose(C.gris, "allure", (d / (S.foulee(70) * 1.1)) % 1, 1)
		else EM.aides.pose(C.gris, "repos", (t / 4) % 1) end
	end
	for _, l in ipairs(C.dormeurs) do
		poser(l.m, point(l.x, l.z), l.lacet)
		EM.aides.pose(l.m, "couche", ((t * 30 + l.i * 37) / 120) % 1)
	end
end

local function animer_cercle(t)
	local course = t - PLAN5
	for _, w in ipairs(C.meute) do
		local l = w.l
		local lacet = (C.iker - w.p):Angle().y
		local p = w.p
		local leve = t - PLAN3 - 1.5 - l.retard * 2
		local d = T.avance(course, l.retard, l.v, l.long)
		if d > 0 then
			local x, z, ux, uz = T.sur(l.trajet, d)
			p, lacet = point(x, z), lacet_vers(ux, uz)
			if d < l.long then EM.aides.pose(w.m, "allure", (d / S.foulee(l.v)) % 1, 2)
			else -- arrivé au pied du croc, il le regarde
				lacet = (C.croc - p):Angle().y
				EM.aides.pose(w.m, "repos", (t / 4 + l.retard) % 1)
			end
		elseif leve < 0 then EM.aides.pose(w.m, "couche", (t / 4) % 1)
		elseif leve < 1.6 then EM.aides.pose(w.m, "coucher", 1 - leve / 1.6)
		else EM.aides.pose(w.m, "repos", (t / 4 + l.retard) % 1) end
		poser(w.m, p, lacet)
	end
	if not C.chef then return end
	local depart, stop = C.P.chef_depart, C.P.chef_stop
	local reste = math.max(0, 1 - (t - PLAN4) / 4) -- part de son arrivée encore à faire
	local p = point(Lerp(reste, stop[1], depart[1]), Lerp(reste, stop[2], depart[2]))
	local lacet = (-C.vers):Angle().y
	local d = T.avance(course, T.CHEF_RETARD, T.CHEF_V, C.P.chef_long)
	if d > 0 then
		local x, z, ux, uz = T.sur(C.P.chef_course, d)
		p, lacet = point(x, z), lacet_vers(ux, uz)
		if d < C.P.chef_long then EM.aides.pose(C.chef, "allure", (d / (S.foulee(35) * 3.1)) % 1, 1)
		else EM.aides.pose(C.chef, "repos", (t / 4) % 1) end
	elseif reste > 0 then
		local fait = T.longueur({ depart, stop }) * (1 - reste)
		EM.aides.pose(C.chef, "allure", (fait / (S.foulee(30) * 3.1)) % 1, 1)
	else EM.aides.pose(C.chef, "repos", (t / 4) % 1) end
	poser(C.chef, p, lacet)
	C.chef_ici = p
end

-- renvoie l'oeil, le point visé et le champ
local function plan(t)
	if t < PLAN2 then
		local k = adoucir(t / PLAN2)
		local oeil = point(EM.VUE_NUIT[1], EM.VUE_NUIT[2], Lerp(k, 260, 150))
		return oeil, point(S.COUCHES[0][1], S.COUCHES[0][2], 40), Lerp(k, 70, 55)
	elseif t < PLAN3 then
		local k = adoucir((t - PLAN2) / (PLAN3 - PLAN2))
		local oeil = point(EM.VUE_NUIT[1], EM.VUE_NUIT[2], Lerp(k, 250, 190))
		return oeil, point(S.COUCHES[0][1], S.COUCHES[0][2], 10), Lerp(k, 66, 48) -- même vue : ils n'y sont plus
	end
	local cote = C.cote
	local tete = C.iker + Vector(0, 0, 60)
	if t < PLAN4 then
		local k = adoucir((t - PLAN3) / (PLAN4 - PLAN3))
		return C.iker - C.vers * Lerp(k, 260, 520) + cote * Lerp(k, 90, 220) + Vector(0, 0, Lerp(k, 90, 230)),
			tete + C.vers * 200, 72
	elseif t < PLAN5 then
		local k = adoucir((t - PLAN4) / (PLAN5 - PLAN4))
		local milieu = C.iker + C.vers * 170
		return milieu + cote * Lerp(k, 600, 500) + Vector(0, 0, Lerp(k, 170, 110)), milieu + Vector(0, 0, 130), 66
	end
	local k = adoucir((t - PLAN5) / (FIN - PLAN5))
	-- derrière le chef qui mène la chasse, puis le regard monte vers le croc
	return C.chef_ici - C.vers * Lerp(k, 520, 760) + cote * Lerp(k, 260, 120) + Vector(0, 0, Lerp(k, 230, 330)),
		LerpVector(adoucir((k - 0.4) / 0.6), C.chef_ici + C.vers * 250 + Vector(0, 0, 90), C.croc + Vector(0, 0, 600)), 78
end

local function vue()
	if not C then return end
	local oeil, vise, champ = plan(CurTime() - C.t0)
	-- jamais dans la pierre : si le décor coupe la ligne, la caméra se rapproche de ce qu'elle filme
	local tr = util.TraceLine({ start = vise, endpos = oeil, filter = player.GetAll() })
	if tr.Hit and not tr.StartSolid then oeil = tr.HitPos + (vise - tr.HitPos):GetNormalized() * 20 end
	return { origin = oeil, angles = (vise - oeil):Angle(), fov = champ, drawviewer = true }
end

-- ce qui reste des dormeurs : les traces de pattes et la cendre qui monte
local function traces(t)
	local k = math.Clamp((t - PLAN2) / 2, 0, 1)
	for _, l in ipairs(C.dormeurs) do
		local p = point(l.x, l.z, 4)
		render.SetMaterial(PATTE)
		for j = 0, 2 do
			local q = point(l.x + j * 26 - 20, l.z + (j % 2) * 18, 4)
			render.DrawQuadEasy(q, vector_up, 22, 22, Color(170, 200, 255, 200 * k), l.lacet)
		end
		render.SetMaterial(CENDRE)
		for j = 1, 5 do
			local monte = ((t * 0.12 + j * 0.2 + l.i * 0.13) % 1)
			local d = Vector(math.sin(l.i * 7 + j * 3) * 40, math.cos(l.i * 5 + j * 2) * 40, 8 + monte * 120)
			local taille = 5 + (j % 3) * 3
			render.DrawSprite(p + d, taille, taille, Color(190, 195, 210, 220 * k * (1 - monte)))
		end
	end
end

local function dessiner()
	if not C then return end
	local t = CurTime() - C.t0
	local liste = {}
	if t < PLAN2 then
		for _, l in ipairs(C.dormeurs) do liste[#liste + 1] = l.m end
	end
	if t < PLAN3 then liste[#liste + 1] = C.gris end
	if t >= PLAN2 and t < PLAN3 then traces(t) end
	if t >= PLAN3 then
		for _, l in ipairs(C.meute) do liste[#liste + 1] = l.m end
		if t >= PLAN4 then liste[#liste + 1] = C.chef end
	end
	for _, m in ipairs(liste) do
		if IsValid(m) then
			render.OverrideDepthEnable(true, true)
			m:DrawModel()
			render.OverrideDepthEnable(false, false)
		end
	end
end

-- noir entre deux plans : à l'ouverture, aux changements de lieu et à la fin
local function noir(t)
	local a = math.max(0, 1 - t / 2.5, (t - (FIN - 1.5)) / 1.5)
	for _, c in ipairs({ PLAN2, PLAN3 }) do a = math.max(a, 1 - math.abs(t - c) / 0.7) end
	return math.min(1, a)
end

local function peindre()
	if not C then return end
	local t = CurTime() - C.t0
	local bande = ScrH() * 0.11
	surface.SetDrawColor(0, 0, 0, 255)
	surface.DrawRect(0, 0, ScrW(), bande)
	surface.DrawRect(0, ScrH() - bande, ScrW(), bande)
	surface.SetDrawColor(0, 0, 0, 255 * noir(t))
	surface.DrawRect(0, 0, ScrW(), ScrH())
	for _, r in ipairs(REPLIQUES) do
		if t >= r[1] and t < r[2] then
			EM.replique(r[3], 255 * math.Clamp(math.min(t - r[1], r[2] - t) / 1, 0, 1))
		end
	end
	if t > NOMS then
		local texte = t < NOMS + 3 and "IKER CORTÉS" or "COLMILLO"
		local depuis = (t - NOMS) % 3
		local alpha = 255 * math.Clamp(math.min(depuis, 3 - depuis) / 0.6, 0, 1)
		draw.SimpleTextOutlined(texte, "iker_em_nom", ScrW() / 2, ScrH() / 2, Color(235, 240, 250, alpha),
			TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, Color(0, 0, 0, alpha * 0.8))
	end
end

local function penser()
	if not C then return end
	local t = CurTime() - C.t0
	if t > FIN then return EM.cine_oter() end
	for k, r in ipairs(REPLIQUES) do
		if t >= r[1] and not C.dits[k] then
			C.dits[k] = true
			EM.voix(r[4])
		end
	end
	if t < PLAN3 then animer_nuit(t) else animer_cercle(t) end
end

-- o : repère gravé ; iker : là où le serveur vient de le poser, au pied du croc
function EM.cine_lancer(o, iker)
	EM.cine_oter()
	C = { o = o, t0 = CurTime(), iker = iker, dits = {}, modeles = {} }
	C.croc = point(S.CROC[1], S.CROC[2])
	local P, raison = T.preparer({ EM.apercu(o, iker) }, EM.VUE_NUIT)
	if not P then
		EM.cine_oter()
		return ErrorNoHalt("[iker_em] cinématique : " .. raison .. "\n")
	end
	C.P = P
	-- l'axe des plans 3 à 5 : d'Iker vers le chef, qui se tient entre lui et le croc
	C.vers = point(P.chef_stop[1], P.chef_stop[2]) - iker
	C.vers.z = 0
	C.vers:Normalize()
	installer_nuit()
	installer_cercle()
	local milieu = iker + C.vers * 170 + Vector(0, 0, 130)
	C.cote = Vector(-C.vers.y, C.vers.x, 0)
	local a = util.TraceLine({ start = milieu, endpos = milieu + C.cote * 600, filter = player.GetAll() })
	local b = util.TraceLine({ start = milieu, endpos = milieu - C.cote * 600, filter = player.GetAll() })
	if b.Fraction > a.Fraction then C.cote = -C.cote end
	hook.Add("Think", "iker_em_cine", penser)
	hook.Add("CalcView", "iker_em_cine", vue)
	hook.Add("HUDPaint", "iker_em_cine", peindre)
	hook.Add("HUDShouldDraw", "iker_em_cine", function(nom) if nom ~= "CHudGMod" then return false end end)
	hook.Add("PostDrawTranslucentRenderables", "iker_em_cine", function(profondeur, ciel)
		if not profondeur and not ciel then dessiner() end
	end)
	EM.regarder(C.croc + Vector(0, 0, 200))
end

net.Receive("iker_em_cine", function()
	local lancer, o, iker = net.ReadBool(), net.ReadVector(), net.ReadVector()
	EM.iker = net.ReadEntity()
	if not lancer then return EM.cine_oter() end
	EM.nuit_oter()
	if EM.arrivee_oter then EM.arrivee_oter() end
	EM.cine_lancer(o, iker)
end)
