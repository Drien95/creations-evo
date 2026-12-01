-- Liberación de Varen : le conducteur des trois scénarios. Serveur seulement, par-dessus varen_p1_sv.lua (VarenServeur).
-- Commandes du MJ, console seulement : varen_etat <1|2|5>  varen_lancer  varen_suite  varen_precedente
--   varen_sequence <n>  varen_choix <lettre>  varen_nom  varen_lame  varen_traza  varen_estoc  varen_carte
--   varen_apercu <n>  varen_ombre <joueur|off>  varen_hollow <joueur|off>  varen_pov  varen_points  varen_effacer
-- Aucun hook périodique : des timers à un coup seulement, annulés à chaque changement de séquence.

local ETATS = include("sv_scenario.lua")
local VS = VarenServeur
local AGE_PASSE = 60                            -- une séquence rejouée est finie depuis longtemps : ni son ni animation

local C = { etat = nil, rang = 0, compteurs = {} }
local generation = 0                            -- un changement de séquence périme les effets différés
local differes = 0
-- les solides arrivent quand le dessin a fini de bouger (râteliers sortis, éclats levés, fente refermée)
local DELAIS = { ["2.3"] = 9, ["5.2"] = 8.5, ["5.8"] = 7 }

local function plusTard(delai, f)
	local voulue = generation
	differes = differes % 64 + 1
	timer.Create("varen_conduite_" .. differes, delai, 1, function()
		if voulue == generation then f() end
	end)
end

local function jouer(mj, liste, passe)
	for _, e in ipairs(liste) do
		local nom, n, t = e[1], e[2] or -1, e.t or 0
		if passe then
			if not e.p then VS.lancer(mj, nom, n, nil, AGE_PASSE) end
		elseif t > 0 then
			plusTard(t, function() VS.lancer(mj, nom, n) end)
		else
			VS.lancer(mj, nom, n)
		end
	end
end

local function scenario() return C.etat and ETATS[C.etat] end

-- ---------- la console du MJ est un conducteur ----------
local function lettres(choix)
	local l = table.GetKeys(choix)
	table.sort(l)
	return l
end
local function annoncer(mj, s)
	VS.dire(mj, string.format("---- %s « %s » ----", s.id, s.nom))
	VS.dire(mj, "on voit : " .. s.voit)
	VS.dire(mj, "à dire  : " .. s.dire)
	for _, k in ipairs(s.choix and lettres(s.choix) or {}) do
		VS.dire(mj, "   varen_choix " .. k .. "   " .. s.choix[k].nom)
	end
	local suite = s.attend or (not s.boucle and not s.auto and ETATS[C.etat].sequences[C.rang + 1] and "varen_suite")
	if s.auto then VS.dire(mj, string.format("(enchaîne seule dans %.1f s)", s.auto)) end
	if suite then VS.dire(mj, "ensuite : " .. suite) end
end

-- remet la scène à zéro pour l'état courant : rien d'allumé, objets rangés
local function table_rase(mj)
	generation = generation + 1
	C.compteurs = {}
	VS.lancer(mj, "rien", -1)
	VS.lancer(mj, "etat", C.etat or 0)
	VS.solides(C.etat, 0)
end

local entrer                                     -- définie plus bas (elle s'appelle elle-même pour les « auto »)
local function programmer(mj, s)
	if s.auto then plusTard(s.auto, function() entrer(mj, C.rang + 1) end) end
end
-- reconstruire : revenir en arrière ou sauter ; les séquences d'avant sont posées finies
function entrer(mj, rang, reconstruire)
	local sc = scenario()
	local s = sc and sc.sequences[rang]
	if not s then return end
	if reconstruire then
		table_rase(mj)
		for i = 1, rang - 1 do jouer(mj, sc.sequences[i].joue, true) end
		VS.solides(C.etat, rang - 1)             -- déjà sortis : solides tout de suite
	else
		generation = generation + 1
	end
	C.rang = rang
	jouer(mj, s.joue, false)
	local etat = C.etat
	if DELAIS[s.id] then plusTard(DELAIS[s.id], function() VS.solides(etat, rang) end) else VS.solides(etat, rang) end
	annoncer(mj, s)
	programmer(mj, s)
end

local function pret(mj)
	if not scenario() then VS.dire(mj, "choisis d'abord l'état : varen_etat 1, 2 ou 5") return false end
	if C.rang < 1 then VS.dire(mj, "lance d'abord : varen_lancer") return false end
	return true
end

local function commande(nom, fn) concommand.Add(nom, VS.reservee(fn)) end

commande("varen_etat", function(mj, args)
	local n = tonumber(args[1] or "")
	if not n or not ETATS[n] then
		VS.dire(mj, "varen_etat <1|2|5> ; en cours : " .. (C.etat and (C.etat .. " « " .. ETATS[C.etat].nom .. " »") or "aucun"))
		return
	end
	C.etat, C.rang = n, 0
	table_rase(mj)
	VS.dire(mj, string.format("état %d « %s » prêt. Désigne Varen (varen_cible), puis varen_lancer.", n, ETATS[n].nom))
end)
commande("varen_lancer", function(mj)
	if not scenario() then VS.dire(mj, "choisis d'abord l'état : varen_etat 1, 2 ou 5") return end
	if not VS.designe() then
		VS.dire(mj, "désigne d'abord Varen : varen_cible <joueur> (les effets d'écran ne touchent que lui)")
		return
	end
	entrer(mj, 1, true)
end)
commande("varen_suite", function(mj)
	if not pret(mj) then return end
	local s = scenario().sequences[C.rang]
	if s.attend then VS.dire(mj, "cette séquence attend : " .. s.attend) return end
	if s.boucle then
		VS.dire(mj, "boucle : on en sort par un choix")
		annoncer(mj, s)
		if s.choix.c and s.choix.c.vers or s.choix.d then return end
	end
	if not scenario().sequences[C.rang + 1] then VS.dire(mj, "fin de l'état : varen_effacer ou varen_etat") return end
	entrer(mj, C.rang + 1)
end)
commande("varen_precedente", function(mj)
	if not pret(mj) then return end
	local rang = math.max(1, C.rang - 1)
	while rang > 1 and scenario().sequences[rang].auto do rang = rang - 1 end   -- une « auto » repartirait aussitôt
	entrer(mj, rang, true)
end)
local function allerA(mj, args)
	if not scenario() then VS.dire(mj, "choisis d'abord l'état : varen_etat 1, 2 ou 5") return end
	local n = tonumber(args[1] or "")
	if not n or n % 1 ~= 0 or not scenario().sequences[n] then
		VS.dire(mj, "séquence de 1 à " .. #scenario().sequences .. " (varen_carte)")
		return
	end
	entrer(mj, n, true)
end
commande("varen_sequence", allerA)
commande("varen_apercu", allerA)                 -- le MJ teste seul : sans cible désignée, les effets d'écran sont pour lui

commande("varen_choix", function(mj, args)
	if not pret(mj) then return end
	local s = scenario().sequences[C.rang]
	local k = string.lower(args[1] or "")
	local c = s.choix and s.choix[k]
	if not c then
		VS.dire(mj, s.choix and ("choix ici : " .. table.concat(lettres(s.choix), " ")) or "aucun choix dans cette séquence")
		return
	end
	if c.exige and (C.compteurs[c.exige[1]] or 0) < c.exige[2] then
		VS.dire(mj, string.format("pas encore : %d sur %d", C.compteurs[c.exige[1]] or 0, c.exige[2]))
		return
	end
	if c.vers then entrer(mj, c.vers) return end
	if c.compteur then
		local v = (C.compteurs[c.compteur] or 0) + 1
		if v > c.max then VS.dire(mj, "déjà au maximum (" .. c.max .. ")") return end
		C.compteurs[c.compteur] = v
		for _, e in ipairs(c.joue) do e[2] = (e[1] == "fele") and -1 or v end
		VS.dire(mj, string.format("choix %s : %d sur %d", k, v, c.max))
	else
		VS.dire(mj, "choix " .. k .. " : " .. c.nom)
	end
	jouer(mj, c.joue, false)
	if c.retour then plusTard(c.retour[1], function() entrer(mj, c.retour[2], true) end) end
end)

-- les trois gestes que le MJ lance au mot du joueur : chacun avance vers sa séquence
local function geste(nom, etat, depuis, vers)
	commande(nom, function(mj)
		if not pret(mj) then return end
		if C.etat ~= etat or C.rang ~= depuis then
			VS.dire(mj, string.format("%s se lance en %s (état %d, séquence %d)", nom, ETATS[etat].sequences[depuis].id, etat, depuis))
			return
		end
		entrer(mj, vers)
	end)
end
geste("varen_nom", 2, 7, 8)
geste("varen_lame", 5, 6, 7)
geste("varen_traza", 5, 7, 8)
commande("varen_estoc", function(mj) VS.lancer(mj, "estoc", -1) end)

commande("varen_carte", function(mj)
	local liste = C.etat and { C.etat } or { 1, 2, 5 }
	for _, n in ipairs(liste) do
		VS.dire(mj, string.format("ÉTAT %d « %s »", n, ETATS[n].nom))
		for i, s in ipairs(ETATS[n].sequences) do
			local marque = (n == C.etat and i == C.rang) and ">" or " "
			local fin = s.auto and "  (auto)" or (s.attend and ("  puis " .. s.attend) or "")
			VS.dire(mj, string.format("%s %d. %s %s%s", marque, i, s.id, s.nom, fin))
			for _, k in ipairs(s.choix and lettres(s.choix) or {}) do
				VS.dire(mj, "       " .. k .. " : " .. s.choix[k].nom)
			end
		end
	end
end)

local function personnage(effet, libelle)
	return function(mj, _, brut)
		if string.lower(string.Trim(brut or "")) == "off" then
			VS.lancer(mj, effet, 0)
			VS.dire(mj, libelle .. " : personne")
			return
		end
		local j = VS.trouverJoueur(mj, brut)
		if not j then return end
		VS.lancer(mj, effet, 1, j)
		VS.dire(mj, libelle .. " : " .. j:Nick())
	end
end
commande("varen_ombre", personnage("ombre", "ombre de jeu"))
commande("varen_hollow", personnage("hollow", "le Hollow"))

commande("varen_pov", function(mj)
	if not IsValid(mj) then VS.dire(mj, "varen_pov se tape en jeu") return end
	mj:ConCommand("varen_pov_cl")
end)

commande("varen_points", function(mj)
	local a = VS.reperePres(mj)
	if not a then VS.dire(mj, "aucun build") return end
	local F = VarenP2 and VarenP2.forme
	local haut, ouY = 0, 2600
	for y = 2200, 3400, 25 do
		local z = F and F.surface(0, y)
		if z and z > haut then haut, ouY = z, y end
	end
	for _, p in ipairs({ { "arrivée de Varen", 0, -1400, 8 }, { "bout de piste (escrimeur)", 0, 1450, 8 },
		{ "crête de la dune (silhouette, Hollow)", 0, ouY, haut + (F and F.H_BASE or 0) + 8 } }) do
		local m = a:LocalToWorld(Vector(p[2], p[3], p[4]))
		VS.dire(mj, string.format("%s : setpos %.0f %.0f %.0f", p[1], m.x, m.y, m.z))
	end
end)

commande("varen_effacer", function(mj)
	C.rang = 0
	table_rase(mj)
	VS.dire(mj, "tout est éteint, le build reste. varen_lancer pour recommencer.")
end)

hook.Add("VarenEtatServeur", "varen_conduite", function()
	if not C.etat then return end
	local s = C.rang > 0 and ETATS[C.etat].sequences[C.rang]
	return string.format("état %d, %s", C.etat, s and (s.id .. " " .. s.nom) or "pas lancé")
end)
hook.Add("VarenUrgenceServeur", "varen_conduite", function()
	generation = generation + 1
	C.rang, C.compteurs = 0, {}
end)
hook.Add("VarenEffaceServeur", "varen_conduite", function()
	generation = generation + 1
	C.etat, C.rang, C.compteurs = nil, 0, {}
	VS.solides(nil, 0)
end)
print("[varen_conduite] chargé v1")
