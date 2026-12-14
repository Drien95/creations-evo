-- Liberación de Varen, duel : la mise en scène chez chaque joueur. Client seulement, 0 prop.
-- Deux duellistes figés par le serveur (varen_duel_sv.lua). Chez tous : leurs corps jouent la chorégraphie avec leurs
-- vraies armes. Chez eux seulement : une caméra propre à chacun, bandes, lignes de vitesse, éclairs, secousses.
-- Phases (une commande du MJ chacune, rien ne s'enchaîne seul après le combat, qui tourne tant que le MJ parle) :
--   1 ouverture (le trait, la lune, le duel) puis combat   2 le MJ rengaine, la rapière naît dans sa main
--   3 Varen à terre, la rapière sur lui   4 le geste, la rapière rendue
-- Console (chacun chez soi) : varen_duel_cam <0|1>   varen_duel_diag

local VERSION = "v2"
-- le trait (1,1 s), la lune (3,2 s), le face-à-face (2,9 s), les yeux de chacun (2 x 1,2 s)
local OUVERTURE = 9.6
local CYCLE = 16

local D = { varen = nil, mj = nil, phase = 0, t = {} }       -- t[phase] : instant de départ
local scene = nil                      -- ce qui est montré à cette image
local camera = true
local vueChoisie = 0                   -- 0 : ma caméra ; 1 : comme Varen ; 2 : comme le MJ ; 3 : du dehors, les deux à l'image
local MAT_TRAIT
local COUL = Color(235, 242, 255, 255)
local function teinte(a) COUL.a = math.Clamp(a, 0, 255) return COUL end
local panne = {}
local lacher                         -- défini plus bas : rend tout chez moi
local coups, dernierBattement = {}, -1

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function repere() return VarenP1 and VarenP1.repere() or nil end
local function actif() return D.phase > 0 and IsValid(D.varen) and IsValid(D.mj) end
local function duelliste() return actif() and (LocalPlayer() == D.varen or LocalPlayer() == D.mj) end
local function garde(nom, f)
	return function(...)
		if panne[nom] then return end
		local ok, a = pcall(f, ...)
		if not ok then
			panne[nom] = true
			print("[varen_duel] " .. nom .. " arrêté après une erreur : " .. tostring(a))
			if (nom == "corps" or nom == "camera") and lacher then
				pcall(lacher)                        -- jamais de joueur laissé tordu ou sans HUD
				print("[varen_duel] tout est rendu chez moi. Le MJ peut taper varen_stop_tout pour libérer tout le monde.")
			end
			return
		end
		return a
	end
end

-- ---------- la chorégraphie d'un cycle : les corps ----------
-- { instant, pose de Varen, pose du MJ, écart (u), rotation ajoutée (degrés), durée de la transition, coup }
local CHOREE = {
	{ 0.00, "garde", "garde", 96, 0, 0.5 },
	{ 0.75, "garde", "arme_haut", 90, 4, 0.3 },
	{ 1.15, "parade", "frappe", 54, 4, 0.14, 1 },
	{ 1.85, "arme_cote", "parade", 62, 12, 0.28 },
	{ 2.25, "frappe_cote", "parade", 52, 12, 0.13, 1 },
	{ 2.90, "arme_haut", "arme_cote", 76, 22, 0.26 },
	{ 3.25, "frappe", "frappe_cote", 42, 22, 0.12, 2 },
	{ 3.60, "croise", "croise", 40, 30, 0.25 },
	{ 4.40, "croise", "croise", 44, 64, 1.2 },
	{ 6.10, "recul", "recul", 150, 70, 0.22, 1 },
	{ 6.85, "arme_cote", "arme_haut", 160, 70, 0.35 },
	{ 7.45, "estoc", "estoc", 40, 82, 0.16, 3 },
	{ 7.90, "estoc", "estoc", 150, 262, 0.16 },        -- ils se croisent : chacun passe derrière l'autre
	{ 9.50, "fin_frappe", "fin_frappe", 150, 262, 0.3 },
	{ 10.20, "garde", "garde", 120, 268, 0.4 },
	{ 10.80, "frappe", "arme_haut", 50, 276, 0.14, 1 },
	{ 11.20, "arme_cote", "frappe", 50, 290, 0.14, 1 },
	{ 11.60, "frappe_cote", "arme_cote", 48, 304, 0.12, 1 },
	{ 12.00, "arme_haut", "frappe_cote", 48, 318, 0.12, 1 },
	{ 12.40, "frappe", "parade", 46, 330, 0.12, 2 },
	{ 13.10, "arme_haut", "arme_haut", 110, 336, 0.35 },
	{ 13.60, "frappe", "frappe", 38, 340, 0.14, 3 },
	{ 14.00, "croise", "croise", 38, 344, 0.2 },
	{ 15.30, "garde", "garde", 96, 360, 0.5 },
}
local ROTATION_CYCLE = 360

-- ---------- le montage d'un cycle : les caméras, coupées au rythme de la référence ----------
-- { instant, plans possibles (un par cycle, à tour de rôle), effet d'écran }
local MONTAGE = {
	{ 0.00, { "large", "rase", "plonge" } },
	{ 0.75, { "yeux_lui", "visage_lui" } },
	{ 1.15, { "epaule", "profil" } },
	{ 1.50, { "mains", "bas" }, "sombre" },
	{ 1.95, { "bas", "contre" } },
	{ 2.25, { "profil", "epaule" }, "slash" },
	{ 2.90, { "visage_moi", "yeux_moi" } },
	{ 3.25, { "lames", "mains" }, "flou" },
	{ 3.75, { "yeux_lui" }, "bandeau" },
	{ 4.28, { "yeux_moi" }, "bandeau" },                    -- les deux regards, en bandeau
	{ 4.80, { "orbite" }, "sombre" },                      -- le corps à corps : lent, on peut parler
	{ 6.10, { "large", "plonge" } },
	{ 6.60, { "yeux_lui", "yeux_moi" }, "sombre" },
	{ 7.05, { "yeux_moi", "yeux_lui" } },
	{ 7.45, { "profil", "rase" }, "flou" },
	{ 7.90, { "apres" }, "trait" },                        -- le grand plan calme, barré d'un trait
	{ 9.50, { "visage_lui", "contre" } },
	{ 10.20, { "rase", "derriere" } },
	{ 10.80, { "mains", "epaule" } },
	{ 11.20, { "contre", "bas" }, "slash" },
	{ 11.60, { "lames", "mains" } },
	{ 12.00, { "visage_moi", "visage_lui" } },
	{ 12.40, { "bas", "profil" }, "flou" },
	{ 13.10, { "yeux_moi", "yeux_lui" }, "bandeau" },
	{ 13.60, { "lames", "plonge" }, "slash" },
	{ 14.20, { "tourne" }, "sombre" },
}
local DUREE_CYCLE = CYCLE

local function rang(table_, instant)
	local i = 1
	while table_[i + 1] and table_[i + 1][1] <= instant do i = i + 1 end
	return i
end

-- l'état du combat à l'instant a : les corps entre deux étapes, et la coupe de montage en cours
local function combat(a)
	local tour = math.floor(a / DUREE_CYCLE)
	local dans = a - tour * DUREE_CYCLE
	local i = rang(CHOREE, dans)
	local e, avant = CHOREE[i], CHOREE[i - 1] or CHOREE[#CHOREE]
	local k = lisse(0, e[6], dans - e[1])
	local rotationAvant = avant[5] - (i == 1 and ROTATION_CYCLE or 0)
	local j = rang(MONTAGE, dans)
	local m = MONTAGE[j]
	return {
		deV = avant[2], versV = e[2], deM = avant[3], versM = e[3], k = k,
		ecart = Lerp(k, avant[4], e[4]), rotation = tour * ROTATION_CYCLE + Lerp(k, rotationAvant, e[5]),
		coup = e[7], battement = tour * 100 + i,
		plan = m[2][(tour % #m[2]) + 1], effet = m[3], depuis = dans - m[1], coupe = tour * 100 + j,
	}
end

-- ---------- la fin : les mêmes personnages, posés ----------
local COUP_FINAL = 0.75                -- après « arme » : l'instant où l'épée de Varen s'envole
-- { instant, pose, durée de la transition (adoucie) }
local GESTE = { { 0, "pointe", 0.3 }, { 0.35, "moulinet", 0.4 }, { 1.55, "salut", 0.55 }, { 2.7, "fourreau_haut", 0.55 },
	{ 3.25, "fourreau_bas", 2.15 }, { 6.5, "rengaine", 0.8 }, { 7.8, "libre", 0.7 } }
local RANGE_DEBUT, RANGE_FIN = 3.2, 5.4      -- la lame glisse au fourreau
local DISPARAIT = 6.0                         -- puis fourreau et rapière s'en vont

local function etape(table_, a)
	local i = 1
	while table_[i + 1] and table_[i + 1][1] <= a do i = i + 1 end
	return i
end
-- phase 2 : { instant, pose de Varen, pose du MJ, écart, transition }
local FINALE = {
	{ 0.00, "garde", "arme_haut", 66, 0.45 },
	{ 0.55, "parade", "frappe", 52, 0.18 },
	{ 0.75, "recul", "fin_frappe", 112, 0.3 },
	{ 1.80, "essouffle", "fin_frappe", 112, 0.8 },
	{ 4.40, "essouffle", "rengaine", 96, 0.7 },
	{ 5.30, "essouffle", "main_tendue", 80, 0.9 },
}
local function fin(maintenant)
	local depart = D.depart or { ecart = 96, rotation = 0, versV = "garde", versM = "garde" }
	local tourFace = 360 * math.floor(depart.rotation / 360 + 0.5)     -- ils reviennent sur l'axe de la dalle
	local a2 = maintenant - D.t[2]
	if D.phase == 2 then
		local i = etape(FINALE, a2)
		local e, avant = FINALE[i], FINALE[i - 1] or { 0, depart.versV, depart.versM, depart.ecart }
		local k = lisse(0, e[5], a2 - e[1])
		return { deV = avant[2], versV = e[2], deM = avant[3], versM = e[3], k = k, ecart = Lerp(k, avant[4], e[4]),
			rotation = Lerp(lisse(0, 0.5, a2), depart.rotation, tourFace) }
	end
	local s = { rotation = tourFace, k = 1 }
	local a3 = maintenant - D.t[3]
	if D.phase == 3 then
		s.ecart = 80 - 6 * lisse(0, 1.2, a3)
		s.deV, s.versV, s.k = "essouffle", "a_terre", lisse(0, 0.85, a3)
		s.deM, s.versM = "main_tendue", "pointe"
		return s
	end
	local a4 = maintenant - D.t[4]
	s.ecart = 74
	s.deV, s.versV = "a_terre", "a_terre"
	local i = etape(GESTE, a4)
	s.versM, s.deM = GESTE[i][2], (GESTE[i - 1] or GESTE[1])[2]
	s.kM = lisse(0, GESTE[i][3], a4 - GESTE[i][1])
	if VarenDuelOs then VarenDuelOs.tour = math.Clamp((a4 - 0.35) / 1.2, 0, 1) * math.pi * 2 end     -- un moulinet
	return s
end

-- le fourreau, à la hanche gauche du MJ : son entrée et sa direction (vers l'arrière et le bas)
local function fourreau(s)
	local face = Angle(0, s.faceM:Angle().y, 0)
	local avant, droite = face:Forward(), face:Right()
	local entree = s.posM + s.haut * 36 - droite * 9 + avant * 8.5
	return entree, (-avant * 0.62 - droite * 0.3 - s.haut * 0.72):GetNormalized(), avant, droite
end
-- les mains du MJ pendant qu'il range : la droite part loin devant l'entrée et la rejoint, la gauche tient le fourreau
local function viserFourreau(maintenant)
	if D.phase ~= 4 or not scene then return end
	local entree, axe = fourreau(scene)
	local k = lisse(RANGE_DEBUT, RANGE_FIN, maintenant - D.t[4])
	VarenDuelOs.viser(D.mj, entree - axe * Lerp(k, 24, 6), entree + axe * 3)
end

local function etatScene(maintenant)
	if D.phase == 1 then
		local a = maintenant - D.t[1] - OUVERTURE
		if a < 0 then return { ecart = 150, rotation = 0, deV = "garde", versV = "garde", deM = "garde", versM = "garde", k = 1, attente = true } end
		return combat(a)
	end
	return fin(maintenant)
end

-- où se tient chacun : centre de la dalle, l'axe du duel tourne autour de lui
local function placer(e, s)
	local r = math.rad(s.rotation - 90)
	local dx, dy = math.cos(r), math.sin(r)
	local h = s.ecart / 2
	local v = e:LocalToWorld(Vector(dx * h, dy * h, 5))
	local m = e:LocalToWorld(Vector(-dx * h, -dy * h, 5))
	local faceV = (m - v):Angle()
	faceV.p, faceV.r = 0, 0
	local faceM = Angle(0, faceV.y + 180, 0)
	return v, faceV, m, faceM
end

local function animer()
	if not actif() then return end
	local e = repere()
	if not e then return end
	local maintenant = CurTime()
	local s = etatScene(maintenant)
	local v, faceV, m, faceM = placer(e, s)
	local sol = e:LocalToWorld(Vector(0, 0, 3.75)).z
	for _, q in ipairs({ { D.varen, v, faceV, s.deV, s.versV, s.k }, { D.mj, m, faceM, s.deM, s.versM, s.kM or s.k } }) do
		local p = q[1]
		p:SetRenderAngles(q[3])
		for _, nom in ipairs({ "aim_yaw", "aim_pitch", "head_yaw", "head_pitch", "body_yaw", "move_x", "move_y" }) do
			p:SetPoseParameter(nom, 0)
		end
		VarenDuelOs.tenir(p, q[4], q[5], q[6], sol)
		VarenDuelOs.placer(p, q[2], q[3])
		if p == D.mj then viserFourreau(maintenant) end
	end
	local haut = e:GetUp()
	local os = D.mj:LookupBone("ValveBiped.Bip01_R_Hand")
	local main = os and D.mj:GetBonePosition(os)
	if not main or main:DistToSqr(m) > 14400 then main = m + haut * 36 end
	local function os_(p, nom, repli)
		local i = p:LookupBone(nom)
		local pos = i and p:GetBonePosition(i)
		if not pos or pos:DistToSqr(repli) > 14400 then return repli end
		return pos
	end
	scene = { s = s, posV = v, posM = m, torseV = v + haut * 48, torseM = m + haut * 48, mainM = main,
		mainV = os_(D.varen, "ValveBiped.Bip01_R_Hand", v + haut * 40),
		teteV = os_(D.varen, "ValveBiped.Bip01_Head1", v + haut * 62), teteM = os_(D.mj, "ValveBiped.Bip01_Head1", m + haut * 62),
		faceV = faceV:Forward(), faceM = faceM:Forward(),
		milieu = (v + m) / 2 + haut * 50, maintenant = maintenant, haut = haut }
end
hook.Add("PreRender", "varen_duel_corps", garde("corps", animer))
local orphelin = nil                 -- depuis quand un duel tourne sans ses deux duellistes
hook.Add("Think", "varen_duel_ecran_nu", function()
	local mien = camera and not panne.camera and scene ~= nil and duelliste() and repere() ~= nil
	if VarenDuelHud then VarenDuelHud.regler(mien) end
	if VarenSecours then
		VarenSecours.camera(mien)
		if actif() then
			VarenSecours.toucher(D.varen)
			VarenSecours.toucher(D.mj)
		end
	end
	-- un duelliste disparu et aucun « stop » reçu : on se défait seul au bout de 3 s
	if D.phase > 0 and not actif() then
		orphelin = orphelin or RealTime()
		if RealTime() - orphelin > 3 then pcall(lacher) end
	else
		orphelin = nil
	end
end)
if VarenSecours then
	VarenSecours.inscrire("duel", function()
		lacher()
		D.varen, D.mj, panne, vueChoisie, camera = nil, nil, {}, 0, true
		if VarenDuelHud then VarenDuelHud.regler(false) end
	end)
end
-- ---------- les coups : son, éclair, secousse, étincelles ----------
local SONS = {
	choc = { "physics/metal/metal_solid_impact_hard1.wav", "physics/metal/metal_solid_impact_hard4.wav",
		"physics/metal/metal_solid_impact_hard5.wav" },
	fer = { "physics/metal/weapon_impact_hard1.wav", "physics/metal/weapon_impact_hard2.wav", "physics/metal/weapon_impact_hard3.wav" },
	boum = { "physics/concrete/boulder_impact_hard1.wav", "physics/concrete/boulder_impact_hard2.wav" },
	air = { "weapons/iceaxe/iceaxe_swing1.wav" },
}
local function jouer(nom, volume, hauteur)
	if not repere() then return end
	local l = SONS[nom]
	local ou = scene and scene.milieu or LocalPlayer():GetPos()
	sound.Play(l[math.random(#l)], ou, 80, hauteur or 100, volume or 1)
end
-- ---------- ce qui vole : éclats de dalle arrachés et lames d'argent, ralentis en l'air ----------
local volants = {}
local function voler(centre, force, sansLames)
	local sol = scene.posV.z
	for i = 1, 7 * force do
		local a, h = math.random() * math.pi * 2, math.random()
		volants[#volants + 1] = { t = CurTime(), lame = not sansLames and i % 3 == 0, i = 1 + (i % 12), ech = 0.07 + 0.16 * h * h,
			p = Vector(centre.x + math.cos(a) * 24, centre.y + math.sin(a) * 24, sol + 4),
			v = Vector(math.cos(a) * (60 + 150 * h), math.sin(a) * (60 + 150 * h), 90 + 190 * math.random()),
			tour = Angle(math.random(-260, 260), math.random(-260, 260), math.random(-260, 260)), sol = sol }
	end
	while #volants > 48 do table.remove(volants, 1) end
end
local function dessinerVolants()
	if not VarenObjets or not VarenObjets.dessinerDebris then return end
	local t = CurTime()
	for k = #volants, 1, -1 do
		local o = volants[k]
		local a = t - o.t
		if a > 3.4 then table.remove(volants, k)
		else
			-- le temps s'étire au sommet : ils restent suspendus, comme dans un ralenti
			local u = a < 0.35 and a or 0.35 + (a - 0.35) * 0.32
			local pos = o.p + o.v * u
			pos.z = pos.z - 190 * u * u
			if pos.z < o.sol then pos.z = o.sol end
			local angle = Angle(o.tour.p * u, o.tour.y * u, o.tour.r * u)
			local reste = 1 - lisse(2.6, 3.4, a)
			if o.lame then
				local axe = angle:Forward()
				VarenObjets.dessinerLame(pos, axe, angle:Right(), 0.55 * reste, 1)
				render.SetMaterial(MAT_TRAIT)
				render.DrawBeam(pos - o.v:GetNormalized() * (44 * math.max(0, 0.6 - a)), pos, 1.4, 0, 1, teinte(150 * reste))
			else
				VarenObjets.dessinerDebris(o.i, pos, angle, o.ech * reste)
			end
		end
	end
end

local function frapper(force, sansLames)
	local c = { t = CurTime(), force = force, graine = math.random() * 100, pos = scene.milieu }
	coups[#coups + 1] = c
	if #coups > 6 then table.remove(coups, 1) end
	jouer("choc", 0.55 + 0.12 * force, 112 - 6 * force)
	jouer("fer", 0.5, 130)
	if force >= 2 then
		jouer("boum", 0.35 + 0.15 * (force - 2), 62)
		voler(scene.posV:Distance(scene.posM) < 90 and scene.milieu or (scene.posV + scene.posM) / 2, force, sansLames)
	end
end
-- ---------- le désarmement : SON arme (son modèle) s'envole, tourne, retombe et reste au sol ----------
-- ce qu'il tient vraiment, en candidats dans l'ordre : son cosmétique en main, les pièces dessinées par son arme, puis le
-- modèle que l'arme déclare. Chaque candidat doit avoir une forme de lame (sinon : l'épée de remplacement du râtelier).
-- Vu sur EVO le 06/12 et le 14/12 : beaucoup d'épées de serveur déclarent un bouche-trou (un cube) et dessinent la vraie
-- lame à part ; copier le modèle déclaré faisait voler un cube.
local function osDeMain(e)
	for i = 0, (e:GetBoneCount() or 1) - 1 do
		if string.find(e:GetBoneName(i) or "", "R_Hand", 1, true) then return i end
	end
	return 0
end
-- une lame : un axe bien plus long que les deux autres (un cube, une plaque ou une boule ne passent pas)
local function formeDeLame(taille)
	local t = { math.abs(taille.x), math.abs(taille.y), math.abs(taille.z) }
	table.sort(t, function(a, b) return a > b end)
	return t[1] >= 18 and t[2] <= t[1] * 0.4
end
-- la copie, sa matrice de départ (là où est l'original), son centre et l'axe de la lame ; nil si ce n'est pas une lame
local function mesurer(copie, depart, echelle)
	local mini, maxi = copie:GetModelBounds()
	mini, maxi = mini * echelle, maxi * echelle
	local taille = maxi - mini
	if not formeDeLame(taille) then copie:Remove() return nil end
	local axe = Vector(1, 0, 0)
	if taille.y > taille.x and taille.y >= taille.z then axe = Vector(0, 1, 0)
	elseif taille.z > taille.x and taille.z > taille.y then axe = Vector(0, 0, 1) end
	local centreLocal = (mini + maxi) / 2
	local lame = depart * (centreLocal + axe) - depart * centreLocal
	lame:Normalize()
	return copie, depart, depart * centreLocal, lame
end
local function nouvelleCopie(chemin)
	if not isstring(chemin) or chemin == "" or not (util.IsValidModel(chemin) or file.Exists(chemin, "GAME")) then return nil end
	local copie = ClientsideModel(chemin, RENDERGROUP_OPAQUE)
	if not IsValid(copie) then return nil end
	copie:SetNoDraw(true)
	copie.varenInterne = true
	copie:SetPos(vector_origin)
	copie:SetAngles(angle_zero)
	copie:SetupBones()
	return copie
end
-- une copie du même modèle, et la matrice qui la pose exactement là où est l'original (bonemerge compris : on lit
-- l'os de l'objet, pas ses angles)
local function copier(source, chemin)
	local copie = nouvelleCopie(chemin)
	if not copie then return nil end
	source:SetupBones()
	local i = osDeMain(source)
	local j = copie:LookupBone(source:GetBoneName(i) or "") or 0
	local ici, la = source:GetBoneMatrix(i), copie:GetBoneMatrix(j)
	local depart = Matrix()
	if ici and la then
		depart = ici * la:GetInverseTR()
	else
		depart:SetTranslation(source:GetPos())
		depart:SetAngles(source:GetAngles())
	end
	return mesurer(copie, depart, 1)
end
-- les pièces que l'arme dessine elle-même (armes du « SWEP Construction Kit » : table WElements, chaque pièce a son
-- modelEnt posé à la dernière image) : la plus longue, copiée à sa place, avec sa taille, sa peau et sa matière
local function copierPieces(arme)
	local liste = istable(arme.WElements) and arme.WElements or nil
	if not liste then return nil end
	local choix, long = nil, 0
	for _, v in pairs(liste) do
		local e = istable(v) and v.modelEnt
		if IsValid(e) and v.type == "Model" then
			local echelle = isvector(v.size) and v.size or Vector(1, 1, 1)
			local mini, maxi = e:GetModelBounds()
			local l = ((maxi - mini) * echelle):Length()
			if l > long then choix, long = v, l end
		end
	end
	if not choix then return nil end
	local copie = nouvelleCopie(choix.modelEnt:GetModel())
	if not copie then return nil end
	local echelle = isvector(choix.size) and choix.size or Vector(1, 1, 1)
	if echelle ~= Vector(1, 1, 1) then
		local m = Matrix()
		m:Scale(echelle)
		copie:EnableMatrix("RenderMultiply", m)
	end
	copie:SetSkin(choix.modelEnt:GetSkin() or 0)
	if isstring(choix.material) and choix.material ~= "" then copie:SetMaterial(choix.material) end
	local depart = Matrix()
	depart:SetTranslation(choix.modelEnt:GetPos())
	depart:SetAngles(choix.modelEnt:GetAngles())
	return mesurer(copie, depart, echelle)
end
-- le premier candidat qui a une forme de lame : copie, départ, centre, lame (ou rien)
local function copierTenu(p)
	local objet = VarenCosmetiques and VarenCosmetiques.enMain(p)
	if IsValid(objet) then
		local c, d, ce, l = copier(objet, objet:GetModel())
		if c then return c, d, ce, l end
	end
	local arme = p:GetActiveWeapon()
	if not IsValid(arme) then return nil end
	local c, d, ce, l = copierPieces(arme)
	if c then return c, d, ce, l end
	return copier(arme, (arme.WorldModel ~= "" and arme.WorldModel) or arme:GetModel())
end

local function desarmer(age)
	local p = D.varen
	local os = p:LookupBone("ValveBiped.Bip01_R_Hand")
	local main = os and p:GetBonePosition(os) or scene.posV + scene.haut * 40
	local arriere = -scene.faceV
	local flanc = arriere:Cross(scene.haut)
	local chute = scene.posV + arriere * 92 + flanc * 38
	chute.z = scene.posV.z - 3
	local ok, modele, depart, centre, lame = pcall(copierTenu, p)
	if not ok then modele, depart, centre, lame = nil, nil, nil, nil end
	D.envol = { t = CurTime() - age, de = centre or main, a = chute, modele = modele, depart = depart, centre = centre,
		lame = lame, pose = age > 2 }
end
local VOL = 2.1                                  -- secondes en l'air : vite au départ, suspendue au sommet
local function trajet(a)
	local x = math.Clamp(a / VOL, 0, 1) * 2 - 1
	local u = 0.5 + 0.5 * (x < 0 and -1 or 1) * math.abs(x) ^ 1.7
	local o = D.envol
	local pos = LerpVector(u, o.de, o.a)
	pos.z = pos.z + 115 * 4 * u * (1 - u)
	return pos, u
end
local function dessinerEnvol()
	local o = D.envol
	if not o then return end
	local a = CurTime() - o.t
	local pos, u = trajet(a)
	local tour = (1 - u) * 1260
	if o.modele then
		-- il part de sa pose réelle, tourne sur lui-même, et finit sa lame couchée sur le sol
		local aPlat = Vector(0.86, 0.5, -0.04):GetNormalized()
		local pivot = o.lame:Cross(aPlat)
		local angleFin = math.deg(math.atan2(pivot:Length(), o.lame:Dot(aPlat)))
		if pivot:LengthSqr() < 0.001 then pivot = Vector(0, 0, 1) end
		pivot:Normalize()
		local couche, vrille = Angle(0, 0, 0), Angle(0, 0, 0)
		couche:RotateAroundAxis(pivot, angleFin * lisse(0.55, 1, u))
		vrille:RotateAroundAxis(Vector(0.35, 0.94, 0), u < 1 and (u * 1440) % 360 or 0)
		local m = Matrix()
		m:SetTranslation(pos)
		m:Rotate(vrille)
		m:Rotate(couche)
		m:Translate(-o.centre)
		m = m * o.depart
		o.modele:SetPos(m:GetTranslation())
		o.modele:SetAngles(m:GetAngles())
		o.modele:SetupBones()
		render.SuppressEngineLighting(true)
		render.ResetModelLighting(0.75, 0.78, 0.88)
		o.modele:DrawModel()
		render.SuppressEngineLighting(false)
	elseif VarenObjets and VarenObjets.dessinerLame then
		-- sans modèle lisible : une épée du râtelier, qui finit plantée, la pointe en bas
		local axe = Angle(tour + 78, 25, 0):Forward()
		if u >= 1 then axe = Vector(0.2, 0.08, -0.97):GetNormalized() pos = pos + Vector(0, 0, 38) end
		VarenObjets.dessinerLame(pos, axe, Vector(0, 1, 0), 0.68, 1)
	end
	if u < 0.96 then                              -- son sillage d'argent
		render.SetMaterial(MAT_TRAIT)
		local avant = pos
		for i = 1, 8 do
			local q = trajet(math.max(0, a - 0.035 * i))
			render.DrawBeam(avant, q, 2.2 * (1 - i / 9), 0, 1, teinte(170 * (1 - i / 9)))
			avant = q
		end
	elseif not o.pose then
		o.pose = true
		jouer("fer", 0.9, 90)
	end
end
local function jeterEnvol()
	if D.envol and IsValid(D.envol.modele) then D.envol.modele:Remove() end
	D.envol = nil
end

local function suivreCoups()
	if scene and D.phase >= 2 and not D.envol and CurTime() - D.t[2] >= COUP_FINAL then
		local age = CurTime() - D.t[2] - COUP_FINAL
		if age < 1 then frapper(3, true) end
		desarmer(age)
	end
	if not scene or D.phase ~= 1 or scene.s.attente then return end
	local s = scene.s
	if s.battement == dernierBattement then return end
	-- le coup tombe quand le geste arrive : au bout de la transition
	if s.k < 0.85 then return end
	dernierBattement = s.battement
	if s.coup then frapper(s.coup) else jouer("air", 0.6, 90) end
end
hook.Add("Think", "varen_duel_coups", garde("coups", suivreCoups))

MAT_TRAIT = CreateMaterial("varen_duel_trait_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$additive"] = 1, ["$nocull"] = 1 })
local MAT_APLAT = CreateMaterial("varen_duel_aplat_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$nocull"] = 1, ["$translucent"] = 1 })
local LUEUR = Material("sprites/light_glow02_add")

local function dessinerCoups()
	local t = CurTime()
	for _, c in ipairs(coups) do
		local a = t - c.t
		if a < 0.55 then
			local reste = 1 - a / 0.55
			local ou = c.pos
			local pres = math.Clamp((EyePos():Distance(ou) - 20) / 150, 0.22, 1)
			render.SetMaterial(LUEUR)
			local halo = (18 + 14 * c.force) * reste * reste * (0.4 + 0.6 * pres)
			render.DrawSprite(ou, halo, halo, teinte(255 * reste))
			render.SetMaterial(MAT_TRAIT)
			for i = 1, 10 + 6 * c.force do          -- des éclats en traits droits, comme à la plume
				local x, y, z = math.sin(c.graine + i * 12.9), math.sin(c.graine * 2 + i * 4.1), math.sin(c.graine * 3 + i * 7.7)
				local d = Vector(x, y, z):GetNormalized()
				local loin = 4 + (20 + 12 * c.force) * (a / 0.55) ^ 0.5 * (0.5 + 0.5 * math.abs(math.sin(i * 3.3)))
				render.DrawBeam(ou + d * (loin * 0.6), ou + d * loin, (0.2 + 0.7 * reste) * pres, 0, 1, teinte(255 * reste))
			end
			if c.force >= 2 then                     -- l'onde, à plat, qui s'ouvre
				local r = 12 + 190 * a / 0.55
				local avant = nil
				for i = 0, 40 do
					local u = i / 40 * math.pi * 2
					local q = ou + Vector(math.cos(u) * r, math.sin(u) * r, -30)
					if avant then render.DrawBeam(avant, q, 2.4 * reste, 0, 1, teinte(190 * reste)) end
					avant = q
				end
			end
		end
	end
end

-- ---------- la rapière du MJ : elle naît dans sa main, le désigne, salue, puis rentre au fourreau ----------
local NAIT_DEBUT, NAIT_FIN = 5.8, 8.2            -- après « arme »
local function formee(maintenant)
	if D.phase < 2 then return 0 end
	local f = lisse(NAIT_DEBUT, NAIT_FIN, maintenant - D.t[2])
	if D.phase == 4 then f = f * (1 - lisse(DISPARAIT, DISPARAIT + 0.8, maintenant - D.t[4])) end
	return f
end
local function mainDroite(p)
	local centre, ligne = VarenDuelOs.poing(p)
	if centre then return centre, ligne end
	local i = p:LookupBone("ValveBiped.Bip01_R_Hand")
	if not i then return nil end
	p:SetupBones()
	local m = p:GetBoneMatrix(i)
	return m and m:GetTranslation() + m:GetForward() * 3.2 or nil       -- le creux de la paume
end
local function melange(k, a, b) return LerpVector(k, a, b):GetNormalized() end
-- la direction de la lame depuis la main, selon le temps du geste
local function orientation(main, maintenant)
	local face = Angle(0, scene.faceM:Angle().y, 0)
	local avant, droite, haut = face:Forward(), face:Right(), scene.haut
	local versLui = (scene.torseV - haut * 24 - main):GetNormalized()
	if D.phase ~= 4 then return versLui, droite end
	local a = maintenant - D.t[4]
	local axe = versLui
	if a < 1.55 then                             -- le moulinet : un cercle dans le plan devant lui
		local u = VarenDuelOs.tour
		local rond = (avant * 0.45 + droite * math.sin(u) * 0.9 + haut * math.cos(u) * 0.9):GetNormalized()
		axe = melange(lisse(0.35, 0.65, a) * (1 - lisse(1.3, 1.55, a)), versLui, rond)
	elseif a < 2.7 then                          -- le salut : lame droite devant le visage
		axe = melange(lisse(1.55, 2.0, a), versLui, (haut + avant * 0.1):GetNormalized())
	else                                         -- au fourreau : la lame part de la main et entre par l'ouverture
		local entree = fourreau(scene)
		local vers = entree - main
		if vers:LengthSqr() < 1 then vers = -haut end
		axe = melange(lisse(2.7, RANGE_DEBUT, a), (haut + avant * 0.1):GetNormalized(), vers:GetNormalized())
	end
	local cote = droite - axe * droite:Dot(axe)
	return axe, cote:GetNormalized()
end

local function dessinerFourreau(maintenant)
	local a = maintenant - D.t[4]
	local n = lisse(2.5, 3.0, a) * (1 - lisse(DISPARAIT, DISPARAIT + 0.8, a))
	if n <= 0.02 then return end
	local entree, axe = fourreau(scene)
	local bout = entree + axe * 40
	render.SetMaterial(MAT_APLAT)
	render.StartBeam(3)
	render.AddBeam(entree, 3.4 * n, 0, Color(22, 20, 26, 255 * n))
	render.AddBeam(entree + axe * 34, 2.5 * n, 0.8, Color(22, 20, 26, 255 * n))
	render.AddBeam(bout, 0.8 * n, 1, Color(22, 20, 26, 255 * n))
	render.EndBeam()
	render.SetMaterial(MAT_TRAIT)                -- la chape d'argent à l'entrée, la bouterolle au bout
	local travers = axe:Cross(EyePos() - entree):GetNormalized()
	for _, d in ipairs({ 0, 2.4, 36 }) do          -- deux anneaux à la chape, un à la bouterolle
		local ici, demi = entree + axe * d, d > 30 and 1.2 or 1.8
		render.DrawBeam(ici - travers * demi, ici + travers * demi, 0.5 * n, 0, 1, teinte(150 * n))
	end
	render.DrawBeam(entree + travers * 1.25, bout + travers * 0.35, 0.22 * n, 0, 1, teinte(80 * n))   -- l'arête qui prend la lune
end

local function dessinerRapiere()
	if not scene or D.phase < 2 then return end
	local maintenant = CurTime()
	local part = formee(maintenant)
	local main, ligne = mainDroite(D.mj)
	if not main then return end
	local voulu, cote = orientation(main, maintenant)
	VarenDuelOs.orienter(D.mj, voulu)               -- le poignet se tourne vers cette direction
	-- le manche reste dans le poing : la lame prend surtout la direction des phalanges, sauf pour entrer au fourreau
	local axe = voulu
	if ligne then
		local rentre = D.phase == 4 and lisse(2.7, RANGE_DEBUT, maintenant - D.t[4]) or 0
		axe = LerpVector(0.55 + 0.45 * rentre, ligne, voulu):GetNormalized()
		cote = (cote - axe * cote:Dot(axe)):GetNormalized()
	end
	if D.phase == 4 then dessinerFourreau(maintenant) end
	-- les fils d'argent qui la tissent, puis qui la reprennent
	local tisse = lisse(NAIT_DEBUT - 0.4, NAIT_DEBUT + 0.4, maintenant - D.t[2]) * (1 - lisse(NAIT_FIN - 0.4, NAIT_FIN + 0.6, maintenant - D.t[2]))
	if D.phase == 4 then tisse = lisse(DISPARAIT - 0.2, DISPARAIT + 0.3, maintenant - D.t[4]) * (1 - lisse(DISPARAIT + 0.8, DISPARAIT + 1.5, maintenant - D.t[4])) end
	if tisse > 0.02 then
		render.SetMaterial(MAT_TRAIT)
		for i = 1, 20 do
			local g = (i * 0.618 + maintenant * (D.phase == 4 and -0.55 or 0.55)) % 1
			local au = main + axe * (30 * ((i * 0.377) % 1) * math.max(part, 0.15))
			local depart = au + Vector(math.sin(i * 2.4), math.cos(i * 1.7), math.sin(i * 3.1)):GetNormalized() * (22 * (1 - g))
			render.DrawBeam(depart, LerpVector(0.4, depart, au), 0.13, 0, 1, teinte(210 * tisse * g))
		end
	end
	if part <= 0.01 or not VarenObjets or not VarenObjets.dessinerLame then return end
	-- au fourreau, tout ce qui a passé l'entrée est dedans : on ne le dessine plus
	local limite = nil
	if D.phase == 4 and maintenant - D.t[4] > RANGE_DEBUT - 0.2 then limite = (fourreau(scene) - main):Dot(axe) end
	local pointe = VarenObjets.dessinerLame(main, axe, cote, 0.6, part, limite)
	local eclat = math.max(math.sin(maintenant * 1.1) ^ 16, 1 - lisse(NAIT_FIN, NAIT_FIN + 1.2, maintenant - D.t[2]))
	if D.phase == 4 and maintenant - D.t[4] > RANGE_DEBUT then eclat = 0 end
	if eclat > 0.03 and pointe then
		render.SetMaterial(LUEUR)
		render.DrawSprite(pointe, 16 * eclat * part, 16 * eclat * part, teinte(235 * eclat))
	end
	if D.phase == 4 then                          -- le déclic de la garde contre la chape
		if maintenant - D.t[4] > RANGE_FIN and not D.declic then
			D.declic = true
			if maintenant - D.t[4] < RANGE_FIN + 0.5 then jouer("fer", 0.7, 165) end
		end
	end
end
-- les armes : Varen perd la sienne au coup final, le MJ range la sienne avant que la rapière naisse
local function cacherArme(p)
	if D.phase >= 2 and p == D.mj and CurTime() - D.t[2] > 4.9 then return true end
	return D.phase >= 2 and p == D.varen and CurTime() - D.t[2] >= COUP_FINAL
end
local armesCachees = {}
local function rendreArmes()
	for arme in pairs(armesCachees) do
		if IsValid(arme) then arme:SetNoDraw(false) end
		armesCachees[arme] = nil
	end
end
hook.Add("Think", "varen_duel_armes", garde("armes", function()
	if not actif() then return end
	if VarenCosmetiques then
		for _, p in ipairs({ D.varen, D.mj }) do VarenCosmetiques.regler(p, "duel", cacherArme(p)) end
	end
	for _, p in ipairs({ D.varen, D.mj }) do
		local arme = p:GetActiveWeapon()
		if IsValid(arme) then
			if cacherArme(p) then arme:SetNoDraw(true) armesCachees[arme] = true
			elseif armesCachees[arme] then arme:SetNoDraw(false) armesCachees[arme] = nil end
		end
	end
end))
hook.Add("PostDrawTranslucentRenderables", "varen_duel_effets", garde("effets", function(prof, ciel)
	if prof or ciel or not actif() or not repere() then return end
	dessinerCoups()
	dessinerRapiere()
	dessinerVolants()
	dessinerEnvol()
end))
-- ---------- les caméras : chacun la sienne ----------
local oeil, vise, champ, roulis = nil, nil, 65, 0
-- moi, lui : torses ; cote : le flanc d'où l'on filme, le même pour les deux joueurs
-- un visage de près, en légère contre-plongée ; « serre » : les yeux seuls
local function portrait(tete, face, c, serre, cote)
	local flanc = face:Cross(c.haut)
	local pousse = 3 * math.min(c.depuis, 2)
	if serre then return tete + face * (46 - pousse) + flanc * (9 * cote) + c.haut * 0.2, tete + c.haut * 1.6, 10.5, 7 * cote end
	return tete + face * (58 - pousse) + flanc * (22 * cote) - c.haut * 12, tete, 34, -6 * cote
end
local PLANS = {
	yeux_moi = function(c) return portrait(c.teteMoi, c.faceMoi, c, true, c.signe) end,
	yeux_lui = function(c) return portrait(c.teteLui, c.faceLui, c, true, -c.signe) end,
	visage_moi = function(c) return portrait(c.teteMoi, c.faceMoi, c, false, c.signe) end,
	visage_lui = function(c) return portrait(c.teteLui, c.faceLui, c, false, -c.signe) end,
	mains = function(c)
		local ici = (c.mainV + c.mainM) / 2
		return ici + c.flanc * (40 - 7 * math.min(c.depuis, 1)) + c.haut * 4, ici, 40, 14 * c.signe
	end,
	rase = function(c)
		return c.milieu + c.flanc * 125 + c.devant * (40 * c.depuis - 30) - c.haut * 44, c.milieu - c.haut * 8, 66, -7 * c.signe
	end,
	plonge = function(c)
		local d = Vector(c.devant.x, c.devant.y, 0)
		d:Rotate(Angle(0, 35 + 30 * c.depuis, 0))
		return c.milieu + d * 62 + c.haut * 168, c.milieu - c.haut * 30, 58, 0
	end,
	apres = function(c) return c.milieu + c.flanc * (250 + 6 * c.depuis) - c.haut * 20, c.milieu - c.haut * 10, 60, 0 end,
	derriere = function(c)
		return c.lui + c.devant * 70 - c.droite * 34 + c.haut * (26 - 6 * c.depuis), c.moi, 56, 6 * c.signe
	end,
	large = function(c) return c.milieu + c.flanc * 168 + c.haut * 14, c.milieu - c.haut * 6, 62, 0 end,
	epaule = function(c) return c.moi - c.devant * 52 + c.droite * 24 + c.haut * 20, c.lui + c.haut * 6, 62, 0 end,
	contre = function(c) return c.lui - c.devant * 46 + c.droite * 20 + c.haut * 14, c.lui + c.haut * 13, 52, 5 * c.signe end,
	lames = function(c) return c.milieu + c.flanc * (62 - 8 * math.min(c.depuis, 1)) + c.haut * 6, c.milieu + c.haut * 2, 46, -4 * c.signe end,
	orbite = function(c)
		local a = c.depuis * 22 * c.signe - 20 * c.signe
		local d = Vector(c.flanc.x, c.flanc.y, 0)
		d:Rotate(Angle(0, a, 0))
		return c.milieu + d * 98 + c.haut * (20 + 5 * c.depuis), c.milieu, 54, 0
	end,
	profil = function(c) return c.milieu + c.flanc * 118 - c.haut * 24, c.milieu + c.haut * 4, 72, 9 * c.signe end,
	bas = function(c) return c.moi - c.devant * 34 - c.droite * 26 - c.haut * 30, c.lui + c.haut * 8, 70, -8 * c.signe end,
	tourne = function(c)
		local d = Vector(c.flanc.x, c.flanc.y, 0)
		d:Rotate(Angle(0, (c.depuis - 1) * 15 * c.signe, 0))
		return c.milieu + d * 190 + c.haut * 46, c.milieu - c.haut * 14, 58, 0
	end,
}

local function planFin(c, maintenant)
	if D.phase == 2 then
		local a = maintenant - D.t[2]
		if a < COUP_FINAL then                       -- le coup final, de profil
			return c.milieu + c.flanc * (118 - 20 * a) - c.haut * 12, c.milieu + c.haut * 2, 62, 8
		elseif a < 2.9 then                          -- on suit son épée dans les airs
			local epee = D.envol and trajet(a - COUP_FINAL) or c.milieu
			return c.milieu + c.flanc * 112 - c.haut * 30, LerpVector(0.9, c.milieu, epee), Lerp(lisse(0.75, 2.9, a), 56, 36), -5
		elseif a < 3.8 then                          -- gros plan sur Varen
			c.depuis = a - 2.9
			return portrait(scene.teteV, scene.faceV, c, false, 1)
		elseif a < 4.4 then                          -- le regard du MJ
			c.depuis = a - 3.8
			return portrait(scene.teteM, scene.faceM, c, true, -1)
		elseif a < 5.6 then                          -- il rengaine
			return c.torseM + c.devantM * 72 + c.flanc * 62 + c.haut * 8, c.torseM + c.haut * 5, 48, 0
		end
		local main = c.mainM                         -- sa main, de près : la rapière y naît
		local k = lisse(8.0, 8.8, a)
		return LerpVector(k, main + c.flanc * (88 - 5 * (a - 5.6)) + c.devantM * 18 + c.haut * 12, c.milieu + c.flanc * 140 + c.haut * 12),
			LerpVector(k, main + c.devantM * 16, c.milieu - c.haut * 8), Lerp(k, 46, 58), 0
	end
	local sol = c.posV + c.haut * 24
	if c.suisVaren then                          -- depuis le sol, derrière son épaule : l'autre le domine
		local a = maintenant - D.t[3]
		local recul = 4 * lisse(2, 14, a)
		return c.posV - c.devantV * (40 + recul) + c.droiteV * 24 + c.haut * 22, c.torseM + c.haut * 6, 64, 0
	end
	return c.torseM - c.devantM * 46 + c.droiteM * 26 + c.haut * 24, sol, 60, 0
end
local function planGeste(c, maintenant)
	local a = maintenant - D.t[4]
	local k = lisse(0.2, 1.2, a)
	local o1, v1, f1 = planFin(c, maintenant)
	local o2, v2 = c.milieu + c.flanc * 128 - c.haut * 4, c.milieu - c.haut * 6
	local o, v, f = LerpVector(k, o1, o2), LerpVector(k, v1, v2), Lerp(k, f1, 56)
	-- la lame au fourreau, de près, par la gauche du MJ ; puis on s'écarte
	local serre = lisse(2.6, 3.4, a) * (1 - lisse(6.2, 7.4, a))
	if serre > 0 then
		local entree, _, avant, droite = fourreau(scene)
		o = LerpVector(serre, o, entree - droite * 58 + avant * 30 + c.haut * 12)
		v = LerpVector(serre, v, entree + avant * 7 + c.haut * 4)
		f = Lerp(serre, f, 46)
	end
	if a > 8 then o = o + c.flanc * (14 * lisse(8, 20, a)) end
	return o, v, f, 0
end

local function contexte()
	local suisVaren = LocalPlayer() == D.varen
	if vueChoisie == 1 then suisVaren = true elseif vueChoisie == 2 then suisVaren = false end
	local moi, lui = scene.torseV, scene.torseM
	if not suisVaren then moi, lui = lui, moi end
	local devant = lui - moi
	devant.z = 0
	devant:Normalize()
	local droite = devant:Cross(scene.haut)
	local devantV = (scene.torseM - scene.torseV)
	devantV.z = 0
	devantV:Normalize()
	local teteMoi, teteLui, faceMoi, faceLui = scene.teteV, scene.teteM, scene.faceV, scene.faceM
	if not suisVaren then teteMoi, teteLui, faceMoi, faceLui = teteLui, teteMoi, faceLui, faceMoi end
	return { suisVaren = suisVaren, signe = suisVaren and 1 or -1, moi = moi, lui = lui, devant = devant, droite = droite,
		teteMoi = teteMoi, teteLui = teteLui, faceMoi = faceMoi, faceLui = faceLui, mainV = scene.mainV,
		-- le flanc : toujours le même côté de l'axe du duel, pour ne jamais « sauter la ligne »
		flanc = devantV:Cross(scene.haut), milieu = scene.milieu, haut = scene.haut, depuis = scene.s.depuis or 0,
		posV = scene.posV, torseM = scene.torseM, mainM = scene.mainM, devantV = devantV, devantM = -devantV,
		droiteV = devantV:Cross(scene.haut), droiteM = (-devantV):Cross(scene.haut) }
end

local function plan()
	local maintenant = CurTime()
	local c = contexte()
	if vueChoisie == 3 then                          -- du dehors : les deux toujours à l'image
		return c.milieu + c.flanc * 190 + c.haut * 30, c.milieu - c.haut * 10, 60, 0
	end
	if D.phase == 1 then
		local a = maintenant - D.t[1]
		if a < 1.1 then                             -- derrière mon épaule, immobile : le trait passe
			return c.moi - c.devant * 62 + c.droite * 24 + c.haut * 22, c.lui + c.haut * 6, 64, 0
		elseif a < 4.3 then                          -- la lune, qui s'approche
			local e = repere()
			local o = c.milieu + c.haut * 52
			local lune = e:LocalToWorld(e:WorldToLocal(o) + Vector(0, 1000, 200))
			return o, lune, Lerp(lisse(1.1, 4.3, a), 52, 24), 0
		elseif a < 7.2 then                          -- le face-à-face
			local k = lisse(4.3, 7.2, a)
			return c.milieu + c.flanc * Lerp(k, 270, 168) + c.haut * Lerp(k, -22, 14), c.milieu - c.haut * 6, Lerp(k, 48, 62), 0
		elseif a < OUVERTURE then                    -- ses yeux à lui, puis les miens
			c.depuis = (a - 7.2) % 1.2
			return PLANS[a < 8.4 and "yeux_lui" or "yeux_moi"](c)
		end
		c.depuis = scene.s.depuis or 0
		return (PLANS[scene.s.plan] or PLANS.large)(c)
	end
	if D.phase == 4 then return planGeste(c, maintenant) end
	return planFin(c, maintenant)
end

local function secousse()
	local t, force = CurTime(), 0
	for _, c in ipairs(coups) do
		local a = t - c.t
		if a < 0.4 then force = math.max(force, c.force * (1 - a / 0.4) ^ 2) end
	end
	if D.phase == 3 then                              -- la chute
		local a = t - D.t[3] - 0.7
		if a > 0 and a < 0.45 then force = math.max(force, 2.2 * (1 - a / 0.45) ^ 2) end
	end
	return force
end

hook.Add("CalcView", "varen_duel_camera", garde("camera", function(p, origine, angles, fov)
	if not camera or not scene or not duelliste() or not repere() then return end
	local o, v, f, r = plan()
	local ang = (v - o):Angle()
	local s = secousse()
	if s > 0 then
		local t = CurTime() * 61
		o = o + Vector(math.sin(t * 1.3), math.sin(t * 1.7 + 2), math.sin(t * 2.1 + 4)) * (1.7 * s)
		r = r + math.sin(t) * 1.8 * s
		f = f - 3 * s
	end
	ang.r = r
	oeil, vise, champ = o, v, f
	return { origin = o, angles = ang, fov = f, drawviewer = true, znear = 3 }
end))
hook.Add("ShouldDrawLocalPlayer", "varen_duel_moi", function() if camera and scene and duelliste() then return true end end)
hook.Add("PreDrawViewModel", "varen_duel_mains", function() if camera and duelliste() then return true end end)

-- ---------- l'écran : bandes de cinéma, le trait, les lignes de vitesse, les éclairs ----------
local function rect(r, v, b, a, x, y, l, h)
	surface.SetDrawColor(r, v, b, a)
	surface.DrawRect(x, y, l, h)
end
local function trait(a)
	local L, H = ScrW(), ScrH()
	local y = H * 0.52
	local avance, passe = lisse(0, 0.16, a), 1 - lisse(0.9, 1.15, a)
	for _, c in ipairs({ { 24, 40 }, { 10, 90 }, { 3, 255 } }) do
		local e = math.max(1, c[1] * H / 1080)
		rect(226, 236, 255, c[2] * passe, 0, y - e / 2, L * avance, e)
	end
	local blanc = lisse(0.75, 1.1, a) * (1 - lisse(1.1, 1.6, a))
	if blanc > 0.01 then rect(240, 244, 252, 255 * blanc, 0, 0, L, H) end
end
local function lignesDeVitesse(force)
	if force <= 0.02 then return end
	local L, H = ScrW(), ScrH()
	local cx, cy = L / 2, H / 2
	local grand = math.sqrt(cx * cx + cy * cy) * 1.05
	local graine = math.floor(CurTime() * 22)      -- elles changent 22 fois par seconde, comme dessinées image par image
	local n = 92
	render.SetMaterial(MAT_APLAT)
	mesh.Begin(MATERIAL_TRIANGLES, n)
	for i = 1, n do
		local h = (math.sin(i * 91.7 + graine * 17.3) * 43758.5453) % 1
		local h2 = (math.sin(i * 47.1 + graine * 5.9) * 24634.6345) % 1
		local u = (i + h) / n * math.pi * 2
		local debut = grand * (0.46 + 0.3 * h2 + 0.2 * (1 - math.min(force, 1)))
		local large = 0.004 + 0.011 * h * h
		local clair = (h2 > 0.3) and 245 or 12
		local function point(angle, rayon, alpha)
			mesh.Position(Vector(cx + math.cos(angle) * rayon, cy + math.sin(angle) * rayon, 0))
			mesh.Color(clair, clair, clair, alpha)
			mesh.AdvanceVertex()
		end
		point(u, debut, 0)
		point(u - large, grand, 235 * math.min(force, 1))
		point(u + large, grand, 235 * math.min(force, 1))
	end
	mesh.End()
end
local VITESSE = { profil = 0.75, contre = 0.35, bas = 0.4, rase = 0.3, derriere = 0.3 }

local MAT_FLOU = CreateMaterial("varen_duel_flou_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$ignorez"] = 1 })
-- l'image redessinée sur elle-même, de plus en plus grande : elle fonce vers le centre
local function flouCentre(force)
	if force <= 0.03 then return end
	render.UpdateScreenEffectTexture()
	MAT_FLOU:SetTexture("$basetexture", render.GetScreenEffectTexture())
	cam.Start2D()
	surface.SetMaterial(MAT_FLOU)
	local L, H = ScrW(), ScrH()
	for i = 1, 5 do
		local k = 0.022 * i * force
		surface.SetDrawColor(255, 255, 255, 62)
		surface.DrawTexturedRect(-L * k / 2, -H * k / 2, L * (1 + k), H * (1 + k))
	end
	cam.End2D()
end
local IMPACT = { ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = -0.22, ["$pp_colour_contrast"] = 2.3, ["$pp_colour_colour"] = 0,
	["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0 }
-- de longs coups de plume blancs, effilés, en travers d'une image noircie
local function slashs(a, graine)
	if a > 0.42 then return end
	local L, H = ScrW(), ScrH()
	rect(0, 0, 0, 170 * (1 - lisse(0.22, 0.42, a)), 0, 0, L, H)
	render.SetMaterial(MAT_APLAT)
	mesh.Begin(MATERIAL_TRIANGLES, 3 * 2)
	for i = 1, 3 do
		local h = (math.sin(graine * 12.9 + i * 78.2) * 43758.5453) % 1
		local angle = (h - 0.5) * 1.3 + (i - 2) * 0.42
		local ux, uy = math.cos(angle), math.sin(angle)
		local cx, cy = L * (0.38 + 0.24 * ((h * 7) % 1)), H * (0.34 + 0.3 * ((h * 13) % 1))
		local pousse = lisse(0, 0.07, a - (i - 1) * 0.05)
		local x1, y1 = cx - ux * L * 0.62, cy - uy * L * 0.62
		local x2, y2 = x1 + ux * L * 1.24 * pousse, y1 + uy * L * 1.24 * pousse
		local mx, my = (x1 + x2) / 2, (y1 + y2) / 2
		local e = H * (0.008 + 0.008 * h) * (1 - lisse(0.2, 0.42, a))
		for _, cote in ipairs({ 1, -1 }) do
			for _, s in ipairs({ { x1, y1 }, { mx - uy * e * cote, my + ux * e * cote }, { x2, y2 } }) do
				mesh.Position(Vector(s[1], s[2], 0))
				mesh.Color(246, 249, 255, 255 * (1 - lisse(0.24, 0.42, a)))
				mesh.AdvanceVertex()
			end
		end
	end
	mesh.End()
end
-- le bandeau des yeux : le noir se referme sur une fente, bordée de deux traits blancs
local function bandeau(a)
	local L, H = ScrW(), ScrH()
	local ferme = lisse(0, 0.14, a % 0.55)
	local haut = H * (0.095 + 0.235 * ferme)
	rect(0, 0, 0, 255, 0, 0, L, haut)
	rect(0, 0, 0, 255, 0, H - haut, L, haut + 1)
	local e = math.max(2, H * 0.005)
	rect(244, 248, 255, 255, 0, haut, L, e)
	rect(244, 248, 255, 255, 0, H - haut - e, L, e)
end

local function habiller()
	local L, H = ScrW(), ScrH()
	local t = CurTime()
	local a1 = t - D.t[1]
	local vitesse, blanc = 0, 0
	for _, c in ipairs(coups) do
		local a = t - c.t
		if a < 0.5 then vitesse = math.max(vitesse, (1 - a / 0.5) * (0.5 + 0.25 * c.force)) end
		if a < 0.12 then blanc = math.max(blanc, (1 - a / 0.12) * ({ 0.14, 0.3, 0.55 })[c.force]) end
	end
	local s = scene.s
	local flou, effet, depuis = 0, nil, 9
	if D.phase == 1 and s.plan and a1 >= OUVERTURE then
		effet, depuis = s.effet, s.depuis
		vitesse = math.max(vitesse, (VITESSE[s.plan] or 0) * (1 - lisse(0.2, 0.9, depuis)))
		if effet == "flou" then flou = 1 - lisse(0.05, 0.45, depuis) end
	end
	for _, c in ipairs(coups) do
		local a = t - c.t
		if c.force >= 3 and a < 0.45 then flou = math.max(flou, 1.3 * (1 - a / 0.45)) end
		if c.force >= 3 and a > 0.07 and a < 0.2 then DrawColorModify(IMPACT) end
	end
	flouCentre(flou)
	cam.Start2D()
	lignesDeVitesse(vitesse)
	if effet == "bandeau" and vueChoisie ~= 3 then bandeau(depuis) end
	if effet == "slash" then slashs(depuis, s.coupe) end
	if effet == "sombre" and depuis < 0.16 then rect(0, 0, 0, 235 * (1 - depuis / 0.16), 0, 0, L, H) end
	if effet == "trait" and depuis < 1.5 then
		local y, passe = H * 0.52, 1 - lisse(0.8, 1.5, depuis)
		rect(224, 234, 255, 60 * passe, 0, y - H * 0.009, L * lisse(0, 0.12, depuis), H * 0.018)
		rect(250, 252, 255, 255 * passe, 0, y - H * 0.0018, L * lisse(0, 0.12, depuis), math.max(2, H * 0.0036))
	end
	if D.phase == 1 and a1 < 1.7 then trait(a1) end
	if D.phase == 3 then
		local a = t - D.t[3] - 0.7
		if a > 0 and a < 0.3 then blanc = math.max(blanc, 0.7 * (1 - a / 0.3)) end
	end
	if blanc > 0.01 then rect(240, 244, 252, 255 * blanc, 0, 0, L, H) end
	local bande = H * 0.095 * lisse(0, 0.5, a1)
	rect(0, 0, 0, 255, 0, 0, L, bande)
	rect(0, 0, 0, 255, 0, H - bande, L, bande + 1)
	cam.End2D()
end
-- après l'étalonnage encre (RenderScreenspaceEffects), les lignes et les éclairs restent nets
hook.Add("PostDrawEffects", "varen_duel_ecran", garde("ecran", function()
	if camera and scene and duelliste() and repere() then habiller() end
end))

-- ---------- les phases reçues ----------
lacher = function()
	if D.phase == 0 and VarenDuelOs.nombre() == 0 then return end
	for _, p in ipairs({ D.varen, D.mj }) do
		-- le corps est rendu par VarenDuelOs.lacher ; les angles sont repris par le jeu dès la prochaine animation
	end
	VarenDuelOs.lacher()
	rendreArmes()
	jeterEnvol()
	if VarenCosmetiques then VarenCosmetiques.lacher("duel") end
	if VarenDuelHud then VarenDuelHud.regler(false) end
	D.phase, D.t, D.depart = 0, {}, nil
	scene, coups, volants, dernierBattement = nil, {}, {}, -1
end

hook.Add("VarenEffet", "varen_duel", function(nom, age, _, _, n, joueur)
	if nom == "rien" then lacher() D.varen, D.mj = nil, nil return end
	if nom == "duelmj" then D.mj = IsValid(joueur) and joueur or nil return end
	if nom ~= "duel" then return end
	if (n or 0) <= 0 then lacher() return end
	panne = {}
	D.varen = IsValid(joueur) and joueur or D.varen
	if n == 2 and D.phase == 1 and D.t[1] then    -- d'où part la fin : là où en était le combat
		local a = CurTime() - D.t[1] - OUVERTURE
		if a > 0 then
			local s = combat(a)
			D.depart = { ecart = s.ecart, rotation = s.rotation, versV = s.versV, versM = s.versM }
		end
	end
	if n == 4 then D.declic = nil end
	local instant = CurTime() - age
	if n == 1 then
		lacher()
		D.t = {}
	end
	D.phase = n
	for i = 1, n do D.t[i] = D.t[i] or (instant - (n - i) * 30) end
	D.t[n] = instant
	-- le duel reprend face à face quand le combat s'arrête
	if n == 3 and age < 1 then
		timer.Create("varen_duel_chute", 0.75, 1, function()
			if D.phase == 3 and scene then
				jouer("boum", 0.9, 70)
				coups[#coups + 1] = { t = CurTime(), force = 1, graine = 3, pos = scene.posV + scene.haut * 34 }
			end
		end)
	end
end)
hook.Add("VarenTout", "varen_duel", function() lacher() D.varen, D.mj = nil, nil end)

local figeGeste = nil
concommand.Add("varen_duel_figer", function(_, _, args) figeGeste = tonumber(args[1] or "") end)
hook.Add("Think", "varen_duel_fige", function()
	if figeGeste and D.phase == 4 then D.t[4] = CurTime() - figeGeste end
end)
-- réglage d'un plan : saute à cet instant du cycle, chez soi seulement (les autres joueurs ne bougent pas)
concommand.Add("varen_duel_aller", function(_, _, args)
	local v = tonumber(args[1] or "")
	if D.phase ~= 1 or not v or v < 0 or v > CYCLE then print("varen_duel_aller <0 à " .. CYCLE .. "> pendant le combat") return end
	D.t[1] = CurTime() - OUVERTURE - v
	dernierBattement = -1
end)
-- le duel tel que chacun le vit : en essai (un bot joue Varen), rejouer la cinématique une fois par point de vue
local POVS = { auto = 0, varen = 1, mj = 2, dehors = 3 }
local NOMS_POV = { [0] = "ma caméra", "celle de Varen", "celle du MJ", "du dehors, les deux à l'image" }
concommand.Add("varen_duel_pov", function(_, _, args)
	local v = POVS[string.lower(args[1] or "")]
	if not v then
		print("varen_duel_pov <mj|varen|dehors|auto> ; ici : " .. NOMS_POV[vueChoisie])
		return
	end
	vueChoisie = v
	print("[varen_duel] vue : " .. NOMS_POV[v])
end)
concommand.Add("varen_duel_vue", function(_, _, args)
	local v = tonumber(args[1] or "")
	if v ~= 0 and v ~= 1 and v ~= 2 and v ~= 3 then
		print("varen_duel_vue <0|1|2|3> : 0 ma caméra, 1 comme Varen, 2 comme le MJ, 3 du dehors (les deux) ; ici " .. vueChoisie)
		return
	end
	vueChoisie = v
end)
concommand.Add("varen_duel_cam", function(_, _, args)
	local v = tonumber(args[1] or "")
	if v ~= 0 and v ~= 1 then print("varen_duel_cam <0|1> : coupe ou rallume la caméra du duel chez toi ; ici " .. (camera and 1 or 0)) return end
	camera = v == 1
end)
concommand.Add("varen_duel_diag", function()
	local pannes = table.GetKeys(panne)
	print(string.format("[varen_duel] %s : phase %d, Varen %s, MJ %s, corps tenus %d, caméra %s, pannes %s", VERSION, D.phase,
		IsValid(D.varen) and D.varen:Nick() or "personne", IsValid(D.mj) and D.mj:Nick() or "personne", VarenDuelOs.nombre(),
		duelliste() and tostring(camera) or "non duelliste", #pannes > 0 and table.concat(pannes, " ") or "aucune"))
	local ecarts = {}
	for _, nom in ipairs({ "main", "piedD", "piedG" }) do
		local v = IsValid(D.varen) and VarenDuelOs.appui(D.varen, nom)
		ecarts[#ecarts + 1] = nom .. " " .. (v and string.format("%.1f", v) or "-")
	end
	if IsValid(D.mj) then
		local coude = VarenDuelOs.coude(D.mj)
		local centre = VarenDuelOs.poing(D.mj)
		print(string.format("[varen_duel] MJ : coude dans le torse %.1f u, poing relevé : %s", coude, tostring(centre ~= nil)))
	end
	for _, q in ipairs({ { "Varen", D.varen }, { "MJ", D.mj } }) do
		if IsValid(q[2]) and VarenDuelOs.etat then print("[varen_duel] " .. q[1] .. " : " .. VarenDuelOs.etat(q[2])) end
	end
	for _, nom in ipairs({ "CalcMainActivity", "UpdateAnimation", "PrePlayerDraw" }) do
		print("[varen_duel] hooks " .. nom .. " : " .. table.concat(table.GetKeys(hook.GetTable()[nom] or {}), ", "))
	end
	print("[varen_duel] écarts aux appuis (u) : " .. table.concat(ecarts, ", ") .. " ; épée envolée : " .. tostring(D.envol ~= nil) .. (D.envol and (D.envol.modele and " (son modèle)" or " (épée de remplacement)") or ""))
end)
print("[varen_duel] chargé " .. VERSION)
