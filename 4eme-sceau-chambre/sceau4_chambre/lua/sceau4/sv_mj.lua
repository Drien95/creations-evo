-- Serveur : commandes du MJ (stations, puits, visions, manifestation, fragments, fins, documents).
local STATIONS = { nom = 1, volonte = 2, puissance = 3 }
local ORDRE = { "nom", "volonte", "puissance" }
local ETATS = { off = true, on = true, stable = true, erreur = true }
local PUITS = { auto = true, repos = true, nom = true, volonte = true, puissance = true, erreur = true, manif = true, kuga = true,
	signature2 = true, stabiliser = true, evacuer = true, decharge = true }
local FINS = { stabiliser = true, evacuer = true, decharge = true }
local repond = SCEAU4.repond

-- MJ : console, hôte, admin, ou SteamID listé (une par ligne) dans data/sceau4_mj.txt
local function listeMJ(p)
	for ligne in string.gmatch(file.Read("sceau4_mj.txt", "DATA") or "", "[^\r\n]+") do
		ligne = string.Trim(ligne)
		if ligne == p:SteamID() or ligne == p:SteamID64() then return true end
	end
	return false
end
function SCEAU4.autorise(p)
	if not IsValid(p) or p:IsListenServerHost() or p:IsAdmin() or listeMJ(p) then return true end
	repond(p, "réservé au MJ.")
	return false
end

local function journal(p, texte)
	local qui = IsValid(p) and (p:Nick() .. " " .. p:SteamID()) or "console"
	ServerLog("[sceau4] " .. string.gsub(qui .. " : " .. texte, "[\r\n]", " ") .. "\n")
end

-- commande MJ : droit vérifié, décor posé, puis action ; false = refus (raison ou usage)
-- ce qui a été joué ce soir : le panneau MJ s'en sert, et le retrouve après réouverture
local NOTES = {
	briefing = function() return "arrivee" end,
	station = function(a) if a[2] == "on" then return "on_" .. a[1] elseif a[2] == "stable" then return "st_" .. a[1] end end,
	vision = function(a) if a[1] ~= "off" then return "v" .. a[1] end end,
	manif = function(a) if a[1] == "on" or a[1] == "cible" then return "manif" end end,
	kuga = function() return "kuga" end,
	fin = function() return "fin" end,
	signature2 = function(a) if a[1] ~= "off" then return "sig2" end end,
	doc = function(a) if a[1] == "k3" then return "k3" end end,
	cloture = function() return "cloture" end,
}
local function noter(nom, args)
	local cle = NOTES[nom] and NOTES[nom](args)
	if not cle then return end
	SCEAU4.etat.fait = SCEAU4.etat.fait or {}
	SCEAU4.etat.fait[cle] = true
end

local function commande(nom, usage, action)
	concommand.Add("sceau4_" .. nom, function(p, _, args, ligne)
		if not SCEAU4.autorise(p) then return end
		if not SCEAU4.etat.pose then return repond(p, "décor non posé.") end
		journal(p, nom .. " " .. (ligne or ""))
		local ok, raison = action(p, args, ligne or "")
		if ok ~= false then noter(nom, args) end
		SCEAU4.maj()
		if ok == false then return repond(p, raison or ("usage : sceau4_" .. nom .. " " .. usage)) end
		repond(p, nom .. " : " .. (raison or "fait."))
	end)
end

local function secousse(force, duree)
	util.ScreenShake(SCEAU4.monde(0, 0, 700), force, 40, duree, 3000, true)
end

------------------------------------------------------------------ stations et puits
local function regler(station, etat)
	local e = SCEAU4.etat
	e.station[station] = etat
	e.t[station] = CurTime()
	e.fin = nil
end

local function erreur(station)
	SCEAU4.evt("erreur", { station = station })
	secousse(6, 2)
end

commande("station", "<nom|volonte|puissance> <off|on|stable|erreur>", function(_, args)
	local s, etat = args[1], args[2]
	if not STATIONS[s] or not ETATS[etat] then return false end
	local e = SCEAU4.etat
	local manque
	if etat == "on" or etat == "stable" then
		for i = 1, STATIONS[s] - 1 do
			local avant = e.station[ORDRE[i]]
			if avant ~= "on" and avant ~= "stable" then manque = ORDRE[i] break end
		end
	end
	regler(s, etat)
	if etat == "erreur" then erreur(s) end
	if manque then return true, s .. " " .. etat .. " (attention : hors ordre, " .. manque .. " n'est pas fixé)" end
	return true, s .. " " .. etat
end)

-- mauvaise séquence : onde ou coupure de 10 s
local coupure = "sceau4_coupure"
local SEQUENCES = {
	onde = function() erreur("puissance") end,
	coupure = function()
		local avant = table.Copy(SCEAU4.etat.station)
		for _, s in ipairs(ORDRE) do regler(s, "off") end
		SCEAU4.evt("coupure")
		SCEAU4.evt("silhouette", { n = math.random(3) })          -- fausse silhouette
		timer.Create(coupure, 10, 1, function()
			for _, s in ipairs(ORDRE) do regler(s, avant[s]) end
			SCEAU4.maj()
		end)
	end,
}
commande("sequence", "<onde|coupure>", function(_, args)
	local f = SEQUENCES[args[1] or ""]
	if not f then return false end
	f()
	return true, args[1]
end)

commande("indice", "", function()
	local e = SCEAU4.etat
	for _, s in ipairs(ORDRE) do
		if e.station[s] ~= "stable" and e.station[s] ~= "on" then
			e.indice = { s = s, t = CurTime() }
			return true, "la station " .. s .. " luit faiblement."
		end
	end
	return false, "les trois stations sont déjà fixées."
end)

commande("puits", "<auto|repos|nom|volonte|puissance|erreur|manif|kuga|signature2|stabiliser|evacuer|decharge>", function(_, args)
	if not PUITS[args[1] or ""] then return false end
	SCEAU4.etat.puits = args[1]
	if args[1] == "erreur" then erreur("puissance") end
	if args[1] == "kuga" then SCEAU4.etat.kuga = CurTime() SCEAU4.evt("kuga") end
	if args[1] == "signature2" then SCEAU4.etat.sig2 = CurTime() end
	return true, args[1]
end)

------------------------------------------------------------------ visions, sons
local function numero(v)
	local n = tonumber(v or "")
	if n == 1 or n == 2 or n == 3 then return n end
end

commande("vision", "<1|2|3|off> [tous]", function(_, args)
	local e = SCEAU4.etat
	if args[1] == "off" then
		e.vision = nil
		return true, "panneaux éteints"
	end
	local n = numero(args[1])
	if not n then return false end
	local tous = args[2] == "tous"
	e.vision = { n = n, tous = tous, t = CurTime() }
	SCEAU4.evt("vision", { n = n })
	return true, "vision " .. n .. (tous and " sur les trois panneaux" or " sur son panneau") .. " (joue la voix)"
end)

-- un reflet aperçu dans un panneau : la figure peinte de la première vision, à peine visible, une à deux secondes
commande("silhouette", "<1|2|3>", function(_, args)
	local n = numero(args[1])
	if not n then return false end
	SCEAU4.evt("silhouette", { n = n })
	return true, "reflet dans le panneau " .. n
end)

commande("pas", "", function()
	SCEAU4.evt("pas")
	return true
end)

commande("repete", "", function()
	local v = SCEAU4.etat.vision
	if not v then return false, "aucune vision affichée." end
	v.t = CurTime()          -- la même vision repart du début
	SCEAU4.evt("repete")
	return true, "vision " .. v.n .. " rejouée (rejoue la phrase)"
end)

-- étapes sans commande (narration) et remise à zéro du déroulé
commande("deroule", "<narration1|narration2|reset>", function(_, args)
	local quoi = args[1]
	if quoi == "reset" then SCEAU4.etat.fait = {} return true, "déroulé remis à zéro" end
	if quoi ~= "narration1" and quoi ~= "narration2" then return false end
	SCEAU4.etat.fait = SCEAU4.etat.fait or {}
	SCEAU4.etat.fait[quoi] = true
	return true, quoi .. " faite"
end)

commande("ouvrir", "", function()
	SCEAU4.etat.ambiance = true
	return true, "vent et cendres"
end)
commande("fermer", "", function()
	SCEAU4.etat.ambiance = false
	return true
end)

commande("reseau", "[off]", function(_, args)
	SCEAU4.etat.reseau = args[1] ~= "off" and CurTime() or nil
	return true, SCEAU4.etat.reseau and "liens entre stations visibles" or "coupé"
end)

commande("signature2", "[off]", function(_, args)
	SCEAU4.etat.sig2 = args[1] ~= "off" and CurTime() or nil
	return true, SCEAU4.etat.sig2 and "2e pulsation décalée" or "coupée"
end)

commande("kuga", "", function()
	SCEAU4.etat.kuga = CurTime()
	SCEAU4.evt("kuga")
	return true, "pulsation de fixation"
end)

commande("ciel", "<on|off>", function(_, args)
	if args[1] ~= "on" and args[1] ~= "off" then return false end
	SCEAU4.etat.ciel = args[1] == "on"
	return true, "mouvement du ciel " .. args[1]
end)

------------------------------------------------------------------ manifestation
local BASCULES = { cendre = true, trace = true, lignes = true, traction = true }
local MANIF = {
	off = function(e)
		e.manif = {}
		return true, "manifestation coupée"
	end,
	cible = function(e, _, ligne)
		local nom = string.Trim((string.gsub(string.sub(string.Trim(ligne), 6), "\"", "")))
		local c = SCEAU4.trouver(nom)
		if not c then return false, "joueur introuvable ou nom ambigu." end
		e.manif.cible = c:EntIndex()
		return true, "cible = " .. c:Nick()
	end,
	on = function(e)
		e.manif.sil, e.manif.recule = CurTime(), nil
		SCEAU4.evt("manif")
		return true, "silhouette au bord du puits"
	end,
	recule = function(e)
		if not e.manif.sil then return false, "pas de silhouette." end
		e.manif.recule = CurTime()
		return true, "elle recule"
	end,
}
commande("manif", "cible <nom|SteamID> | on | recule | off | <cendre|trace|lignes|traction> <on|off>", function(_, args, ligne)
	local e = SCEAU4.etat
	local quoi = args[1] or ""
	if MANIF[quoi] then return MANIF[quoi](e, args, ligne) end
	if not BASCULES[quoi] or (args[2] ~= "on" and args[2] ~= "off") then return false end
	if args[2] == "on" and quoi ~= "lignes" and not e.manif.cible then return false, "choisis d'abord : sceau4_manif cible <nom>" end
	e.manif[quoi] = args[2] == "on" or nil
	return true, quoi .. " " .. args[2]
end)

------------------------------------------------------------------ fragments
local boites = {}
function SCEAU4.objet(nom, present)
	SCEAU4.etat.objets[nom] = present or nil
	if IsValid(boites[nom]) then boites[nom]:Remove() end
	if present then boites[nom] = SCEAU4.creerCoques(nom) end
end

function SCEAU4.poserObjets()
	for _, o in ipairs(SCEAU4.objets) do SCEAU4.objet(o.nom, o.etat ~= "sorti") end
	SCEAU4.maj()
end

local function tas(i) return "obj_cendre_puits_" .. i .. "_depart" end

commande("vent", "[tout]", function(_, args)
	local n = 0
	for i = 0, 6 do
		if SCEAU4.etat.objets[tas(i)] then
			SCEAU4.objet(tas(i), false)
			SCEAU4.evt("vent", { i = i })
			n = n + 1
			if args[1] ~= "tout" then break end
		end
	end
	if n == 0 then return false, "la cendre du puits est déjà partie." end
	return true, n .. " tas soufflé(s)"
end)

local function sortirLame()
	if not SCEAU4.etat.objets.obj_releve_cache then return end
	SCEAU4.objet("obj_releve_cache", false)
	SCEAU4.objet("obj_releve_sorti", true)
	SCEAU4.evt("lame")
	return true
end

commande("lame", "", function()
	if not sortirLame() then return false, "la lame est déjà sortie." end
	return true, "la lame de bronze sort"
end)

commande("fragments_reset", "", function()
	SCEAU4.poserObjets()
	return true, "fragments recachés"
end)

-- la bande du puits ne se lit qu'à mesure que la cendre part
local function texteFragment(f)
	if f.id ~= "margelle" then return f.texte end
	local vus = 0
	for i = 0, 6 do
		if not SCEAU4.etat.objets[tas(i)] then vus = vus + 1 end
	end
	if vus == 0 then return end
	local mots = string.Explode(" ", f.texte)
	local n = math.ceil(#mots * vus / 7)
	return table.concat(mots, " ", 1, n) .. (n < #mots and " [...]" or "")
end

local function prevenirMJ(texte)
	for _, p in ipairs(player.GetAll()) do
		if p:IsAdmin() or p:IsListenServerHost() or listeMJ(p) then repond(p, texte) end
	end
	ServerLog("[sceau4] " .. string.gsub(texte, "[\r\n]", " ") .. "\n")
end

local REVELER = {
	plaque = function()
		SCEAU4.objet("obj_cendre_plaque_1_depart", false)
		SCEAU4.objet("obj_cendre_plaque_2_depart", false)
	end,
	releve = sortirLame,
}

-- appelée par l'usage (E par défaut) du décor : fouille près d'un point. Aucune indication à l'écran.
-- Tout le monde peut lire, autant de fois qu'il veut (une fois par 3 s) ; l'effet du décor ne joue qu'une fois.
local attente = setmetatable({}, { __mode = "k" })
local prevenu = setmetatable({}, { __mode = "k" })
function SCEAU4.utiliser(p)
	if not IsValid(p) or not p:IsPlayer() or not SCEAU4.etat.pose or (attente[p] or 0) > CurTime() then return end
	local d = p:GetPos() - SCEAU4.etat.origine
	for _, f in ipairs(SCEAU4.fragments) do
		local x, y = f.pos[1], f.pos[2]
		if (d.x - x) ^ 2 + (d.y - y) ^ 2 <= (f.rayon + 30) ^ 2 and math.abs(d.z - f.pos[3]) < 130 then
			attente[p] = CurTime() + 3
			if REVELER[f.id] then REVELER[f.id]() end
			SCEAU4.maj()
			local texte = texteFragment(f)
			if not texte then return end
			SCEAU4.evt("indice", { texte = texte }, p)
			prevenu[p] = prevenu[p] or {}
			if prevenu[p][f.id] then return end
			prevenu[p][f.id] = true
			return prevenirMJ(p:Nick() .. " a trouvé « " .. f.id .. " ».")
		end
	end
end

------------------------------------------------------------------ fins, documents, arrêt
commande("fin", "<stabiliser|evacuer|decharge>", function(_, args)
	local f = args[1]
	if not FINS[f or ""] then return false end
	local e = SCEAU4.etat
	e.fin = { quoi = f, t = CurTime() }
	e.vision, e.reseau, e.sig2, e.puits = nil, nil, nil, "auto"
	if f ~= "stabiliser" then
		e.manif = {}
		for _, s in ipairs(ORDRE) do e.station[s] = "off" end
	end
	SCEAU4.evt("fin", { quoi = f })
	if f == "decharge" then secousse(12, 3) end
	return true, f
end)

resource.AddSingleFile("materials/sceau4/papier.png")
local CAMPS = { rukongai = -1, hueco = 1 }
commande("doc", "<k1|k3|off> [rukongai|hueco]", function(_, args)
	local d = args[1]
	if d == "off" then
		SCEAU4.evt("doc", {})
		return true, "feuilles fermées"
	end
	if d ~= "k1" and d ~= "k3" then return false end
	local fin = SCEAU4.etat.fin and SCEAU4.etat.fin.quoi
	if d == "k3" and not fin then return false, "K3 se remplit selon la fin : lance d'abord sceau4_fin." end
	local camp, cibles = CAMPS[args[2] or ""], {}
	for _, p in ipairs(player.GetAll()) do
		local x = p:GetPos().x - SCEAU4.etat.origine.x
		if not camp or x * camp > 0 then cibles[#cibles + 1] = p end
	end
	SCEAU4.evt("doc", { d = d, fin = fin }, cibles)
	return true, d .. " envoyé à " .. #cibles .. " joueurs"
end)

------------------------------------------------------------------ fin de soirée
local CLOTURE = "sceau4_cloture_"
local function annulerCloture()
	for i = 1, 8 do timer.Remove(CLOTURE .. i) end
end

local function apres(i, delai, action)
	timer.Create(CLOTURE .. i, delai, 1, function()
		if not SCEAU4.etat.pose then return end
		action(SCEAU4.etat)
		SCEAU4.maj()
	end)
end

local function retour()
	annulerCloture()
	SCEAU4.etat.sortie = nil
	SCEAU4.maj()
	return SCEAU4.retour()
end

commande("cloture", "[noir]", function(_, args)
	local e = SCEAU4.etat
	if not e.fin then return false, "choisis d'abord la fin : sceau4_fin." end
	annulerCloture()
	local noir, quoi = args[1] == "noir", e.fin.quoi
	e.cloture = CurTime()
	e.vision, e.reseau, e.sig2, e.kuga = nil, nil, nil, nil
	e.puits, e.manif = "repos", {}
	for i, s in ipairs(ORDRE) do apres(i, 1 + (i - 1) * 5, function() e.station[s] = "off" end) end
	apres(4, 16, function() e.ambiance = false end)
	apres(5, 18, function() e.pulse = CurTime() end)
	apres(6, 20, function()
		SCEAU4.evt("doc", { d = "k3", fin = quoi })
		if noir then
			for _, p in ipairs(player.GetAll()) do p:ScreenFade(SCREENFADE.OUT, color_black, 4, 2) end
		else
			e.sortie = true
		end
	end)
	if noir then
		apres(7, 25, function()
			retour()
			for _, p in ipairs(player.GetAll()) do p:ScreenFade(SCREENFADE.IN, color_black, 2, 0) end
		end)
	else
		apres(8, 140, function() retour() end)
	end
	return true, noir and "clôture, sortie au noir dans 25 s" or "clôture : sorties ouvertes dans 20 s, retour forcé 2 min après"
end)

commande("retour", "", function()
	return true, retour() .. " joueurs ramenés"
end)

function SCEAU4.arreter()
	annulerCloture()
	SCEAU4.etat.sortie, SCEAU4.etat.cloture, SCEAU4.etat.pulse = nil, nil, nil
	timer.Remove(coupure)
	local e = SCEAU4.etat
	if not e.pose then return end
	for _, s in ipairs(ORDRE) do e.station[s] = "off" end
	e.vision, e.reseau, e.sig2, e.fin, e.kuga, e.repete, e.indice = nil, nil, nil, nil, nil, nil, nil, nil
	e.puits, e.ambiance, e.manif = "auto", false, {}
	SCEAU4.evt("stop")
	SCEAU4.maj()
end

commande("stop", "", function()
	SCEAU4.arreter()
	return true, SCEAU4.finVisions() .. " joueurs ramenés, tous les effets coupés (décor gardé)"
end)

------------------------------------------------------------------ vie (5 fois par seconde)
local prochaineTraction = 0
function SCEAU4.vie()
	SCEAU4.portes()
	SCEAU4.instances()
	-- aucune marche de la chambre ne demande un saut (la plus haute fait 20 u)
	for _, p in ipairs(player.GetAll()) do
		local ici = SCEAU4.dedans(p:GetPos())
		if ici and p:GetStepSize() < 22 then p.sceau4_pas = p:GetStepSize() p:SetStepSize(22)
		elseif not ici and p.sceau4_pas then p:SetStepSize(p.sceau4_pas) p.sceau4_pas = nil end
	end
	local m = SCEAU4.etat.manif
	if not m.traction or CurTime() < prochaineTraction then return end
	prochaineTraction = CurTime() + 2.5
	local c = Entity(m.cible or 0)
	if not IsValid(c) or not c:IsPlayer() or not c:Alive() then return end
	local dir = SCEAU4.monde(0, 0, 700) - c:GetPos()
	dir.z = 0
	if dir:Length() < 320 then return end        -- jamais poussé dans le puits
	c:SetVelocity(dir:GetNormalized() * 90)
	SCEAU4.evt("traction", {}, c)
end
