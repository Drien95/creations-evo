-- « Le croc respire » : le croc n'est qu'une dent d'une mâchoire enterrée grande comme la plaine. Elle respire
-- (le sol et les parois se gonflent, les dents montent, le sable fume au pied), puis s'ouvre à la Libération.
-- Le serveur donne les heures (iker_machoire [0|ouvre]) : tout le monde voit le même souffle.
-- Décor dessiné seulement : les dents ne sont pas solides.
local SOUFFLE = 7.0                     -- durée d'une respiration, en secondes
local OUVERTURE = 6.0                   -- durée de l'ouverture
local ETIRE = 1.6                       -- les dents sont plus effilées que le croc
local GONFLE = 0.022                    -- part de hauteur gagnée par le décor à pleine inspiration

-- pied de chaque dent relatif à la scène (x, y, sol mesuré dans les données), angle sur l'ellipse, taille
local DENTS = {
	{ -338, 1869, 727, 110, 0.15 }, { -913, 1551, 326, 128, 0.12 }, { -1381, 1041, 418, 147, 0.16 },
	{ -1658, 407, 533, 166, 0.11 }, { -1708, -319, 459, 186, 0.13 }, { -1507, -1018, 484, 206, 0.10 },
	{ -1052, -1632, 274, 227, 0.12 }, { -407, -2042, 589, 248, 0.09 }, { 1167, -2042, 323, 292, 0.09 },
	{ 1812, -1632, 331, 313, 0.12 }, { 2267, -1018, 265, 334, 0.10 }, { 2468, -319, 314, 354, 0.13 },
	{ 2418, 407, 471, 14, 0.11 }, { 2141, 1041, 362, 33, 0.16 }, { 1673, 1551, 382, 52, 0.12 },
	{ 1098, 1869, 572, 70, 0.15 },
}
local HAUT_MAILLE = 2740                -- hauteur du maillage du croc à l'échelle 1

local function lisse(k) k = math.Clamp(k, 0, 1) return k * k * (3 - 2 * k) end

local function etat()
	local debut = GetGlobalFloat("iker_machoire", 0)
	if debut == 0 then return nil end
	local t = CurTime() - debut
	local ouvre = GetGlobalFloat("iker_machoire_ouvre", 0)
	local o = ouvre > 0 and lisse((CurTime() - ouvre) / OUVERTURE) or 0
	-- inspiration lente, expiration plus vive ; le premier souffle monte depuis zéro
	local p = (t % SOUFFLE) / SOUFFLE
	local s = p < 0.6 and lisse(p / 0.6) or 1 - lisse((p - 0.6) / 0.4)
	return s, o, t, p
end

-- facteur de hauteur du décor, lu par le script de la scène
function IKER_SOUFFLE()
	local s, o = etat()
	if not s then return 1 end
	return 1 + GONFLE * s * (1 - o)
end

local fumee = Material("particle/particle_smokegrenade")
local function poussiere(pied, rayon, force)
	if force <= 0.02 then return end
	render.SetMaterial(fumee)
	for i = 1, 7 do
		local a = i * 0.9 + CurTime() * 0.15
		local q = pied + Vector(math.cos(a) * rayon, math.sin(a) * rayon, 20 + (i % 3) * 14)
		local reste = 1
		if IKER_TROU_AIR then q, reste = IKER_TROU_AIR(q, i * 0.37) end
		if reste > 0 then render.DrawSprite(q, (150 + 60 * force) * reste, (70 + 30 * force) * reste, Color(150, 155, 170, 70 * force * reste)) end
	end
end

local mat = Matrix()
local function dessiner_dents(c, modele, s, o, p)
	local croc = modele("croc")
	local oeil, regard = EyePos(), EyeAngles():Forward()
	for i, d in ipairs(DENTS) do
		local pied = c.origine + Vector(d[1], d[2], d[3])
		local e = d[5] * 1.25 * (1 + 0.2 * o)
		local haut = HAUT_MAILLE * e * ETIRE
		local reste = 1
		if IKER_TROU_AIR then pied, reste = IKER_TROU_AIR(pied, i * 0.37) end
		e, haut = e * reste, haut * reste
		local vers = pied - oeil
		if reste > 0 and vers:Dot(regard) > -haut then               -- avalé ou derrière la caméra : rien
			-- repos : les trois quarts enfouis ; le souffle en découvre un peu ; l'ouverture les sort
			local sorti = 0.38 + 0.14 * s * (1 - o) + 0.55 * o
			local vers_centre = (d[4] + 180) % 360
			mat:Identity()
			mat:Translate(pied - Vector(0, 0, haut * (1 - sorti) + 30))
			mat:Rotate(Angle(0, vers_centre + 90, 0))                -- le dos du croc vers le dehors
			mat:Rotate(Angle(0, 0, 30 - 22 * o))                     -- penchées vers l'intérieur, puis écartées
			mat:Scale(Vector(e, e, e * ETIRE))
			cam.PushModelMatrix(mat)
			render.SetMaterial(croc.mat)
			croc.m:Draw()
			cam.PopModelMatrix()
			-- le sable est chassé à l'expiration, et à gros bouillons pendant l'ouverture
			local expire = p > 0.6 and math.sin((p - 0.6) / 0.4 * math.pi) or 0
			poussiere(pied, 90 + haut * 0.22, math.max(expire * (1 - o), math.sin(o * math.pi)))
		end
	end
end

hook.Add("PostDrawOpaqueRenderables", "iker_machoire", function(prof, ciel)
	if prof or ciel or IKER_GROTTE_ACTIVE or not IKER_SCENE then return end
	local s, o, _, p = etat()
	if not s then return end
	local c, modele = IKER_SCENE()
	if not c or not EyePos():WithinAABox(c.mins, c.maxs) then return end
	if IKER_BROUILLARD then IKER_BROUILLARD(true) end
	dessiner_dents(c, modele, s, o, p)
	if IKER_BROUILLARD then IKER_BROUILLARD(false) end
end)

-- le souffle s'entend et se sent : grondement grave à chaque inspiration, secousse légère à l'expiration
local dernier, dernier_ouvre = nil, 0
hook.Add("Think", "iker_machoire", function()
	local s, o, t, p = etat()
	if not s then dernier = nil return end
	local c = IKER_SCENE and IKER_SCENE()
	if not c or not EyePos():WithinAABox(c.mins, c.maxs) then return end
	local rang = math.floor(t / SOUFFLE) * 2 + (p >= 0.6 and 1 or 0)
	if rang ~= dernier and o < 0.05 then
		dernier = rang
		if p >= 0.6 then
			util.ScreenShake(EyePos(), 1.6, 12, 2.2, 500)
		else
			surface.PlaySound("ambient/atmosphere/terrain_rumble1.wav")
		end
	end
	local ouvre = GetGlobalFloat("iker_machoire_ouvre", 0)
	if ouvre > 0 and ouvre ~= dernier_ouvre and CurTime() >= ouvre then
		dernier_ouvre = ouvre
		if CurTime() - ouvre < 2 then
			util.ScreenShake(EyePos(), 9, 30, OUVERTURE, 500)
			surface.PlaySound("ambient/atmosphere/terrain_rumble1.wav")
		end
	end
end)

-- mesure : 6 s d'images, résultat dans data/iker_machoire_bench.txt
concommand.Add("iker_machoire_bench", function()
	local images, fin = {}, SysTime() + 6
	hook.Add("Think", "iker_machoire_bench", function()
		images[#images + 1] = RealFrameTime()
		if SysTime() < fin then return end
		hook.Remove("Think", "iker_machoire_bench")
		table.sort(images)
		local total = 0
		for _, d in ipairs(images) do total = total + d end
		file.Write("iker_machoire_bench.txt", string.format("%.0f images/s, 1 %% lent %.0f, machoire %.0f",
			#images / total, 1 / images[math.ceil(#images * 0.99)], GetGlobalFloat("iker_machoire", 0)))
	end)
end)
