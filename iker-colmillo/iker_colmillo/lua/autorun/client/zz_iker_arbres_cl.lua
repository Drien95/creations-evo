-- Liberación d'Iker, arbres morts : surfaces dessinées (client seulement, 0 prop). Données : iker_arbre_<n>_data.lua
-- Banc : posés autour du premier prop_physics du dupe repère. Console : iker_arbres <0|1>   iker_arbres_diag
if not CLIENT then return end

local POSES = { { "A1", 0, 0 }, { "A2", 480, 150 }, { "A3", -480, 100 } }
local actif, panne = true, false
print("[iker_arbres] version v62-memoire chargee")
-- pierres de meute : données en data/iker_pierre10_<nom>.txt. Console : iker_pierres <0|1> (0 revient aux arbres)
local PIERRES = { { "lame", -760, 120, 190 }, { "bloc", -250, 0, 330 }, { "moignon", 300, -60, 290 }, { "dalle", 860, 140, 400 } }
local pierres = true
local maillages, repere
local mesure = { images = 0, ms = 0 }

-- en jeu, les joueurs n'ont pas data/ : les mêmes fichiers voyagent dans l'addon (compo/emballer.py).
-- iker_paquet 1 (ou un fichier data/iker_paquet_essai.txt) force les fichiers de l'addon, pour les essayer chez l'auteur
local paquet_force = CreateClientConVar("iker_paquet", file.Exists("iker_paquet_essai.txt", "DATA") and "1" or "0", false, false)
local lus = {}
local function donnee(nom)
	lus[nom] = true
	if not paquet_force:GetBool() and file.Exists(nom, "DATA") then return nom, "DATA" end
	-- tout en .dat : le téléchargement direct (FastDL) n'envoie que ça depuis data_static (garrysmod-issues 7152)
	return "data_static/iker/" .. nom .. ".dat", "GAME"
end
-- les textes du paquet voyagent compressés (compo/livrer.py) ; chez l'auteur, data/ les a en clair
local function texte_de(nom)
	local chemin, ou = donnee(nom)
	local brut = file.Read(chemin, ou)
	if brut and ou == "GAME" then brut = util.Decompress(brut) end
	return brut
end
IKER_TEXTE = texte_de
local function image_de(nom)
	lus[nom] = true
	-- texture précompilée (VTF) : rien à décoder. Un JPG ou PNG chargé à l'exécution gèle l'image (1,2 s pour le croc)
	local cuite = "iker/" .. (nom:gsub("%.png$", ""))
	if file.Exists("materials/" .. cuite .. ".vtf", "GAME") then return cuite end
	if not paquet_force:GetBool() and file.Exists(nom, "DATA") then return "../data/" .. nom end
	local jpg = "iker/" .. (nom:gsub("%.png$", ".jpg"))
	if file.Exists("materials/" .. jpg, "GAME") then return jpg end
	return "iker/" .. nom
end
concommand.Add("iker_fichiers", function()
	local l = {}
	for nom in pairs(lus) do l[#l + 1] = nom end
	table.sort(l)
	file.Write("iker_fichiers.txt", table.concat(l, string.char(10)))
end)
local NUIT = Vector(0.56, 0.58, 0.68)          -- la nuit noire du loup : tout le lieu est assombri
local function materiau(nom, prefixe)
	prefixe = prefixe or "iker_arbre8_"
	local src = Material(image_de(prefixe .. string.lower(nom) .. ".png"), "noclamp smooth mips")
	local tex = src and not src:IsError() and src:GetTexture("$basetexture")
	if not tex or tex:IsError() then error("patron absent : " .. nom) end
	local m = CreateMaterial(prefixe .. string.lower(nom), "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$nocull"] = 1 })
	m:SetTexture("$basetexture", tex)
	m:SetVector("$color2", NUIT)
	return m
end

local json   -- décodeur, défini après respirer()
local function lire(nom)
	local texte = texte_de("iker_pierre10_" .. nom .. ".txt")
	return json(texte)
end

-- CHARGEMENT ÉTALÉ : le décor se prépare dans une coroutine, quelques millisecondes par image (sinon tout se
-- construisait dans la même image et le jeu gelait au collage). respirer() rend la main quand le budget de l'image
-- est dépensé ; hors de cette coroutine elle ne fait rien. JAMAIS entre mesh.Begin et mesh.End.
local CHARGE = { tache = nil, limite = 0, lot = 2000 }
CHARGE.budget = CreateClientConVar("iker_budget", "8", true, false, "ms par image pour préparer le décor", 1, 20)
function CHARGE.en_fond()
	local co = coroutine.running()
	return co ~= nil and (co == CHARGE.tache or co == CHARGE.extra)
end
local function respirer()
	if CHARGE.en_fond() and SysTime() > CHARGE.limite then coroutine.yield() end
end
-- le décor apparaît morceau par morceau : chaque maillage neuf passe une fois par la carte graphique (hors de vue)
-- dès sa construction, sinon tout partirait au premier regard et le jeu gèlerait
CHARGE.chauffe = {}
function CHARGE.chauffer(m, mat)
	if CHARGE.en_fond() then CHARGE.chauffe[#CHARGE.chauffe + 1] = { m = m, mat = mat } end
end
-- apparition comme un collage AdvDupe2 : un morceau visible à la fois, même quand la construction va plus vite
CHARGE.apparition = CreateClientConVar("iker_apparition", "15", true, false, "ms entre deux morceaux du décor", 0, 200)
CHARGE.montre, CHARGE.prochain = false, 0
function CHARGE.morceau()
	if not (CHARGE.en_fond() and CHARGE.montre) then return end
	while SysTime() < CHARGE.prochain do coroutine.yield() end
	CHARGE.prochain = SysTime() + CHARGE.apparition:GetFloat() / 1000
end

-- gros JSON pendant la préparation : décodé ici en rendant la main (util.JSONToTable d'un bloc gelait 0,5 s).
-- Mêmes conversions que util.JSONToTable : les clés numériques deviennent des nombres. Données de l'addon seulement.
do
	local find, sub, match = string.find, string.sub, string.match
	local ECHAPPES = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f" }
	local MOTS = { ["true"] = true, ["false"] = false, null = nil }
	local PROFONDEUR = 32
	local function decoder(texte)
		local i, lus = 1, 0
		local function suivant()
			i = find(texte, "[^ \t\r\n,:]", i) or #texte + 1
			return sub(texte, i, i)
		end
		local function chaine()
			local bouts = {}
			i = i + 1
			while true do
				local j = find(texte, '["\\]', i)
				if not j then error("JSON : chaîne non fermée") end
				bouts[#bouts + 1] = sub(texte, i, j - 1)
				if sub(texte, j, j) == '"' then i = j + 1 return table.concat(bouts) end
				local c = sub(texte, j + 1, j + 1)
				if c == "u" then
					bouts[#bouts + 1] = utf8.char(tonumber(sub(texte, j + 2, j + 5), 16))
					i = j + 6
				else
					bouts[#bouts + 1] = ECHAPPES[c] or c
					i = j + 2
				end
			end
		end
		-- tableau de nombres seuls (l'essentiel du volume) : lu d'une traite, sans récursion
		local function nombres(fin)
			local liste, n = {}, 0
			for mot in string.gmatch(sub(texte, i, fin - 1), "[^, \t\r\n]+") do
				n = n + 1
				liste[n] = tonumber(mot)
				if n % 1000 == 0 then respirer() end
			end
			i = fin + 1
			return liste
		end
		local function valeur(niveau)
			if niveau > PROFONDEUR then error("JSON : trop profond") end
			lus = lus + 1
			if lus % 200 == 0 then respirer() end
			local c = suivant()
			if c == '"' then return chaine() end
			if c == "{" then
				local objet = {}
				i = i + 1
				while suivant() == '"' do
					local cle = chaine()
					suivant()
					objet[tonumber(cle) or cle] = valeur(niveau + 1)
				end
				i = i + 1
				return objet
			end
			if c == "[" then
				i = i + 1
				local fin, autre = find(texte, "]", i, true), find(texte, '[%[{"tfn]', i)
				if fin and (not autre or autre > fin) then return nombres(fin) end
				local liste, n = {}, 0
				while suivant() ~= "]" and i <= #texte do
					n = n + 1
					liste[n] = valeur(niveau + 1)
				end
				i = i + 1
				return liste
			end
			local mot = match(texte, "^[%w%.%+%-]+", i)
			if not mot then error("JSON : valeur illisible en " .. i) end
			i = i + #mot
			local nombre = tonumber(mot)
			if nombre then return nombre end
			return MOTS[mot]
		end
		return valeur(1)
	end
	function json(texte)
		if not texte then return end
		if CHARGE.en_fond() and #texte > 60000 then return decoder(texte) end
		return util.JSONToTable(texte, true)
	end
end

-- un IMesh Source porte au plus 65 535 sommets : on découpe en morceaux de 21 000 triangles
local MAX_TRIS = 21000
local Paquets = {}
Paquets.__index = Paquets
function Paquets:Draw() for _, m in ipairs(self) do m:Draw() end end
function Paquets:Destroy() for _, m in ipairs(self) do m:Destroy() end end
local function morceaux(n, sommets)
	local liste = setmetatable({}, Paquets)
	local lot = CHARGE.en_fond() and CHARGE.lot or MAX_TRIS
	for debut = 0, n - 1, lot do
		local fin = math.min(debut + lot, n) - 1
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, fin - debut + 1)
		for t = debut, fin do sommets(t) end
		mesh.End()
		liste[#liste + 1] = m
		CHARGE.chauffer(m)
		respirer()
	end
	return liste
end

-- MANGA (05/12) : lumière peinte dans les couleurs de sommets. Aucun triangle de plus.
-- Une seule famille bleu-gris, surtout des écarts de valeur ; la normale est interpolée entre blocs voisins,
-- les tons passent donc progressivement d'un pan à l'autre.
local MANGA = { lumiere = Vector(0.35, -0.5, 0.79):GetNormalized(), pan_piece = 80, pan_terrain = 170 }
function MANGA.sommet(pos, s) return Vector(pos[s * 3 + 1], pos[s * 3 + 2], pos[s * 3 + 3]) end
local function cle(i, j, k) return (i + 512) + (j + 512) * 1024 + (k + 512) * 1048576 end
-- champ de normales : somme par bloc, lue par interpolation entre les 8 blocs autour du point
function MANGA.champ(pos, n, taille, terrain)
	local nx, ny, nz, signe = {}, {}, {}, 0
	for t = 0, n - 1 do
		if t % 100 == 99 then respirer() end
		local i = t * 9
		local ax, ay, az = pos[i + 1], pos[i + 2], pos[i + 3]
		local ux, uy, uz = pos[i + 4] - ax, pos[i + 5] - ay, pos[i + 6] - az
		local vx, vy, vz = pos[i + 7] - ax, pos[i + 8] - ay, pos[i + 9] - az
		local x, y, z = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
		signe = signe + (terrain and z or ax * x + ay * y + az * z)
		local k = cle(math.floor((ax + (ux + vx) / 3) / taille), math.floor((ay + (uy + vy) / 3) / taille),
			math.floor((az + (uz + vz) / 3) / taille))
		nx[k], ny[k], nz[k] = (nx[k] or 0) + x, (ny[k] or 0) + y, (nz[k] or 0) + z
	end
	signe = signe >= 0 and 1 or -1
	return function(p)
		local u, v, w = p.x / taille - 0.5, p.y / taille - 0.5, p.z / taille - 0.5
		local i, j, k = math.floor(u), math.floor(v), math.floor(w)
		local fu, fv, fw = u - i, v - j, w - k
		local x, y, z = 0, 0, 0
		for a = 0, 1 do
			for b = 0, 1 do
				for c = 0, 1 do
					local id = cle(i + a, j + b, k + c)
					if nx[id] then
						local poids = (a == 1 and fu or 1 - fu) * (b == 1 and fv or 1 - fv) * (c == 1 and fw or 1 - fw)
						x, y, z = x + nx[id] * poids, y + ny[id] * poids, z + nz[id] * poids
					end
				end
			end
		end
		return Vector(x * signe, y * signe, z * signe):GetNormalized()
	end
end
-- le grand croc : RÉFÉRENCE VALIDÉE le 05/12 (07:53). Ne plus toucher (sauvegarde_croc_valide).
function MANGA.axe(pos, n, tranche)
	local somme = {}
	for s = 0, n * 3 - 1 do
		if s % 1000 == 999 then respirer() end
		local p = MANGA.sommet(pos, s)
		local k = math.floor(p.z / tranche + 0.5)
		local c = somme[k] or { 0, 0, 0 }
		c[1], c[2], c[3] = c[1] + p.x, c[2] + p.y, c[3] + 1
		somme[k] = c
	end
	local function centre(k, z)
		local c = somme[k]
		if c then return c[1] / c[3], c[2] / c[3] end
		local o = somme[math.floor(z / tranche + 0.5)]
		return o[1] / o[3], o[2] / o[3]
	end
	return function(p)
		local u = p.z / tranche
		local k = math.floor(u)
		local x0, y0 = centre(k, p.z)
		local x1, y1 = centre(k + 1, p.z)
		local f = u - k
		return Vector(p.x - x0 - (x1 - x0) * f, p.y - y0 - (y1 - y0) * f, 0):GetNormalized() * 0.97 + Vector(0, 0, 0.24)
	end
end
local function passage(a, b, x)
	local t = math.Clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
-- les tons du croc validé, pour tout le décor : ombre (0,72 0,72 0,82), moyen (1 1 1,02), clair (1,28 1,29 1,34)
function MANGA.teinte(r, g, b, normale)
	local d = normale:Dot(MANGA.lumiere)
	local m, h = passage(-0.05, 0.15, d), passage(0.45, 0.65, d)
	local kr = 0.72 + 0.28 * m + 0.28 * h
	local kg = 0.72 + 0.28 * m + 0.29 * h
	local kb = 0.82 + 0.20 * m + 0.32 * h
	return math.min(255, r * kr), math.min(255, g * kg), math.min(255, b * kb)
end

-- couleur de base moyennée sur les sommets confondus : sans elle chaque facette garde son ton
function MANGA.lisser(pos, col, n)
	local somme, de = {}, {}
	for s = 0, n * 3 - 1 do
		if s % 200 == 199 then respirer() end
		local k = math.floor(pos[s * 3 + 1] + 0.5) .. ":" .. math.floor(pos[s * 3 + 2] + 0.5) .. ":" .. math.floor(pos[s * 3 + 3] + 0.5)
		local c = somme[k] or { 0, 0, 0, 0 }
		c[1], c[2], c[3], c[4] = c[1] + col[s * 3 + 1], c[2] + col[s * 3 + 2], c[3] + col[s * 3 + 3], c[4] + 1
		somme[k], de[s] = c, c
	end
	return function(s)
		local c = de[s]
		return c[1] / c[4], c[2] / c[4], c[3] / c[4]
	end
end
-- rochers : moitié moins d'écart que le croc, pied dans l'ombre douce, sable déposé sur le dessus
function MANGA.pierre(r, g, b, normale, u)
	local tr, tg, tb = MANGA.teinte(r, g, b, normale)
	r, g, b = (r + tr) / 2, (g + tg) / 2, (b + tb) / 2
	local f = 0.74 + 0.26 * passage(0, 0.45, u) + 0.06 * passage(0.55, 1, u)
	local sable = passage(0.55, 0.88, normale.z) * passage(0.3, 0.6, u)
	r = r * f * (1.08 + 0.14 * sable)
	g = g * f * (1.05 + 0.08 * sable)
	b = b * (f + (1 - f) * 0.3) * (1.0 - 0.07 * sable)
	return math.min(255, r), math.min(255, g), math.min(255, b)
end

local function construire(nom, d)
	d = d or IKER_ARBRES and IKER_ARBRES[nom]
	if not d then error("données absentes : " .. nom) end
	local pos, uv, col = d.pos, d.uv, d.col
	local croc = nom == "croc"
	local paroi = nom:match("^f_") ~= nil          -- les falaises restent à leur rendu d'origine
	local roche = not croc and not paroi and not nom:match("^[Aa]%d$")
	local champ = not paroi and (croc and MANGA.axe(pos, d.n, 90) or MANGA.champ(pos, d.n, roche and 150 or MANGA.pan_piece))
	local lisse = roche and MANGA.lisser(pos, col, d.n)
	local pied, tete = math.huge, -math.huge
	for s = 0, d.n * 3 - 1 do
		if s % 2000 == 1999 then respirer() end
		local z = pos[s * 3 + 3]
		pied, tete = math.min(pied, z), math.max(tete, z)
	end
	return morceaux(d.n, function(t)
		for s = t * 3, t * 3 + 2 do
			local p = MANGA.sommet(pos, s)
			mesh.Position(p)
			mesh.TexCoord(0, uv[s * 2 + 1], uv[s * 2 + 2])
			local r, g, b
			if lisse then r, g, b = lisse(s) else r, g, b = col[s * 3 + 1], col[s * 3 + 2], col[s * 3 + 3] end
			if roche then
				r, g, b = MANGA.pierre(r, g, b, champ(p), (p.z - pied) / math.max(1, tete - pied))
			elseif not paroi then
				r, g, b = MANGA.teinte(r, g, b, champ(p))
			end
			mesh.Color(r, g, b, 255)
			mesh.AdvanceVertex()
		end
	end)
end

-- assombrissement au pied : disque noir, opaque au centre, transparent au bord
local OMBRE = CreateMaterial("iker_arbre_ombre", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
local function ombre(rayon)
	local m = Mesh()
	mesh.Begin(m, MATERIAL_TRIANGLES, 24)
	for k = 0, 23 do
		local a, b = k / 24 * 2 * math.pi, (k + 1) / 24 * 2 * math.pi
		for _, s in ipairs({ { 0, 0, 215 }, { math.cos(a), math.sin(a), 0 }, { math.cos(b), math.sin(b), 0 } }) do
			mesh.Position(Vector(s[1] * rayon, s[2] * rayon, 0.6))
			mesh.TexCoord(0, 0, 0)
			mesh.Color(4, 6, 12, s[3])
			mesh.AdvanceVertex()
		end
	end
	mesh.End()
	return m
end

-- netteté de près : deuxième passe d'un grain répété (projection par la face), en multiplication x2
local PAS_GRAIN = 170
local matgrain
local function grain()
	if matgrain then return matgrain end
	local src = Material(image_de("iker_grain4.png"), "noclamp smooth mips")
	local tex = src and not src:IsError() and src:GetTexture("$basetexture")
	if not tex or tex:IsError() then error("grain absent") end
	matgrain = CreateMaterial("iker_grain4", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$nocull"] = 1 })
	matgrain:SetTexture("$basetexture", tex)
	return matgrain
end

local function couche(d, pas)
	pas = pas or PAS_GRAIN
	local pos = d.pos
	return morceaux(d.n, function(t)
		local p = {}
		for k = 0, 2 do
			local i = (t * 3 + k) * 3
			p[k + 1] = Vector(pos[i + 1], pos[i + 2], pos[i + 3])
		end
		local n = (p[2] - p[1]):Cross(p[3] - p[1])
		local ax, ay, az = math.abs(n.x), math.abs(n.y), math.abs(n.z)
		for k = 1, 3 do
			local v = p[k]
			local u, w
			if ax >= ay and ax >= az then u, w = v.y, v.z elseif ay >= az then u, w = v.x, v.z else u, w = v.x, v.y end
			mesh.Position(v)
			mesh.TexCoord(0, u / pas, w / pas)
			mesh.Color(255, 255, 255, 255)
			mesh.AdvanceVertex()
		end
	end)
end

-- sol gelé : un maillage et une texture répétée (data/iker_sol3.*). Console : iker_sol <0|1>
local sol_actif, sol_maillage = true, nil
local matgrainsol
local function grain_sol()
	if matgrainsol then return matgrainsol end
	matgrainsol = materiau("", "iker_grainsol1")   -- grain plus clair : la multiplication assombrit en jeu
	return matgrainsol
end

local function dessiner_sol(centre)
	if not sol_actif then return end
	if not sol_maillage then
		local texte = texte_de("iker_sol3.txt")
		local d = texte and util.JSONToTable(texte, true)
		if not d then error("données du sol absentes") end
		local z = util.TraceLine({ start = centre + Vector(0, 0, 300), endpos = centre - Vector(0, 0, 3000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
		local matrice = Matrix()
		matrice:SetTranslation(Vector(centre.x, centre.y, z))
		sol_maillage = { m = construire("sol", d), mat = materiau("", "iker_sol4"), matrice = matrice,
			-- grain fin pour la netteté, grandes taches (pas premier avec la tuile de 768 u) contre la répétition
			fin = couche(d, 97), large = couche(d, 2130) }
	end
	render.SetMaterial(sol_maillage.mat)
	cam.PushModelMatrix(sol_maillage.matrice)
	sol_maillage.m:Draw()
	render.SetMaterial(grain_sol())
	render.OverrideBlend(true, BLEND_DST_COLOR, BLEND_SRC_COLOR, BLENDFUNC_ADD)
	sol_maillage.fin:Draw()
	sol_maillage.large:Draw()
	render.OverrideBlend(false)
	cam.PopModelMatrix()
end
concommand.Add("iker_sol", function(_, _, args)
	sol_actif = args[1] ~= "0"
end)

local function assembler()
	local liste = {}
	local debut = SysTime()
	for _, pose in ipairs(pierres and PIERRES or POSES) do
		local nom, x, y = pose[1], repere.x + pose[2], repere.y + pose[3]
		local sol = util.TraceLine({ start = Vector(x, y, repere.z + 300), endpos = Vector(x, y, repere.z - 3000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
		local matrice = Matrix()
		matrice:SetTranslation(Vector(x, y, sol))
		local d = pierres and lire(nom) or nil
		liste[#liste + 1] = { m = construire(nom, d), detail = d and couche(d), mat = materiau(nom, pierres and "iker_pierre10_" or nil),
			matrice = matrice, ombre = ombre(pose[4] or 190) }
	end
	print(string.format("[iker_arbres] %d pièces construites en %.0f ms", #liste, (SysTime() - debut) * 1000))
	return liste
end

-- composition en greybox (compo/greybox.py) : tout le lieu, couleurs de sommets, sans texture. Console : iker_compo <0|1>
local compo, compo_cache = true, nil
local matgris = CreateMaterial("iker_compo_gris", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$nocull"] = 1 })
local matciel = CreateMaterial("iker_compo_ciel", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$nocull"] = 1, ["$ignorez"] = 1 })
matciel:SetVector("$color2", Vector(0.35, 0.35, 0.4))
-- le décor est découpé en cases au sol : une case hors du champ de la caméra n'est pas envoyée à la carte graphique
local CASE, DEMI_CHAMP = 600, math.rad(68)      -- cases assez petites pour que le trou noir arrache des plaques
local TAN_CHAMP, COS_CHAMP = math.tan(DEMI_CHAMP), math.cos(DEMI_CHAMP)
local image, ex, ey, ez, fx, fy, fz = -1, 0, 0, 0, 1, 0, 0
local function visible(centre, rayon)
	local n = FrameNumber()
	if n ~= image then
		local o, f = EyePos(), EyeAngles():Forward()
		image, ex, ey, ez, fx, fy, fz = n, o.x, o.y, o.z, f.x, f.y, f.z
	end
	local x, y, z = centre.x - ex, centre.y - ey, centre.z - ez
	local d = x * fx + y * fy + z * fz
	if d < -rayon then return false end
	local ecart = math.sqrt(math.max(0, x * x + y * y + z * z - d * d))
	return ecart <= math.max(0, d) * TAN_CHAMP + rayon / COS_CHAMP
end
-- triangles rangés par case, avec la sphère qui les contient
local function cases(d)
	local pos, par, liste = d.pos, {}, {}
	for t = 0, d.n - 1 do
		if t % 200 == 199 then respirer() end
		local i = t * 9
		local cle = math.floor((pos[i + 1] + pos[i + 4] + pos[i + 7]) / 3 / CASE) * 1000
			+ math.floor((pos[i + 2] + pos[i + 5] + pos[i + 8]) / 3 / CASE)
		local c = par[cle]
		if not c then
			c = { tris = {}, mini = Vector(1e9, 1e9, 1e9), maxi = Vector(-1e9, -1e9, -1e9) }
			par[cle] = c
			liste[#liste + 1] = c
		end
		c.tris[#c.tris + 1] = t
		for k = 0, 2 do
			local x, y, z = pos[i + k * 3 + 1], pos[i + k * 3 + 2], pos[i + k * 3 + 3]
			c.mini.x, c.mini.y, c.mini.z = math.min(c.mini.x, x), math.min(c.mini.y, y), math.min(c.mini.z, z)
			c.maxi.x, c.maxi.y, c.maxi.z = math.max(c.maxi.x, x), math.max(c.maxi.y, y), math.max(c.maxi.z, z)
		end
	end
	for _, c in ipairs(liste) do
		c.centre = (c.mini + c.maxi) / 2
		c.rayon = c.mini:Distance(c.maxi) / 2
	end
	table.sort(liste, function(a, b) return a.centre:Length2DSqr() < b.centre:Length2DSqr() end)
	return liste
end
local function paquet(liste, mat, d, tuile, gain)
	gain = gain or 1
	local pos, col, LOT = d.pos, d.col, CHARGE.en_fond() and CHARGE.lot or 8000
	for _, case in ipairs(cases(d)) do
	for debut = 1, #case.tris, LOT do
		local n = math.min(LOT, #case.tris - debut + 1)
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, n)
		for rang = debut, debut + n - 1 do
			local t = case.tris[rang]
			local p = {}
			for k = 1, 3 do
				local i = (t * 3 + k - 1) * 3
				p[k] = Vector(pos[i + 1], pos[i + 2], pos[i + 3])
			end
			local ax, ay, az = 0, 0, 1
			if tuile then
				local no = (p[2] - p[1]):Cross(p[3] - p[1])
				ax, ay, az = math.abs(no.x), math.abs(no.y), math.abs(no.z)
			end
			for k = 1, 3 do
				local i, v = (t * 3 + k - 1) * 3, p[k]
				local u, w = 0, 0
				if tuile then
					if ax >= ay and ax >= az then u, w = v.y / tuile, v.z / tuile
					elseif ay >= az then u, w = v.x / tuile, v.z / tuile
					else u, w = v.x / tuile, v.y / tuile end
				end
				mesh.Position(v)
				mesh.TexCoord(0, u, w)
				mesh.Color(math.min(255, col[i + 1] * gain), math.min(255, col[i + 2] * gain), math.min(255, col[i + 3] * gain), 255)
				mesh.AdvanceVertex()
			end
		end
		mesh.End()
		liste[#liste + 1] = { m = m, centre = case.centre, rayon = case.rayon }
		CHARGE.chauffer(m, mat)
		CHARGE.morceau()
		respirer()
	end
	end
end
local matvoile
local function mat_voile()
	if matvoile then return matvoile end
	local src = Material(image_de("iker_roche1.png"), "noclamp smooth mips")
	matvoile = CreateMaterial("iker_voile_roche", "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
	matvoile:SetTexture("$basetexture", src:GetTexture("$basetexture"))
	matvoile:SetVector("$color2", NUIT)
	return matvoile
end
local matsable
local function mat_sable()
	if matsable then return matsable end
	local src = Material(image_de("iker_sable2.png"), "noclamp smooth mips")
	matsable = CreateMaterial("iker_sable2", "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
	matsable:SetTexture("$basetexture", src:GetTexture("$basetexture"))
	matsable:SetVector("$color2", NUIT)
	return matsable
end
local function paquet_voile(liste, mat, d, tuile, gain)
	local pos, col, a, LOT = d.pos, d.col, d.a, CHARGE.en_fond() and CHARGE.lot or 8000
	for _, case in ipairs(cases(d)) do
	for debut = 1, #case.tris, LOT do
		local n = math.min(LOT, #case.tris - debut + 1)
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, n)
		for rang = debut, debut + n - 1 do
			local t = case.tris[rang]
			local p = {}
			for k = 1, 3 do
				local i = (t * 3 + k - 1) * 3
				p[k] = Vector(pos[i + 1], pos[i + 2], pos[i + 3])
			end
			local no = (p[2] - p[1]):Cross(p[3] - p[1])
			local ax, ay, az = math.abs(no.x), math.abs(no.y), math.abs(no.z)
			for k = 1, 3 do
				local s, v = t * 3 + k - 1, p[k]
				local u, w
				if ax >= ay and ax >= az then u, w = v.y, v.z elseif ay >= az then u, w = v.x, v.z else u, w = v.x, v.y end
				mesh.Position(v)
				mesh.TexCoord(0, u / tuile, w / tuile)
				mesh.Color(math.min(255, col[s * 3 + 1] * gain), math.min(255, col[s * 3 + 2] * gain), math.min(255, col[s * 3 + 3] * gain), a[s + 1])
				mesh.AdvanceVertex()
			end
		end
		mesh.End()
		liste[#liste + 1] = { m = m, centre = case.centre, rayon = case.rayon }
		CHARGE.chauffer(m, mat)
		CHARGE.morceau()
		respirer()
	end
	end
end
-- données compressées (compo/comprime.py) : blocs [u32 longueur][LZMA]. nil si absentes ou illisibles
local function decompresser(nom, souffler)
	local chemin, ou = donnee(nom)
	local fichier = file.Open(chemin, "rb", ou)
	if not fichier then return end
	local morceaux_lus = {}
	while fichier:Tell() < fichier:Size() do
		local texte = util.Decompress(fichier:Read(fichier:ReadULong()) or "")
		if not texte or texte == "" then fichier:Close() print("[iker] " .. nom .. " illisible") return end
		morceaux_lus[#morceaux_lus + 1] = texte
		;(souffler or respirer)()
	end
	fichier:Close()
	return table.concat(morceaux_lus)
end
-- décor binaire : un en-tête JSON, puis les grands tableaux en entiers de 16 bits
local function lire_decor(nom)
	local brut = decompresser(nom .. ".lzm")
	if not brut then
		local texte = texte_de(nom .. ".txt")
		return json(texte)
	end
	local octet = string.byte
	local a, b, c, e = octet(brut, 1, 4)
	local taille = a + b * 256 + c * 65536 + e * 16777216
	respirer()
	local d = json(string.sub(brut, 5, 4 + taille))
	respirer()
	local function ouvrir(x)
		for cle, v in pairs(x) do
			if type(v) == "table" then
				local r = v.__b
				if r then
					local place, n, echelle = 4 + taille + r[1], r[2], r[3]
					local liste = {}
					for i = 1, n do
						local bas, haut = octet(brut, place + i * 2 - 1, place + i * 2)
						local u = bas + haut * 256
						if i % 1000 == 0 then respirer() end
						liste[i] = (u > 32767 and u - 65536 or u) / echelle
					end
					x[cle] = liste
				else
					ouvrir(v)
				end
			end
		end
	end
	ouvrir(d)
	return d
end
-- le croissant peint dans le ciel est retiré (le loup du ciel prend sa place) : ses triangles sont réduits à un point
local function sans_croissant(d)
	for t = 0, d.n - 1 do
		if t % 2000 == 1999 then respirer() end
		if d.col[t * 9 + 1] > 200 then
			for k = 0, 8 do d.pos[t * 9 + k + 1] = 0 end
		end
	end
	return d
end
local function charger_compo(centre)
	local d = lire_decor("iker_compo34")
	if not d then error("composition absente") end
	local z = util.TraceLine({ start = centre + Vector(0, 0, 300), endpos = centre - Vector(0, 0, 3000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
	local origine = Vector(centre.x, centre.y, z)
	local matrice = Matrix()
	matrice:SetTranslation(origine)
	local demi, bas, haut, demi_y = d.boite[1], d.boite[2], d.boite[3], d.boite[4]
	print(string.format("[iker_compo] %d + %d + %d triangles", d.monde.n, d.geants.n, d.ciel.n))
	local c = { sable = {}, voile = {}, monde = {}, roche = {}, geants = {}, ciel = {},
		dehors = { monde = {}, voile = {}, sable = {} }, pieces = d.pieces, vie = d.vie, matrice = matrice, origine = origine,
		mins = origine + Vector(-demi, -demi_y, bas), maxs = origine + Vector(demi, demi_y, haut),
		brut = { d.monde, d.voile, d.sable, d.roche } }
	local function proche(q) return q.p[1] * q.p[1] + q.p[2] * q.p[2] end
	local ordre = {}                                     -- pièces dans l'ordre d'apparition, sans changer leur liste
	for _, q in ipairs(c.pieces) do ordre[#ordre + 1] = q end
	table.sort(ordre, function(a, b) return proche(a) < proche(b) end)
	-- ordre d'apparition : le sol, la roche, le sable, puis les pièces ; le lointain en dernier
	for _, q in ipairs(c.pieces) do q.pret = nil end
	local function remplir(mats, piece)
		CHARGE.montre = true
		paquet(c.monde, mats.sol, d.monde, 768, 2.5)
		paquet(c.roche, mats.roche, d.roche, 640, 2.3)
		paquet_voile(c.sable, mats.sable, d.sable, 520, 1)
		paquet_voile(c.voile, mats.voile, d.voile, 640, 2.3)
		for _, q in ipairs(ordre) do piece(q) end
		CHARGE.montre = false                            -- le lointain, hors de la boîte, sans attendre
		paquet(c.geants, nil, d.geants)
		paquet(c.dehors.monde, mats.sol, d.dehors.monde, 768, 2.5)
		paquet_voile(c.dehors.voile, mats.voile, d.dehors.voile, 640, 2.3)
		paquet_voile(c.dehors.sable, mats.sable, d.dehors.sable, 520, 1)
		paquet(c.ciel, nil, sans_croissant(d.ciel))
	end
	return c, remplir
end
-- origine : position du repère de la liste ; sans elle (le ciel), tout est dessiné
local function dessiner_liste(liste, origine)
	for _, e in ipairs(liste) do
		if origine and e.base ~= origine then e.base, e.monde = origine, origine + e.centre end   -- calculé une fois
		local arrache
		if origine and IKER_TROU_PLAQUE then arrache = IKER_TROU_PLAQUE(e, origine, visible) end
		if arrache then                                  -- plaque en train d'être aspirée
			cam.PushModelMatrix(arrache, true)
			e.m:Draw()
			cam.PopModelMatrix()
		elseif arrache == nil then
			if not origine or visible(e.monde, e.rayon) then e.m:Draw() end
		end
	end
end
-- nos pièces (croc, pierres de meute, arbres), construites une fois et posées par matrice
local modeles, matsol = {}, nil
local function modele(nom)
	if modeles[nom] then return modeles[nom] end
	local m
	if nom == "croc" then
		local d = json(texte_de("iker_croc_g5.txt"))
		if not d then error("croc absent") end
		m = { m = construire(nom, d), mat = materiau("g5", "iker_croc_"), detail = couche(d, 230) }
	elseif nom:sub(1, 2) == "f_" then
		local d = json(texte_de("iker_falaise2_" .. nom:sub(3) .. ".txt"))
		if not d then error("module de falaise absent : " .. nom) end
		m = { m = construire(nom, d), mat = materiau(nom:sub(3), "iker_falaise2_"), detail = couche(d, 150) }
		m.mat:SetVector("$color2", Vector(0.74, 0.70, 0.70) * NUIT)   -- parois plus sombres que le sol
	elseif nom:sub(1, 1) == "a" and #nom == 2 then
		local cle = nom:upper()
		local d = json(texte_de("iker_arbre_" .. nom .. ".txt"))
		if not d then error("arbre absent : " .. nom) end
		m = { m = construire(cle, d), mat = materiau(cle) }
		m.mat:SetVector("$color2", Vector(1.06, 1.08, 1.12) * NUIT)   -- arbres blancs du Hueco
	else
		local d = lire(nom)
		m = { m = construire(nom, d), mat = materiau(nom, "iker_pierre10_"), detail = couche(d) }
		local clair = Vector(1.22, 1.18, 1.12)
		m.mat:SetVector("$color2", NUIT and clair * NUIT or clair)
	end
	modeles[nom] = m
	return m
end
-- geants : nil = toutes ; true = seules celles qui dépassent le plafond ; base : matrice appliquée avant la pose
local function poser_piece(c, q, base)
	local mat = Matrix()
	if base then mat:Set(base) end
	mat:Translate(c.origine + Vector(q.p[1], q.p[2], q.p[3]))
	mat:Rotate(Angle(q.i, q.a, 0))
	mat:Scale(Vector(q.e[1], q.e[2], q.e[3]))
	return mat
end
local function dessiner_pieces(c, geants, base)
	local oeil = EyePos()
	for _, q in ipairs(c.pieces) do
		if not geants or q.g == 1 then
			local e                                       -- pendant la préparation : pièce par pièce
			if CHARGE.tache then e = q.pret and modeles[q.m] else e = modeles[q.m] or modele(q.m) end
			if e then
			if q.de ~= c then q.de, q.mat, q.monde = c, poser_piece(c, q), c.origine + Vector(q.p[1], q.p[2], q.p[3]) end
			local place = IKER_TROU_PIECE and IKER_TROU_PIECE(c, q, q.mat)          -- le trou noir arrache, lointain compris
			if place == nil then place = q.mat end
			if place and base then
				if place == q.mat then
					place = poser_piece(c, q, base)
				else
					local loin = Matrix()
					loin:Set(base)
					loin:Mul(place)
					place = loin
				end
			end
			if place and not (q.m == "croc" and IKER_CROC_BRISE and IKER_CROC_BRISE(place, e.mat)) then
			cam.PushModelMatrix(place)
			render.SetMaterial(e.mat)
			e.m:Draw()
			if q.m:sub(1, 2) == "f_" and e.detail and oeil:DistToSqr(q.monde) < 3000 * 3000 then
				render.SetMaterial(grain())
				render.OverrideBlend(true, BLEND_DST_COLOR, BLEND_SRC_COLOR, BLENDFUNC_ADD)
				e.detail:Draw()
				render.OverrideBlend(false)
			end
			cam.PopModelMatrix()
			end
			end
		end
	end
end
local matroche
local function mat_roche()
	matroche = matroche or materiau("", "iker_roche1")
	return matroche
end
-- perspective aérienne : le lointain se fond dans le bleu de l'horizon. Console : iker_brume <0|1>
local brume = true
-- 0 loin des parois, 1 tout contre : force de la tempête de sable pour ce joueur
local tempete, force_tempete = true, 0
local function brouillard(actif, k_echelle)
	if actif and brume then
		local f, e = force_tempete, k_echelle or 1
		render.FogMode(MATERIAL_FOG_LINEAR)
		render.FogStart(Lerp(f, 500, 30) * e)
		render.FogEnd(Lerp(f, 7000, 650) * e)
		render.FogMaxDensity(Lerp(f, 0.72, 0.99))
		render.FogColor(Lerp(f, 9, 90), Lerp(f, 11, 90), Lerp(f, 20, 96))
	else
		render.FogMode(MATERIAL_FOG_NONE)
	end
end
concommand.Add("iker_brume", function(_, _, args)
	brume = args[1] ~= "0"
end)
local function mat_sol()
	matsol = matsol or materiau("", "iker_sol4")
	return matsol
end
do
-- prépare tout le décor AVANT de le montrer : composition, matériaux, puis chaque pièce une fois
local function preparer(centre)
	local c, remplir = charger_compo(centre)
	respirer()
	local mats = {}
	for nom, f in pairs({ sol = mat_sol, voile = mat_voile, sable = mat_sable, roche = mat_roche, grain = grain }) do
		mats[nom] = f()
		respirer()
	end
	if IKER_LUNE_CHARGER then
		IKER_LUNE_CHARGER(function() CHARGE.prochain = 0 coroutine.yield() end)   -- avant le premier dessin du ciel
	end
	compo_cache = c
	remplir(mats, function(q)
		if not modeles[q.m] then
			local m = modele(q.m)
			CHARGE.chauffer(m.m[1], m.mat)
		end
		q.pret = true
		CHARGE.morceau()
		respirer()
	end)
end
-- appelée dans le rendu : les maillages construits depuis l'image précédente, dessinés très loin sous la carte
function CHARGE.dessiner_chauffe()
	local file_chauffe = CHARGE.chauffe
	if #file_chauffe == 0 then return end
	CHARGE.chauffe = {}
	local loin = Matrix()
	loin:SetTranslation(Vector(0, 0, -60000))
	cam.PushModelMatrix(loin)
	for _, e in ipairs(file_chauffe) do
		render.SetMaterial(e.mat or matgris)
		e.m:Draw()
	end
	cam.PopModelMatrix()
end

local function noter(texte)
	print("[iker] " .. texte)
	file.Append("iker_chargement.txt", os.date("%d/%m %H:%M:%S ") .. texte .. string.char(10))
end

local function finir()
	CHARGE.tache = nil
	hook.Remove("Think", "iker_charge")
end

local function avancer()
	local pos = IKER_REPERE_POS and IKER_REPERE_POS()
	if not pos or pos:DistToSqr(CHARGE.cible) >= 1 then
		noter("préparation abandonnée : repère retiré ou déplacé")
		compo_cache = nil
		return finir()
	end
	CHARGE.images = CHARGE.images + 1
	local maintenant = SysTime()
	if CHARGE.dernier then CHARGE.pire = math.max(CHARGE.pire, (maintenant - CHARGE.dernier) * 1000) end
	CHARGE.dernier = maintenant
	local t = SysTime()
	CHARGE.limite = t + CHARGE.budget:GetFloat() / 1000
	local ok, err = coroutine.resume(CHARGE.tache, CHARGE.cible)
	CHARGE.tranche = math.max(CHARGE.tranche, (SysTime() - t) * 1000)
	if not ok then
		panne = true
		noter("préparation arrêtée après une erreur : " .. tostring(err))
		finir()
	elseif coroutine.status(CHARGE.tache) == "dead" then
		noter(string.format("décor prêt en %.1f s (%d images), pire image %.0f ms, plus longue tranche %.0f ms",
			SysTime() - CHARGE.depart, CHARGE.images, CHARGE.pire, CHARGE.tranche))
		finir()
		CHARGE.scenes()
	end
end

-- le décor monté, ce que les scènes construiraient à leur lancement se prépare en fond (gels de 1 à 3 s sinon)
function CHARGE.scenes()
	if CHARGE.chauffees or CHARGE.extra then return end
	local function pause() coroutine.yield() end
	CHARGE.extra = coroutine.create(function()
		if IKER_GENJUTSU_CHARGER then IKER_GENJUTSU_CHARGER() pause() end
		if IKER_HURLE_CHARGER then IKER_HURLE_CHARGER(respirer) pause() end
		if CHARGE.course then CHARGE.course() end
	end)
	hook.Add("Think", "iker_charge_scenes", function()
		CHARGE.limite = SysTime() + CHARGE.budget:GetFloat() / 1000
		local ok, err = coroutine.resume(CHARGE.extra)
		if not ok then noter("préchauffage des scènes arrêté : " .. tostring(err)) end
		if not ok or coroutine.status(CHARGE.extra) == "dead" then
			hook.Remove("Think", "iker_charge_scenes")
			CHARGE.extra, CHARGE.chauffees = nil, ok
			if ok then noter("scènes prêtes") end
		end
	end)
end
IKER_JSON = function(texte) return json(texte) end

function CHARGE.demander(centre)
	if CHARGE.tache and CHARGE.cible:DistToSqr(centre) < 1 then return end
	CHARGE.cible, CHARGE.tache = centre, coroutine.create(preparer)
	CHARGE.depart, CHARGE.images, CHARGE.pire, CHARGE.tranche = SysTime(), 0, 0, 0
		CHARGE.dernier = nil
	noter("le décor se prépare, sans bloquer le jeu")
	hook.Add("Think", "iker_charge", avancer)
end
end

-- boîte fermée : tout ce qui est au-delà de ses parois est effacé puis remplacé par le ciel sans fin
-- et par la suite des géants (croc, arbres de lisière). Console : iker_boite <0|1>
local boite = true
-- cube fermé de la scène : six faces pleines. Console : iker_cube <0|1> ; l'effet d'infini d'essai : iker_boite 1
local cube = true
local function dessiner_cube(c)
	local a, b = c.mins, c.maxs
	local function coin(x, y, z)
		return Vector(x == 0 and a.x or b.x, y == 0 and a.y or b.y, z == 0 and a.z or b.z)
	end
	local FACES = { { 62, "000", "010", "110", "100" }, { 96, "001", "101", "111", "011" }, { 112, "000", "100", "101", "001" },
		{ 92, "100", "110", "111", "101" }, { 104, "110", "010", "011", "111" }, { 84, "010", "000", "001", "011" } }
	render.SetMaterial(matgris)
	for _, f in ipairs(FACES) do
		local p = {}
		for k = 2, 5 do p[k - 1] = coin(tonumber(f[k]:sub(1, 1)), tonumber(f[k]:sub(2, 2)), tonumber(f[k]:sub(3, 3))) end
		mesh.Begin(MATERIAL_QUADS, 1)
		for k = 1, 4 do
			mesh.Position(p[k])
			mesh.TexCoord(0, 0, 0)
			mesh.Color(f[1], f[1] + 6, f[1] + 16, 255)
			mesh.AdvanceVertex()
		end
		mesh.End()
	end
end
concommand.Add("iker_cube", function(_, _, args)
	cube = args[1] ~= "0"
end)
local ECHELLE = 0.25
local cine_dehors, cine_dedans            -- posés plus bas par la cinématique
local function infini(c, oeil)
	local a, b = c.mins, c.maxs
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(1)
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)
	render.SetStencilZFailOperation(STENCILOPERATION_KEEP)
	render.SetStencilPassOperation(STENCILOPERATION_REPLACE)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.OverrideColorWriteEnable(true, false)
	render.OverrideDepthEnable(true, false)
	render.SetColorMaterial()
	-- les six faces vues de l'intérieur
	render.CullMode(MATERIAL_CULLMODE_CW)
	render.DrawBox(vector_origin, angle_zero, a, b, color_white)
	render.CullMode(MATERIAL_CULLMODE_CCW)
	render.OverrideDepthEnable(false)
	render.OverrideColorWriteEnable(false)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)
	render.SetStencilPassOperation(STENCILOPERATION_KEEP)
	render.ClearBuffersObeyStencil(0, 0, 0, 255, true)
	local autour = Matrix()
	autour:SetTranslation(oeil)
	autour:Scale(Vector(ECHELLE, ECHELLE, ECHELLE))
	render.SetMaterial(matciel)
	cam.PushModelMatrix(autour)
	local nuit = IKER_TROU_NUIT and IKER_TROU_NUIT() or 1
	matciel:SetVector("$color2", Vector(0.35, 0.35, 0.4) * nuit)
	if nuit > 0.02 then
		dessiner_liste(c.ciel)
		if IKER_LUNE then IKER_LUNE() end            -- la lune est un œil
	end
	cam.PopModelMatrix()
	if IKER_TROU_LOIN then
		render.OverrideDepthEnable(true, false)
		IKER_TROU_LOIN(c, oeil, ECHELLE)
		render.OverrideDepthEnable(false)
	end
	brouillard(true, ECHELLE)
	-- homothétie de centre l'oeil : p' = oeil + k (p - oeil) se projette exactement au même endroit que p
	local petit = Matrix()
	petit:SetTranslation(oeil + (c.origine - oeil) * ECHELLE)
	petit:Scale(Vector(ECHELLE, ECHELLE, ECHELLE))
	local base = Matrix()
	base:SetTranslation(oeil)
	base:Scale(Vector(ECHELLE, ECHELLE, ECHELLE))
	base:Translate(-oeil)
	brouillard(true, ECHELLE)
	cam.PushModelMatrix(petit)
	render.SetMaterial(mat_sol())
	dessiner_liste(c.dehors.monde, c.origine)
	render.SetMaterial(mat_voile())
	dessiner_liste(c.dehors.voile, c.origine)
	render.SetMaterial(mat_sable())
	dessiner_liste(c.dehors.sable, c.origine)
	cam.PopModelMatrix()
	dessiner_pieces(c, true, base)
	if cine_dehors then cine_dehors(base, oeil) end
	brouillard(false)
	render.SetStencilEnable(false)
end
-- le soleil de la map passe à travers notre nuit : l'infini efface la profondeur du fond. On la referme sur les parois
-- après tout le reste. Seuls ceux qui sont dans la boîte passent ici : le soleil reste allumé pour les autres.
hook.Add("PostDrawTranslucentRenderables", "iker_soleil", function(prof, ciel)
	local c = compo_cache
	if prof or ciel or IKER_GROTTE_ACTIVE or not boite or not compo or not c or not EyePos():WithinAABox(c.mins, c.maxs) then return end
	render.OverrideColorWriteEnable(true, false)
	render.OverrideDepthEnable(true, true)
	render.SetColorMaterial()
	render.CullMode(MATERIAL_CULLMODE_CW)
	render.DrawBox(vector_origin, angle_zero, c.mins, c.maxs, color_white)
	render.CullMode(MATERIAL_CULLMODE_CCW)
	render.OverrideDepthEnable(false)
	render.OverrideColorWriteEnable(false)
end)
-- la meute se dessine ici, avant le décor lointain : celui-ci est une miniature proche de l'oeil qui la couperait
local meute_dedans, course_dedans
local function dessiner_compo(centre)
	local c = compo_cache
	if not c then return CHARGE.demander(centre) end
	-- vu du dehors, rien : ni décor ni cube gris (marge sous le plancher pour un joueur accroupi)
	local oeil = EyePos()
	if not oeil:WithinAABox(c.mins - Vector(0, 0, 80), c.maxs) then return end
	brouillard(true)
	render.SetMaterial(mat_sol())
	local k = IKER_SOUFFLE and IKER_SOUFFLE() or 1       -- la mâchoire respire
	local gonflee = c.matrice
	if k ~= 1 then
		gonflee = Matrix()
		gonflee:Set(c.matrice)
		gonflee:Scale(Vector(1, 1, k))
	end
	cam.PushModelMatrix(gonflee)
	if cube then
		local plans = { { Vector(0, 0, -1), -c.maxs.z }, { Vector(1, 0, 0), c.mins.x }, { Vector(-1, 0, 0), -c.maxs.x },
			{ Vector(0, 1, 0), c.mins.y }, { Vector(0, -1, 0), -c.maxs.y } }
		local avant = render.EnableClipping(true)
		for _, pl in ipairs(plans) do render.PushCustomClipPlane(pl[1], pl[2]) end
		dessiner_liste(c.monde, c.origine)
		render.SetMaterial(mat_voile())
		dessiner_liste(c.voile, c.origine)
		render.SetMaterial(mat_sable())
		dessiner_liste(c.sable, c.origine)
		render.SetMaterial(mat_roche())
		dessiner_liste(c.roche, c.origine)
		cam.PopModelMatrix()
		dessiner_pieces(c)
		cam.PushModelMatrix(c.matrice)
		for _ = 1, #plans do render.PopCustomClipPlane() end
		render.EnableClipping(avant)
	else
		dessiner_liste(c.monde, c.origine)
		render.SetMaterial(mat_voile())
		dessiner_liste(c.voile, c.origine)
		render.SetMaterial(mat_sable())
		dessiner_liste(c.sable, c.origine)
		render.SetMaterial(mat_roche())
		dessiner_liste(c.roche, c.origine)
		cam.PopModelMatrix()
		dessiner_pieces(c)
		cam.PushModelMatrix(c.matrice)
	end
	cam.PopModelMatrix()
	brouillard(false)
	if not CHARGE.tache then                             -- meute et scènes : une fois le décor entier monté
		if meute_dedans then meute_dedans() end
		if course_dedans then course_dedans() end
		if cine_dedans then cine_dedans() end
		if IKER_ECHO_DESSINER then IKER_ECHO_DESSINER() end
	end
	if boite then infini(c, oeil) elseif cube then dessiner_cube(c) end
end
-- la scène vue à travers la dernière paroi de la grotte. base : matrice scène vers grotte ; oeil, regard : la caméra
-- exprimée dans la scène, pour ne dessiner que ce qui se voit par la porte
function IKER_PORTE_DESSINER(base, oeil, regard, delta)
	if not repere then
		repere = IKER_REPERE_POS and IKER_REPERE_POS()
		if not repere then return end
	end
	local c = compo_cache
	if not c then return CHARGE.demander(repere) end
	-- le ciel de la nuit, centré sur la vraie caméra, sans écrire la profondeur : tout le reste passe devant
	local autour = Matrix()
	autour:SetTranslation(EyePos())
	autour:Rotate(Angle(0, -delta, 0))
	render.OverrideDepthEnable(true, false)
	render.SetMaterial(matciel)
	cam.PushModelMatrix(autour)
	dessiner_liste(c.ciel)
	if IKER_LUNE then IKER_LUNE() end            -- la lune est un œil
	cam.PopModelMatrix()
	render.OverrideDepthEnable(false)
	image, ex, ey, ez, fx, fy, fz = FrameNumber(), oeil.x, oeil.y, oeil.z, regard.x, regard.y, regard.z
	brouillard(true)
	cam.PushModelMatrix(base * c.matrice)
	render.SetMaterial(mat_sol())
	dessiner_liste(c.monde, c.origine)
	render.SetMaterial(mat_voile())
	dessiner_liste(c.voile, c.origine)
	render.SetMaterial(mat_sable())
	dessiner_liste(c.sable, c.origine)
	render.SetMaterial(mat_roche())
	dessiner_liste(c.roche, c.origine)
	cam.PopModelMatrix()
	dessiner_pieces(c, nil, base)
	brouillard(false)
	image = -1                                      -- le reste de l'image reprend la vraie caméra
end

function IKER_MAT_ROCHE() return mat_sol() end
-- les autres scripts n'ont la scène que complète : à moitié construite, le genjutsu partirait et gèlerait le jeu
function IKER_SCENE() return not CHARGE.tache and compo_cache or nil, modele end
-- redessine les pièces (falaises, croc, arbres, pierres) avec le matériau déjà posé par l'appelant
function IKER_PIECES_DESSINER(avant_piece, base)
	local c = compo_cache
	if not c or not c.pieces then return end
	for _, q in ipairs(c.pieces) do
		if q.de == c then
			if avant_piece then avant_piece(q.m) end
			cam.PushModelMatrix(base and base * q.mat or q.mat)
			modele(q.m).m:Draw()
			cam.PopModelMatrix()
		end
	end
end
function IKER_IMAGE(nom) return image_de(nom) end
function IKER_BROUILLARD(actif) brouillard(actif) end

-- tempête et désorientation : tout est côté client. Près d'une paroi, la vue se ferme ; si le joueur
-- avance encore vers elle, son regard est ramené peu à peu vers le centre. Console : iker_tempete <0|1>
local PORTEE_DEBUT, PORTEE_PLEINE = 400, 120
local MARGE_VITESSE = 500   -- au plus : même lancé, rien ne se passe à plus de 900 unités d'une paroi
-- la portée suit la vitesse : chaque paroi est jugée là où le joueur sera dans ANTICIPATION secondes
local ANTICIPATION = 1.5
local function vitesse()
	local p = LocalPlayer()
	return IsValid(p) and p:GetVelocity() or vector_origin
end
-- accélération mesurée sur le joueur, lissée ; bornée pour qu'une téléportation ne fasse pas un pic
local ACCEL_MAX = 8000
local acc, v_avant, t_avant = Vector(), Vector(), 0
local function mesurer_acc()
	local t = CurTime()
	local dt = t - t_avant
	if dt < 0.05 then return end
	local v = vitesse()
	local brute = dt < 0.5 and (v - v_avant) / dt or Vector()
	local n = brute:Length()
	if n > ACCEL_MAX then brute = brute * (ACCEL_MAX / n) end
	acc = LerpVector(0.4, acc, brute)
	v_avant, t_avant = v, t
end
-- chemin parcouru vers la paroi dans ANTICIPATION secondes : vitesse, plus accélération si elle pousse vers elle
local function avancee(v, n)
	return math.max(0, v:Dot(n) * ANTICIPATION + 0.5 * math.max(0, acc:Dot(n)) * ANTICIPATION ^ 2)
end
local function bord_proche(pos)
	local c = compo_cache
	if not c or not pos:WithinAABox(c.mins, c.maxs) then return nil end
	local d, dehors, reel = math.huge, nil, math.huge
	local v = vitesse()
	for _, cas in ipairs({ { pos.x - c.mins.x, Vector(-1, 0, 0) }, { c.maxs.x - pos.x, Vector(1, 0, 0) },
		{ pos.y - c.mins.y, Vector(0, -1, 0) }, { c.maxs.y - pos.y, Vector(0, 1, 0) } }) do
		local prevu = cas[1] - math.min(avancee(v, cas[2]), MARGE_VITESSE)
		if prevu < d then d, dehors, reel = prevu, cas[2], cas[1] end
	end
	return math.Clamp((PORTEE_DEBUT - d) / (PORTEE_DEBUT - PORTEE_PLEINE), 0, 1), dehors, c, reel
end

local SONS = { "ambient/ambience/wind_light02_loop.wav", "ambient/wind/wind1.wav", "ambient/wind/wasteland_wind.wav" }
local vent
local function regler_vent(f)
	if not vent then
		for _, nom in ipairs(SONS) do
			if file.Exists("sound/" .. nom, "GAME") then vent = CreateSound(LocalPlayer(), nom) break end
		end
		if not vent then return end
	end
	if f > 0.02 then
		if not vent:IsPlaying() then vent:PlayEx(0, 90) end
		vent:ChangeVolume(f, 0.2)
	elseif vent:IsPlaying() then
		vent:Stop()
	end
end

hook.Add("Think", "iker_tempete", function()
	mesurer_acc()
	local f = tempete and compo and bord_proche(EyePos()) or 0
	force_tempete = math.Approach(force_tempete, f, FrameTime() * (f > force_tempete and 4 or 0.8))
	regler_vent(force_tempete)
end)

local GRAINS = 260
hook.Add("HUDPaint", "iker_tempete", function()
	local f = force_tempete
	if f <= 0.02 then return end
	local w, h, t = ScrW(), ScrH(), CurTime()
	surface.SetDrawColor(128, 126, 130, 150 * f * f)
	surface.DrawRect(0, 0, w, h)
	for i = 1, math.floor(GRAINS * f) do
		local v = 0.7 + (i * 37 % 100) / 100
		local x = (i * 211 + t * v * w * 1.3) % (w + 200) - 100
		local y = (i * 97 + t * v * 60 + math.sin(t * 3 + i) * 14) % h
		surface.SetDrawColor(205, 200, 195, 30 + 90 * f * (i % 5) / 4)
		surface.DrawRect(x, y, 14 + (i % 9) * 6, 1 + i % 2)
	end
end)

-- demi-tour : seulement au tout dernier moment (position prévue à moins de SEUIL de la paroi)
local SEUIL, VIRAGE, REPOS = 150, 600, 1.5   -- unités, degrés par seconde, secondes entre deux demi-tours
local cap_voulu, prochain = nil, 0
hook.Add("CreateMove", "iker_tempete", function(cmd)
	if not tempete or not compo then cap_voulu = nil return end
	local f, dehors, _, reel = bord_proche(EyePos())
	if not f then cap_voulu = nil return end
	local ang = cmd:GetViewAngles()
	if not cap_voulu and CurTime() >= prochain then
		local v = vitesse()
		local voulu = Vector(v.x, v.y, 0)
		if voulu:LengthSqr() < 50 * 50 then
			local plat = Angle(0, ang.y, 0)
			voulu = plat:Forward() * cmd:GetForwardMove() + plat:Right() * cmd:GetSideMove()
		end
		local vers = voulu:LengthSqr() >= 1 and voulu:GetNormalized():Dot(dehors) or 0
		if vers > 0.15 and reel - math.min(avancee(v, dehors), MARGE_VITESSE) < SEUIL then
			-- rebond : la direction suivie, renvoyée par la paroi (de face, c'est un demi-tour complet)
			local retour = voulu - dehors * (2 * voulu:Dot(dehors))
			cap_voulu = ang.y + math.AngleDifference(retour:Angle().y, voulu:Angle().y)
			prochain = CurTime() + REPOS
		end
	end
	if not cap_voulu then return end
	local ecart = math.AngleDifference(cap_voulu, ang.y)
	local pas = VIRAGE * FrameTime()
	ang.y = math.NormalizeAngle(ang.y + math.Clamp(ecart, -pas, pas))
	cmd:SetViewAngles(ang)
	if math.abs(ecart) <= pas then cap_voulu = nil end
end)
concommand.Add("iker_tempete", function(_, _, args)
	tempete = args[1] ~= "0"
end)

-- brume basse au pied du croc : petits halos qui dérivent. Console : iker_pied <0|1>
local pied = true
local BOUFFEE = Material("particle/particle_smokegrenade")
hook.Add("PostDrawTranslucentRenderables", "iker_pied", function(prof, ciel)
	if IKER_GROTTE_ACTIVE then return end
	local c = compo_cache
	if prof or ciel or not pied or not compo or not c or not EyePos():WithinAABox(c.mins - Vector(0, 0, 80), c.maxs) then return end
	if not c.croc_pied then
		for _, q in ipairs(c.pieces) do
			if q.m == "croc" then c.croc_pied = c.origine + Vector(q.p[1], q.p[2], q.p[3]) end
		end
		if not c.croc_pied then return end
	end
	local t = IKER_HEURE and IKER_HEURE() or CurTime()
	render.SetMaterial(BOUFFEE)
	for i = 1, 70 do
		local a = i * 2.399 + t * 0.03 * (i % 2 == 0 and 1 or -1)
		local r = 300 + (i * 137 % 620)
		local pos = c.croc_pied + Vector(math.cos(a) * r, math.sin(a) * r, 260 + (i * 53 % 160) + 18 * math.sin(t * 0.4 + i))
		local taille = 220 + (i * 29 % 240)
		local reste = 1
		if IKER_TROU_AIR then pos, reste = IKER_TROU_AIR(pos, i * 0.37) end
		if reste > 0 then render.DrawSprite(pos, taille * reste, taille * 0.5 * reste, Color(165, 180, 220, 60 * reste)) end
	end
end)
concommand.Add("iker_pied", function(_, _, args) pied = args[1] ~= "0" end)

-- vie du lieu et Liberación. Console : iker_vie <0|1>   iker_liberacion <0|1>
-- Tout est côté client : chaque joueur ne voit que sa propre commande (la synchroniser demanderait le serveur).
local vie, debut_lib = true, nil
local function donnees_vie()
	local c = compo_cache
	if IKER_GROTTE_ACTIVE or not compo or not c or not c.vie then return nil end
	return c.vie, c
end
local function sol_vie(v, c, x, y)
	local u = math.Clamp((x - c.origine.x + v.demi) / (2 * v.demi) * (v.n - 1), 0, v.n - 1.001)
	local w = math.Clamp((y - c.origine.y + v.demi) / (2 * v.demi) * (v.n - 1), 0, v.n - 1.001)
	local i, j = math.floor(u), math.floor(w)
	local function h(a, b) return v.haut[b * v.n + a + 1] end
	local bas = Lerp(u - i, h(i, j), h(i + 1, j))
	local haut = Lerp(u - i, h(i, j + 1), h(i + 1, j + 1))
	return c.origine.z + Lerp(w - j, bas, haut)
end

function IKER_SOL(x, y)
	local v, c = donnees_vie()
	if v then return sol_vie(v, c, x, y) end
end

local function premier_son(liste)
	for _, nom in ipairs(liste) do
		if file.Exists("sound/" .. nom, "GAME") then return nom end
	end
end
-- aucun hurlement de loup dans le jeu de base : voix de substitution, à remplacer si une voix est fournie
local HURLEMENTS = { "ambient/creatures/town_zombie_call1.wav", "ambient/creatures/rats1.wav" }
local GRONDEMENTS = { "ambient/atmosphere/terrain_rumble1.wav", "ambient/atmosphere/thunder1.wav", "ambient/explosions/exp1.wav" }
local function jouer(liste, hauteur, volume)
	local nom = premier_son(liste)
	if nom then surface.PlaySound(nom) LocalPlayer():EmitSound(nom, 75, hauteur, volume) end
end
local function hurler(origine)
	local nom = premier_son(HURLEMENTS)
	if nom then sound.Play(nom, origine, 100, math.random(55, 70), 0.7) end
end

-- filets de sable : les tracés épousent le sol et contournent les montées, calculés UNE fois par scène ;
-- à chaque image seule une fenêtre glisse le long du tracé : rien ne peut trembler
local VENT = Vector(0.93, 0.37, 0)
local NB, LONGUEUR, FENETRE, PAS_RUBAN, MARGE_PAROI = 420, 56, 14, 22, 240
local function degage(v, c, x, y, z)
	local haut = math.max(sol_vie(v, c, x + MARGE_PAROI, y), sol_vie(v, c, x - MARGE_PAROI, y),
		sol_vie(v, c, x, y + MARGE_PAROI), sol_vie(v, c, x, y - MARGE_PAROI))
	return math.Clamp((150 - (haut - z)) / 80, 0, 1)
end
local function courant(v, c, x, y, i)
	local z = sol_vie(v, c, x, y)
	local gx = (sol_vie(v, c, x + 60, y) - sol_vie(v, c, x - 60, y)) / 120
	local gy = (sol_vie(v, c, x, y + 60) - sol_vie(v, c, x, y - 60)) / 120
	local dx, dy = VENT.x, VENT.y
	local monte, pente = dx * gx + dy * gy, math.sqrt(gx * gx + gy * gy)
	if monte > 0 and pente > 0.01 then
		local k = monte / (pente * pente) * math.min(1, pente * 2.5)
		dx, dy = dx - gx * k, dy - gy * k
	end
	local a = math.atan2(dy, dx) + 0.5 * math.sin(x / 190 + i) + 0.3 * math.sin(y / 120 + i * 2)
	return math.cos(a), math.sin(a), z
end
local function tracer_rubans(v, c)
	local liste = {}
	for i = 1, NB do
		local x = c.origine.x + ((i * 0.7548776662) % 1 * 2 - 1) * (v.demi - 300)
		local y = c.origine.y + ((i * 0.5698402909) % 1 * 2 - 1) * (v.demi - 300)
		local pts = {}
		for k = 1, LONGUEUR do
			local dx, dy, z = courant(v, c, x, y, i)
			local ouvert = degage(v, c, x, y, z)
			if ouvert <= 0 or math.abs(x - c.origine.x) > v.demi - 150 or math.abs(y - c.origine.y) > v.demi - 150 then break end
			pts[k] = { x = x, y = y, ouvert = ouvert }
			x, y = x + dx * PAS_RUBAN, y + dy * PAS_RUBAN
		end
		if #pts >= 18 then
			for _ = 1, 4 do                                              -- lissage : aucun angle
				for k = 2, #pts - 1 do
					pts[k].x = (pts[k - 1].x + 2 * pts[k].x + pts[k + 1].x) / 4
					pts[k].y = (pts[k - 1].y + 2 * pts[k].y + pts[k + 1].y) / 4
				end
			end
			for k, p in ipairs(pts) do
				p.pos = Vector(p.x, p.y, sol_vie(v, c, p.x, p.y) + 6 + i % 4 * 4 + 4 * math.sin(k * 0.45 + i))
			end
			liste[#liste + 1] = { pts = pts, i = i, depart = pts[1].pos }
		end
	end
	return liste
end
-- rubans de sable au vent retirés le 05/12 (sauvegarde : sauvegarde_avant_manga)

-- poussière sous les pas
hook.Add("PlayerFootstep", "iker_vie_pas", function(joueur, pos)
	local v, c = donnees_vie()
	if not vie or not v or not pos:WithinAABox(c.mins, c.maxs) then return end
	local e = ParticleEmitter(pos)
	if not e then return end
	for _ = 1, 4 do
		local p = e:Add("particle/particle_smokegrenade", pos + VectorRand() * 8)
		if p then
			p:SetVelocity(Vector(math.Rand(-20, 20), math.Rand(-20, 20), math.Rand(8, 26)))
			p:SetDieTime(math.Rand(0.8, 1.4))
			p:SetStartAlpha(70) p:SetEndAlpha(0)
			p:SetStartSize(6) p:SetEndSize(30)
			p:SetColor(190, 190, 200)
		end
	end
	e:Finish()
end)

-- hurlement lointain de temps en temps
local prochain_cri = 0
hook.Add("Think", "iker_vie_cris", function()
	local v, c = donnees_vie()
	if not vie or not v or CurTime() < prochain_cri or not EyePos():WithinAABox(c.mins, c.maxs) then return end
	prochain_cri = CurTime() + math.Rand(25, 55)
	local l = v.meute[math.random(#v.meute)]
	if l then hurler(c.origine + Vector(l.yeux[1], l.yeux[2], l.yeux[3])) end
end)

-- Liberación : 0 à 6 s les fissures courent, 4 à 9 s la meute sort du sol, puis les yeux s'allument
local HALO = Material("sprites/light_glow02_add")
local function meshes_meute(v, c)
	if c.meute_mesh then return c.meute_mesh end
	c.meute_mesh = {}
	for nom, l in pairs(v.formes) do
		c.meute_mesh[nom] = morceaux(l.n, function(tri)
			for s = tri * 3, tri * 3 + 2 do
				mesh.Position(Vector(l.pos[s * 3 + 1], l.pos[s * 3 + 2], l.pos[s * 3 + 3]))
				mesh.Color(l.col[s * 3 + 1], l.col[s * 3 + 2], l.col[s * 3 + 3], 255)
				mesh.AdvanceVertex()
			end
		end)
	end
	return c.meute_mesh
end

-- fissures : un ruban continu par ligne (cœur blanc fin, halo bleu fondu), construit une fois par tranche de distance
local TRANCHE = 40
local lueur
local function ruban(v, c)
	if c.rubans_lib then return c.rubans_lib end
	local tranches, haut = {}, 0
	for _, f in ipairs(v.fissures) do
		local p, pts = f.p, {}
		for i = 1, #p, 4 do
			pts[#pts + 1] = { pos = c.origine + Vector(p[i], p[i + 1], p[i + 2]), d = p[i + 3] }
		end
		for k, q in ipairs(pts) do
			local t = pts[math.min(k + 1, #pts)].pos - pts[math.max(k - 1, 1)].pos
			local cote = Vector(-t.y, t.x, 0)
			cote:Normalize()
			-- effilée aux deux bouts et avec la distance au croc
			local bout = math.min(1, (k - 1) / 6, (#pts - k) / 14)
			local w = f.l * 0.5 * math.max(0.25, 1 - q.d / 2200) * bout * (0.8 + 0.2 * math.sin(q.d * 0.071))
			q.v = {
				{ q.pos - cote * (w * 2.2), 70, 140, 255, 0 },
				{ q.pos - cote * (w * 0.55), 110, 185, 255, 120 },
				{ q.pos + Vector(0, 0, 0.6), 225, 245, 255, 235 },
				{ q.pos + cote * (w * 0.55), 110, 185, 255, 120 },
				{ q.pos + cote * (w * 2.2), 70, 140, 255, 0 },
			}
			if k > 1 then
				local n = math.floor(pts[k - 1].d / TRANCHE) + 1
				tranches[n] = tranches[n] or {}
				table.insert(tranches[n], { pts[k - 1].v, q.v })
				haut = math.max(haut, n)
			end
		end
	end
	local function sommet(s)
		mesh.Position(s[1])
		mesh.TexCoord(0, 0.5, 0.5)
		mesh.Color(s[2], s[3], s[4], s[5])
		mesh.AdvanceVertex()
	end
	local out = { haut = haut }
	for n, segments in pairs(tranches) do
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, #segments * 8)
		for _, sg in ipairs(segments) do
			local a, b = sg[1], sg[2]
			for j = 1, 4 do
				sommet(a[j]) sommet(a[j + 1]) sommet(b[j + 1])
				sommet(a[j]) sommet(b[j + 1]) sommet(b[j])
			end
		end
		mesh.End()
		out[n] = m
	end
	c.rubans_lib = out
	return out
end

local function fissures(v, c, t)
	if IKER_TROU_T and (IKER_TROU_T() or 0) > 9 then return end
	lueur = lueur or CreateMaterial("iker_fissure", "UnlitGeneric", { ["$basetexture"] = "vgui/white",
		["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$additive"] = 1, ["$nocull"] = 1 })
	local r = ruban(v, c)
	render.SetMaterial(lueur)
	for n = 1, math.min(r.haut, math.floor(t * 330 / TRANCHE)) do
		if r[n] then r[n]:Draw() end
	end
end

hook.Remove("PostDrawOpaqueRenderables", "iker_liberacion")
hook.Remove("PostDrawTranslucentRenderables", "iker_liberacion_diag")
meute_dedans = function()
	local v, c = donnees_vie()
	if not v or not debut_lib then return end
	if not EyePos():WithinAABox(c.mins, c.maxs) then return end
	local t = CurTime() - debut_lib
	fissures(v, c, t)
	local liste = meshes_meute(v, c)
	for k, l in ipairs(v.meute) do
		local sorti = math.Clamp((t - 4 - k * 0.3) / 1.6, 0, 1)
		if sorti > 0 then
			local q, m = l.mat, Matrix()
			local o = c.origine
			m:SetUnpacked(q[1], q[2], q[3], q[4] + o.x, q[5], q[6], q[7], q[8] + o.y,
				q[9], q[10], q[11], q[12] + o.z - (1 - sorti) ^ 2 * 220 * l.e, 0, 0, 0, 1)
			local pose = m
			if IKER_TROU_MATRICE then m = IKER_TROU_MATRICE(m, k * 0.37) end
			if m then
			cam.PushModelMatrix(m)
			-- même matériau que le terrain : un matériau propre aux loups ne testait pas la profondeur (on voyait à travers)
			render.SetMaterial(matgris)
			liste[l.forme]:Draw()
			cam.PopModelMatrix()
			end
			local allume = math.Clamp((t - 8.5 - k * 0.15) / 0.3, 0, 1)
			if allume > 0 and m == pose then
				render.SetMaterial(HALO)
				for i = 0, 1 do
					local o = c.origine + Vector(l.yeux[i * 3 + 1], l.yeux[i * 3 + 2], l.yeux[i * 3 + 3])
					render.DrawSprite(o, 12 * l.e * allume, 7 * l.e * allume, Color(255, 50, 25, 170))
					render.DrawSprite(o, 4 * l.e * allume, 3 * l.e * allume, Color(255, 170, 110, 170))
				end
			end
		end
	end
end

-- essai de course : un loup arrive en galopant, saute deux fois, ralentit et prend sa place. Console : iker_course [0]
-- poses cuites par compo/anim.py (1 à 12 : galop, 13 à 19 : saut, 20 à 31 : galop en tournant la tête,
-- 32 à 43 : marche, 44 : arrêt avec les pattes ajustées au sol) ; le jeu ne fait que les afficher à la suite
do
	local LOUP, VITESSE, FREIN, FIN, PAS = 10, 900, 600, 110, 320
	local SAUTS, LONG, HAUTEUR = { 0.28, 0.62 }, 520, 230
	local ETAPES = { { 0.10, 13 }, { 0.24, 14 }, { 0.44, 15 }, { 0.62, 16 }, { 0.80, 17 }, { 0.92, 18 }, { 1.01, 19 } }
	local anim, depart, place

	local function charger()
		if anim then return anim end
		local texte = texte_de("iker_loup_anim.txt")
		if not texte then print("[iker_course] iker_loup_anim.txt absent") return end
		local d, debut = json(texte), SysTime()
		local poses_lues = {}                                -- publiées une fois complètes
		for k, p in ipairs(d.poses) do
			poses_lues[k] = morceaux(d.n, function(t)
				for i = t * 3 + 1, t * 3 + 3 do
					local v = (d.idx[i] - 1) * 3
					mesh.Position(Vector(p[v + 1], p[v + 2], p[v + 3]))
					mesh.Color(d.col[i * 3 - 2], d.col[i * 3 - 1], d.col[i * 3], 255)
					mesh.AdvanceVertex()
				end
			end)
		end
		anim, place = poses_lues, d.arret
		print(string.format("[iker_course] %d poses de %d triangles en %.1f s", #anim, d.n, SysTime() - debut))
		return anim
	end

	CHARGE.course = charger

	course_dedans = function()
		local v, c = donnees_vie()
		if not v or not depart or not anim then return end
		local l = v.meute[LOUP]
		local q, e = l.mat, l.e
		local fin = Vector(q[4], q[8], 0)
		local cap = Vector(q[1], q[5], 0):GetNormalized()
		local longueur = 2600
		while longueur > 600 and math.max(math.abs(fin.x - cap.x * longueur), math.abs(fin.y - cap.y * longueur)) > v.demi - 150 do
			longueur = longueur - 100
		end
		local t, plein = CurTime() - depart, (longueur - FREIN) / VITESSE
		local s
		plein = (longueur - FREIN - PAS) / VITESSE
		if t < plein then
			s = t * VITESSE
		else
			local duree = 2 * FREIN / (VITESSE + FIN)
			local u = math.min(t - plein, duree)
			s = longueur - PAS - FREIN + VITESSE * u + (FIN - VITESSE) * u * u / (2 * duree)
			s = s + math.max(0, t - plein - duree) * FIN
			if s >= longueur then
				-- arrivé : pose calculée hors jeu pour le sol sous chacune des quatre pattes
				local m = Matrix()
				m:Translate(c.origine + Vector(place[1], place[2], place[3]))
				m:Rotate(Angle(0, place[4], 0))
				m:Scale(Vector(place[5], place[5], place[5]))
				cam.PushModelMatrix(m)
				render.SetMaterial(matgris)
				anim[44]:Draw()
				cam.PopModelMatrix()
				return
			end
		end
		local function point(d)
			local p = c.origine + fin - cap * (longueur - d)
			return Vector(p.x, p.y, sol_vie(v, c, p.x, p.y))
		end
		local function sol_lisse(d)
			return (point(d - 60).z + point(d).z * 2 + point(d + 60).z) / 4
		end
		local pos = point(s)
		local z, pente, pose = sol_lisse(s), math.atan2(sol_lisse(s + 50 * e) - sol_lisse(s - 50 * e), 100 * e), nil
		pose = math.floor((s / (270 * e)) % 1 * 12) + 1
		if math.floor(s / (270 * e)) % 3 == 1 and anim[pose + 19] then pose = pose + 19 end
		-- en freinant sous 330 u/s, il passe au pas
		if s > longueur - PAS - FREIN * 0.12 then pose = 32 + math.floor((s / (74 * e)) % 1 * 12) end
		for _, f in ipairs(SAUTS) do
			local a = f * (longueur - PAS - FREIN)
			if s >= a and s < a + LONG then
				local k = (s - a) / LONG
				local za, zb = sol_lisse(a), sol_lisse(a + LONG)
				z = Lerp(k, za, zb) + 4 * HAUTEUR * k * (1 - k)
				pente = math.atan2(zb - za + 4 * HAUTEUR * (1 - 2 * k), LONG) * 0.35       -- les poses portent déjà leur tangage
				for _, etape in ipairs(ETAPES) do
					if k < etape[1] then pose = etape[2] break end
				end
			end
		end
		local m = Matrix()
		m:Translate(Vector(pos.x, pos.y, z - 3))
		-- le corps penche aussi de côté, selon le sol sous les pattes gauches et droites
		local cote = Vector(cap.y, -cap.x, 0) * (22 * e)
		local devers = math.atan2(sol_vie(v, c, pos.x - cote.x, pos.y - cote.y) - sol_vie(v, c, pos.x + cote.x, pos.y + cote.y), 44 * e)
		m:Rotate(Angle(-math.deg(math.Clamp(pente, -0.6, 0.6)), math.deg(math.atan2(cap.y, cap.x)), math.deg(math.Clamp(devers, -0.25, 0.25))))
		m:Scale(Vector(e, e, e))
		cam.PushModelMatrix(m)
		render.SetMaterial(matgris)
		anim[pose]:Draw()
		cam.PopModelMatrix()
	end

	concommand.Add("iker_course", function(_, _, args)
		depart = nil
		if args[1] == "0" then return end
		if not donnees_vie() then print("[iker_course] pas de scène chargée") return end
		RunConsoleCommand("iker_liberacion", "0")
		if charger() then depart = CurTime() + 0.5 end
	end)
end

-- cinématique « L'appel du Colmillo » (53 s). Console : iker_cinematique [0]   iker_phrase "..."
-- trajets et poses d'arrivée calculés par compo/cine.py, poses de course par compo/anim.py ; chaque joueur voit la sienne
do
	local VITESSE, FREIN, FIN, PAS_FIN = 900, 600, 110, 320
	local SAUT = { { 0.10, 13 }, { 0.24, 14 }, { 0.44, 15 }, { 0.62, 16 }, { 0.80, 17 }, { 0.92, 18 }, { 1.01, 19 } }
	local phrase = CreateClientConVar("iker_phrase", "Caza, Colmillo.", true, false)
	local poses, finales, loups, loups_pas, depart, attente
	local bas_poses, bas_finales           -- les mêmes loups, 7 000 triangles, pour le loin
	local faits = {}
	function IKER_LOUPS_LEGERS() return bas_poses end -- poses à 7 000 triangles, pour l'écho

	-- chef de meute (compo/chef.py) : arrive au pas devant Iker, s'arrête face à lui, incline la tête
	local CHEF_E, CHEF_PART, CHEF_PAS, CHEF_LONG = 2.3, 30, 95, 800
	local PATTES = { { 45, -15 }, { 45, 15 }, { -41, -24 }, { -41, 24 } }
	local chef_poses, chef, trajet_chef

	local function haut_grille(c, x, y)
		local n, demi = chef.grille, c.vie.demi
		local i = math.Clamp(math.Round((x - c.origine.x + demi) / (2 * demi) * (n - 1)), 0, n - 1)
		local j = math.Clamp(math.Round((y - c.origine.y + demi) / (2 * demi) * (n - 1)), 0, n - 1)
		return chef.haut[j * n + i + 1]
	end

	-- la direction d'arrivée la plus plate, sans rocher, ni arbre, ni loup posé, de préférence côté croc
	local function choisir_trajet(v, c, pied, croc)
		local mieux, cout_min
		local cote = math.atan2(croc.y - pied.y, croc.x - pied.x)
		for k = 0, 35 do
			local a = k * math.pi / 18
			local dir = Vector(math.cos(a), math.sin(a), 0)
			local fin = Vector(pied.x, pied.y, 0) + dir * (130 * CHEF_E + 90)
			local cout = 60 * math.abs(math.AngleDifference(math.deg(a), math.deg(cote))) / 90
			local avant
			for d = -250, CHEF_LONG, 48 do
				local p = fin + dir * d
				if math.abs(p.x - c.origine.x) > v.demi - 250 or math.abs(p.y - c.origine.y) > v.demi - 250 then cout = cout + 400 end
				local h = haut_grille(c, p.x, p.y)
				if avant then cout = cout + math.max(0, math.abs(h - avant) - 20) end
				avant = h
				for _, l in ipairs(loups) do
					local q = c.origine + Vector(l.place[1], l.place[2], 0)
					if math.Distance(p.x, p.y, q.x, q.y) < 220 then cout = cout + 150 end
				end
			end
			if not cout_min or cout < cout_min then mieux, cout_min = { fin = fin, dir = dir }, cout end
		end
		return mieux
	end

	-- corps posé sur le plan du sol sous ses quatre pattes, aucune en l'air
	local function dessiner_chef(v, c, t)
		if not trajet_chef or t < CHEF_PART then return end
		local reste = math.max(0, CHEF_LONG - (t - CHEF_PART) * CHEF_PAS)
		local p = trajet_chef.fin + trajet_chef.dir * reste
		local yaw = math.deg(math.atan2(-trajet_chef.dir.y, -trajet_chef.dir.x))
		local co, si = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
		local h = {}
		for k, q in ipairs(PATTES) do
			h[k] = sol_vie(v, c, p.x + (co * q[1] - si * q[2]) * CHEF_E, p.y + (si * q[1] + co * q[2]) * CHEF_E)
		end
		local pente = math.Clamp(((h[1] + h[2]) - (h[3] + h[4])) / 2 / (86 * CHEF_E), -0.35, 0.35)
		local devers = math.Clamp(((h[2] + h[4]) - (h[1] + h[3])) / 2 / (39 * CHEF_E), -0.3, 0.3)
		local z
		for k, q in ipairs(PATTES) do
			local bas = h[k] - (pente * q[1] + devers * q[2]) * CHEF_E
			z = z and math.min(z, bas) or bas
		end
		local pose = 13
		if reste > 0 then pose = 1 + math.floor(((CHEF_LONG - reste) / (74 * CHEF_E)) % 1 * 12)
		elseif t > 39.4 and t < 41.6 then pose = t < 39.6 and 14 or (t < 39.8 and 15 or 16)
		elseif t >= 41.6 and t < 41.9 then pose = t < 41.75 and 15 or 14 end
		local m = Matrix()
		m:Translate(Vector(p.x, p.y, z - 3))
		m:Rotate(Angle(-math.deg(math.atan(pente)), yaw, -math.deg(math.atan(devers))))
		m:Scale(Vector(CHEF_E, CHEF_E, CHEF_E))
		cam.PushModelMatrix(m)
		render.SetMaterial(matgris)
		chef_poses[pose]:Draw()
		cam.PopModelMatrix()
		return Vector(p.x, p.y, z)
	end

	-- préchargement en fond dès que la scène est là : quelques millisecondes par image, aucun écran d'attente.
	-- données en binaire (compo/binaire.py) ; chaque pose est découpée en morceaux de 3 000 triangles
	local BUDGET_FOND, BUDGET_PRESSE, MORCEAU = 0.003, 0.012, 3000
	local budget, reprise, tache = BUDGET_FOND, 0, nil
	local mesure = { duree = 0, pire = 0, images = 0 }

	local function respirer()
		if SysTime() - reprise > budget then coroutine.yield() end
	end
	local function lecteur(texte)                                            -- lit une chaîne comme un fichier
		local o, octet = 0, string.byte
		local function lire(_, k) o = o + k return string.sub(texte, o - k + 1, o) end
		local function nombre(k)
			local v = 0
			for i = k, 1, -1 do v = v * 256 + octet(texte, o + i) end
			o = o + k
			return v
		end
		return { Read = lire, ReadUShort = function() return nombre(2) end, ReadULong = function() return nombre(4) end,
			Close = function() end, ecarts = true }
	end
	local function entiers(fichier, n, avant)                                -- n entiers de 16 bits non signés
		local texte, t, octet = fichier:Read(n * 2), {}, string.byte
		if avant ~= nil and fichier.ecarts then                              -- pose compressée : écart avec la précédente
			for i = 1, n do
				local a, b = octet(texte, i * 2 - 1, i * 2)
				t[i] = (a + b * 256 + (avant and avant[i] or 0)) % 65536
				if i % 4000 == 0 then respirer() end
			end
			return t
		end
		for i = 1, n do
			local a, b = octet(texte, i * 2 - 1, i * 2)
			t[i] = a + b * 256
			if i % 4000 == 0 then respirer() end
		end
		return t
	end
	local function maillage(nv, n, idx, col, coords)
		local v = {}
		for i = 1, nv do
			local x, y, z = coords[i * 3 - 2], coords[i * 3 - 1], coords[i * 3]
			if x > 32767 then x = x - 65536 end
			if y > 32767 then y = y - 65536 end
			if z > 32767 then z = z - 65536 end
			v[i] = Vector(x / 20, y / 20, z / 20)
			if i % 1500 == 0 then respirer() end
		end
		local liste, octet = setmetatable({}, Paquets), string.byte
		for debut = 0, n - 1, MORCEAU do
			local fin = math.min(debut + MORCEAU, n) - 1
			local m = Mesh()
			mesh.Begin(m, MATERIAL_TRIANGLES, fin - debut + 1)
			for i = debut * 3 + 1, fin * 3 + 3 do
				mesh.Position(v[idx[i] + 1])
				local rouge, vert, bleu = octet(col, i * 3 - 2, i * 3)
				mesh.Color(rouge, vert, bleu, 255)
				mesh.AdvanceVertex()
			end
			mesh.End()
			liste[#liste + 1] = m
			respirer()
		end
		return liste
	end
	local function jeu_de_poses(fichier)
		local nv, n, nombre = fichier:ReadUShort(), fichier:ReadULong(), fichier:ReadUShort()
		local idx = entiers(fichier, n * 3)
		local col = fichier:Read(n * 9)
		local liste, avant = {}, false
		for p = 1, nombre do
			avant = entiers(fichier, nv * 3, avant)
			liste[p] = maillage(nv, n, idx, col, avant)
		end
		return liste
	end

	local function charger()
		local meta = texte_de("iker_cine_meta.txt")
		local compresse = decompresser("iker_cine.lzm", respirer)
		local fichier = compresse and lecteur(compresse) or file.Open("iker_cine.dat", "rb", "DATA")
		if not meta or not fichier then print("[iker_cinematique] iker_cine.lzm ou iker_cine_meta.txt absent") return false end
		local k = util.JSONToTable(meta, true)
		respirer()
		local haut, bas, c_poses = jeu_de_poses(fichier), jeu_de_poses(fichier), jeu_de_poses(fichier)
		fichier:Close()
		local function ranger(liste)                                         -- 43 poses de course, puis 3 par loup
			local course, fins = {}, {}
			for i = 1, 43 do course[i] = liste[i] end
			for n = 1, #k.loups do fins[n] = { liste[41 + n * 3], liste[42 + n * 3], liste[43 + n * 3] } end
			return course, fins
		end
		for n, l in ipairs(k.loups) do
			l.n = #l.chemin / 3
			l.longueur = (l.n - 1) * k.pas
			l.depart = 16 + (n * 7 % 14) * 0.12
		end
		local v, c = donnees_vie()
		if v then ruban(v, c) respirer() end                                 -- les fissures aussi
		for _, nom in ipairs(GRONDEMENTS) do util.PrecacheSound(nom) end
		loups, loups_pas = k.loups, k.pas
		chef, chef_poses = k, c_poses
		bas_poses, bas_finales = ranger(bas)
		poses, finales = ranger(haut)
		return true
	end

	local function precharger()
		if poses or tache then return end
		tache = coroutine.create(charger)
		local debut = SysTime()
		hook.Add("Think", "iker_precharge", function()
			reprise = SysTime()
			local ok, fini = coroutine.resume(tache)
			mesure.pire = math.max(mesure.pire, (SysTime() - reprise) * 1000)
			mesure.images = mesure.images + 1
			if not ok then print("[iker_cinematique] préchargement : " .. tostring(fini)) end
			if not ok or coroutine.status(tache) == "dead" then
				hook.Remove("Think", "iker_precharge")
				mesure.duree = SysTime() - debut
				if ok and fini then print(string.format("[iker_cinematique] prête (%.1f s en fond, pire à-coup %.0f ms)", mesure.duree, mesure.pire)) end
			end
		end)
	end
	timer.Create("iker_precharge_attente", 2, 0, function()
		if donnees_vie() and not CHARGE.tache then
			timer.Remove("iker_precharge_attente")
			precharger()
		end
	end)

	-- où en est le loup à l'instant t de la scène : distance parcourue, ou nil s'il est arrivé
	local function avance(l, t)
		local u = t - l.depart
		if u < 0 then return 0 end
		local plein = (l.longueur - FREIN - PAS_FIN) / VITESSE
		if u < plein then return u * VITESSE end
		local duree = 2 * FREIN / (VITESSE + FIN)
		local k = math.min(u - plein, duree)
		local d = l.longueur - PAS_FIN - FREIN + VITESSE * k + (FIN - VITESSE) * k * k / (2 * duree) + math.max(0, u - plein - duree) * FIN
		if d < l.longueur then return d end
	end

	local function point(c, l, d)
		local i = math.Clamp(math.floor(d / loups_pas), 0, l.n - 2)
		local k = math.Clamp(d / loups_pas - i, 0, 1)
		local p, a, b = l.chemin, i * 3, i * 3 + 3
		return c.origine + Vector(Lerp(k, p[a + 1], p[b + 1]), Lerp(k, p[a + 2], p[b + 2]), Lerp(k, p[a + 3], p[b + 3]))
	end

	-- matrice et pose d'un loup à l'instant t
	local function etat(c, n, t)
		local l, m = loups[n], Matrix()
		local d = avance(l, t)
		if not d then
			local q = l.place
			m:Translate(c.origine + Vector(q[1], q[2], q[3]))
			m:Rotate(Angle(0, q[4], 0))
			m:Scale(Vector(q[5], q[5], q[5]))
			local j = t < 41.8 + n * 0.12 and 1 or (t < 42.05 + n * 0.12 and 2 or 3)
			return m, finales[n][j], c.origine + Vector(q[1], q[2], q[3]), bas_finales[n][j]
		end
		local e = l.e
		local p, avant, arriere = point(c, l, d), point(c, l, d + 60 * e), point(c, l, math.max(0, d - 60 * e))
		local dir = avant - arriere
		local cycle = d / (270 * e)
		local pose = math.floor(cycle % 1 * 12) + 1
		if (math.floor(cycle) + n) % 4 == 1 then pose = pose + 19 end
		if d > l.longueur - PAS_FIN - FREIN * 0.12 then pose = 32 + math.floor((d / (74 * e)) % 1 * 12) end
		local pente = math.atan2(dir.z, math.max(1, dir:Length2D()))
		for _, sa in ipairs(l.sauts) do
			local a, b = (sa[1] - 1) * loups_pas, (sa[2] - 1) * loups_pas
			if d >= a and d < b then
				local k = (d - a) / (b - a)
				for _, etape in ipairs(SAUT) do
					if k < etape[1] then pose = etape[2] break end
				end
				pente = pente * 0.35                                        -- les poses portent déjà leur tangage
			end
		end
		m:Translate(p - Vector(0, 0, 3))
		m:Rotate(Angle(-math.deg(math.Clamp(pente, -0.6, 0.6)), math.deg(math.atan2(dir.y, dir.x)), 0))
		m:Scale(Vector(e, e, e))
		return m, poses[pose], p, bas_poses[pose]
	end

	local function dans_boite(c, p)
		return p.x > c.mins.x and p.x < c.maxs.x and p.y > c.mins.y and p.y < c.maxs.y
	end

	local function dessiner(base, dehors)
		local v, c = donnees_vie()
		if not v or not depart or not poses then return end
		local t = CurTime() - depart
		for n = 1, #loups do
			if t >= loups[n].depart then
				local m, maille, p, leger = etat(c, n, t)
				if p:DistToSqr(EyePos()) > 900 * 900 then maille = leger end
				if IKER_TROU_MATRICE then m = IKER_TROU_MATRICE(m, n * 0.37) end
				if m and dans_boite(c, p) ~= dehors and visible(p, 450) then
					if base then
						local g = Matrix()
						g:Set(base)
						g:Mul(m)
						m = g
					end
					cam.PushModelMatrix(m)
					render.SetMaterial(matgris)
					maille:Draw()
					cam.PopModelMatrix()
				end
			end
		end
	end

	cine_dedans = function()
		local v, c = donnees_vie()
		if not v or not depart or not poses then return end
		local t = CurTime() - depart
		if t > 9 then fissures(v, c, t - 9) end
		dessiner(nil, false)
		if not (IKER_TROU_T and (IKER_TROU_T() or 0) > 12) then dessiner_chef(v, c, t) end
	end

	cine_dehors = function(base, oeil)
		local v, c = donnees_vie()
		if not v or not depart or not poses then return end
		dessiner(base, true)
		local t = CurTime() - depart
		if t < 13.8 or t > 18.5 or (IKER_TROU_T and IKER_TROU_T()) then return end
		-- les yeux s'allument au loin, un à un, avant que les corps ne se voient
		render.SetMaterial(HALO)
		for n = 1, #loups do
			if t > 13.8 + n * 0.17 and (t < loups[n].depart or not dans_boite(c, point(c, loups[n], avance(loups[n], t) or 0))) then
				local m, _, p = etat(c, n, math.max(t, loups[n].depart))
				local dir = m:GetForward()
				local travers = Vector(-dir.y, dir.x, 0):GetNormalized()
				for _, y in ipairs({ -9, 9 }) do
					local o = p + dir * (115 * loups[n].e) + travers * (y * loups[n].e) + Vector(0, 0, 96 * loups[n].e)
					render.DrawSprite(oeil + (o - oeil) * ECHELLE, 17, 9, Color(255, 60, 30, 255))
				end
			end
		end
	end

	local function borne(v, c, p)
		p.x = math.Clamp(p.x, c.mins.x + 200, c.maxs.x - 200)
		p.y = math.Clamp(p.y, c.mins.y + 200, c.maxs.y - 200)
		p.z = math.Clamp(p.z, sol_vie(v, c, p.x, p.y) + 80, c.maxs.z - 90)
		return p
	end

	local function adoucir(k) k = math.Clamp(k, 0, 1) return k * k * (3 - 2 * k) end

	local function iker()
		for _, j in ipairs(player.GetAll()) do
			if string.find(string.lower(j:Nick()), "iker", 1, true) then return j end
		end
		return LocalPlayer()
	end

	-- renvoie position, point visé, champ
	local function plan(v, c, t)
		local croc
		for _, q in ipairs(c.pieces) do
			if q.m == "croc" then croc = c.origine + Vector(q.p[1], q.p[2], q.p[3]) break end
		end
		local o = c.origine
		if t < 3.5 then
			local pos = o + Vector(0, -1500, 1300)
			local lune = Vector(0.282, 0.869, 0.407)
			return pos, pos + lune * 1000 - Vector(0, 0, (1 - adoucir(t / 3.5)) * 200), 62
		elseif t < 8.5 then
			local k = adoucir((t - 3.5) / 5)
			local pos = borne(v, c, croc + Vector(Lerp(k, -500, -150), Lerp(k, -1100, -750), Lerp(k, 1250, 140)))
			return pos, croc + Vector(0, 0, Lerp(k, 1100, 220)), 70
		elseif t < 13.5 then
			local j = iker()
			local pied = j:GetPos()
			local vers = croc - pied
			vers.z = 0
			vers:Normalize()
			local k = adoucir((t - 8.5) / 5)
			local pos = borne(v, c, pied - vers * Lerp(k, 150, 330) + Vector(vers.y, -vers.x, 0) * 45 + Vector(0, 0, Lerp(k, 80, 170)))
			return pos, pied + vers * 600 + Vector(0, 0, 150), 75
		elseif t < 17.5 then
			local k = (t - 13.5) / 4
			local pos = borne(v, c, o + Vector(250, 2550 + 150 * k, 0))
			pos.z = pos.z + 90
			return pos, pos + Vector(0, 1000, 60), Lerp(k, 70, 52)
		elseif t < 21.5 then
			local l = loups[3]
			local d = math.Clamp((20 - l.depart) * VITESSE, 0, l.longueur - 600)
			local p, q = point(c, l, d), point(c, l, d + 80)
			local dir = (q - p):GetNormalized()
			local pos = borne(v, c, p + Vector(-dir.y, dir.x, 0) * 190 + Vector(0, 0, 70))
			local _, _, loup = etat(c, 3, math.max(t, l.depart))
			return pos, loup + Vector(0, 0, 110), 80
		elseif t < 25.5 then
			local m, _, loup = etat(c, 10, t)
			local dir = m:GetForward()
			dir.z = 0
			dir:Normalize()
			local pos = borne(v, c, loup + Vector(-dir.y, dir.x, 0) * 430 + dir * 220 + Vector(0, 0, 190))
			return pos, loup + Vector(0, 0, 130), 70
		elseif t < 29.5 then
			local k = (t - 25.5) / 4
			local pos = borne(v, c, croc + Vector(-1700 + 250 * k, -1100, 1150 - 150 * k))
			return pos, croc + Vector(0, 200, 200), 78
		end
		if t >= 33 and t < 41.8 and trajet_chef then
			local pied, dir = iker():GetPos(), trajet_chef.dir
			local travers = Vector(-dir.y, dir.x, 0)
			local la = trajet_chef.fin + dir * math.max(0, CHEF_LONG - (t - CHEF_PART) * CHEF_PAS)
			local vise = Vector(la.x, la.y, sol_vie(v, c, la.x, la.y) + 170)
			if t < 37.8 then                                                -- par-dessus l'épaule d'Iker
				return borne(v, c, pied - dir * 190 + travers * 75 + Vector(0, 0, 110)), vise, 68
			end
			local k = adoucir((t - 37.8) / 4)                                -- de profil : le chef et Iker face à face
			local milieu = (Vector(pied.x, pied.y, 0) + trajet_chef.fin) / 2
			local pos = milieu + travers * Lerp(k, 640, 520)
			pos.z = sol_vie(v, c, pos.x, pos.y) + 120
			return borne(v, c, pos), Vector(milieu.x, milieu.y, sol_vie(v, c, milieu.x, milieu.y) + 120), 66
		end
		local k = adoucir((t - 41.8) / 11)
		local a = math.rad(-100 + 55 * k)
		local rayon = Lerp(k, 1250, 1900)
		local pos = borne(v, c, croc + Vector(math.cos(a) * rayon, math.sin(a) * rayon, Lerp(k, 250, 1100)))
		return pos, croc + Vector(0, 0, Lerp(k, 300, 450)), 78
	end

	local function en_cours()
		return depart and poses and CurTime() >= depart and CurTime() - depart < 53
	end

	hook.Add("CalcView", "iker_cinematique", function(_, pos, ang)
		local v, c = donnees_vie()
		if not v or not en_cours() or not c.pieces then return end
		local oeil, vise, champ = plan(v, c, CurTime() - depart)
		return { origin = oeil, angles = (vise - oeil):Angle(), fov = champ, drawviewer = true }
	end)
	hook.Add("HUDShouldDraw", "iker_cinematique", function(nom)
		if nom ~= "CHudGMod" and en_cours() then return false end
	end)

	surface.CreateFont("iker_cine_texte", { font = "Trajan Pro", size = math.floor(ScrH() * 0.036), weight = 400, extended = true })
	surface.CreateFont("iker_cine_nom", { font = "Trajan Pro", size = math.floor(ScrH() * 0.085), weight = 700, extended = true })
	local TEXTES = {
		{ 0.8, 3.4, "Le Hueco n'oublie rien." },
		{ 4.5, 8.2, "Ici dort le croc." },
		{ 9.2, 13.2, true },
		{ 21.8, 25.2, "Il n'a jamais chassé seul." },
		{ 44.0, 47.8, "IKER CORTÉS", true },
		{ 48.2, 52.5, "COLMILLO", true },
	}
	hook.Add("HUDPaint", "iker_cinematique", function()
		if not en_cours() then return end
		local t = CurTime() - depart
		local bande = ScrH() * 0.11
		surface.SetDrawColor(0, 0, 0, 255)
		surface.DrawRect(0, 0, ScrW(), bande)
		surface.DrawRect(0, ScrH() - bande, ScrW(), bande)
		local noir = math.max(1 - t / 1.2, (t - 51.8) / 1.2)
		if noir > 0 then
			surface.SetDrawColor(0, 0, 0, 255 * math.min(1, noir))
			surface.DrawRect(0, 0, ScrW(), ScrH())
		end
		for _, x in ipairs(TEXTES) do
			if t > x[1] and t < x[2] then
				local alpha = 255 * math.min(1, (t - x[1]) / 0.7, (x[2] - t) / 0.5)
				local texte, grand = x[3], x[4]
				if texte == true then texte = phrase:GetString() if string.sub(texte, 1, 1) == "[" or texte == "Mords, Colmillo." then texte = "Caza, Colmillo." end end
				draw.SimpleTextOutlined(texte, grand and "iker_cine_nom" or "iker_cine_texte", ScrW() / 2,
					grand and ScrH() * 0.5 or ScrH() - bande * 1.6, Color(235, 240, 250, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER,
					2, Color(0, 0, 0, alpha * 0.8))
			end
		end
	end)

	local debut_voulu                                -- heure serveur du départ commun, sinon tout de suite
	local function arreter()
		depart, attente, debut_voulu = nil, false, nil
		budget = BUDGET_FOND
		hook.Remove("Think", "iker_cinematique")
		hook.Remove("Think", "iker_bench")
	end
	local function lancer()
		local v, c = donnees_vie()
		local pied = iker():GetPos()
		local croc = c.origine
		for _, q in ipairs(c.pieces) do
			if q.m == "croc" then croc = c.origine + Vector(q.p[1], q.p[2], q.p[3]) break end
		end
		trajet_chef = choisir_trajet(v, c, pied, croc)
		depart = debut_voulu or CurTime()
		print(string.format("[iker_cinematique] départ%s", debut_voulu and string.format(" commun, dans %.1f s", debut_voulu - CurTime()) or ""))
		debut_voulu = nil
		faits = {}
		if IKER_HURLE_LOCAL then IKER_HURLE_LOCAL(true) end
		hook.Add("Think", "iker_cinematique", function()
			local v, c = donnees_vie()
			if not v or not depart then return end
			local t = CurTime() - depart
			if t > 9 and not faits.gronde then
				faits.gronde = true
				util.ScreenShake(LocalPlayer():GetPos(), 6, 40, 5, 5000)
				jouer(GRONDEMENTS, 70, 0.9)
			end
			if t > 39.4 and not faits.salut then
				faits.salut = true
				jouer(GRONDEMENTS, 55, 0.5)
			end
			if t > 42.5 and not faits.eclate and IKER_HURLE_LOCAL then
				faits.eclate = true
				IKER_HURLE_LOCAL()
			end
			for n = 1, #loups, 2 do
				if t > 41.8 + n * 0.12 and not faits[n] then
					faits[n] = true
					hurler(c.origine + Vector(loups[n].place[1], loups[n].place[2], loups[n].place[3] + 150))
				end
			end
		end)
	end

	-- benchmark : joue la cinématique et note chaque image. Rapport à l'écran, en console et dans data/iker_bench.txt
	local PLANS = { { 0, "lune" }, { 3.5, "croc" }, { 8.5, "Iker et fissures" }, { 13.5, "yeux au loin" }, { 17.5, "course" },
		{ 29.5, "arrêts" }, { 33, "chef" }, { 41.8, "hurlement" } }
	local function rapport(images)
		local function resume(a, b)
			local liste, somme = {}, 0
			for _, x in ipairs(images) do
				if x[1] >= a and x[1] < b then liste[#liste + 1] = x[2] somme = somme + x[2] end
			end
			if #liste == 0 then return nil end
			table.sort(liste, function(p, q) return p > q end)
			local n, bas = math.max(1, math.floor(#liste / 100)), 0
			for i = 1, n do bas = bas + liste[i] end
			return #liste / somme, n / bas, liste[1] * 1000
		end
		local lignes = { string.format("benchmark iker_cinematique, %dx%d", ScrW(), ScrH()),
			string.format("préchargement %.1f s en fond sur %d images, pire à-coup %.0f ms", mesure.duree, mesure.images, mesure.pire),
			"plan                 fps moyen   1 % le plus bas   pire image (ms)" }
		for i, p in ipairs(PLANS) do
			local moy, bas, pire = resume(p[1], PLANS[i + 1] and PLANS[i + 1][1] or 53)
			if moy then lignes[#lignes + 1] = string.format("%-20s %8.0f %12.0f %16.0f", p[2], moy, bas, pire) end
		end
		local moy, bas, pire = resume(0, 53)
		if moy then lignes[#lignes + 1] = string.format("%-20s %8.0f %12.0f %16.0f", "TOUT", moy, bas, pire) end
		-- les pires images, datées : un à-coup se désigne par son instant, pas par une moyenne
		local pires = {}
		for _, x in ipairs(images) do pires[#pires + 1] = x end
		table.sort(pires, function(p, q) return p[2] > q[2] end)
		for i = 1, math.min(8, #pires) do
			local x = pires[i]
			lignes[#lignes + 1] = string.format("à-coup %d : t = %5.2f s, %3.0f ms, mémoire Lua %.0f Mo (%+.1f Mo)", i, x[1], x[2] * 1000, x[3] / 1024, x[4] / 1024)
		end
		local jete = 0
		for _, x in ipairs(images) do if x[4] > 0 then jete = jete + x[4] end end
		lignes[#lignes + 1] = string.format("mémoire Lua allouée par image : %.0f Ko", jete / math.max(1, #images))
		for _, l in ipairs(lignes) do print(l) end
		file.Write("iker_bench.txt", table.concat(lignes, "\n"))
		print("[iker_bench] terminé : " .. (moy and string.format("%.0f fps en moyenne, %.0f au plus bas", moy, bas) or "aucune image"))
	end
	local function mesurer()
		local images, avant = {}, collectgarbage("count")
		hook.Add("Think", "iker_bench", function()
			if not depart then return end
			local t = CurTime() - depart
			if t >= 53 then
				hook.Remove("Think", "iker_bench")
				rapport(images)
			elseif t > 0.2 then
				local memoire = collectgarbage("count")
				images[#images + 1] = { t, RealFrameTime(), memoire, memoire - avant }
				avant = memoire
			end
		end)
	end

	local function demarrer(bench, debut)
		arreter()
		debut_voulu = debut
		if not donnees_vie() then print("[iker_cinematique] pas de scène chargée") return end
		RunConsoleCommand("iker_liberacion", "0")
		RunConsoleCommand("iker_course", "0")
		local function go()
			lancer()
			if bench then mesurer() end
		end
		if poses then go() return end
		precharger()
		attente, budget = true, BUDGET_PRESSE
		print("[iker_cinematique] encore en préparation : elle partira toute seule")
		hook.Add("Think", "iker_cinematique", function()
			if attente and poses then
				attente, budget = false, BUDGET_FOND
				hook.Remove("Think", "iker_cinematique")
				go()
			end
		end)
	end
	concommand.Add("iker_cinematique", function(_, _, args)
		if args[1] == "0" then arreter() return end
		demarrer(false)
	end)
	concommand.Add("iker_bench", function() demarrer(true) end)
	local vue_commune = 0
	timer.Create("iker_cine_commune", 0.2, 0, function()
		local d = GetGlobalFloat("iker_cine", 0)
		if d == vue_commune then return end
		if d == 0 then vue_commune = 0 arreter() return end
		if CurTime() - d > 50 then vue_commune = d return end             -- arrivé trop tard : rien
		local v, c = donnees_vie()
		if not v then return end                                         -- scène pas encore là : on réessaie
		vue_commune = d
		if not LocalPlayer():GetPos():WithinAABox(c.mins, c.maxs) then return end -- hors de la boîte : sa caméra reste à lui
		demarrer(false, d)
	end)
end

local function arreter_liberacion()
	debut_lib = nil
	timer.Remove("iker_lib_cris")
end
concommand.Add("iker_liberacion", function(_, _, args)
	arreter_liberacion()
	if args[1] == "0" then return end
	local v, c = donnees_vie()
	if not v then print("[iker] pas de scène chargée") return end
	debut_lib = CurTime() - (tonumber(args[2]) or 0)
	util.ScreenShake(LocalPlayer():GetPos(), 6, 40, 6, 5000)
	jouer(GRONDEMENTS, 70, 0.9)
	local k = 0
	timer.Create("iker_lib_cris", 0.45, 14, function()
		k = k + 1
		local l = v.meute[k]
		if l and CurTime() - debut_lib > 8 then hurler(c.origine + Vector(l.yeux[1], l.yeux[2], l.yeux[3])) else k = k - 1 end
	end)
	timer.Adjust("iker_lib_cris", 0.45, 40)
end)
concommand.Add("iker_vie", function(_, _, args) vie = args[1] ~= "0" end)

concommand.Add("iker_boite", function(_, _, args)
	boite = args[1] ~= "0"
end)
concommand.Add("iker_compo", function(_, _, args)
	compo = args[1] ~= "0"
end)

-- croc colossal, pièce seule (formes/croc_geant.py). Console : iker_croc_geant <0|1>
local crocg, crocg_cache = false, nil
local function dessiner_croc_geant(centre)
	if not crocg_cache then
		local texte = texte_de("iker_croc_g5.txt")
		local d = texte and util.JSONToTable(texte, true)
		if not d then error("données du croc absentes") end
		local z = util.TraceLine({ start = centre + Vector(0, 0, 300), endpos = centre - Vector(0, 0, 3000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
		local matrice = Matrix()
		matrice:SetTranslation(Vector(centre.x, centre.y, z))
		crocg_cache = { m = construire("croc", d), mat = materiau("g5", "iker_croc_"), detail = couche(d, 230), matrice = matrice, ombre = ombre(620) }
	end
	local c = crocg_cache
	cam.PushModelMatrix(c.matrice)
	render.SetMaterial(OMBRE)
	c.ombre:Draw()
	render.SetMaterial(c.mat)
	c.m:Draw()
	render.SetMaterial(grain())
	render.OverrideBlend(true, BLEND_DST_COLOR, BLEND_SRC_COLOR, BLENDFUNC_ADD)
	c.detail:Draw()
	render.OverrideBlend(false)
	cam.PopModelMatrix()
end
concommand.Add("iker_croc_geant", function(_, _, args)
	crocg = args[1] == "1"
end)

local kit = false
local function dessiner_kit(centre)
	local z = util.TraceLine({ start = centre + Vector(0, 0, 300), endpos = centre - Vector(0, 0, 3000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
	local c = { origine = Vector(centre.x, centre.y, z), pieces = {} }
	for k, nom in ipairs({ "bancs", "orgues", "surplomb", "eboulis" }) do
		c.pieces[k] = { m = "f_" .. nom, p = { (k - 2.5) * 1150, 0, 0 }, a = 0, i = 0, e = { 1, 1, 1 }, g = 0 }
	end
	dessiner_pieces(c)
end
concommand.Add("iker_kit", function(_, _, args)
	kit = args[1] == "1"
end)

local function dessiner(prof, ciel)
	if prof or ciel or not actif or IKER_GROTTE_ACTIVE then return end
	if not repere then
		repere = IKER_REPERE_POS and IKER_REPERE_POS()
		if not repere then return end
	end
	if not compo then maillages = maillages or assembler() end
	local debut = SysTime()
	render.FogMode(MATERIAL_FOG_NONE)
	if kit then dessiner_kit(repere) return end
	if crocg then dessiner_croc_geant(repere) return end
	CHARGE.dessiner_chauffe()
	if compo then dessiner_compo(repere) return end
	dessiner_sol(repere)
	for _, e in ipairs(maillages) do
		render.SetMaterial(e.mat)
		cam.PushModelMatrix(e.matrice)
		render.SetMaterial(OMBRE)
		e.ombre:Draw()
		render.SetMaterial(e.mat)
		e.m:Draw()
		if e.detail then
			render.SetMaterial(grain())
			render.OverrideBlend(true, BLEND_DST_COLOR, BLEND_SRC_COLOR, BLENDFUNC_ADD)
			e.detail:Draw()
			render.OverrideBlend(false)
		end
		cam.PopModelMatrix()
	end
	mesure.images, mesure.ms = mesure.images + 1, mesure.ms + (SysTime() - debut) * 1000
end

hook.Add("PostDrawOpaqueRenderables", "iker_arbres", function(prof, ciel)
	if panne then return end
	local ok, err = pcall(dessiner, prof, ciel)
	if not ok then panne = true print("[iker_arbres] arrêté après une erreur : " .. tostring(err)) end
	if ok and IKER_TROU_APRES then IKER_TROU_APRES(prof, ciel) end
end)

local function refaire()
	for _, e in ipairs(maillages or {}) do e.m:Destroy() e.ombre:Destroy() if e.detail then e.detail:Destroy() end end
	maillages, repere, panne = nil, nil, false
end
concommand.Add("iker_arbres", function(_, _, args)
	actif = args[1] ~= "0"
	refaire()
end)
concommand.Add("iker_pierres", function(_, _, args)
	pierres = args[1] ~= "0"
	refaire()
end)
-- banc seulement : imite la nuit sans lune de la DA (même réglage que le croc)
local nuit = false
concommand.Add("iker_arbres_nuit", function(_, _, args) nuit = args[1] == "1" end)
hook.Add("RenderScreenspaceEffects", "iker_arbres_nuit", function()
	if IKER_GROTTE_ACTIVE then return end
	if not nuit then return end
	DrawColorModify({ ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0.01, ["$pp_colour_addb"] = 0.04, ["$pp_colour_brightness"] = -0.30,
		["$pp_colour_contrast"] = 1.0, ["$pp_colour_colour"] = 0.45, ["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0 })
end)
concommand.Add("iker_arbres_diag", function()
	print(string.format("[iker_arbres] %.3f ms CPU par image (%d images)", mesure.ms / math.max(1, mesure.images), mesure.images))
	mesure.images, mesure.ms = 0, 0
end)

-- Le repère gravé fait foi : disparu, on oublie tout (plus de boîte grise après un nettoyage) ; revenu au même
-- endroit, on réutilise le décor déjà préparé.
local garde
timer.Create("iker_arbres_repere", 0.5, 0, function()
	local pos = IKER_REPERE_POS and IKER_REPERE_POS()
	if pos then
		if repere and repere:DistToSqr(pos) < 1 then return end
		if repere then maillages, compo_cache = nil, nil end
		if garde and garde.pos:DistToSqr(pos) < 1 then compo_cache = garde.c end
		repere = pos
	elseif repere then
		garde = { pos = repere, c = not CHARGE.tache and compo_cache or nil }
		repere, compo_cache, maillages = nil, nil, nil
	end
end)
