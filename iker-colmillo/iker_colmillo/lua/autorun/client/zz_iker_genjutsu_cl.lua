-- Genjutsu à l'entrée dans la zone, sans téléportation : une onde part des pieds, le décor se couvre d'une grille qui
-- en épouse les formes, l'espace ondule, une nuit se referme au-dessus du joueur, des kaléidoscopes, puis tout se retire.
-- Chacun vit le sien, côté client. Console : iker_genjutsu (rejouer)  iker_genjutsu 0 (en sortir)  iker_genjutsu_auto 0
local ONDE, FERME_DE, FERME_A, LIBERE, FIN = 4.8, 4.5, 7.5, 19, 22
local KALEIDOS = {}                       -- retirés ; avant : { { 11, 13.5 }, { 15.5, 18 } }
local PLAT_DE, PLAT_A = 2.8, 6.5         -- enfermé : tout le relief s'affaisse en un sol parfaitement plat
local DEPART = 19.5                       -- instant de la téléportation vers la caverne (le serveur compte pareil)
local PORTEE = 4200                      -- remplacé par la diagonale de la zone

local auto = CreateClientConVar("iker_genjutsu_auto", "1", true, false, "genjutsu à l'entrée dans la zone d'Iker")
local debut, centre, vers_grotte

local function lisse(k) k = math.Clamp(k, 0, 1) return k * k * (3 - 2 * k) end

local function temps()
	if not debut then return nil end
	local t = CurTime() - debut
	if t > FIN then debut = nil return nil end
	return t
end

local function prevenir(commence)
	if util.NetworkStringToID("iker_genjutsu") == 0 then return end          -- serveur sans la caverne
	net.Start("iker_genjutsu")
	net.WriteBool(commence)
	net.SendToServer()
end
local function lancer()
	debut, centre = CurTime(), LocalPlayer():GetPos()
	vers_grotte = GetGlobalBool("iker_genjutsu_grotte", false)
	prevenir(true)
end
concommand.Add("iker_genjutsu", function(_, _, args)
	if args[1] == "0" then debut = nil prevenir(false) else lancer() end
end)

-- on entre dans la zone (pas : on apparaît dedans)
local dedans_avant, prochain, deja = nil, 0, false
hook.Add("Think", "iker_genjutsu_entree", function()
	if CurTime() < prochain or not IKER_SCENE then return end
	prochain = CurTime() + 0.2
	local c = IKER_SCENE()
	local moi = LocalPlayer()
	if not c or not IsValid(moi) then dedans_avant = nil return end
	local dedans = moi:EyePos():WithinAABox(c.mins, c.maxs)
	if dedans and dedans_avant == false and not deja and auto:GetBool() and not debut and not IKER_GROTTE_ACTIVE then deja = true lancer() end
	dedans_avant = dedans
end)

local function rayon_onde(t)
	if t >= LIBERE and not vers_grotte then return PORTEE * (1 - lisse((t - LIBERE) / 2.2)) end
	return PORTEE * (math.Clamp(t / ONDE, 0, 1) ^ 1.6)
end

local grille, blanc, voute
local function materiaux()
	if grille then return true end
	local src = Material(IKER_IMAGE("iker_gen_grille.png"), "noclamp smooth mips")
	if src:IsError() then return false end
	local ciel = Material(IKER_IMAGE("iker_gen_ciel.png"), "noclamp smooth mips")
	if ciel:IsError() then return false end
	voute = CreateMaterial("iker_gen_voute", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$nocull"] = 1 })
	voute:SetTexture("$basetexture", ciel:GetTexture("$basetexture"))
	grille = CreateMaterial("iker_gen_grille", "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$additive"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
	grille:SetTexture("$basetexture", src:GetTexture("$basetexture"))
	blanc = CreateMaterial("iker_gen_blanc", "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$additive"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
	return true
end
-- stencil : marque les pixels dont la géométrie est à l'intérieur d'une sphère (volume, « z fail »)
local function volume(o, r, ref_op)
	render.CullMode(MATERIAL_CULLMODE_CW)
	render.SetStencilZFailOperation(ref_op and STENCILOPERATION_INCR or STENCILOPERATION_DECR)
	render.DrawSphere(o, r, 40, 40, color_white)
	render.CullMode(MATERIAL_CULLMODE_CCW)
	render.SetStencilZFailOperation(ref_op and STENCILOPERATION_DECR or STENCILOPERATION_INCR)
	render.DrawSphere(o, r, 40, 40, color_white)
end

local function dans_spheres(o, r_ext, r_int)
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(0)
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
	render.SetStencilPassOperation(STENCILOPERATION_KEEP)
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)
	render.OverrideColorWriteEnable(true, false)
	render.OverrideDepthEnable(true, false)
	render.SetColorMaterial()
	volume(o, r_ext, true)
	if r_int and r_int > 0 then volume(o, r_int, false) end
	render.OverrideDepthEnable(false)
	render.OverrideColorWriteEnable(false)
	render.SetStencilZFailOperation(STENCILOPERATION_KEEP)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_NOTEQUAL)
end

-- le relief refait pour la grille : coordonnées projetées d'en haut, les mêmes que celles du sol plat, donc de vrais
-- carreaux qui suivent les bosses. Seules les parois presque verticales sont projetées de côté.
local function batir_carreaux(c, souffler)
	local liste, o, tampon = {}, c.origine, {}
	local function vider()
		if #tampon == 0 then return end
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, #tampon / 3)
		for _, q in ipairs(tampon) do
			mesh.Position(q[1])
			mesh.TexCoord(0, q[2], q[3])
			mesh.Color(255, 255, 255, 255)
			mesh.AdvanceVertex()
		end
		mesh.End()
		liste[#liste + 1], tampon = m, {}
	end
	for _, d in ipairs(c.brut) do
		local pos = d.pos
		for t = 0, d.n - 1 do
			if t % 100 == 99 then souffler() end
			local i = t * 9
			local p1 = Vector(pos[i + 1], pos[i + 2], pos[i + 3])
			local p2 = Vector(pos[i + 4], pos[i + 5], pos[i + 6])
			local p3 = Vector(pos[i + 7], pos[i + 8], pos[i + 9])
			local no = (p2 - p1):Cross(p3 - p1):GetNormalized()
			local dessus, cote_x = math.abs(no.z) > 0.35, math.abs(no.x) >= math.abs(no.y)
			for _, v in ipairs({ p1, p2, p3 }) do
				local x, y, z = v.x + o.x, v.y + o.y, v.z + o.z
				if dessus then tampon[#tampon + 1] = { v, x / 768, y / 768 }
				else tampon[#tampon + 1] = { v, (cote_x and y or x) / 768, z / 768 } end
			end
			if #tampon >= 6000 then vider() souffler() end
		end
	end
	vider()
	c.carreaux = liste
end

-- construits en fond, quelques millisecondes par image (d'un bloc : 1,8 s de gel). Vrai quand ils sont prêts.
local BUDGET = 0.004
local function pret(c)
	if c.carreaux then return true end
	if not c.chantier then
		local reprise = 0
		local function souffler()
			if SysTime() > reprise then coroutine.yield() reprise = SysTime() + BUDGET end
		end
		c.chantier = coroutine.create(function()
			reprise = SysTime() + BUDGET
			batir_carreaux(c, souffler)
		end)
	end
	local ok, erreur = coroutine.resume(c.chantier)
	if not ok then
		print("[iker_genjutsu] relief de la grille abandonné : " .. tostring(erreur))
		c.carreaux = {}
	end
	return c.carreaux ~= nil
end

-- préchauffage, une fois le décor monté. pause() rend la main jusqu'à l'image suivante
function IKER_GENJUTSU_CHARGER(pause)
	materiaux()
	local c = IKER_SCENE and IKER_SCENE()
	while c and not pret(c) do pause() end
end

-- le décor redessiné avec la grille : ses coordonnées suivent le monde, la grille épouse chaque relief
local function redessiner(c, materiau, gonfle)
	local m = Matrix()
	m:Set(c.matrice)
	m:Scale(Vector(1, 1, gonfle))
	render.SetMaterial(materiau)
	cam.PushModelMatrix(m)
	for _, e in ipairs(c.carreaux) do e:Draw() end
	cam.PopModelMatrix()
	if not IKER_PIECES_DESSINER then return end
	-- les pièces débordent de la zone : mêmes plans de coupe que la scène
	local avant = render.EnableClipping(true)
	local plans = { { Vector(1, 0, 0), c.mins.x }, { Vector(-1, 0, 0), -c.maxs.x },
		{ Vector(0, 1, 0), c.mins.y }, { Vector(0, -1, 0), -c.maxs.y } }
	for _, pl in ipairs(plans) do render.PushCustomClipPlane(pl[1], pl[2]) end
	local serre, large = Matrix(), Matrix()
	large:Scale(Vector(0.22, 0.22, 1))
	IKER_PIECES_DESSINER(function(nom)
		materiau:SetMatrix("$basetexturetransform", nom:sub(1, 2) == "f_" and serre or large)
		render.SetMaterial(materiau)
	end)
	materiau:SetMatrix("$basetexturetransform", serre)
	for _ = 1, #plans do render.PopCustomClipPlane() end
	render.EnableClipping(avant)
end

local function onde_au_sol(c, t)
	local r = rayon_onde(t)
	if r < 20 then return end
	local gonfle = IKER_SOUFFLE and IKER_SOUFFLE() or 1
	local pulse = 0.85 + 0.15 * math.sin(t * 5)
	-- derrière le front : le sol noyé de nuit puis la grille
	dans_spheres(centre, r)
	local f = lisse(t / 1.5) * pulse
	render.SetColorMaterial()
	cam.Start2D()
	surface.SetDrawColor(2, 5, 20, 255 * lisse(t / 0.5))   -- derrière le front, le monde est absorbé (opaque)
	surface.DrawRect(0, 0, ScrW(), ScrH())
	cam.End2D()
	grille:SetVector("$color2", Vector(f, f, f))
	redessiner(c, grille, gonfle)
	-- le front : un liseré vif qui court sur les formes
	if t < ONDE + 0.3 or t >= LIBERE then
		dans_spheres(centre, r, r - 70)
		blanc:SetVector("$color2", Vector(0.35, 0.6, 1.0))
		redessiner(c, blanc, gonfle)
	end
	render.SetStencilEnable(false)
end

-- la nuit qui se referme, loin : les parois montent aux bords de la zone et se rejoignent très haut. Forme de boîte
-- arrondie ajustée à la zone : le plus loin possible sans rien dessiner dehors.
local MERIDIENS, ETAGES, ARRONDI = 96, 24, 6
local function point(o, rx, ry, rz, a, el)
	local ca, sa = math.cos(a), math.sin(a)
	local k = (math.abs(ca) ^ ARRONDI + math.abs(sa) ^ ARRONDI) ^ (-1 / ARRONDI)
	local ce, se = math.cos(el), math.sin(el)
	local v = (math.abs(ce) ^ ARRONDI + math.abs(se) ^ ARRONDI) ^ (-1 / ARRONDI)
	return Vector(o.x + ca * k * ce * v * rx, o.y + sa * k * ce * v * ry, o.z + se * v * rz)
end
-- dans le build, la nuit s'ajuste à la zone (inchangé) ; pris hors du build, elle se referme autour de ses pieds
local function dehors(c)
	return centre.x < c.mins.x or centre.x > c.maxs.x or centre.y < c.mins.y or centre.y > c.maxs.y
end
local function milieu(c)
	if dehors(c) then return centre end
	return (c.mins + c.maxs) / 2
end
local function paroi(c, sol, ouverture, t)
	if ouverture <= 0.01 then return end
	local mi = milieu(c)
	local o = Vector(mi.x, mi.y, sol)
	local rx, ry = (c.maxs.x - c.mins.x) * 0.485, (c.maxs.y - c.mins.y) * 0.485
	local rz = (c.maxs.z - sol) * 0.97
	local haut = -0.3 + ouverture * (math.pi / 2 + 0.3)          -- jusqu'où les parois sont montées
	local glisse = t * 0.004
	render.SetMaterial(voute)
	mesh.Begin(MATERIAL_QUADS, MERIDIENS * ETAGES)
	for j = 0, MERIDIENS - 1 do
		for i = 0, ETAGES - 1 do
			for n = 1, 4 do
				local mj = (n == 2 or n == 3) and j + 1 or j
				local mi = n >= 3 and i + 1 or i
				local a = mj / MERIDIENS * math.pi * 2
				local bord = haut + 0.1 * math.sin(a * 5 + t * 3) * (1 - ouverture)     -- la crête ondule en montant
				local el = -0.3 + (math.min(bord, math.pi / 2) + 0.3) * mi / ETAGES
				mesh.Position(point(o, rx, ry, rz, a, el))
				mesh.TexCoord(0, mj / MERIDIENS * 4 + glisse, (math.pi / 2 - el) / (math.pi / 2 + 0.3))
				local crete = mi == ETAGES and ouverture < 0.98
				mesh.Color(255, 255, 255, crete and 0 or 255)
				mesh.AdvanceVertex()
			end
		end
	end
	mesh.End()
	-- la crête qui monte : un trait vif
	if ouverture < 0.98 then
		render.SetColorMaterial()
		render.StartBeam(MERIDIENS + 1)
		for j = 0, MERIDIENS do
			local a = j / MERIDIENS * math.pi * 2
			local bord = haut + 0.1 * math.sin(a * 5 + t * 3) * (1 - ouverture)
			render.AddBeam(point(o, rx, ry, rz, a, math.min(bord, math.pi / 2)), 14, 0, Color(150, 200, 255))
		end
		render.EndBeam()
	end
end

local function ouverture(t)
	if t >= LIBERE and not vers_grotte then return 1 - lisse((t - LIBERE) / 1.6) end
	return lisse((t - FERME_DE) / (FERME_A - FERME_DE))
end

-- le domaine : une fois fermé, le monde est remplacé ; le relief s'écrase jusqu'au sol lisse sous vos pieds
local aplat
local sol_lisse
local function sol_plat(o, rx, ry, z, materiau, r, g, b)
	render.SetMaterial(materiau)
	mesh.Begin(MATERIAL_QUADS, 1)
	for _, q in ipairs({ { -1, -1 }, { -1, 1 }, { 1, 1 }, { 1, -1 } }) do
		local p = Vector(o.x + q[1] * rx, o.y + q[2] * ry, z)
		mesh.Position(p)
		mesh.TexCoord(0, p.x / 768, p.y / 768)
		mesh.Color(r, g, b, 255)
		mesh.AdvanceVertex()
	end
	mesh.End()
end
local function domaine(c, t)
	if not aplat then
		aplat = CreateMaterial("iker_gen_aplat", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$nocull"] = 1, ["$color2"] = "[0.016 0.027 0.08]" })
		sol_lisse = CreateMaterial("iker_gen_sol_lisse", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$additive"] = 1, ["$nocull"] = 1 })
		sol_lisse:SetTexture("$basetexture", grille:GetTexture("$basetexture"))
	end
	local z = math.min(LocalPlayer():GetPos().z, EyePos().z - 40)       -- le sol reste toujours sous le regard
	local k = 1 - lisse((t - PLAT_DE) / (PLAT_A - PLAT_DE))
	render.Clear(2, 4, 14, 255, true, true)              -- plus rien du monde réel
	paroi(c, z, ouverture(t), t)
	local o = milieu(c)
	local rx, ry = (c.maxs.x - c.mins.x) * 0.485, (c.maxs.y - c.mins.y) * 0.485
	if dehors(c) and k > 0.08 then          -- un sol sous ses pieds pendant que le build s'affaisse au loin
		sol_plat(o, rx, ry, z - 1, aplat, 255, 255, 255)
		sol_plat(o, rx, ry, z, sol_lisse, 255, 255, 255)
	end
	if k > 0.08 then
		local base = Matrix()
		base:Translate(Vector(0, 0, z * (1 - k)))
		base:Scale(Vector(1, 1, k))
		local m = base * c.matrice
		for passe, materiau in ipairs({ aplat, grille }) do
			if passe == 2 then render.OverrideDepthEnable(true, false) end
			render.SetMaterial(materiau)
			cam.PushModelMatrix(m)
			for _, e in ipairs(c.carreaux) do e:Draw() end
			cam.PopModelMatrix()
			if IKER_PIECES_DESSINER then          -- écrasées plus bas, les pièces scintillent
				IKER_PIECES_DESSINER(function() render.SetMaterial(materiau) end, base)
			end
		end
		render.OverrideDepthEnable(false)
	else
		sol_plat(o, rx, ry, z - 1, aplat, 255, 255, 255)
		sol_plat(o, rx, ry, z, sol_lisse, 255, 255, 255)
	end
end

hook.Add("PostDrawTranslucentRenderables", "iker_genjutsu", function(prof, ciel)
	local t = temps()
	if prof or ciel or not t or IKER_GROTTE_ACTIVE or not IKER_SCENE then return end
	local c = IKER_SCENE()
	if not c or not materiaux() or not pret(c) then return end
	if t >= PLAT_DE and (vers_grotte or t < LIBERE) then domaine(c, t) return end
	PORTEE = c.mins:Distance(c.maxs)
	onde_au_sol(c, t)
	paroi(c, centre.z, ouverture(t), t)
end)

-- kaléidoscope : sur du blanc, votre propre corps, répété en miroir autour du centre, sous une trame de points
local cible = GetRenderTargetEx("iker_gen_kal_rgb", 1024, 1024, RT_SIZE_LITERAL, MATERIAL_RT_DEPTH_SEPARATE, 0, 0, IMAGE_FORMAT_RGB888)
local miroir = CreateMaterial("iker_gen_miroir", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$ignorez"] = 1, ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
local double, trame
local SECTEURS = 10

local function filmer_double(t)
	local moi = LocalPlayer()
	if not IsValid(double) or double:GetModel() ~= moi:GetModel() then
		if IsValid(double) then double:Remove() end
		double = ClientsideModel(moi:GetModel(), RENDERGROUP_OPAQUE)
		if not IsValid(double) then return false end
		double:SetNoDraw(true)
		local debout = double:SelectWeightedSequence(ACT_HL2MP_IDLE)
		if debout < 0 then debout = double:LookupSequence("idle_all_01") end
		double:SetSequence(math.max(0, debout))
	end
	local pied = moi:GetPos()
	double:SetPos(pied)
	double:SetAngles(Angle(0, t * 240, 0))
	double:SetupBones()
	render.PushRenderTarget(cible)
	render.Clear(238, 240, 246, 255, true, true)
	-- le corps entier sous le centre de l'image, tête presque au milieu : les miroirs le répètent en étoile
	local vise = pied + Vector(0, 0, 79 + 9 * math.sin(t * 6.5))
	local oeil = vise + Vector(200 + 45 * math.sin(t * 8), 0, 0)
	cam.Start3D(oeil, (vise - oeil):Angle(), 46, 0, 0, 1024, 1024)
	render.SuppressEngineLighting(true)
	render.ResetModelLighting(0.45, 0.47, 0.58)
	double:DrawModel()
	render.SuppressEngineLighting(false)
	cam.End3D()
	render.PopRenderTarget()
	miroir:SetTexture("$basetexture", cible)
	return true
end

-- un sommet du kaléidoscope : angle et rayon à l'écran, angle et rayon dans l'image du double
local function sommet(cx, cy, a, r, b, rb, alpha)
	mesh.Position(Vector(cx + math.cos(a) * r, cy + math.sin(a) * r, 0))
	mesh.TexCoord(0, 0.5 + math.cos(b) * rb, 0.5 + math.sin(b) * rb)
	mesh.Color(255, 255, 255, alpha)
	mesh.AdvanceVertex()
end
local function kaleidoscope(force, t)
	local w, h = ScrW(), ScrH()
	local cx, cy = w / 2, h / 2
	local grand = math.sqrt(cx * cx + cy * cy) * 1.08
	local pas = math.pi * 2 / SECTEURS
	local base = math.pi / 2 - pas / 2 + 0.3 * math.sin(t * 7)
	local portee = 0.43 + 0.06 * math.sin(t * 11)
	local tour = t * 1.8 + 0.5 * math.sin(t * 3)
	local plein = math.floor(255 * force)
	render.SetMaterial(miroir)
	mesh.Begin(MATERIAL_TRIANGLES, SECTEURS * 3)
	-- première couche : les miroirs
	for i = 0, SECTEURS - 1 do
		local a1, a2 = i * pas + tour, (i + 1) * pas + tour
		local b1, b2 = base, base + pas
		if i % 2 == 1 then b1, b2 = b2, b1 end
		sommet(cx, cy, a1, 0, b1, 0, plein)
		sommet(cx, cy, a1, grand, b1, portee, plein)
		sommet(cx, cy, a2, grand, b2, portee, plein)
	end
	-- seconde couche à cheval sur chaque raccord, continue et fondue sur ses bords : aucune ligne de coupe
	for i = 0, SECTEURS - 1 do
		local milieu, b = i * pas + tour, base + pas / 2
		for _, cote in ipairs({ -1, 1 }) do
			local bord = milieu + cote * pas * 0.5
			sommet(cx, cy, milieu, 0, b, 0, plein)
			sommet(cx, cy, milieu, grand, b, portee, plein)
			sommet(cx, cy, bord, grand, b + cote * pas * 0.5, portee, 0)
		end
	end
	mesh.End()
	if not trame then trame = Material(IKER_IMAGE("iker_gen_trame.png"), "smooth") end
	surface.SetMaterial(trame)
	surface.SetDrawColor(255, 255, 255, 235 * force)
	surface.DrawTexturedRectRotated(cx, cy, grand * 2.1, grand * 2.1, -t * 110)
end

hook.Add("RenderScreenspaceEffects", "iker_genjutsu", function()
	local t = temps()
	if not t then return end
	-- relié à la caverne : le blanc couvre la téléportation puis se dissipe sur place
	if vers_grotte and t >= DEPART - 0.5 then
		local a = t < DEPART + 0.4 and math.min(1, (t - DEPART + 0.5) / 0.4) or 1 - lisse((t - DEPART - 0.4) / 1.8)
		cam.Start2D()
		surface.SetDrawColor(236, 238, 246, 255 * a)
		surface.DrawRect(0, 0, ScrW(), ScrH())
		cam.End2D()
		return
	end
	if IKER_GROTTE_ACTIVE then return end
	local k = 0
	for _, f in ipairs(KALEIDOS) do
		local fin = (vers_grotte and f == KALEIDOS[#KALEIDOS]) and 1 or 1 - lisse((t - f[2] + 0.7) / 0.7)
		k = math.max(k, lisse((t - f[1]) / 0.7) * fin)
	end
	if k > 0.01 and filmer_double(t) then
		cam.Start2D()
		kaleidoscope(k, t)
		cam.End2D()
	end
	local flash = not vers_grotte and t >= LIBERE and t < LIBERE + 0.7 and 200 * (1 - (t - LIBERE) / 0.7) or 0
	if flash > 0 then
		cam.Start2D()
		surface.SetDrawColor(225, 235, 255, flash)
		surface.DrawRect(0, 0, ScrW(), ScrH())
		cam.End2D()
	end
end)

local piste, joue
local function arreter()
	joue = nil
	if IsValid(piste) then piste:Stop() end
	piste = nil
end
hook.Add("Think", "iker_genjutsu_son", function()
	if not temps() or IKER_GROTTE_ACTIVE then if joue then arreter() end return end
	if joue == debut then
		if IsValid(piste) then piste:SetVolume(GetConVar("volume"):GetFloat()) end
		return
	end
	arreter()
	joue = debut
	local pour = debut
	sound.PlayFile("sound/iker/genjutsu.mp3", "noplay noblock", function(canal, _, err)
		if not IsValid(canal) then print("[iker_genjutsu] son illisible : " .. tostring(err)) return end
		if joue ~= pour then canal:Stop() return end
		piste = canal
		canal:SetVolume(GetConVar("volume"):GetFloat())
		canal:Play()
		print("[iker_genjutsu] son lancé")
	end)
end)
