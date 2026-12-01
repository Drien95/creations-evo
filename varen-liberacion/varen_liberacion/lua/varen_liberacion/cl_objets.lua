-- Liberación de Varen : dessin des râteliers (état 2) et des éclats de dalle (état 5). Client seulement, 0 prop.
-- Effets : rateliers (sortent du sable qui ruisselle), tombe (n épées à terre), vibre, eclats, refermer, fer qui tinte.
-- Console : varen_objets_diag

local VERSION = "v1"
local F = VarenObjets.forme
local LUNE_METAL = Vector(0.1, 0.8, 0.59):GetNormalized()
local S = { sortie = nil, tombees = 0, tombeT = nil, vibre = nil, eclats = nil, ferme = nil }
local meshes = nil
local grains = {}
local panne = false
local mesure = { images = 0, ms = 0 }

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function repere() return VarenP1 and VarenP1.repere() or nil end

-- lumière de lune peinte par sommet, la formule du métal de la rapière : diffuse, reflet en puissance 12 qui court
-- sur les tubes, un peu de ciel. « reflet » le dose (acier 0,7 ; fer 0,5 ; bois et pierre presque rien).
local ECLAT_METAL = Vector(0.34, 0.72, 0.6):GetNormalized()
local LOT = 8000                                 -- triangles par maillage
local function batir(faces, base, reflet)
	local triangles = {}
	for _, f in ipairs(faces) do
		for i = 2, #f.pts - 1 do triangles[#triangles + 1] = { f, 1, i, i + 1 } end
	end
	local liste = {}
	for debut = 1, #triangles, LOT do
		local fin = math.min(debut + LOT - 1, #triangles)
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, fin - debut + 1)
		for t = debut, fin do
			local f = triangles[t][1]
			for c = 2, 4 do
				local j = triangles[t][c]
				local n = f.ns and f.ns[j] or f.n
				local k = (0.26 + 0.46 * math.max(0, n:Dot(LUNE_METAL)) + reflet * math.abs(n:Dot(ECLAT_METAL)) ^ 12
					+ 0.1 * math.max(0, n.z)) * ((j >= 3 and f.ks) or f.k)
				mesh.Position(f.pts[j])
				mesh.Color(math.Clamp(base[1] * k, 0, 255), math.Clamp(base[2] * k, 0, 255), math.Clamp(base[3] * k, 0, 255), 255)
				mesh.AdvanceVertex()
			end
		end
		mesh.End()
		liste[#liste + 1] = m
	end
	return liste
end
-- les éclats prennent la pierre des ruines : même texture, même lumière
local function batirPierre(faces)
	local P = VarenP3.pierre
	local m = Mesh()
	mesh.Begin(m, MATERIAL_QUADS, #faces)
	for _, f in ipairs(faces) do
		for i = 1, 4 do
			local p = f.pts[i] or f.pts[3]
			local u, v = P.uv(p, f.n)
			local r, g, b = P.couleur(p, f.n, f.k * 1.15)
			mesh.Position(p)
			mesh.TexCoord(0, u, v)
			mesh.Color(math.Clamp(r, 0, 255), math.Clamp(g, 0, 255), math.Clamp(b, 0, 255), 255)
			mesh.AdvanceVertex()
		end
	end
	mesh.End()
	return { m }
end
local function tracer(liste)
	for _, m in ipairs(liste) do m:Draw() end
end
local function jeter(liste)
	for _, m in ipairs(liste) do m:Destroy() end
end
local function construire()
	local eclats = {}
	for i, e in ipairs(F.eclats()) do eclats[i] = batirPierre(e.faces) end
	local bois, fer = F.bati()
	local avecCorbeille = F.epee(true)
	meshes = { fine = batir(F.epee(false), { 204, 214, 236 }, 0.8), corbeille = batir(avecCorbeille, { 204, 214, 236 }, 0.8),
		vive = batir(avecCorbeille, { 238, 243, 255 }, 0.95),
		bois = batir(bois, { 132, 116, 108 }, 0.18), fer = batir(fer, { 150, 156, 172 }, 0.55), eclats = eclats }
end
local function detruire()
	if not meshes then return end
	jeter(meshes.fine) jeter(meshes.corbeille) jeter(meshes.vive) jeter(meshes.bois) jeter(meshes.fer)
	for _, l in ipairs(meshes.eclats) do jeter(l) end
	meshes = nil
end
local BLANC = CreateMaterial("varen_objets_mat_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$nocull"] = 1 })
local MAT_GRAIN = CreateMaterial("varen_objets_grain_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "particle/particle_glow_04", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1 })

-- les râteliers sortent l'un après l'autre, de Varen vers le bout de la piste
local function enfoui(rang)                     -- 70 u sous la dalle, puis 0
	if not S.sortie then return 70 end
	return 72 * (1 - lisse(0, 5, CurTime() - S.sortie - (rang - 1) * 1.6))
end

local matrice, locale, finale = Matrix(), Matrix(), Matrix()
local posLocale, angLocal = Vector(), Angle()
local function poser(base, x, y, z, lacet, penche, roulis)
	posLocale:SetUnpacked(x, y, z)
	angLocal:SetUnpacked(penche, lacet, roulis)
	locale:Identity()
	locale:SetTranslation(posLocale)
	locale:SetAngles(angLocal)
	finale:Set(base)
	finale:Mul(locale)
	cam.PushModelMatrix(finale)
end
-- part de chute de l'épée i (0 debout, 1 à plat), rang : sa place dans l'ordre des chutes
local function chute(rang)
	if not rang or rang > S.tombees then return 0 end
	if rang < S.tombees or not S.tombeT then return 1 end
	local a = CurTime() - S.tombeT
	local k = math.min(a / 0.55, 1) ^ 2
	if a > 0.55 then k = 1 - 0.07 * math.abs(math.sin((a - 0.55) * 11)) * (1 - lisse(0.55, 1.2, a)) end
	return k
end
local ordre = {}
for rang, i in ipairs(F.CHUTES) do ordre[i] = rang end

local function dessinerRateliers(base)
	for i, R in ipairs(F.RATELIERS) do
		local bas = enfoui(R.rang)
		if bas < 71 then
			poser(base, R.x, R.y, F.SOL - bas, R.vers > 0 and 0 or 180, 0, 0)   -- les fourches côté piste
			render.SetMaterial(BLANC)
			tracer(meshes.bois)
			tracer(meshes.fer)
			cam.PopModelMatrix()
		end
	end
	local vibre = 0
	if S.vibre then
		local a = CurTime() - S.vibre
		if a > 6 then S.vibre = nil else vibre = 2.2 * lisse(0, 0.3, a) * (1 - lisse(3, 6, a)) end
	end
	for i, E in ipairs(F.EPEES) do
		local R = F.RATELIERS[E.ratelier]
		local bas = enfoui(R.rang)
		if bas < 71 then
			local k = chute(ordre[i])
			-- debout : appuyée sur la traverse ; tombée : couchée vers la piste, la garde loin du bâti
			local x = E.x + R.vers * 5 * k
			local z = Lerp(k, F.SOL + E.haut, F.SOL + 5.4) - bas      -- à plat sur sa garde
			local penche = Lerp(k, E.penche, R.vers * 90)
			local roulis = Lerp(k, E.roulis, E.roulis * 3)
			if vibre > 0 then penche = penche + math.sin(CurTime() * 61 + i * 1.7) * vibre * (1 - k) end
			poser(base, x, E.y, z, 0, penche, roulis * (1 - k))
			render.SetMaterial(BLANC)
			tracer(E.corbeille and meshes.corbeille or meshes.fine)
			cam.PopModelMatrix()
		end
	end
end

local function dessinerEclats(base)
	if not S.eclats then return end
	local a = CurTime() - S.eclats
	local ferme = S.ferme and (CurTime() - S.ferme) or -1
	local pierre = VarenP3.pierre and VarenP3.pierre.materiau()
	if not pierre then return end
	for i, e in ipairs(F.eclats()) do
		-- chacun se lève au passage du front de la fente (8 s de la dune aux pieds), et rentre quand elle se referme
		local passe = (1880 - e.y) / 3240 * 8
		local sort = lisse(0, 0.3, a - passe)
		if ferme >= 0 then sort = sort * (1 - lisse(0, 1.2, ferme - (8 - passe) * 0.7)) end
		if sort > 0.01 then
			poser(base, 0, 0, -(1 - sort) * (e.leve + 14), 0, 0, 0)
			render.SetMaterial(pierre)
			tracer(meshes.eclats[i])
			cam.PopModelMatrix()
		end
	end
end

-- ---------- sable qui ruisselle des râteliers ----------
local COUL = Color(150, 150, 160, 255)
local point = Vector()
local function ruisseler(ancre)
	if not S.sortie then return end
	local t = CurTime()
	for i, R in ipairs(F.RATELIERS) do
		local a = t - S.sortie - (R.rang - 1) * 1.6
		if a > 0 and a < 7 then
			local force = lisse(0, 0.6, a) * (1 - lisse(5, 7, a))
			for j = 1, 26 do
				local g, h = (j * 0.618 + i * 0.31) % 1, (j * 0.7548) % 1
				local chuteGrain = (a * (0.9 + 0.5 * h) + g) % 1
				local sommet = 58 - enfoui(R.rang)
				if sommet > 4 then
					point:SetUnpacked(R.x + (h - 0.5) * 22 + R.vers * chuteGrain * 8, R.y + (g - 0.5) * 160,
						F.SOL + sommet * (1 - chuteGrain * chuteGrain))
					COUL.a = 170 * force
					render.SetMaterial(MAT_GRAIN)
					render.DrawSprite(ancre:LocalToWorld(point), 4 + 5 * h, 6 + 7 * h, COUL)
				end
			end
		end
	end
end

local function dessiner(ancre)
	if not meshes then construire() end
	local debut = SysTime()
	matrice:Identity()
	matrice:SetTranslation(ancre:GetPos())
	matrice:SetAngles(ancre:GetAngles())
	render.FogMode(MATERIAL_FOG_NONE)
	render.CullMode(MATERIAL_CULLMODE_NONE)
	if S.sortie then dessinerRateliers(matrice) end
	dessinerEclats(matrice)
	render.CullMode(MATERIAL_CULLMODE_CCW)
	mesure.images, mesure.ms = mesure.images + 1, mesure.ms + (SysTime() - debut) * 1000
end
local function sousGarde(nom, f)
	if panne then return end
	local ok, err = pcall(f)
	if not ok then
		panne = true
		print("[varen_objets] " .. nom .. " arrêté après une erreur : " .. tostring(err))
	end
end
-- la rapière du duel (varen_duel_cl.lua) : la même épée, tenue par le milieu de la poignée.
-- main : point tenu ; axe : de la main vers la pointe ; cote : sens des quillons ; ech : taille ; part : 0 à 1 formée
local POIGNEE = 52 * 1.15                        -- hauteur du milieu de la poignée au-dessus de la pointe
local tenue, avantX, avantY, avantZ = Matrix(), Vector(), Vector(), Vector()
function VarenObjets.dessinerLame(main, axe, cote, ech, part, coupe)   -- coupe : rien au-delà de cette distance de la main
	if not meshes then construire() end
	local z = -axe
	local y = (cote - z * cote:Dot(z)):GetNormalized()
	local x = y:Cross(z)
	tenue:Identity()
	avantX:Set(x) avantX:Mul(ech)
	avantY:Set(y) avantY:Mul(-ech)               -- SetRight prend l'opposé de l'axe y
	avantZ:Set(z) avantZ:Mul(ech)
	tenue:SetForward(avantX) tenue:SetRight(avantY) tenue:SetUp(avantZ)
	tenue:SetTranslation(main - z * (POIGNEE * ech))
	-- elle se forme de la garde vers la pointe : tout ce qui dépasse la longueur atteinte est coupé
	local limite = axe:Dot(main) + (14 + POIGNEE * part) * ech
	if coupe then limite = math.min(limite, axe:Dot(main) + coupe) end
	local avant = render.EnableClipping(true)
	render.PushCustomClipPlane(-axe, -limite)
	render.CullMode(MATERIAL_CULLMODE_NONE)
	cam.PushModelMatrix(tenue)
	render.SetMaterial(BLANC)
	tracer(meshes.vive)
	cam.PopModelMatrix()
	render.CullMode(MATERIAL_CULLMODE_CCW)
	render.PopCustomClipPlane()
	render.EnableClipping(avant)
	return main + axe * (POIGNEE * ech * part)   -- la pointe, pour son éclat
end

-- un éclat de dalle en vol (duel) : le maillage d'un des éclats, ramené sur son centre
local centres = {}
local vol, volCentre = Matrix(), Matrix()
function VarenObjets.dessinerDebris(i, pos, angle, ech)
	if not meshes then construire() end
	local pierre = VarenP3.pierre and VarenP3.pierre.materiau()
	local e = F.eclats()[i]
	if not pierre or not e then return end
	if not centres[i] then
		local f = e.faces[1]                     -- la plaque est le premier bloc : ses 54 faces
		local c, n = Vector(0, 0, 0), 0
		for k = 1, math.min(54, #e.faces) do
			for _, p in ipairs(e.faces[k].pts) do c:Add(p) n = n + 1 end
		end
		c:Div(n)
		centres[i] = -c
	end
	vol:Identity()
	vol:SetTranslation(pos)
	vol:SetAngles(angle)
	vol:Scale(Vector(ech, ech, ech))
	volCentre:Identity()
	volCentre:SetTranslation(centres[i])
	vol:Mul(volCentre)
	render.CullMode(MATERIAL_CULLMODE_NONE)
	cam.PushModelMatrix(vol)
	render.SetMaterial(pierre)
	tracer(meshes.eclats[i])
	cam.PopModelMatrix()
	render.CullMode(MATERIAL_CULLMODE_CCW)
end

-- l'enfoui passe sous la dalle : la dalle dessinée écrit la profondeur et le cache
hook.Add("PostDrawOpaqueRenderables", "varen_objets", function(prof, ciel)
	if prof or ciel or not (S.sortie or S.eclats) then return end
	local ancre = repere()
	if ancre then sousGarde("dessin", function() dessiner(ancre) end) end
end)
hook.Add("PostDrawTranslucentRenderables", "varen_objets_sable", function(prof, ciel)
	if prof or ciel or not S.sortie or CurTime() - S.sortie > 12 then return end
	local ancre = repere()
	if ancre then sousGarde("sable", function() ruisseler(ancre) end) end
end)

-- ---------- sons : le fer ----------
local minuteries = 0
local function sonner(delai, i, chemin, volume, hauteur)
	minuteries = minuteries % 40 + 1
	timer.Create("varen_objets_son_" .. minuteries, math.max(delai, 0.01), 1, function()
		local ancre = repere()
		local R = F.RATELIERS[i]
		if not ancre or not R then return end
		sound.Play(chemin, ancre:LocalToWorld(Vector(R.x, R.y, 40)), 82, hauteur, volume)
	end)
end
local function couperSons()
	for i = 1, 40 do timer.Remove("varen_objets_son_" .. i) end
end

local EFFETS = {}
EFFETS.rateliers = function(age)
	S.sortie = CurTime() - age
	if age > 1 then return end
	for i, R in ipairs(F.RATELIERS) do
		local d = (R.rang - 1) * 1.6
		sonner(d + 0.1, i, "physics/surfaces/sand_impact_bullet2.wav", 1, 70)
		sonner(d + 2.6, i, "physics/metal/metal_box_impact_bullet1.wav", 0.7, 150 + 7 * i)
		sonner(d + 4.4, i, "physics/metal/metal_solid_impact_bullet4.wav", 0.55, 165 + 5 * i)
	end
end
EFFETS.tombe = function(age, n)
	S.tombees = math.Clamp(n or (S.tombees + 1), 0, #F.CHUTES)
	S.tombeT = CurTime() - age
	local E = F.EPEES[F.CHUTES[math.max(S.tombees, 1)]]
	if age <= 1 and E then sonner(0.55, E.ratelier, "physics/metal/weapon_impact_hard1.wav", 1, 108) end
end
EFFETS.vibre = function(age)
	if age > 1 or not S.sortie then return end
	S.vibre = CurTime()
	for i = 1, #F.RATELIERS do
		for k, h in ipairs({ 150, 188, 225 }) do sonner(0.75 + 0.04 * k, i, "physics/metal/metal_solid_impact_bullet1.wav", 0.55, h) end
	end
end
EFFETS.eclats = function(age) S.eclats, S.ferme = CurTime() - age, nil end
EFFETS.refermer = function(age) S.ferme = CurTime() - age end

local function toutEteindre()
	S = { tombees = 0 }
	panne = false
	couperSons()
end
hook.Add("VarenEffet", "varen_objets", function(nom, age, _, _, n)
	if nom == "rien" then toutEteindre() return end
	local f = EFFETS[nom]
	if f then f(age, n) end
end)
hook.Add("VarenTout", "varen_objets", function() toutEteindre() detruire() end)

concommand.Add("varen_objets_diag", function()
	print(string.format("[varen_objets] %s : râteliers %s, épées à terre %d, éclats %s (%d), %.3f ms par image sur %d images, panne %s",
		VERSION, tostring(S.sortie ~= nil), S.tombees, tostring(S.eclats ~= nil), #F.eclats(),
		mesure.ms / math.max(mesure.images, 1), mesure.images, tostring(panne)))
	mesure.images, mesure.ms = 0, 0
end)
print("[varen_objets] chargé " .. VERSION)
