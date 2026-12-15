-- Client : 3 arcs témoins qui tournent au-dessus du puits. (15/12 : plus de halo ni de « E » sur la margelle ; l'interaction E reste côté serveur.)
local V = Vector
local LUEUR = Material("sprites/light_glow02_add")
local TRAIT = Material("trails/laser")
local RAYON, HAUT, PAS = 130, 105, 40

-- aucune allocation par image : points et couleurs réutilisés (3 arcs x 41 points + couleurs créaient ~150 tables/image)
local POOL = {}                -- POOL[arc] = { [1..PAS+1] = Vector }
local PTS_TOMBE = {}
local VP = V()
local function point(o, a, r, z)
	VP:SetUnpacked(o.x + math.cos(a) * r, o.y + math.sin(a) * r, o.z + z)
	return VP
end
local COUL = {}
local function coul(i, r, g, b, a)
	local c = COUL[i]
	if not c then c = Color(0, 0, 0, 0) COUL[i] = c end
	c.r, c.g, c.b, c.a = r, g, b, a
	return c
end
local BLANC = Color(235, 240, 255, 255)
local D = V()
local PAIRE = { false, false }

local function ruban(mat, pts, epais, couleur)
	if mat then render.SetMaterial(mat) else render.SetColorMaterial() end
	render.StartBeam(#pts)
	for i = 1, #pts do render.AddBeam(pts[i], epais, (i - 1) / (#pts - 1), couleur) end
	render.EndBeam()
end

local ROT = 0
local function teinte(c, a, k)
	ROT = ROT % 8 + 1                   -- 8 couleurs tournantes : une couleur n'est utilisée que dans l'appel qui la reçoit
	k = k or 1
	return coul(ROT, c.r * k, c.g * k, c.b * k, a * SCEAU4B.vigueur)
end

-- l'arc rompu : ses tronçons tombent l'un après l'autre et s'éteignent
local function tomber(pts, couleur, depuis)
	for i = 1, PAS, 2 do
		local s = math.max(0, depuis - i * 0.03)
		if s < 1 then
			D:SetUnpacked(0, 0, -260 * s * s)
			local p1, p2 = PTS_TOMBE[1], PTS_TOMBE[2]
			if not p1 then p1, p2 = V(), V() PTS_TOMBE[1], PTS_TOMBE[2] = p1, p2 end
			p1:Set(pts[i]) p1:Add(D)
			p2:Set(pts[i + 1]) p2:Add(D)
			PAIRE[1], PAIRE[2] = p1, p2
			ruban(nil, PAIRE, 5, teinte(couleur, 230 * (1 - s)))
		end
	end
end

-- un arc de 100 degrés : plein s'il est lisible, en tirets tremblants sinon
local function arc(o, a, base, lisible, z, chute, t, k)
	local pts = POOL[k]
	if not pts then pts = {} for i = 1, PAS + 1 do pts[i] = V() end POOL[k] = pts end
	for i = 0, PAS do pts[i + 1]:Set(point(o, base + 1.7453292519943 * i / PAS, RAYON, z)) end
	if chute then return tomber(pts, a.couleur, chute) end
	if lisible then
		ruban(TRAIT, pts, 26, teinte(a.couleur, 200))
		return ruban(nil, pts, 4, teinte(a.couleur, 255))
	end
	-- pas encore lisible : un ruban continu, lisse, qui respire (plus de tirets) + un point de lumière qui le parcourt
	local c = teinte(a.couleur, 70 + 50 * math.abs(math.sin(t * 1.7 + a.bit)), 0.8)
	ruban(TRAIT, pts, 14, c)
	ruban(nil, pts, 2.5, teinte(a.couleur, 150, 0.9))
	render.SetMaterial(LUEUR)
	local k = math.floor((t * 0.6 + a.bit * 0.37) % 1 * PAS) + 1
	render.DrawSprite(pts[k], 22, 22, teinte(a.couleur, 170))
end

local function dessinerArcs(o, t)
	local mode, vus = GetGlobalString("sceau4b_bassin", "veille"), GetGlobalInt("sceau4b_arcs", 0)
	local depuis = t - GetGlobalFloat("sceau4b_bassin_t", 0)
	local calme = mode == "stable" or mode == "relaye"
	for k, a in ipairs(SCEAU4B.ARCS) do
		local rompu = mode == "coupe" and a.cle == "kuga"
		local lisible = bit.band(vus, a.bit) ~= 0
		local base = t * 0.25 + (k - 1) * math.pi * 2 / 3
		local z = HAUT + (calme and 0 or (k - 2) * 14 + math.sin(t * 0.8 + k * 2) * 4)
		arc(o, a, base, lisible, z, rompu and depuis or nil, t, k)
		if lisible and not rompu then
			render.SetMaterial(LUEUR)
			render.DrawSprite(point(o, base + math.rad(50), RAYON, z), 46, 46, teinte(a.couleur, 200))
		end
	end
	if mode ~= "relaye" then return end
	render.SetMaterial(LUEUR)
	for k = 0, 2 do
		render.DrawSprite(point(o, t * 2.4 + k * math.pi * 2 / 3, RAYON, HAUT), 60, 60, BLANC)
	end
end

local cv_arcs = CreateClientConVar("sceau4b_bassin_arcs", "1", true, false, "Arcs et repères du bassin", 0, 1)
SCEAU4B.hookZone("PostDrawTranslucentRenderables", "sceau4b_bassin", function(fond, ciel, ciel3d)
	if not cv_arcs:GetBool() then return end
	local e = SCEAU4B.etat
	if fond or ciel or ciel3d or not e.pose or e.revele < 1 then return end
	if EyePos():DistToSqr(e.origine) > 5000 * 5000 then return end
	local t = CurTime()
	dessinerArcs(e.origine, t)
end)

-- touche E à la margelle : sous-titre 3,5 s en bas (jamais dans le tchat) + note de carillon ; l'onde dans le bassin vient du serveur
net.Receive("sceau4b_bassin_lu", function()
	SCEAU4B.sousTitre(SCEAU4B.lectureBassin(GetGlobalString("sceau4b_bassin", "veille"), GetGlobalInt("sceau4b_arcs", 0)), "n", 3.5)
	SCEAU4B.sonLecture()
end)
