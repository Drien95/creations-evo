-- Liberación de Varen, duel : les corps. Client seulement.
-- Une pose = une animation du jeu (celles des animateurs : le modèle ne peut pas se déformer), arrêtée ou parcourue à
-- un instant choisi, plus au besoin quelques ROTATIONS d'os de faible amplitude (jamais de déplacement ni d'étirement).

VarenDuelOs = VarenDuelOs or {}

local OS = {
	dos = "ValveBiped.Bip01_Spine2", tete = "ValveBiped.Bip01_Head1",
	bd = "ValveBiped.Bip01_R_UpperArm", abd = "ValveBiped.Bip01_R_Forearm",
	bg = "ValveBiped.Bip01_L_UpperArm", abg = "ValveBiped.Bip01_L_Forearm",
	md = "ValveBiped.Bip01_R_Hand", mg = "ValveBiped.Bip01_L_Hand",
	cd = "ValveBiped.Bip01_R_Thigh", jd = "ValveBiped.Bip01_R_Calf",
	cg = "ValveBiped.Bip01_L_Thigh", jg = "ValveBiped.Bip01_L_Calf",
}
local MAX_OS = 80                    -- aucune rotation d'os au-delà (degrés par axe)

-- { s = animation, c = instant (0 à 1) ou v = tours par seconde pour une animation en boucle, os = rotations }
local P = {}
VarenDuelOs.POSES = P
P.libre = { s = "idle_all_01", v = 0.1 }
P.garde = { s = "idle_melee2", v = 0.9 }
P.arme_haut = { s = "seq_baton_swing", c = 0.17 }
P.frappe = { s = "seq_baton_swing", c = 0.46 }
P.fin_frappe = { s = "seq_baton_swing", c = 0.62 }
P.arme_cote = { s = "seq_meleeattack01", c = 0.16 }
P.frappe_cote = { s = "seq_meleeattack01", c = 0.52 }
P.parade = { s = "cidle_melee2", v = 0.9, os = { dos = Angle(0, -10, 0) } }
P.croise = { s = "cidle_melee2", v = 0.9, os = { dos = Angle(0, 16, 0) } }
P.estoc = { s = "run_melee2", c = 0.22, os = { dos = Angle(0, 18, 0) } }
P.recul = { s = "walk_melee2", c = 0.3, os = { dos = Angle(0, -14, 0) } }
P.essouffle = { s = "cidle_all", v = 0.16, os = { dos = Angle(0, 14, 0), tete = Angle(0, 12, 0) } }
P.rengaine = { s = "idle_all_01", v = 0.1 }
P.main_tendue = { s = "idle_all_01", v = 0.1, tient = true, os = { bd = Angle(8, -48, 0), abd = Angle(0, -22, 65),
	md = Angle(-40, 9, -6), bg = Angle(0, 22, 0), abg = Angle(0, -60, 0) } }
P.pointe = { s = "idle_all_01", v = 0.1, tient = true, os = { bd = Angle(8, -42, 0), abd = Angle(0, -12, 65),
	md = Angle(-40, 9, -6), bg = Angle(0, 22, 0), abg = Angle(0, -60, 0), tete = Angle(0, 12, 0) } }
-- assis en arrière ; « appui » : le bras gauche va chercher le sol derrière lui, paume à plat, et les talons se posent
P.a_terre = { s = "zombie_slump_rise_02_slow", c = 0.05, appui = true,
	os = { bg = Angle(9, 45, -9), abg = Angle(0, 9, 0), cd = Angle(0, 9, 0), cg = Angle(0, 18, 0) } }
-- le moulinet vient du bras : épaule, coude et poignet tournent ensemble ; « tour » est l'angle du cercle
VarenDuelOs.tour = 0
local DOS_MAIN = { bg = P.pointe.os.bg, abg = P.pointe.os.abg }
P.moulinet = { s = "idle_all_01", v = 0.1, tient = true, os_fn = function()
	local c, s = math.cos(VarenDuelOs.tour), math.sin(VarenDuelOs.tour)
	return { bd = Angle(4 + 14 * s, -50 + 13 * c, 0), abd = Angle(6 * s, -34 + 12 * c, 48),
		md = Angle(-30 + 12 * c, 6 + 16 * s, 0), bg = DOS_MAIN.bg, abg = DOS_MAIN.abg }
end }
-- au fourreau, deux poses fixes : la lame présentée à l'ouverture, puis la garde contre la chape ; la main gauche
-- tient le fourreau à la hanche. Le passage de l'une à l'autre suit une courbe adoucie.
P.fourreau_haut = { s = "idle_all_01", v = 0.1, tient = true, serreG = true, os = { bd = Angle(20, -62, -26),
	abd = Angle(5, -45, -63), md = Angle(-12, 0, -40), bg = Angle(-9, 0, 0), abg = Angle(0, -35, 0) } }
P.fourreau_bas = { s = "idle_all_01", v = 0.1, tient = true, serreG = true, os = { bd = Angle(3, -40, -34),
	abd = Angle(-20, -45, -65), md = Angle(-24, 0, -27), bg = Angle(-9, 1, 0), abg = Angle(0, -35, 0) } }
P.salut = { s = "idle_all_01", v = 0.1, tient = true, os = { md = Angle(-39, -3, 7), bd = Angle(9, -30, 0),
	abd = Angle(0, -75, 9), bg = P.pointe.os.bg, abg = P.pointe.os.abg } }
P.rabattue = { s = "idle_all_01", v = 0.1, tient = true, os = { md = Angle(0, 22, 0), bd = Angle(30, -22, 0), abd = Angle(0, -10, 0), bg = P.pointe.os.bg, abg = P.pointe.os.abg } }

local tenus = {}                    -- joueur -> { de, vers, part }

local function couranteDe(t) return t.part < 0.35 and t.de or t.vers end
local function cycle(t)
	local a, b = t.de, t.vers
	local p = couranteDe(t)
	if p.v then return (CurTime() * p.v) % 1 end
	if a.s == b.s and a.c and b.c then return Lerp(t.part, a.c, b.c) end
	return p.c or 0
end

hook.Add("CalcMainActivity", "varen_duel_anim", function(p)
	local t = tenus[p]
	if not t then return end
	local seq = p:LookupSequence(couranteDe(t).s)
	if seq and seq >= 0 then return ACT_HL2MP_IDLE, seq end
end)
hook.Add("UpdateAnimation", "varen_duel_cycle", function(p)
	local t = tenus[p]
	if not t then return end
	p:SetPlaybackRate(0)
	p:SetCycle(cycle(t))
	return true
end)

-- Sur EVO, d'autres addons tiennent aussi l'animation des joueurs (wiltOS, stances, armes). Selon l'ordre des hooks,
-- les deux ci-dessus peuvent ne jamais tourner : la séquence et surtout son instant (SetCycle) restent ceux du serveur.
-- Les coups du combat ne sont faits QUE de l'instant de l'animation (lever, frapper) : les bras restaient figés, alors
-- que le geste et le relevé, faits de rotations d'os, passaient (vu sur EVO le 14/12). Juste avant de dessiner chaque
-- duelliste, et à chaque image depuis le duel, on repose donc la séquence et l'instant voulus, et on vide les gestes
-- superposés (wiltOS joue ses attaques dans un emplacement de geste, par-dessus le corps).
local GESTES = {}
for _, g in ipairs({ "GESTURE_SLOT_ATTACK_AND_RELOAD", "GESTURE_SLOT_GRENADE", "GESTURE_SLOT_JUMP", "GESTURE_SLOT_SWIM",
	"GESTURE_SLOT_FLINCH", "GESTURE_SLOT_VCD", "GESTURE_SLOT_CUSTOM" }) do
	if _G[g] then GESTES[#GESTES + 1] = _G[g] end
end
local function imposer(p)
	local t = tenus[p]
	if not t or not t.de then return end
	local nom = couranteDe(t).s
	local seq = p:LookupSequence(nom)
	if not seq or seq < 0 then t.manque = nom return end
	t.manque = nil
	if p:GetSequence() ~= seq then p:SetSequence(seq) end
	p:SetPlaybackRate(0)
	p:SetCycle(cycle(t))
	for _, g in ipairs(GESTES) do p:AnimResetGestureSlot(g) end
end
hook.Add("PrePlayerDraw", "varen_duel_imposer", function(p)
	if tenus[p] then
		imposer(p)
		p:InvalidateBoneCache()
	end
end)
-- pour le diagnostic : séquence et instant voulus, puis ceux du joueur
function VarenDuelOs.etat(p)
	local t = tenus[p]
	if not t or not t.de then return "pas tenu" end
	local seq = p:GetSequence()
	return string.format("voulu %s %.2f, joué %s %.2f%s", couranteDe(t).s, cycle(t), p:GetSequenceName(seq) or "?", p:GetCycle(),
		t.manque and (" ; séquence absente du modèle : " .. t.manque) or "")
end

-- ---------- les appuis : la paume gauche et les deux talons cherchent le sol ----------
-- Aucune cinématique inverse dans le jeu : à chaque image, un des angles d'un membre est essayé un peu plus loin ;
-- l'essai est gardé si le bout du membre s'est rapproché de son appui, annulé sinon. Marche quel que soit le modèle.
local function posOs(p, nom)
	local i = p:LookupBone(nom)
	return i and p:GetBonePosition(i) or nil
end
local function ecartMain(p, sol)
	local pm, pe = posOs(p, OS.mg), posOs(p, OS.bg)
	if not pm or not pe then return nil end
	local face = p:GetRenderAngles() or p:GetAngles()
	local avant = Angle(0, face.y, 0)
	-- le point d'appui : sous l'épaule, un peu en arrière et sur le côté
	local but = pe - avant:Forward() * 9 - avant:Right() * 5
	but.z = sol + 2.2
	local e = pm:Distance(but) + math.abs(pm.z - but.z) * 1.5      -- la hauteur compte le plus : la main doit toucher
	local pd = posOs(p, "ValveBiped.Bip01_L_Finger2") or posOs(p, "ValveBiped.Bip01_L_Finger1")
	if pd then e = e + math.abs(pd.z - (sol + 1.2)) * 0.8 end      -- les doigts posés à plat
	return e
end
local function ecartPied(os_)
	return function(p, sol)
		local pied = posOs(p, os_)
		return pied and math.abs(pied.z - (sol + 3.2)) or nil
	end
end
-- de combien le coude et l'avant-bras entrent dans le torse (0 : dégagés). cote : 1 à droite, -1 à gauche.
local function dansTorse(p, lettre, cote)
	local bassin, cou = posOs(p, "ValveBiped.Bip01_Pelvis"), posOs(p, "ValveBiped.Bip01_Neck1")
	local coude, main = posOs(p, "ValveBiped.Bip01_" .. lettre .. "_Forearm"), posOs(p, "ValveBiped.Bip01_" .. lettre .. "_Hand")
	if not bassin or not cou or not coude or not main then return 0 end
	local face = Angle(0, (p:GetRenderAngles() or p:GetAngles()).y, 0)
	local avant, droite = face:Forward(), face:Right()
	local tronc = cou - bassin
	local function depuisTronc(pt)
		local k = math.Clamp((pt - bassin):Dot(tronc) / math.max(tronc:LengthSqr(), 1), 0, 1)
		local v = pt - (bassin + tronc * k)
		v.z = 0
		return v
	end
	local c = depuisTronc(coude)
	local peine = math.max(0, 9 - c:Length())
	if c:Dot(avant) < 9 then peine = peine + math.max(0, 7 - c:Dot(droite) * cote) end   -- le coude reste de son côté
	peine = peine + math.max(0, 8.5 - depuisTronc((coude + main) / 2):Length())
	return peine
end

local MEMBRES = {
	main = { mesure = ecartMain, assez = 3, angles = { { "bg", "p", -75, 75 }, { "bg", "y", -75, 75 }, { "bg", "r", -45, 45 },
		{ "abg", "y", -45, 35 }, { "mg", "p", -60, 60 }, { "mg", "y", -70, 70 } } },
	-- « vise » : chaque main va au point que le duel lui donne (la droite range la lame, la gauche tient le fourreau).
	-- Les bornes sont celles d'un bras : le coude ne plie que dans un sens, et le bras n'entre pas dans le torse.
	versD = { mesure = function(p, _, t)
		local main = posOs(p, OS.md)
		return main and t.cibles and main:Distance(t.cibles.d) + dansTorse(p, "R", 1) * 2.5 or nil
	end, assez = 1.4, angles = { { "bd", "p", -55, 55 }, { "bd", "y", -70, 35 }, { "bd", "r", -35, 35 }, { "abd", "y", -75, 0 },
		{ "abd", "p", -20, 20 } } },
	versG = { mesure = function(p, _, t)
		local main = posOs(p, OS.mg)
		return main and t.cibles and main:Distance(t.cibles.g) + dansTorse(p, "L", -1) * 2.5 or nil
	end, assez = 2, angles = { { "bg", "p", -55, 55 }, { "bg", "y", -55, 40 }, { "abg", "y", -75, 0 }, { "abg", "p", -20, 20 } } },
	-- le coude droit reste hors du ventre pendant tout le geste
	ecarteD = { mesure = function(p) return dansTorse(p, "R", 1) end, assez = 0.2,
		angles = { { "bd", "p", -45, 45 }, { "bd", "r", -35, 35 } } },
	-- le manche suit la ligne des phalanges : le poignet (et la rotation de l'avant-bras) l'amène vers la lame voulue
	poignet = { mesure = function(_, _, t)
		if not t.axe or not t.poing then return nil end
		return math.deg(math.acos(math.Clamp(t.poing.ligne:Dot(t.axe), -1, 1))) * 0.12
	end, assez = 1.2, angles = { { "md", "p", -40, 40 }, { "md", "y", -40, 40 }, { "md", "r", -45, 45 }, { "abd", "r", -65, 65 } } },
	piedD = { mesure = ecartPied("ValveBiped.Bip01_R_Foot"), assez = 1.2,
		angles = { { "cd", "y", -35, 35 }, { "cd", "p", -20, 20 }, { "jd", "y", -50, 50 } } },
	piedG = { mesure = ecartPied("ValveBiped.Bip01_L_Foot"), assez = 1.2,
		angles = { { "cg", "y", -35, 35 }, { "cg", "p", -20, 20 }, { "jg", "y", -50, 50 } } },
}
local function chercher(p, t, membre, a)
	local e = membre.mesure(p, t.sol, t)
	if not e then return end
	a.mesure = e
	local liste = membre.angles
	if a.essai then
		if e < a.meilleur - 0.05 then a.meilleur, a.rates = e, 0
		else
			a.v[a.essai.i] = a.essai.avant
			a.rates = a.rates + 1
			a.sens = -a.sens
			if a.sens == 1 then a.i = a.i % #liste + 1 end
			if a.rates >= 2 * #liste then a.pas, a.rates = math.max(1.5, a.pas * 0.6), 0 end
		end
		a.essai = nil
		return                                     -- une image pour que l'annulation soit prise en compte
	end
	a.meilleur = e
	if e < membre.assez then return end            -- posé
	local c = liste[a.i]
	a.essai = { i = a.i, avant = a.v[a.i] }
	a.v[a.i] = math.Clamp(a.v[a.i] + a.sens * a.pas, c[3], c[4])
end
-- fait avancer chaque recherche d'un pas et rend les rotations trouvées, par os
local AU_SOL = { "main", "piedD", "piedG" }
local function appuis(p, t, noms)
	if not t.sol then return nil end
	t.appuis = t.appuis or {}
	local ajout = {}
	for _, nom in ipairs(noms) do
		local membre = MEMBRES[nom]
		local a = t.appuis[nom]
		if not a then
			a = { v = {}, i = 1, sens = 1, pas = 9, rates = 0 }
			for k = 1, #membre.angles do a.v[k] = 0 end
			t.appuis[nom] = a
		end
		chercher(p, t, membre, a)
		for k, c in ipairs(membre.angles) do
			ajout[c[1]] = ajout[c[1]] or { p = 0, y = 0, r = 0 }
			ajout[c[1]][c[2]] = ajout[c[1]][c[2]] + a.v[k]
		end
	end
	return ajout
end

local ang = Angle()
local function rotations(pose)
	return pose.os_fn and pose.os_fn() or pose.os
end
-- les doigts refermés sur le manche : calibré au banc, « y » négatif ferme les quatre doigts
-- amplitudes d'une main humaine, phalange par phalange (base, milieu, bout) ; le pouce garde sa pose naturelle, qui se
-- referme déjà sur le manche (le plier sur cet axe le dressait en l'air, vu au banc).
-- Des rotations seulement, jamais de déplacement d'os ; « force » 0 remet les quinze phalanges à zéro.
local DOIGTS, POUCE = { -46, -56, -40 }, { 0, 0, 0 }
local plie = Angle()
local function serrer(p, lettre, force)
	for f = 0, 4 do
		for rang, suffixe in ipairs({ "", "1", "2" }) do
			local i = p:LookupBone("ValveBiped.Bip01_" .. lettre .. "_Finger" .. f .. suffixe)
			if i then
				plie.p, plie.y, plie.r = 0, (f == 0 and POUCE or DOIGTS)[rang] * force, 0
				p:ManipulateBoneAngles(i, plie, false)
			end
		end
	end
end
-- part d'un drapeau (« tient », « serreG ») dans la transition en cours
local function partDe(t, drapeau)
	local de, vers = t.de[drapeau], t.vers[drapeau]
	if de and vers then return 1 end
	if vers then return t.part end
	if de then return 1 - t.part end
	return 0
end

local function appliquer(p, t)
	local de, vers = rotations(t.de), rotations(t.vers)
	local pose = couranteDe(t)
	local noms = {}
	if VarenDuelOs.calibrer and t.part > 0.9 then       -- outil de réglage seulement : chaque essai se voit à l'écran
		if pose.appui then noms = AU_SOL end
		if pose.vise then noms[#noms + 1] = "versD" noms[#noms + 1] = "versG" end
		if pose.tient then
			if not pose.vise then noms[#noms + 1] = "ecarteD" end
			noms[#noms + 1] = "poignet"
		end
	end
	local trouve = VarenDuelOs.calibrer and (#noms > 0 or t.appuis) and appuis(p, t, noms) or nil
	local tient, serreG = partDe(t, "tient"), partDe(t, "serreG")
	-- les corrections trouvées ne valent que pour les poses qui les cherchent, et s'effacent avec elles
	local poidsAjout = t.vers.appui and t.part or tient
	local ajout = poidsAjout > 0 and trouve or nil
	for cle, nom in pairs(OS) do
		local i = p:LookupBone(nom)
		if i then
			local a, b = de and de[cle], vers and vers[cle]
			local x = ajout and ajout[cle]
			local k = t.part
			ang.p = math.Clamp(Lerp(k, a and a.p or 0, b and b.p or 0) + (x and x.p * poidsAjout or 0), -MAX_OS, MAX_OS)
			ang.y = math.Clamp(Lerp(k, a and a.y or 0, b and b.y or 0) + (x and x.y * poidsAjout or 0), -MAX_OS, MAX_OS)
			ang.r = math.Clamp(Lerp(k, a and a.r or 0, b and b.r or 0) + (x and x.r * poidsAjout or 0), -MAX_OS, MAX_OS)
			p:ManipulateBoneAngles(i, ang, false)
		end
	end
	if tient > 0 or t.serre then serrer(p, "R", tient) t.serre = tient > 0 or nil end
	if serreG > 0 or t.serreGauche then serrer(p, "L", serreG) t.serreGauche = serreG > 0 or nil end
end

-- le poing, relevé quand le jeu pose les os (seul moment où ceux des doigts sont justes) : le centre de la boucle que
-- forment les doigts repliés, et la ligne des phalanges, du petit doigt vers l'index
local function releverPoing(p)
	local t = tenus[p]
	if not t then return end
	local function ou(nom)
		local i = p:LookupBone("ValveBiped.Bip01_R_" .. nom)
		local m = i and p:GetBoneMatrix(i)
		return m and m:GetTranslation() or nil
	end
	local main, index, petit = ou("Hand"), ou("Finger1"), ou("Finger4") or ou("Finger2")
	local a, b, c = ou("Finger2"), ou("Finger21"), ou("Finger22")
	if not main or not index or not petit or not a or not b or not c then t.poing = nil return end
	local ligne = index - petit
	if ligne:LengthSqr() < 0.04 then return end
	ligne:Normalize()
	local paume = main + (a - main) * 0.62
	t.poing = { centre = (a + b + c + paume) / 4, ligne = ligne }
end
function VarenDuelOs.poing(p)
	local t = tenus[p]
	if t and t.poing then return t.poing.centre, t.poing.ligne end
end
function VarenDuelOs.orienter(p, axe)
	local t = tenus[p]
	if t then t.axe = axe end
end
-- calibrage (banc) : les corrections trouvées par la recherche, en angles par os
function VarenDuelOs.releve(p)
	local t = tenus[p]
	if not t or not t.appuis then return nil end
	local somme, mesures = {}, {}
	for nom, a in pairs(t.appuis) do
		mesures[#mesures + 1] = string.format("%s %.1f", nom, a.mesure or -1)
		for k, c in ipairs(MEMBRES[nom].angles) do
			somme[c[1]] = somme[c[1]] or { p = 0, y = 0, r = 0 }
			somme[c[1]][c[2]] = somme[c[1]][c[2]] + a.v[k]
		end
	end
	local lignes = {}
	for cle, v in pairs(somme) do lignes[#lignes + 1] = string.format("%s=%.0f,%.0f,%.0f", cle, v.p, v.y, v.r) end
	table.sort(lignes)
	table.sort(mesures)
	return table.concat(lignes, " "), table.concat(mesures, ", ")
end
function VarenDuelOs.oublier(p) if tenus[p] then tenus[p].appuis = nil end end

-- ce que le coude entre dans le torse, pour le diagnostic
function VarenDuelOs.coude(p) return dansTorse(p, "R", 1) end

-- les points que visent les mains dans la pose « fourreau » (monde)
function VarenDuelOs.viser(p, droite, gauche)
	local t = tenus[p]
	if t then t.cibles = { d = droite, g = gauche } end
end

-- écart restant entre la paume (ou un talon) et son appui, pour le diagnostic
function VarenDuelOs.appui(p, nom)
	local t = tenus[p]
	local a = t and t.appuis and t.appuis[nom or "main"]
	return a and a.mesure
end

-- ---------- le déplacement : le squelette entier, par son os racine (SetRenderOrigin ne déplace pas les os d'un joueur) ----------
local decalage = Vector()
function VarenDuelOs.placer(p, ou, face)
	local i = p:LookupBone("ValveBiped.Bip01_Pelvis")
	if not i then return end
	local d = ou - p:GetPos()
	decalage:SetUnpacked(d:Dot(face:Forward()), -d:Dot(face:Right()), d.z)   -- repère du modèle : avant, gauche, haut
	p:ManipulateBonePosition(i, decalage, false)
	-- il est dessiné loin de son entité : élargir sa boîte d'affichage pour qu'il ne disparaisse pas au bord de l'écran
	p:SetRenderBounds(Vector(-160, -160, -20), Vector(160, 160, 110))
	local t = tenus[p]
	if t then t.deplace = i end
end

-- pose « de » vers « vers » à la part k ; à appeler à chaque image
function VarenDuelOs.tenir(p, de, vers, k, sol)
	if not IsValid(p) then return end
	local t = tenus[p]
	if not t then
		t = {}
		tenus[p] = t
		t.rappel = p:AddCallback("BuildBonePositions", function(e)      -- lecture seule : aucun os n'est réécrit
			local ok = pcall(releverPoing, e)
			if not ok and t.rappel then e:RemoveCallback("BuildBonePositions", t.rappel) end
		end)
	end
	t.sol = sol
	t.de, t.vers, t.part = P[de] or P.libre, P[vers] or P.libre, math.Clamp(k, 0, 1)
	imposer(p)
	appliquer(p, t)
	p:InvalidateBoneCache()
end

-- tout est rendu : chaque os retrouve sa rotation d'origine, chaque joueur son animation
function VarenDuelOs.lacher()
	local zero = Angle(0, 0, 0)
	for p in pairs(tenus) do
		if IsValid(p) then
			if tenus[p].rappel then p:RemoveCallback("BuildBonePositions", tenus[p].rappel) end
			serrer(p, "R", 0)
			serrer(p, "L", 0)
			for _, nom in pairs(OS) do
				local i = p:LookupBone(nom)
				if i then p:ManipulateBoneAngles(i, zero, false) end
			end
			if tenus[p].deplace then
				p:ManipulateBonePosition(tenus[p].deplace, Vector(0, 0, 0), false)
				local mini, maxi = p:GetModelRenderBounds()
				p:SetRenderBounds(mini, maxi)
			end
			p:InvalidateBoneCache()
		end
		tenus[p] = nil
	end
end
function VarenDuelOs.nombre() return table.Count(tenus) end
