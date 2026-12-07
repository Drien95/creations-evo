-- Machine à états du parcours « Le croc et les échos » (serveur autoritaire, Lua pur).
-- Une phase : nom, instant d'entrée (t0, temps de la meute), et ce qu'elle attend du joueur (E ou lecture fermée).
local S = ...

local P = {}
local long = S.long

P.GUIDES = { 3, 8, 5, 0 }                       -- le 4e est le meneur : il ramène Iker à sa propre place
P.OBJETS = { S.pose(2300, 200), S.pose(1500, -2300), S.pose(-1500, -2400) }     -- corde, os, givre
P.PORTEE = 130                                  -- u : assez près pour appuyer sur E
P.RETOUR = S.PIED

-- les trois indices de chaque souvenir, autour de la zone (décalages en u) : il faut les chercher
P.INDICES = {
	{ { 260, 80 }, { -180, 270 }, { -90, -300 } },
	{ { -300, 40 }, { 120, -260 }, { 200, 250 } },
	{ { 70, 320 }, { 280, -150 }, { -270, -130 } },
	{ { -240, 200 }, { 310, 120 }, { -40, -280 } },
}

P.LECTURES = { indice_texte = true, croc = true, texte = true, eclat_texte = true, fin = true, brise = true }
P.INVITES = { fouille = "Examiner", prologue = "Ramasser le croc", invite = "Ramasser", eclat_invite = "Prendre l'éclat" }

function P.nouveau()
	local m = S.nouveau()
	m.phase, m.t0, m.t, m.etape, m.eclats, m.courant = "prologue", 0, 0, 0, {}, true
	return m
end

local function entrer(m, nom)
	m.phase, m.t0 = nom, m.t
end

local function prochain_guide(m)
	m.etape = m.etape + 1
	m.guide, m.actif, m.tCendreGuide = P.GUIDES[m.etape], true, 0
	local G = m.loups[m.guide]
	local o = P.OBJETS[m.etape]
	m.O = o and { o[1], o[2] } or { G.x, G.z }   -- le poil attend à la place du meneur
	G.tp, G.posee = math.min(G.tp, 1.5), false
	m.indices, m.proche, m.trouve = {}, 0, 0
	entrer(m, "lever")
end

local function cacher_indices(m)
	for i, d in ipairs(P.INDICES[m.etape]) do
		local c = S.pose(m.O[1] + d[1], -(m.O[2] + d[2]))
		m.indices[i] = { x = c[1], z = c[2], vu = false }
	end
end

function P.trouves(m)
	local n = 0
	for _, q in ipairs(m.indices or {}) do
		if q.vu then n = n + 1 end
	end
	return n
end

-- l'indice pas encore vu le plus près du joueur : c'est lui que la touche E examine
local function plus_proche(m, j)
	local mieux, ou = 1e9, 0
	for i, q in ipairs(m.indices) do
		local d = long(j.x - q.x, j.z - q.z)
		if not q.vu and d < mieux then mieux, ou = d, i end
	end
	m.proche = ou
end

-- le maître de jeu passe à la suite après la question du loup
function P.suite(m)
	if m.phase ~= "question" then return false, "aucune question en cours" end
	m.tCendreGuide = m.t
	entrer(m, "cendre")
	return true
end

-- point que le joueur doit approcher pour la touche E de la phase courante, ou nil
function P.cible(m)
	if m.phase == "prologue" then return S.PETIT_CROC end
	if m.phase == "invite" then return m.O end
	if m.phase == "fouille" then
		local q = m.indices[m.proche]
		return q and { q.x, q.z }
	end
	if m.phase == "eclat_invite" then
		local E = m.eclats[#m.eclats]
		return { E.x, E.z }
	end
end

-- E du joueur. Rend vrai s'il a fait avancer la scène, sinon faux et la raison.
function P.utiliser(m, j)
	local c = P.cible(m)
	if not c then return false, "rien à faire ici" end
	if long(j.x - c[1], j.z - c[2]) > P.PORTEE then return false, "trop loin" end
	if m.phase == "prologue" then
		entrer(m, "croc")
	elseif m.phase == "invite" then
		entrer(m, "texte")
	elseif m.phase == "fouille" then
		m.trouve = m.proche
		m.indices[m.trouve].vu = true
		entrer(m, "indice_texte")
	else
		m.eclats[#m.eclats].pris = m.t
		entrer(m, "eclat_texte")
	end
	return true
end

-- le joueur a fermé la boîte de texte
function P.lu(m)
	if not P.LECTURES[m.phase] then return false, "pas de texte ouvert" end
	if m.phase == "croc" then
		m.t = 0                                  -- la meute surgit : son temps part d'ici
		entrer(m, "meute")
	elseif m.phase == "texte" then
		entrer(m, "question")
	elseif m.phase == "indice_texte" then
		m.proche = 0
		entrer(m, P.trouves(m) >= #m.indices and "invite" or "fouille")
	elseif m.phase == "eclat_texte" then
		if m.etape < 4 then
			prochain_guide(m)
		else
			m.actif, m.guide = false, -1
			entrer(m, "retour")
		end
	elseif m.phase == "fin" then
		m.tCendres = m.t
		entrer(m, "cendres")
	else
		entrer(m, "fini")
	end
	return true
end

local SUITES = {
	meute = function(m)
		if m.t < S.T_PARC + 2 then return end
		local couches = true
		for i = 0, S.NB - 1 do couches = couches and m.loups[i].couche >= 1 end
		if couches or m.t > 45 then prochain_guide(m) end
	end,
	lever = function(m) if m.t - m.t0 > 1.7 then entrer(m, "venir") end end,
	venir = function(m, j, G) if long(G.x - j.x, G.z - j.z) < 200 and G.v < 25 then entrer(m, "regard") end end,
	regard = function(m) if m.t - m.t0 > 1.3 then entrer(m, "mener") end end,
	mener = function(m, _, G) if long(G.x - m.O[1], G.z - m.O[2]) < 80 then entrer(m, "arrive") end end,
	arrive = function(m, j) if long(j.x - m.O[1], j.z - m.O[2]) < P.PORTEE then
		cacher_indices(m)
		entrer(m, "fouille")
	end end,
	fouille = plus_proche,
	cendre = function(m, _, G)
		if m.t - m.t0 > 1.5 then
			m.partis[m.guide] = true
			m.eclats[#m.eclats + 1] = { x = G.x, z = G.z, t = m.t }
			entrer(m, "eclat")
		end
	end,
	eclat = function(m) if m.t - m.t0 > 1.6 then entrer(m, "eclat_invite") end end,
	retour = function(m, j) if long(j.x - P.RETOUR[1], j.z - P.RETOUR[2]) < 150 then entrer(m, "fin") end end,
	cendres = function(m) if m.t - m.t0 > 3.8 then entrer(m, "brise") end end,
}

-- un pas fixe de simulation. Le temps de la meute n'avance qu'après le croc.
function P.pas(m, j)
	if m.phase == "prologue" or m.phase == "croc" then return end
	local suite = SUITES[m.phase]
	if suite then suite(m, j, m.guide >= 0 and m.loups[m.guide] or nil) end
	S.pas(m, j, m.t)
	m.t = m.t + S.DT
end

-- saut de chapitre (banc) : 0 croc, 1 meute, 2 à 5 les quatre guides, 6 le retour au croc
function P.chapitre(n, j)
	local m = P.nouveau()
	if n <= 0 then return m end
	m.phase = "meute"
	if n == 1 then return m end
	local ici = { x = j.x, z = j.z, enCourse = false }
	while m.phase == "meute" do P.pas(m, ici) end
	for _ = 3, math.min(n, 6) do
		local G = m.loups[m.guide]
		G.x, G.z, G.tp = m.O[1], m.O[2], 0
		m.partis[m.guide] = true
		m.eclats[#m.eclats + 1] = { x = m.O[1], z = m.O[2], t = m.t, pris = m.t }
		m.phase = "eclat_texte"
		P.lu(m)
	end
	return m
end

return P
