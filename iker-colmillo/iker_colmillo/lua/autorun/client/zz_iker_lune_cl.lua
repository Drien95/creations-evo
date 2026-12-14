-- Le loup divin du ciel (plus de lune) : un vide en forme de tête qui casse l'espace, parmi étoiles et nébuleuses.
-- Les failles palpitent, un éclair montre la face un instant, et les deux yeux suivent celui qui regarde.
-- Dessiné dans le ciel, donc tout passe devant. Calques : compo/loup_ciel.py ; globe, iris, pupille : compo/lune.py.
-- Convar iker_lune 0 : ciel nu.
local voulue = CreateClientConVar("iker_lune", "1", false, false)
local AZ, EL = math.rad(90), math.rad(24)             -- derrière le croc, qui lui tombe entre les deux yeux
local DIST = 2900                                      -- juste devant le dôme du ciel (rayon 3000)
local UNITE = DIST * math.tan(math.rad(9.5))
local DEMI = 6                                         -- demi-côté des calques, comme dans loup_ciel.py
local YEUX_X, YEUX_Y = 1.55, 0.2
local FORWARD = Vector(math.cos(EL) * math.cos(AZ), math.cos(EL) * math.sin(AZ), math.sin(EL))
local DROITE = Vector(math.sin(AZ), -math.cos(AZ), 0)  -- vers la droite de celui qui regarde
local HAUT = DROITE:Cross(FORWARD)
local CENTRE = FORWARD * DIST

local function matiere(nom, image)
	local m = CreateMaterial(nom, "UnlitGeneric", { ["$basetexture"] = "vgui/white",
		["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1, ["$ignorez"] = 1 })
	if image then
		m:SetTexture("$basetexture", Material(IKER_IMAGE(image), "smooth mips"):GetTexture("$basetexture"))
	end
	return m
end

local mats
-- pause : rend la main entre deux images (dix PNG chargés d'un bloc gelaient le jeu une demi-seconde)
local function matieres(pause)
	if mats then return mats end
	if not IKER_IMAGE then return nil end
	local lus = {}
	for cle, image in pairs({ nebuleuse = "iker_ciel_nebuleuse", vide = "iker_loup_vide", lueur = "iker_loup_lueur",
		failles = "iker_loup_failles", eclair = "iker_loup_eclair", pupille = "iker_lune_pupille",
		globe = "iker_peur_globe", anneau = "iker_peur_iris", lueur_oeil = "iker_peur_lueur", filets = "iker_peur_filets" }) do
		lus[cle] = matiere("iker_ciel_" .. cle, image .. ".png")
		if pause then pause() end
	end
	mats = lus
	return mats
end
IKER_LUNE_CHARGER = matieres

-- point du plan du loup : x vers la droite, y vers le haut, en unités de tête
-- quand le trou noir s'ouvre, la tête entière est tordue en vrille vers lui
local aspire = { k = 0, x = 0, y = 0 }
local function p3(x, y)
	local k = aspire.k
	if k > 0 then
		local dx, dy = x - aspire.x, y - aspire.y
		local a = k * k * (7 - math.min(6, math.sqrt(dx * dx + dy * dy)))
		local ca, sa, r = math.cos(a), math.sin(a), 1 - k * k * k
		x, y = aspire.x + (dx * ca - dy * sa) * r, aspire.y + (dx * sa + dy * ca) * r
	end
	return CENTRE + DROITE * (x * UNITE) + HAUT * (y * UNITE)
end

local function sommet(x, y, u, v, c, alpha)
	mesh.Position(p3(x, y))
	mesh.TexCoord(0, u, v)
	mesh.Color(c, c, c, alpha)
	mesh.AdvanceVertex()
end

local function carre(mat, cx, cy, demi, c, alpha)
	render.SetMaterial(mat)
	mesh.Begin(MATERIAL_QUADS, 1)
	sommet(cx - demi, cy + demi, 0, 0, c, alpha)
	sommet(cx + demi, cy + demi, 1, 0, c, alpha)
	sommet(cx + demi, cy - demi, 1, 1, c, alpha)
	sommet(cx - demi, cy - demi, 0, 1, c, alpha)
	mesh.End()
end

-- étoiles : trois essaims qui scintillent chacun à son pas, sur tout le dôme
local essaims
local function etoiles(t)
	if not essaims then
		essaims = {}
		local n = 0
		local function hasard() n = n + 1 return util.SharedRandom("iker_etoile", 0, 1, n) end
		for g = 1, 3 do
			local m = Mesh()
			mesh.Begin(m, MATERIAL_QUADS, 700)
			for _ = 1, 700 do
				local a, haut = hasard() * math.pi * 2, math.asin(hasard() * 1.05 - 0.05)
				local d = Vector(math.cos(haut) * math.cos(a), math.cos(haut) * math.sin(a), math.sin(haut))
				local d1 = d:Cross(Vector(0, 0, 1)):GetNormalized()
				local d2 = d1:Cross(d)
				local taille = 2 + 7 * hasard() ^ 4
				local teinte = hasard()
				local r, v, b, al = 180 + 75 * teinte, 195 + 40 * teinte, 255 - 40 * teinte, 90 + 165 * hasard() ^ 2
				for _, q in ipairs({ { -1, 0 }, { 0, 1 }, { 1, 0 }, { 0, -1 } }) do
					mesh.Position(d * 2960 + d1 * (q[1] * taille) + d2 * (q[2] * taille))
					mesh.Color(r, v, b, al)
					mesh.AdvanceVertex()
				end
			end
			mesh.End()
			essaims[g] = { m = m, mat = matiere("iker_ciel_etoiles" .. g) }
		end
	end
	for g, e in ipairs(essaims) do
		e.mat:SetFloat("$alpha", 0.7 + 0.3 * math.sin(t * (0.9 + g * 0.55) + g * 2.1))
		render.SetMaterial(e.mat)
		e.m:Draw()
	end
end

-- éclair commun à tous (heure du serveur) : deux battements puis une braise qui s'éteint
local function eclair()
	local t = CurTime()
	local n = math.floor(t / 11)
	local k = t - n * 11 - util.SharedRandom("iker_eclair", 0, 7, n % 100000)
	if k < 0 then return 0 end
	if k < 0.09 then return 1 end
	if k < 0.19 then return 0.1 end
	if k < 1.1 then return (1 - (k - 0.19) / 0.91) ^ 2 end
	return 0
end

-- yeux : u compte depuis le centre vers le coin EXTÉRIEUR, qui remonte (le coin intérieur plonge vers le mufle)
local LARGE = 0.82
local function amande(u, ouvert)
	local k = math.Clamp(u / LARGE, -1, 1)
	local forme = (1 - k * k) ^ 0.8
	local axe = 0.34 * k
	return axe + (0.36 - 0.17 * math.max(0, -k)) * forme * ouvert, axe - 0.27 * forme * ouvert
end

-- image rectangulaire de centre (ix, iy) découpée à la forme de l'oeil : rien ne dépasse, aucun masque autour
local PAS = 24
local function dans_oeil(mat, s, ouvert, ix, iy, demi_x, demi_y, c, alpha)
	local cx = s * YEUX_X
	local x0 = math.max(ix - demi_x, cx - LARGE)
	local x1 = math.min(ix + demi_x, cx + LARGE)
	local function point(x, y) sommet(x, y, 0.5 + (x - ix) / (2 * demi_x), 0.5 - (y - iy) / (2 * demi_y), c, alpha) end
	local function bornes(x)
		local haut, bas = amande(s * (x - cx), ouvert)
		haut, bas = math.min(YEUX_Y + haut, iy + demi_y), math.max(YEUX_Y + bas, iy - demi_y)
		return math.max(haut, bas), bas
	end
	render.SetMaterial(mat)
	mesh.Begin(MATERIAL_QUADS, PAS)
	for i = 0, PAS - 1 do
		local a, b = Lerp(i / PAS, x0, x1), Lerp((i + 1) / PAS, x0, x1)
		local ha, ba = bornes(a)
		local hb, bb = bornes(b)
		point(a, ha) point(b, hb) point(b, bb) point(a, ba)
	end
	mesh.End()
end

local regard = { x = 0, y = 0, cligne = 4, fente = 0.5, temps = 0 }
-- Le loup fixe CELUI QUI REGARDE (sans cible, ou si l'on est la cible) : la tête est dessinée autour de la caméra, donc
-- des iris centrés dans chaque oeil, un peu rentrés vers le mufle, pointent exactement sur lui, sans retard ni écart.
-- Les autres (iker_regard sur quelqu'un) voient les yeux se tourner vers la cible.
local CONVERGE, CENTRE_OEIL = 0.07, 0.03            -- iris vers le mufle ; milieu de la fente, un peu au-dessus de YEUX_Y
local function cible()
	local sid = GetGlobalString("iker_regard", "")
	if sid == "" then return nil end
	for _, p in ipairs(player.GetAll()) do
		if p:SteamID64() == sid then return p end
	end
end
local function suivre(t)
	if t == regard.temps then return end
	local dt = math.min(t - regard.temps, 0.1)
	regard.temps = t
	local c, vx, vy = cible(), 0, 0
	local autre = IsValid(c) and c ~= LocalPlayer()
	if autre then
		local vers = c:WorldSpaceCenter() - EyePos()
		vx = math.Clamp(vers:Dot(DROITE) / 900, -0.26, 0.26)
		vy = math.Clamp(vers:Dot(HAUT) / 2500, -0.08, 0.05)
	end
	local k = math.min(1, dt * 3)                                    -- il tourne lentement, sans à-coups
	if not autre then k = 1 end                                       -- sur soi : aucun retard
	regard.x, regard.y, regard.autre = regard.x + (vx - regard.x) * k, regard.y + (vy - regard.y) * k, autre
	local serre = (IsValid(c) and c == LocalPlayer()) and 0.2 or math.Clamp((EyeAngles():Forward():Dot(FORWARD) - 0.9) / 0.09, 0, 1) * -0.4 + 0.6
	regard.fente = regard.fente + (serre - regard.fente) * math.min(1, dt * 2.5)
	if t >= regard.cligne + 0.4 then regard.cligne = t + math.Rand(9, 20) end
end

local function yeux(m, t, feu)
	local k = (t - regard.cligne) / 0.4
	local ouvert = (k > 0 and k < 1) and (1 - math.sin(k * math.pi)) or 1
	ouvert = ouvert * (0.62 + 0.05 * math.sin(t * 0.6) + 0.38 * feu)        -- deux fentes ; écarquillés à l'éclair
	ouvert = ouvert * (1 - aspire.ferme)                    -- il ferme les yeux avant que tout bascule
	if ouvert < 0.03 then return end
	local x, y = regard.x, regard.y
	-- la braise tremble, et par secousses les yeux se dédoublent
	local tremble = 0.85 + 0.15 * math.sin(t * 11) * math.sin(t * 4.3)
	local secousse = math.sin(t * 0.83) * math.sin(t * 2.9) > 0.9 and math.Rand(-0.09, 0.09) or 0
	for _, s in ipairs({ 1, -1 }) do
		local cx = s * YEUX_X
		local ix, iy = cx + x - (regard.autre and 0 or s * CONVERGE), YEUX_Y + CENTRE_OEIL + y
		carre(m.lueur_oeil, cx, YEUX_Y, 1.15, 255, math.min(255, 16 * tremble + 90 * feu))
		carre(m.filets, cx + s * 0.35, YEUX_Y + 0.75 + 0.05 * math.sin(t * 1.3 + s), 0.8, 255, 30)
		dans_oeil(m.globe, s, ouvert, ix, iy, 1.0, 0.8, 255, 255)
		dans_oeil(m.anneau, s, ouvert, ix, iy, 0.34, 0.34, 255, 90 * tremble)
		dans_oeil(m.pupille, s, ouvert, ix, iy, 0.27 * regard.fente, 0.34, 0, 255)       -- lame noire
		if secousse ~= 0 then dans_oeil(m.anneau, s, ouvert, ix + secousse, iy, 0.34, 0.34, 255, 110) end
	end
end

function IKER_LUNE()
	if not voulue:GetBool() then return end
	local m = matieres()
	if not m then return end
	local t = RealTime()
	local feu = eclair()
	suivre(t)
	local bat = 0.5 + 0.5 * math.sin(CurTime() * 2 * math.pi / 7)        -- le souffle de la mâchoire
	local grand = DEMI * (1 + 0.012 * bat)
	render.OverrideDepthEnable(true, false)
	-- le trou noir : les yeux se ferment (9 à 12 s), puis les étoiles tournent et la tête est avalée (13 à 29 s)
	local heure, trou
	if IKER_TROU_CIEL then heure, trou = IKER_TROU_CIEL() end
	aspire.k, aspire.ferme = 0, 0
	if heure then
		aspire.ferme = math.Clamp((heure - 9) / 3, 0, 1)
		aspire.k = math.Clamp((heure - 13) / 16, 0, 1)
		local vers = (trou - EyePos()):GetNormalized()
		local devant = math.max(0.35, vers:Dot(FORWARD))
		local ou = vers * (DIST / devant) - CENTRE
		aspire.x, aspire.y = math.Clamp(ou:Dot(DROITE) / UNITE, -5, 5), math.Clamp(ou:Dot(HAUT) / UNITE, -5, 3)
		local spin = Matrix()
		local angle = Angle(0, 0, 0)
		angle:RotateAroundAxis(vers, (heure / 9) ^ 3 * 9)
		spin:Rotate(angle)
		cam.PushModelMatrix(spin, true)
		etoiles(t)
		cam.PopModelMatrix()
	else
		etoiles(t)
	end
	carre(m.nebuleuse, 0, 0, DEMI * 1.25, 255, math.min(255, 40 + 14 * bat + 150 * feu))
	carre(m.vide, 0, 0, grand, 255, 255)
	carre(m.lueur, 0, 0, grand, 255, math.min(255, 8 + 12 * bat + 215 * feu))
	-- les failles n'apparaissent qu'à l'éclair
	carre(m.failles, 0, 0, grand, 255, math.min(255, 220 * feu))
	if feu > 0.02 then carre(m.eclair, 0, 0, grand, 255, 225 * feu) end
	yeux(m, t, feu)
	render.OverrideDepthEnable(false)
end
