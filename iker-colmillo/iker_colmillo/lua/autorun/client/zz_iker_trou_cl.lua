-- Le trou noir de la mémoire : une sphère noire s'ouvre dans la plaine, la lumière se tord autour, elle arrache les
-- arbres et les rochers, puis avale le ciel et tout le monde. Dedans, tout est blanc et silencieux : le frère attend.
-- Le serveur donne l'heure (iker_trou, iker_trou 0). Rien n'est solide ni déplacé pour de vrai.
local PLACE = Vector(0, -300, 950)       -- centre, relatif à la scène
local PORTEE = 6500                      -- rayon dans lequel les choses sont arrachées : tout le lieu

local function lisse(k) k = math.Clamp(k, 0, 1) return k * k * (3 - 2 * k) end

local vu, memo = -1, {}
local calculer
local function etat()
	if vu ~= FrameNumber() then
		vu = FrameNumber()
		memo[1], memo[2], memo[3], memo[4] = calculer()
	end
	return memo[1], memo[2], memo[3], memo[4]
end
function calculer()
	local debut = GetGlobalFloat("iker_trou", 0)
	if debut == 0 or not IKER_SCENE then return nil end
	local t = CurTime() - debut
	if t < 0 then return nil end
	local c = IKER_SCENE()
	if not c then return nil end
	-- naît, grossit, enfle, puis engloutit tout d'un coup
	local r = 130 * lisse(t / 3) + 270 * lisse((t - 4) / 14) + 450 * lisse((t - 18) / 9)
	local fin = math.Clamp((t - 28) / 4, 0, 1)
	r = r + 9000 * fin * fin * fin
	return t, r, c.origine + PLACE, c
end

-- une chose posée en p est happée à un instant qui dépend de sa distance : 0 (en place) à 1 (avalée)
local function prise(t, p, centre, graine)
	local d = p:Distance(centre)
	local depart = 5 + math.min(d, PORTEE) / PORTEE * 14 + (graine % 1) * 2
	return math.Clamp((t - depart) / 6, 0, 1)
end

-- chemin en spirale vers le centre, de plus en plus vite
local function spirale(p, centre, k)
	local v = p - centre
	local a = k * k * 5.5
	local ca, sa = math.cos(a), math.sin(a)
	local reste = 1 - k * k * k
	return centre + Vector(v.x * ca - v.y * sa, v.x * sa + v.y * ca, v.z * (1 - k) + math.sin(k * math.pi) * 260) * reste
end

-- ce qui flotte (brumes, rubans, poussière, crocs de la mâchoire) : position aspirée et part qu'il en reste (0 à 1)
function IKER_TROU_AIR(p, graine)
	local t, _, centre = etat()
	if not t then return p, 1 end
	local k = prise(t, p, centre, graine)
	if k <= 0 then return p, 1 end
	return spirale(p, centre, k), 1 - k
end

-- l'abîme se prolonge jusqu'à l'horizon derrière les parois : sinon son bord dessine le carré de la zone.
-- Appelé dans le passage « lointain » (miniature autour de l'oeil), sans écrire la profondeur.
function IKER_TROU_LOIN(c, oeil, echelle)
	local t = etat()
	if not t or t <= 5 then return end
	local z, d = c.origine.z + 6, 60000
	local function q(x, y) return oeil + (Vector(oeil.x + x, oeil.y + y, z) - oeil) * echelle end
	render.SetColorMaterial()
	render.DrawQuad(q(-d, d), q(d, d), q(d, -d), q(-d, -d), Color(1, 0, 3, 255))
end

-- une chose posée par matrice (loup, etc.) : la matrice aspirée, ou false si elle est avalée
function IKER_TROU_MATRICE(matrice, graine)
	local p = matrice:GetTranslation()
	local ou, reste = IKER_TROU_AIR(p, graine)
	if reste >= 1 then return matrice end
	if reste <= 0 then return false end
	local m = Matrix()
	m:Translate(ou)
	m:Scale(Vector(reste, reste, reste))
	m:Translate(-p)
	m:Mul(matrice)
	return m
end

function IKER_TROU_T()
	local t = etat()
	return t
end

-- le ciel s'éteint avant la fin : il ne reste que la sphère, son liseré et le gouffre
function IKER_TROU_NUIT()
	local t = etat()
	if not t then return 1 end
	return 1 - lisse((t - 19) / 8)
end

-- les pièces de la scène : renvoie la matrice déplacée, ou false si elles sont avalées

function IKER_TROU_PIECE(c, q, matrice)
	local t, _, centre = etat()
	if not t then return matrice end
	local p = c.origine + Vector(q.p[1], q.p[2], q.p[3])
	if q.m == "croc" then                       -- le croc résiste, ploie vers le trou, puis cède
		local k = math.Clamp((t - 13) / 17, 0, 1)
		if k <= 0 then return matrice end
		if k >= 1 then return false end
		local vers = centre - p
		local plie = Matrix()
		plie:Translate(p + vers * (k ^ 4) + Vector(math.sin(t * 31), math.cos(t * 27), 0) * (14 * k))
		local axe = Vector(0, 0, 1):Cross(vers):GetNormalized()
		local tourne = Angle(0, 0, 0)
		tourne:RotateAroundAxis(axe, 75 * k * k)
		plie:Rotate(tourne)
		plie:Rotate(Angle(q.i, q.a, 0))
		local e = 1 - k ^ 3
		plie:Scale(Vector(q.e[1] * e * (1 - 0.35 * k), q.e[2] * e * (1 - 0.35 * k), q.e[3] * e * (1 + 0.5 * k)))
		return plie
	end
	local k = prise(t, p, centre, q.p[1] * 0.013)
	if k <= 0 then return matrice end
	if k >= 1 then return false end
	local m = Matrix()
	m:Translate(spirale(p, centre, k))
	m:Rotate(Angle(q.i + k * k * 200, q.a + k * 340, k * k * 120))
	local e = 1 - k * k
	m:Scale(Vector(q.e[1] * e, q.e[2] * e, q.e[3] * e * (1 + k)))     -- étiré en tombant
	return m
end

-- une plaque de sol ou de paroi : nil = en place, false = avalée, sinon sa matrice (dans le repère de la scène).
-- Avant de partir elle tressaute ; puis elle se soulève, bascule et tombe en spirale dans la sphère.
local sin, cos, max, min = math.sin, math.cos, math.max, math.min
local ou, bascule, retour, angle = Vector(), Vector(), Vector(), Angle()
function IKER_TROU_PLAQUE(e, origine, voit)
	local t, _, centre = etat()
	if not t then return nil end
	if e.t_base ~= origine then
		local p = origine + e.centre
		e.t_base, e.t_graine = origine, e.centre.x * 0.0137 + e.centre.y * 0.0071
		e.t_v = p - (origine + PLACE)
		e.t_depart = 5 + min(e.t_v:Length(), PORTEE) / PORTEE * 14 + (e.t_graine % 1) * 2
		e.t_mat = Matrix()
	end
	local depart = e.t_depart
	local k = (t - depart) / 6
	if k >= 1 then return false end
	if t <= depart - 3 then return nil end
	local tremble = min((t - depart + 3) / 3, 1)
	k = max(0, k)
	local graine, v = e.t_graine, e.t_v
	local a, reste = k * k * 5.5, 1 - k * k * k
	local ca, sa = cos(a), sin(a)
	ou.x = centre.x + (v.x * ca - v.y * sa) * reste
	ou.y = centre.y + (v.x * sa + v.y * ca) * reste
	ou.z = centre.z + (v.z * (1 - k) + sin(k * math.pi) * 260) * reste + sin(t * 29 + graine * 9) * 9 * tremble * (1 - k) + 45 * tremble
	if voit and not voit(ou, e.rayon) then return false end
	local ech = 1 - k * k
	if k > 0 then ech = ech * min(1, max(0, (ou:Distance(EyePos()) - 250) / 1100)) end   -- jamais un pan devant les yeux
	if ech <= 0.01 then return false end
	local m = e.t_mat
	m:Identity()
	bascule.x, bascule.y, bascule.z = ou.x - origine.x, ou.y - origine.y, ou.z - origine.z
	m:Translate(bascule)
	local sens = (graine % 2) < 1 and 1 or -1
	angle.p, angle.y, angle.r = sens * (3 * tremble + k * k * 150), sens * k * k * 220, 4 * tremble * sin(graine * 5) + k * k * 90
	m:Rotate(angle)
	bascule.x, bascule.y, bascule.z = ech, ech, ech * (1 + k * 0.6)
	m:Scale(bascule)
	retour.x, retour.y, retour.z = -e.centre.x, -e.centre.y, -e.centre.z
	m:Translate(retour)
	return m
end

-- sous le sol arraché : l'abîme, au lieu de l'herbe de la map
local function abime(c)
	render.SetColorMaterial()
	local x, y, z = (c.maxs.x - c.mins.x) / 2, (c.maxs.y - c.mins.y) / 2, c.origine.z + 6
	local o = Vector((c.mins.x + c.maxs.x) / 2, (c.mins.y + c.maxs.y) / 2, z)
	render.DrawQuad(o + Vector(-x, y, 0), o + Vector(x, y, 0), o + Vector(x, -y, 0), o + Vector(-x, -y, 0), Color(1, 0, 3, 255))
end

local function additif(nom)
	return CreateMaterial(nom, "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1,
		["$vertexalpha"] = 1, ["$additive"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
end
local braises = { additif("iker_trou_bras1"), additif("iker_trou_bras2") }
local filets = { additif("iker_trou_filet1"), additif("iker_trou_filet2"), additif("iker_trou_filet3") }
local BRAS, PIECES = 9, 48

local function sommet(p, r, v, b, a)
	mesh.Position(p)
	mesh.Color(r, v, b, a)
	mesh.AdvanceVertex()
end

-- chaque bras : une coulée en deux moitiés, vive au milieu et nulle aux bords, pour une lueur et non un ruban
local function point_bras(b, i, bord)
	local k = i / PIECES                                         -- 0 au coeur, 1 au large
	local depart = b / BRAS * 6.283 + (b % 3) * 0.23
	local a = depart + (1 - k) ^ 2 * 5.5 + 0.12 * math.sin(k * 23 + b * 4) + 0.05 * math.sin(k * 61 + b)
	local d = 60 + k * 4200
	local large = (40 + 520 * k * (1 - k)) * (0.7 + 0.3 * math.sin(k * 37 + b * 2)) * bord / d
	local pouls = 0.25 + 0.75 * math.max(0, math.sin(k * 17 + b * 1.7)) ^ 2
	sommet(Vector(math.cos(a + large) * d, math.sin(a + large) * d, 0), 210, 30 + 90 * (1 - k) ^ 4, 40 + 150 * k,
		bord == 0 and 210 * pouls * (1 - k) ^ 0.7 or 0)
end

local m_bras, m_filets
local function cuire()
	m_bras = Mesh()
	mesh.Begin(m_bras, MATERIAL_QUADS, BRAS * PIECES * 2)
	for b = 1, BRAS do
		for i = 0, PIECES - 1 do
			for _, bord in ipairs({ -1, 1 }) do
				point_bras(b, i, bord) point_bras(b, i + 1, bord) point_bras(b, i + 1, 0) point_bras(b, i, 0)
			end
		end
	end
	mesh.End()
	-- filets de poussière : des traits courts pointés vers le centre, sur une coquille de rayon 1
	m_filets = Mesh()
	local N = 240
	mesh.Begin(m_filets, MATERIAL_QUADS, N)
	for i = 1, N do
		local z = util.SharedRandom("iker_filet_z", -0.35, 0.75, i)
		local a = util.SharedRandom("iker_filet_a", 0, 6.283, i)
		local dir = Vector(math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)
		local d = util.SharedRandom("iker_filet_d", 0.55, 1, i)
		local long = util.SharedRandom("iker_filet_l", 0.08, 0.22, i)
		local travers = dir:Cross(Vector(math.sin(i), math.cos(i), 0.4)):GetNormalized() * 0.0009
		sommet(dir * d + travers, 150, 140, 200, 130)
		sommet(dir * d - travers, 150, 140, 200, 130)
		sommet(dir * (d + long) - travers * 0.2, 120, 120, 160, 0)
		sommet(dir * (d + long) + travers * 0.2, 120, 120, 160, 0)
	end
	mesh.End()
end

local mat_tour = Matrix()
local function placer(o, lacet, echelle)
	mat_tour:Identity()
	mat_tour:Translate(o)
	mat_tour:Rotate(Angle(0, lacet, 0))
	mat_tour:Scale(Vector(echelle, echelle, echelle))
	return mat_tour
end

local function tourbillon(centre, z, t)
	if t <= 7 then return end
	if not m_bras then cuire() end
	local force = lisse((t - 7) / 8)
	local tourne = math.deg(t * 0.35 + (t / 14) ^ 3)
	for n = 1, 2 do                    -- deux nappes à des vitesses différentes : la lumière court et se croise
		local f = force * (n == 1 and 2.4 or 1.3) * (0.8 + 0.2 * math.sin(t * 6 + n * 2))
		braises[n]:SetVector("$color2", Vector(f, f, f))
		render.SetMaterial(braises[n])
		cam.PushModelMatrix(placer(Vector(centre.x, centre.y, z + 2 + n), tourne * (n == 1 and 1 or 1.6), n == 1 and 1 or 0.8))
		m_bras:Draw()
		cam.PopModelMatrix()
	end
end

-- la poussière file vers la sphère, de plus en plus vite
local function aspiration(centre, r, t)
	if t <= 2 then return end
	if not m_filets then cuire() end
	local force = lisse((t - 2) / 8)
	local avance = t * 0.5 + (t / 17) ^ 3
	for n = 1, 3 do
		local p = (avance + n / 3) % 1
		local echelle = r + 1400 * (1 - p * p)
		local f = force * math.sin(math.pi * p)
		filets[n]:SetVector("$color2", Vector(f, f, f))
		render.SetMaterial(filets[n])
		cam.PushModelMatrix(placer(centre, n * 120 + p * 70 + t * 9, echelle))
		m_filets:Draw()
		cam.PopModelMatrix()
	end
end

-- le ciel est aspiré lui aussi : lu par zz_iker_lune_cl.lua (instant, centre de la sphère)
function IKER_TROU_CIEL()
	local t, _, centre = etat()
	if not t then return nil end
	return t, centre
end

-- bande sonore synthétisée (compo/sons_trou.py, pas de musique), lue en fichier local pour pouvoir la caler :
-- un joueur qui arrive en cours de route entend le bon moment
local pistes, voulu = {}, {}
local function arreter(nom)
	voulu[nom] = nil
	if IsValid(pistes[nom]) then pistes[nom]:Stop() end
	pistes[nom] = nil
end
local function jouer(nom, instant)
	if voulu[nom] then
		if IsValid(pistes[nom]) then pistes[nom]:SetVolume(GetConVar("volume"):GetFloat()) end
		return
	end
	voulu[nom] = true
	local depart = RealTime()
	sound.PlayFile("sound/iker/" .. nom .. ".wav", "noplay noblock", function(canal, code, err)
		if not IsValid(canal) then print("[iker_trou] son illisible : " .. nom .. " " .. tostring(err)) return end
		if not voulu[nom] then canal:Stop() return end
		pistes[nom] = canal
		canal:SetVolume(GetConVar("volume"):GetFloat())
		canal:SetTime(instant + RealTime() - depart)
		canal:Play()
		print("[iker_trou] son lancé : " .. nom)
	end)
end
local avale = false                       -- tenu à jour par le dessin, plus bas
hook.Add("Think", "iker_trou_sons", function()
	local t, _, _, c = etat()
	if not t or IKER_GROTTE_ACTIVE or not LocalPlayer():EyePos():WithinAABox(c.mins, c.maxs) then
		arreter("trou_monte") arreter("trou_impact")
	elseif avale then
		arreter("trou_monte") jouer("trou_impact", 0)
	elseif t < 34 then
		arreter("trou_impact") jouer("trou_monte", t)
	end
end)

-- blocs arrachés au sol
local blocs, bloc
local function debris()
	if blocs then return blocs end
	local points = { Vector(1.2, 0.2, 0.1), Vector(-0.7, 0.3, 0.2), Vector(0.2, 0.8, -0.2), Vector(0.3, -0.5, 0.1), Vector(-0.2, 0.1, 0.45), Vector(0.1, -0.2, -0.3) }
	local faces = { { 1, 3, 5 }, { 3, 2, 5 }, { 2, 4, 5 }, { 4, 1, 5 }, { 3, 1, 6 }, { 2, 3, 6 }, { 4, 2, 6 }, { 1, 4, 6 } }
	bloc = Mesh()
	mesh.Begin(bloc, MATERIAL_TRIANGLES, #faces)
	for _, f in ipairs(faces) do
		local n = (points[f[2]] - points[f[1]]):Cross(points[f[3]] - points[f[1]]):GetNormalized()
		local c = math.Clamp(135 + 100 * n.z, 60, 240)
		for _, i in ipairs(f) do
			local p = points[i]
			mesh.Position(p)
			mesh.TexCoord(0, (p.x + p.z) * 0.4, (p.y - p.z) * 0.4)
			mesh.Color(c, c, math.min(255, c + 18), 255)
			mesh.AdvanceVertex()
		end
	end
	mesh.End()
	blocs = {}
	for i = 1, 260 do
		local a, d = util.SharedRandom("iker_trou_a", 0, 6.283, i), 200 + 2300 * math.sqrt(util.SharedRandom("iker_trou_d", 0, 1, i))
		blocs[i] = { x = math.cos(a) * d, y = math.sin(a) * d, e = 28 + 110 * util.SharedRandom("iker_trou_e", 0, 1, i) ^ 3, g = i * 0.618 }
	end
	return blocs
end

local m = Matrix()
-- appelé par la scène après son ciel : deux hooks séparés passaient dans un ordre non garanti
hook.Remove("PostDrawOpaqueRenderables", "iker_trou")
function IKER_TROU_APRES(prof, ciel)
	if prof or ciel or IKER_GROTTE_ACTIVE then return end
	local t, r, centre, c = etat()
	if not t or not EyePos():WithinAABox(c.mins, c.maxs) or EyePos():Distance(centre) < r then return end
	local coupe = render.EnableClipping(true)
	local plans = { { Vector(1, 0, 0), c.mins.x }, { Vector(-1, 0, 0), -c.maxs.x }, { Vector(0, 1, 0), c.mins.y },
		{ Vector(0, -1, 0), -c.maxs.y }, { Vector(0, 0, -1), -c.maxs.z } }
	for _, pl in ipairs(plans) do render.PushCustomClipPlane(pl[1], pl[2]) end
	if t > 5 then
		abime(c)
		tourbillon(centre, c.origine.z + 6, t)
	end
	aspiration(centre, r, t)
	local liste = debris()
	local oeil, regard = EyePos(), EyeAngles():Forward()
	render.SetMaterial(IKER_MAT_ROCHE())
	for _, b in ipairs(liste) do
		local p = Vector(centre.x + b.x, centre.y + b.y, c.origine.z + 420)
		local k = prise(t, p, centre, b.g)
		local ou = k > 0 and k < 1 and spirale(p, centre, k)
		if ou and (ou - oeil):Dot(regard) > 0 then
			m:Identity()
			m:Translate(ou)
			m:Rotate(Angle(t * 90 + b.g * 100, b.g * 57 + k * 300, t * 40))
			local e = b.e * math.min(1, k * 6) * (1 - k * k * 0.8)
			m:Scale(Vector(e, e, e))
			cam.PushModelMatrix(m)
			bloc:Draw()
			cam.PopModelMatrix()
		end
	end
	for _ = 1, #plans do render.PopCustomClipPlane() end
	render.EnableClipping(coupe)
end

-- la lumière tordue : l'image déjà dessinée est relue décalée, d'autant plus qu'on frôle la sphère
local lentille = CreateMaterial("iker_trou_lentille", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1, ["$ignorez"] = 1 })
local lueur = CreateMaterial("iker_trou_lueur", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1, ["$additive"] = 1 })
local ANNEAUX, SECTEURS = { 1.0, 1.12, 1.3, 1.55, 1.9, 2.4, 3.0 }, 48

local function tordre(centre, r)
	render.UpdateScreenEffectTexture()
	lentille:SetTexture("$basetexture", render.GetScreenEffectTexture())
	local vers = (centre - EyePos()):GetNormalized()
	local droite = vers:Cross(Vector(0, 0, 1)):GetNormalized()
	local haut = droite:Cross(vers)
	local o = centre:ToScreen()
	local rayon = math.abs((centre + droite * r):ToScreen().x - o.x)
	local pts = {}
	for i, k in ipairs(ANNEAUX) do
		pts[i] = {}
		for j = 0, SECTEURS do
			local a = j / SECTEURS * math.pi * 2
			local p = centre + (droite * math.cos(a) + haut * math.sin(a)) * (r * k)
			local s = p:ToScreen()
			local dx, dy = s.x - o.x, s.y - o.y
			local d = math.max(1, math.sqrt(dx * dx + dy * dy))
			local force = (1 - (k - 1) / 2) ^ 2
			local lu = d - rayon * rayon / d * 0.95 * force                -- près du bord, on lit de l'autre côté
			pts[i][j] = { p = p, u = (o.x + dx / d * lu) / ScrW(), v = (o.y + dy / d * lu) / ScrH(), a = i == #ANNEAUX and 0 or 255 }
		end
	end
	render.SetMaterial(lentille)
	mesh.Begin(MATERIAL_QUADS, (#ANNEAUX - 1) * SECTEURS)
	for i = 1, #ANNEAUX - 1 do
		for j = 0, SECTEURS - 1 do
			for _, q in ipairs({ pts[i][j], pts[i][j + 1], pts[i + 1][j + 1], pts[i + 1][j] }) do
				mesh.Position(q.p)
				mesh.TexCoord(0, q.u, q.v)
				mesh.Color(255, 255, 255, q.a)
				mesh.AdvanceVertex()
			end
		end
	end
	mesh.End()
	return droite, haut
end

-- liseré brûlant au bord de la sphère
local function lisere(centre, r, droite, haut, t)
	render.SetMaterial(lueur)
	local bandes = { { 0.995, 0 }, { 1.025, 230 }, { 1.07, 70 }, { 1.25, 0 } }
	mesh.Begin(MATERIAL_QUADS, (#bandes - 1) * SECTEURS)
	for i = 1, #bandes - 1 do
		for j = 0, SECTEURS - 1 do
			for _, q in ipairs({ { i, j }, { i, j + 1 }, { i + 1, j + 1 }, { i + 1, j } }) do
				local b, a = bandes[q[1]], q[2] / SECTEURS * math.pi * 2
				local feu = 0.55 + 0.45 * math.sin(a * 3 + t * 2.1) * math.sin(a * 7 - t * 3.3)
				mesh.Position(centre + (droite * math.cos(a) + haut * math.sin(a)) * (r * b[1]))
				mesh.Color(225, 215, 255, b[2] * feu)
				mesh.AdvanceVertex()
			end
		end
	end
	mesh.End()
end

-- dedans : le blanc, et lui. Une ombre blanche cernée de noir, qui sourit : une forme humaine, sans visage de personnage.
local function ombre_au_sol(p)
	render.SetColorMaterial()
	for i = 1, 5 do
		render.DrawQuadEasy(p + Vector(0, 0, 0.4 + i * 0.05), Vector(0, 0, 1), 90 - i * 13, 90 - i * 13, Color(60, 60, 70, 22), 0)
	end
end

local CORPS_MDL = "models/player/group01/male_07.mdl"   -- sa forme seule : blanc uni, on ne reconnaît personne
local CONTOUR = 0.9                        -- épaisseur du trait noir (unités à la distance où il se tient)
local plat = CreateMaterial("iker_frere_plat", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$model"] = "1" })
local frere

local function ombre_du_frere()
	if IsValid(frere) then return frere end
	frere = ClientsideModel(CORPS_MDL, RENDERGROUP_OPAQUE)
	if not IsValid(frere) then return end
	frere:SetNoDraw(true)
	frere:SetSequence(frere:LookupSequence("idle_all_01"))
	local tete = frere:LookupBone("ValveBiped.Bip01_Head1")
	if tete then frere:ManipulateBoneAngles(tete, Angle(0, 0, 9)) end   -- la tête un peu penchée, douce
	return frere
end

local function silhouette(m, p, clarte)
	m:SetPos(p)
	m:SetupBones()
	render.SetColorModulation(clarte, clarte, clarte)
	m:DrawModel()
end

-- un arc fin posé sur le visage, face à celui qui regarde
local function trait(centre, droite, haut, large, creux)
	render.StartBeam(13)
	for i = 0, 12 do
		local x = i / 12 * 2 - 1
		render.AddBeam(centre + droite * (x * large) + haut * (creux * x * x), 0.22 * (1 - 0.7 * x * x), 0, Color(20, 20, 26))
	end
	render.EndBeam()
end

local function sourire(m, regard)
	local tete = m:LookupBone("ValveBiped.Bip01_Head1")
	if not tete then return end
	local os = m:GetBonePosition(tete)
	local face = regard - os
	face.z = 0
	face:Normalize()
	local droite, haut = face:Angle():Right(), Vector(0, 0, 1)
	local centre = os + face * 5
	render.SetColorMaterial()
	cam.IgnoreZ(true)
	trait(centre + haut * 1.1, droite, haut, 1.5, 0.55)
	cam.IgnoreZ(false)
end

local function dessiner_frere(p, regard)
	local m = ombre_du_frere()
	if not m then return end
	p = p + Vector(0, 0, 1.5 + math.sin(CurTime() * 1.3) * 1.2)           -- il flotte à peine
	local vers = regard - p
	m:SetAngles(Angle(0, vers:Angle().y, 0))
	local droite, haut = EyeAngles():Right(), EyeAngles():Up()
	render.SuppressEngineLighting(true)
	render.MaterialOverride(plat)
	for i = 0, 15 do                       -- le contour : la forme en noir, décalée tout autour
		local a = i / 16 * math.pi * 2
		silhouette(m, p + (droite * math.cos(a) + haut * math.sin(a)) * CONTOUR, 0.05)
	end
	render.ClearDepth()
	silhouette(m, p, 1)
	render.SetColorModulation(1, 1, 1)
	render.MaterialOverride()
	render.SuppressEngineLighting(false)
	sourire(m, regard)
end

local devant                               -- où il se tient : face au joueur au moment où le blanc le prend
local function interieur(c, blanc)
	local moi = LocalPlayer()
	if blanc < 1 then
		cam.Start2D()
		surface.SetDrawColor(255, 255, 255, 255 * blanc)
		surface.DrawRect(0, 0, ScrW(), ScrH())
		cam.End2D()
		return
	end
	render.Clear(232, 232, 236, 255, true, true)
	local p = moi:GetPos() * 1
	p.x, p.y = devant.x, devant.y
	ombre_au_sol(p)
	dessiner_frere(p, moi:EyePos())
end

-- le blanc efface tout, vous compris : on redessine votre arme (1re personne) ou votre personnage (3e personne)
local function soi(moi)
	local arme = moi:GetActiveWeapon()
	if moi:ShouldDrawLocalPlayer() then
		ombre_au_sol(moi:GetPos())
		moi:DrawModel()
		if IsValid(arme) then arme:DrawModel() end
		return
	end
	local vm, mains = moi:GetViewModel(), moi:GetHands()
	if not IsValid(vm) or not IsValid(arme) then return end
	cam.Start3D(EyePos(), EyeAngles(), arme.ViewModelFOV or GetConVar("viewmodel_fov"):GetFloat())
	cam.IgnoreZ(true)
	vm:DrawModel()
	if IsValid(mains) then mains:DrawModel() end
	cam.IgnoreZ(false)
	cam.End3D()
end

local entre                                -- instant où le joueur a été avalé
-- après tout le décor transparent (voiles de sable, braises) : sinon ils se dessinent par-dessus la sphère et le blanc
hook.Add("PreDrawEffects", "iker_trou", function()
	if IKER_GROTTE_ACTIVE then return end
	local t, r, centre, c = etat()
	local pose = LocalPlayer():GetNW2Bool("iker_blanc")
	if not t or not (pose or EyePos():WithinAABox(c.mins, c.maxs)) then entre, avale = nil, false return end
	avale = pose or EyePos():Distance(centre) < r + 12
	if avale then
		if not entre then
			entre = CurTime()
			devant = LocalPlayer():GetPos() + Angle(0, LocalPlayer():EyeAngles().y, 0):Forward() * 130
			RunConsoleCommand("stopsound")               -- le silence
		end
		local k = math.Clamp((CurTime() - entre) / 1.2, 0, 1)
		interieur(c, k)
		if k >= 1 then soi(LocalPlayer()) end
		return
	end
	entre = nil
	if r < 1 then return end
	local droite, haut = tordre(centre, r)
	render.SetColorMaterial()
	render.DrawSphere(centre, r, 48, 48, Color(0, 0, 0, 255))
	lisere(centre, r, droite, haut, t)
end)

-- la vue traîne, de plus en plus, en battant avec le coeur (le flou maison relisait l'écran : voiles gris par moments)
local function tirer(t)
	local k = lisse((t - 8) / 20)
	if k <= 0 then return end
	local bat = math.max(0, math.sin(t * (4 + 6 * k))) ^ 6
	DrawMotionBlur(1 - (0.6 + 0.15 * bat) * k, 0.95 * k, 0)
end
local function eclair(t)
	local a = t < 0.7 and 190 * (1 - t / 0.7) or 0
	if a <= 0 then return end
	cam.Start2D()
	surface.SetDrawColor(235, 230, 255, a)
	surface.DrawRect(0, 0, ScrW(), ScrH())
	cam.End2D()
end

-- le monde se vide de ses couleurs à mesure que la sphère enfle
hook.Add("RenderScreenspaceEffects", "iker_trou", function()
	local t, r, centre, c = etat()
	if not t or IKER_GROTTE_ACTIVE or entre or not EyePos():WithinAABox(c.mins, c.maxs) then return end
	eclair(t)
	tirer(t)
	local k = lisse((t - 6) / 20)
	if k <= 0 then return end
	DrawColorModify({ ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0, ["$pp_colour_brightness"] = -0.02 * k,
		["$pp_colour_contrast"] = 1 + 0.1 * k, ["$pp_colour_colour"] = 1 - 0.75 * k, ["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0 })
	if t < 28 then util.ScreenShake(EyePos(), 9 * k * k + 1.5 * k + (t > 27 and (t - 27) * 4 or 0), 14, 0.1, 100) end
end)

concommand.Add("iker_trou_profil", function()
	local cumul, images, garde = {}, 0, {}
	local function chrono(nom, f)
		return function(...)
			local d = SysTime()
			local a, b = f(...)
			cumul[nom] = (cumul[nom] or 0) + SysTime() - d
			return a, b
		end
	end
	for _, nom in ipairs({ "IKER_TROU_PLAQUE", "IKER_TROU_PIECE", "IKER_TROU_APRES", "IKER_TROU_AIR" }) do
		garde[nom] = _G[nom]
		_G[nom] = chrono(nom, _G[nom])
	end
	local debut = SysTime()
	hook.Add("PostRender", "iker_trou_profil", function()
		images = images + 1
		if SysTime() - debut < 4 then return end
		hook.Remove("PostRender", "iker_trou_profil")
		for nom, f in pairs(garde) do _G[nom] = f end
		local lignes = { string.format("%.0f images/s", images / (SysTime() - debut)) }
		for nom, s in pairs(cumul) do lignes[#lignes + 1] = string.format("%s %.2f ms par image", nom, s / images * 1000) end
		file.Write("iker_trou_profil.txt", table.concat(lignes, "\n"))
	end)
end)
