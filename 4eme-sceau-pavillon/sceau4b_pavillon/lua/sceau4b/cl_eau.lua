-- Eau noire (recette du Lac noir) : miroir au pochoir, voile de Fresnel, ondes et gouttes. Coordonnées du décor.
local cv_eau = CreateClientConVar("sceau4b_eau", "1", true, false, "Eau noire et reflets", 0, 1)
local cv_ondes = CreateClientConVar("sceau4b_ondes", "1", true, false, "Ondes et gouttes de l'eau", 0, 1)
local cv_grandes = CreateClientConVar("sceau4b_ondes_grandes", "0", true, false, "Grandes ondes (jusqu'a 6700 u) : anneaux fins visibles de loin", 0, 1)
local ZNOIR = -330             -- le « bassin_fond » du lointain
local ZEAU = ZNOIR + 3.5       -- surface et plan du miroir
SCEAU4B.ZEAU = ZEAU            -- lu par cl_decor : dans le miroir, un morceau entièrement sous la surface n'est pas redessiné
local DEMI = 32000             -- étendue : jusqu'à l'horizon, cache l'herbe de flatgrass
local CIEL_R, CIEL_V, CIEL_B = 38, 46, 64   -- ciel renvoyé, en attendant le ciel scripté
local FRESNEL_MAX = 0.45
local MAX_ONDES = 24

-- $nocull : le sens des triangles n'a aucune importance ; $translucent + $vertexalpha comme les montagnes du ciel (cl_ciel)
local VOILE = CreateMaterial("sceau4b_eau_voile_v2", "UnlitGeneric", { ["$basetexture"] = "color/white",
	["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
local NOIR = Color(0, 0, 0, 255)
local V = Vector
local v1, v2, v3, v4, haut = V(), V(), V(), V(), V(0, 0, -1)
local ondes, gouttes, prochaine = {}, {}, 0
local GOUTTE_C

local function eauQuad(o)
	v1:SetUnpacked(o.x - DEMI, o.y - DEMI, o.z + ZEAU)
	v2:SetUnpacked(o.x - DEMI, o.y + DEMI, o.z + ZEAU)
	v3:SetUnpacked(o.x + DEMI, o.y + DEMI, o.z + ZEAU)
	v4:SetUnpacked(o.x + DEMI, o.y - DEMI, o.z + ZEAU)
	render.DrawQuad(v1, v2, v3, v4, NOIR)
end

local function sommet(x, y, z, r, g, b, a)
	v1:SetUnpacked(x, y, z)
	mesh.Position(v1)
	mesh.Color(r, g, b, a)
	mesh.AdvanceVertex()
end

-- Voile de l'eau : demi-sphère sous l'horizon centrée sur l'oeil, FIXE dans l'espace des directions.
-- Couleur et opacité ne dépendent QUE de l'angle de vue (jamais d'un motif, d'un rayon ou de la position) : rien ne peut
-- former de cercle qui suive le regard. Sous ~2,6 degrés (au-delà de ~8500 u pour un oeil à 390 u) l'eau noire fond vers la
-- brume du panorama, OPAQUE à l'horizon : on ne voit jamais le reflet blanc du ciel rasant, ni de ligne avec le ciel.
-- Plus bas, le noir est opaque à 55 a 88 % : le reflet reste secondaire (eau noire, pas miroir).
local DESCENTE = { 0, 0.3, 0.6, 1, 1.4, 1.9, 2.6, 3.4, 4.4, 5.6, 7, 9, 12, 16, 21, 28, 37, 48, 62, 78, 90 }   -- degrés sous l'horizon
local SECT_VOILE, RAYON_VOILE, FONDU_HORIZON = 48, 3000, 2.6
local voileMesh, voileCle

local function couleurVoile(deg, brume)
	local c = math.sin(math.rad(deg))                          -- angle de vue sur l'eau (1 = à la verticale)
	local q = math.min(FRESNEL_MAX, 0.12 + 0.8 * (1 - c) ^ 4)  -- part de reflet
	local t = (1 - math.Clamp(deg / FONDU_HORIZON, 0, 1)) ^ 1.6  -- 0 = eau noire, 1 = brume (à l'horizon)
	local noir = 255 * (1 - q)
	return 2 + (brume[1] - 2) * t, 4 + (brume[2] - 4) * t, 9 + (brume[3] - 9) * t, noir + (255 - noir) * t
end

local function batirVoile(brume)
	local t0, k0 = SysTime(), collectgarbage("count")
	if voileMesh then voileMesh:Destroy() end
	voileMesh = Mesh(VOILE)
	mesh.Begin(voileMesh, MATERIAL_QUADS, (#DESCENTE - 1) * SECT_VOILE)
	local function point(i, j)
		local d, a = math.rad(DESCENTE[i]), j / SECT_VOILE * math.pi * 2
		v1:SetUnpacked(math.cos(a) * math.cos(d) * RAYON_VOILE, math.sin(a) * math.cos(d) * RAYON_VOILE,
			-math.sin(d) * RAYON_VOILE)
		mesh.Position(v1)
		mesh.Color(couleurVoile(DESCENTE[i], brume))
		mesh.AdvanceVertex()
	end
	for i = 1, #DESCENTE - 1 do
		for j = 0, SECT_VOILE - 1 do
			point(i, j) point(i, j + 1) point(i + 1, j + 1) point(i + 1, j)
		end
	end
	mesh.End()
	if SCEAU4B.reconNote then SCEAU4B.reconNote("voile d'eau", (SysTime() - t0) * 1000, collectgarbage("count") - k0) end
end

local PAS_CLE, DELAI = { [1] = 100, [2] = 220, [3] = 500 }, { [1] = 1.5, [2] = 0.5, [3] = 0.15 }
local voileSuivant = 0
local MV = Matrix()
local function voile()
	local h = SCEAU4B.heure()
	local id = SCEAU4B.P.id
	local cle = SCEAU4B.cielGen or math.floor(h.phase * PAS_CLE[id])      -- rebâti quand l'heure a bougé (la brume change de teinte), pas plus d'une fois par DELAI
	if not voileMesh or (cle ~= voileCle and SysTime() >= voileSuivant) then
		voileCle, voileSuivant = cle, SysTime() + DELAI[id]
		batirVoile(SCEAU4B.brume and SCEAU4B.brume(h) or { 214, 227, 240 })
	end
	local m = MV
	m:SetTranslation(EyePos())
	cam.IgnoreZ(true)                       -- recouvre tout le reflet (le pochoir limite à l'eau visible)
	cam.PushModelMatrix(m)
	render.SetMaterial(VOILE)
	voileMesh:Draw()
	cam.PopModelMatrix()
	cam.IgnoreZ(false)
end

local function detruireVoile()
	if voileMesh then voileMesh:Destroy() voileMesh = nil end
end
hook.Add("ShutDown", "sceau4b_eau_fin", detruireVoile)
if SCEAU4B.eau_detruire then SCEAU4B.eau_detruire() end
SCEAU4B.eau_detruire = detruireVoile

-- anneau doux : alpha nul au bord intérieur et extérieur, maximal au milieu. Blanc bleuté, lisible sur l'eau noire.
-- Tous les anneaux sont écrits dans des maillages immédiats groupés (au plus QUADS_MAX quads par maillage).
-- Dessinés AVANT la profondeur du plan d'eau, sous le pochoir, sans test de profondeur : plus de z-fight avec la surface,
-- et seulement là où l'eau est visible (le décor devant les cache toujours).
local QUADS_MAX = 3500
local function quadAnneau(cx, cy, z, c1, s1, c2, s2, ri, ai, ci, si, ro, ao, co, so)   -- sens horaire vu de dessus
	sommet(cx + c1 * ri, cy + s1 * ri, z, ci, si, 255, ai)
	sommet(cx + c2 * ri, cy + s2 * ri, z, ci, si, 255, ai)
	sommet(cx + c2 * ro, cy + s2 * ro, z, co, so, 255, ao)
	sommet(cx + c1 * ro, cy + s1 * ro, z, co, so, 255, ao)
end

-- sinus/cosinus des segments par nombre de segments (jamais recalculés par image)
local TRIG = {}
local function trig(seg)
	local t = TRIG[seg]
	if not t then
		t = { c = {}, s = {} }
		for j = 0, seg do
			local a = j / seg * math.pi * 2
			t.c[j], t.s[j] = math.cos(a), math.sin(a)
		end
		TRIG[seg] = t
	end
	return t
end

-- r : anneau (x, y, r, l, a, s, vis) ; seuls les segments marqués visibles (devant l'oeil) sont écrits
local function anneau(o, r, net)
	local z = o.z + ZEAU + 1
	local rr, larg, alpha, seg, vis = r.r, r.l, r.a, r.s, r.vis
	local r0, rm, r1 = math.max(0, rr - larg), rr, rr + larg * 0.6
	local cx, cy = o.x + r.x, o.y + r.y
	if net then
		local demi = math.max(2, larg * 0.3)
		r0, r1 = math.max(0, rr - demi), rr + demi
	end
	local T = trig(seg)
	local TC, TS = T.c, T.s
	for j = 0, seg - 1 do
		if vis[j] then
			local c1, s1, c2, s2 = TC[j], TS[j], TC[j + 1], TS[j + 1]
			if net then
				quadAnneau(cx, cy, z, c1, s1, c2, s2, r0, alpha * 0.9, 205, 225, r1, alpha * 0.9, 205, 225)
			else
				quadAnneau(cx, cy, z, c1, s1, c2, s2, r0, 0, 150, 180, rm, alpha, 205, 225)
				quadAnneau(cx, cy, z, c1, s1, c2, s2, rm, alpha, 205, 225, r1, 0, 150, 180)
			end
		end
	end
end

local function ajouterOnde(x, y, force, vie, portee)
	if #ondes >= math.min(36, SCEAU4B.P.ondes * 2) then table.remove(ondes, 1) end
	ondes[#ondes + 1] = { x = x, y = y, force = force, t0 = SCEAU4B.t12(), vie = vie, r = portee }
end

SCEAU4B.onde_locale = ajouterOnde   -- éclats tombés du ciel (cl_ciel)

net.Receive("sceau4b_onde", function()
	local x, y, f = net.ReadFloat(), net.ReadFloat(), net.ReadFloat()
	ajouterOnde(x, y, f, 14, math.min(4200 * math.min(f, 1.6), cv_grandes:GetBool() and 6720 or 2400))   -- grandes rides lentes
end)

local ANN = {}          -- anneaux de l'image (tables reutilisees, aucune allocation par image)
local function dessinerOndes(o, t, avant)
	if not cv_ondes:GetBool() then return end
	local P = SCEAU4B.P
	local net = SCEAU4B.ips12()                 -- 12 i/s : anneau net, bords durs, comme dessiné
	local crete = P.id >= 3 and 3 or (P.id == 2 and 2 or 1)
	local ex, ey, ez = EyePos():Unpack()
	local fx, fy, fz = avant.x, avant.y, avant.z
	local zr = o.z + ZEAU + 1
	local N = 0
	for i = #ondes, 1, -1 do
		local w = ondes[i]
		local a = (t - w.t0) / w.vie
		if a >= 1 then
			table.remove(ondes, i)
		elseif a >= 0 then
			local fort = math.min(1, w.force) * (1 - a) ^ 1.1
			for k = 0, crete - 1 do                         -- crêtes qui se suivent
				local b = a - k * 0.06
				local al = 230 * fort * (1 - k * 0.3)
				if b > 0 and al >= 4 then
					local rr = 8 + w.r * b
					local dx, dy = o.x + w.x - ex, o.y + w.y - ey
					local dc = math.sqrt(dx * dx + dy * dy)
					local d = math.sqrt(math.max(math.abs(dc - rr), 60) ^ 2 + (o.z + ZEAU - ez) ^ 2)   -- distance à l'arc le plus proche
					local larg = math.min(70, math.max(6 + w.r * 0.012, d * 0.02))                   -- épaisseur vue ~constante
					local seg = math.Clamp(math.floor(rr / 10), 16, P.id >= 3 and 72 or 48)
					-- segments derrière le plan de l'oeil : jamais visibles, non écrits (marge = longueur du segment + largeur)
					local T = trig(seg)
					local lim = -(6.2832 * rr / seg + 2 * larg + 20)
					local r = ANN[N + 1]
					if not r then r = { vis = {} } ANN[N + 1] = r end
					local vis, nv = r.vis, 0
					local bx, by, bz = o.x + w.x - ex, o.y + w.y - ey, (zr - ez) * fz
					for j = 0, seg - 1 do
						local v = (bx + T.c[j] * rr) * fx + (by + T.s[j] * rr) * fy + bz >= lim
						vis[j] = v
						if v then nv = nv + 1 end
					end
					if nv > 0 then
						N = N + 1
						r.x, r.y, r.r, r.l, r.a, r.s, r.q = w.x, w.y, rr, larg, al, seg, nv * (net and 1 or 2)
					end
				end
			end
		end
	end
	if N == 0 then return end
	render.SetMaterial(VOILE)
	local i = 1
	while i <= N do
		local j, quads = i, 0
		while j <= N and (j == i or quads + ANN[j].q <= QUADS_MAX) do quads = quads + ANN[j].q j = j + 1 end
		mesh.Begin(MATERIAL_QUADS, quads)
		for k = i, j - 1 do
			local r = ANN[k]
			anneau(o, r, net)
		end
		mesh.End()
		i = j
	end
end

-- gouttes au hasard autour du joueur : une chute brève, puis deux petits anneaux
local function gouttesEau(o, t)
	if not cv_ondes:GetBool() then return end
	if t >= prochaine then
		prochaine = t + 0.12 + math.random() * 0.28
		local oeil, a, r = EyePos(), math.random() * math.pi * 2, 150 + math.random() ^ 0.5 * 2200
		if #gouttes < SCEAU4B.P.id * 5 then
			gouttes[#gouttes + 1] = { x = oeil.x - o.x + math.cos(a) * r, y = oeil.y - o.y + math.sin(a) * r, t0 = t }
		end
	end
	render.SetColorMaterial()
	GOUTTE_C = GOUTTE_C or Color(150, 175, 215, 170)
	for i = #gouttes, 1, -1 do
		local g = gouttes[i]
		local a = (t - g.t0) / 0.5
		if a >= 1 then
			table.remove(gouttes, i)
			ajouterOnde(g.x, g.y, 1, 3.4, 260)
		else
			local z = o.z + ZEAU + 190 * (1 - a * a)
			v2:SetUnpacked(o.x + g.x, o.y + g.y, z)
			v3:SetUnpacked(o.x + g.x, o.y + g.y, z + 4 + 14 * a)
			render.DrawLine(v2, v3, GOUTTE_C, true)
		end
	end
end

-- Appelé par cl_decor après le décor. dessiner(œil, regard) redessine les morceaux visibles.
local MIROIR, MIR_T, MIR_S, MIR_D, MIR_A = Matrix(), V(), V(1, 1, -1), V(), V()
MIROIR:SetScale(MIR_S)
function SCEAU4B.eau(e, d, avant, dessiner)
	if not cv_eau:GetBool() then return end
	local o, t = e.origine, SCEAU4B.t12()
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(1)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)
	render.OverrideColorWriteEnable(true, false)
	render.SetColorMaterial()
	eauQuad(o)                                  -- seulement là où l'eau est visible (le décor la cache ailleurs)
	render.OverrideColorWriteEnable(false, false)
	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)
	local h = SCEAU4B.heure().relief
	render.ClearBuffersObeyStencil(CIEL_R * h[1], CIEL_V * h[2], CIEL_B * h[3], 255, true)
	if SCEAU4B.ciel_reflet then SCEAU4B.ciel_reflet(o) end

	-- le décor à l'envers sous le plan de l'eau, coupé à la surface
	local m = MIROIR
	MIR_T:SetUnpacked(o.x + math.sin(t * 0.7) * 1.5, o.y + math.cos(t * 0.55) * 1.5, o.z + 2 * ZEAU)
	m:SetTranslation(MIR_T)
	local coupe = render.EnableClipping(true)
	render.PushCustomClipPlane(haut, -(o.z + ZEAU))
	render.CullMode(MATERIAL_CULLMODE_CW)
	cam.PushModelMatrix(m)
	MIR_D:SetUnpacked(d.x, d.y, 2 * ZEAU - d.z)
	MIR_A:SetUnpacked(avant.x, avant.y, -avant.z)
	if SCEAU4B.P.miroirDecor > 0 and not SCEAU4B.coupe.miroir then dessiner(MIR_D, MIR_A) end   -- niveau 1 : pas de reflet du décor
	cam.PopModelMatrix()
	render.CullMode(MATERIAL_CULLMODE_CCW)
	render.PopCustomClipPlane()
	render.EnableClipping(coupe)

	voile()
	cam.IgnoreZ(true)                           -- ondes : sous le pochoir (encore actif), sans profondeur
	dessinerOndes(o, t, avant)
	cam.IgnoreZ(false)
	-- on rend à la surface sa profondeur (effacée pour le miroir)
	render.OverrideColorWriteEnable(true, false)
	render.OverrideDepthEnable(true, true)
	render.SetColorMaterial()
	eauQuad(o)
	render.OverrideDepthEnable(false, false)
	render.OverrideColorWriteEnable(false, false)
	render.SetStencilEnable(false)

	gouttesEau(o, t)
end

-- l'arme en main disparaissait quand on visait l'eau (profondeur du plan d'eau réécrite) : elle repasse toujours au premier plan
SCEAU4B.hookZone("PreDrawViewModel", "sceau4b_eau_arme", function()
	if not cv_eau:GetBool() or not SCEAU4B.etat or not SCEAU4B.etat.pose then return end
	render.SetStencilEnable(false)
	render.ClearDepth()
end)
