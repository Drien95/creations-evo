-- Liberación de Varen : les personnages du scénario. Client seulement, 0 prop, aucun PM changé.
--   ombre    : un joueur dessiné en noir pur, liseré d'argent (silhouette de l'écho, escrimeur)
--   defait   : le Hollow se défait en lignes d'argent qui coulent vers la main de Varen (aucune arme dessinée)
--   voile    : un rideau de sable se lève entre Varen et la silhouette
--   souvenir : une ombre se dessine dans la lune (1 l'enfant au bâton, 2 le maître, 3 le premier masque)
-- Console : varen_acteurs_diag

local VERSION = "v1"
local ombre, hollow, varen = nil, nil, nil      -- joueurs désignés
local prise, rideau, souvenir = nil, nil, nil
local panne = {}

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function repere() return VarenP1 and VarenP1.repere() or nil end
local function garde(nom, f)
	return function(...)
		if panne[nom] then return end
		local ok, a, b = pcall(f, ...)
		if not ok then
			panne[nom] = true
			render.MaterialOverride(nil)
			render.SuppressEngineLighting(false)
			render.SetColorModulation(1, 1, 1)
			render.SetBlend(1)
			print("[varen_acteurs] " .. nom .. " arrêté après une erreur : " .. tostring(a))
			return
		end
		return a, b
	end
end

-- ---------- l'ombre de jeu et le Hollow qui s'efface ----------
local MAT_NOIR = CreateMaterial("varen_acteurs_noir_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "color/white", ["$model"] = 1 })
local teint = {}                                 -- joueurs dont le dessin est en cours de remplacement

local function disparu() return prise and CurTime() - prise.t or nil end
local function noircir(p)
	render.MaterialOverride(MAT_NOIR)
	render.SuppressEngineLighting(true)
	render.SetColorModulation(0.004, 0.004, 0.007)
	teint[p] = true
end
hook.Add("PrePlayerDraw", "varen_acteurs_avant", garde("avant", function(p)
	if not repere() then return end
	if p == hollow and prise then
		local k = lisse(0.3, 5.5, disparu())
		if k >= 1 then return true end             -- défait : il n'est plus là (jusqu'à l'effacement)
		render.SetBlend(1 - k)
		teint[p] = true
	elseif p == ombre then
		noircir(p)
	end
end))
hook.Add("PostPlayerDraw", "varen_acteurs_apres", garde("apres", function(p)
	if not teint[p] then return end
	teint[p] = nil
	render.MaterialOverride(nil)
	render.SuppressEngineLighting(false)
	render.SetColorModulation(1, 1, 1)
	render.SetBlend(1)
end))
local armeTeinte = nil                            -- l'arme de l'ombre est une autre entité : même traitement
local function dessinNoir(self)
	if not repere() then self:DrawModel() return end
	noircir(self)
	self:DrawModel()
	teint[self] = nil
	render.MaterialOverride(nil)
	render.SuppressEngineLighting(false)
	render.SetColorModulation(1, 1, 1)
end
local function suivreArme()
	local arme = IsValid(ombre) and ombre:GetActiveWeapon() or nil
	if arme == armeTeinte then return end
	if IsValid(armeTeinte) then armeTeinte.RenderOverride = nil end
	armeTeinte = IsValid(arme) and arme or nil
	if armeTeinte then armeTeinte.RenderOverride = dessinNoir end
end
hook.Add("Think", "varen_acteurs_arme", garde("arme", suivreArme))
local LISERE, liste = Color(196, 214, 255), {}
hook.Add("PreDrawHalos", "varen_acteurs_lisere", garde("lisere", function()
	if not repere() or not IsValid(ombre) then return end
	if ombre == LocalPlayer() and not ombre:ShouldDrawLocalPlayer() then return end
	liste[1] = ombre
	halo.Add(liste, LISERE, 1.4, 1.4, 1, true, false)
end))

-- ---------- lumière : traits d'argent ----------
local MAT_TRAIT = CreateMaterial("varen_acteurs_trait_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$additive"] = 1, ["$nocull"] = 1 })
local LUEUR = Material("sprites/light_glow02_add")
local MAT_GRAIN = CreateMaterial("varen_acteurs_grain_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "particle/particle_glow_04", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$translucent"] = 1 })
local COUL = Color(214, 226, 245, 255)
local function teinte(a, r, v, b) COUL.r, COUL.g, COUL.b, COUL.a = r or 214, v or 226, b or 245, math.Clamp(a, 0, 255) return COUL end
local function bande(a, b, large, alpha)
	render.DrawBeam(a, b, large * 3.4, 0, 1, teinte(alpha * 0.16, 130, 155, 210))
	render.DrawBeam(a, b, large, 0, 1, teinte(alpha))
end

-- ---------- le Hollow défait ----------
local FILS = 48
local function mainDe(p)
	local os = p:LookupBone("ValveBiped.Bip01_R_Hand")
	local pos = os and p:GetBonePosition(os)
	if not pos or pos:DistToSqr(p:GetPos()) < 4 then pos = p:LocalToWorld(Vector(8, -12, 38)) end
	return pos
end
-- d'où partent les fils : le Hollow s'il est désigné, sinon la crête de la dune
local function source()
	if IsValid(hollow) then return hollow:GetPos() end
	local e = repere()
	local F = VarenP2 and VarenP2.forme
	local z = F and F.surface(0, 2650)
	return e:LocalToWorld(Vector(0, 2650, (z or 300) + (F and F.H_BASE or 0)))
end
local function bezier(a, b, c, k)
	local u = 1 - k
	return a * (u * u) + b * (2 * u * k) + c * (k * k)
end
local function fils(a, depart, main, fin)     -- fin : épaisseur des traits (moindre sous les yeux de Varen)
	for i = 1, FILS do
		local g = prise.fils[i]
		local k = (a - g.retard) / g.duree
		if k > 0 and k < 1.25 then
			local p0 = depart + g.d
			local p1 = (p0 + main) / 2 + g.courbe
			local avant = bezier(p0, p1, main, math.max(0, math.min(k, 1) - 0.25))
			for j = 1, 8 do
				local u = math.Clamp(k - 0.25 + 0.25 * j / 8, 0, 1)
				local ici = bezier(p0, p1, main, u)
				bande(avant, ici, (0.6 + 1.8 * j / 8) * fin, 235 * j / 8 * (1 - lisse(1.05, 1.25, k)))
				avant = ici
			end
		end
	end
end
-- les fils coulent vers sa main et y meurent dans un éclat ; aucune arme n'est dessinée, il a la sienne en jeu
local function dessinerPrise()
	if not prise or not IsValid(varen) then return end
	local a = CurTime() - prise.t
	if a >= 10 then return end
	local main, fin = mainDe(varen), 1
	if varen == LocalPlayer() and not varen:ShouldDrawLocalPlayer() then      -- 1re personne : devant lui, en bas à droite
		local ang = EyeAngles()
		main, fin = EyePos() + ang:Forward() * 52 + ang:Right() * 20 - ang:Up() * 20, 0.28
	end
	render.SetMaterial(MAT_TRAIT)
	fils(a, source(), main, fin)
	local eclat = lisse(2.5, 5.5, a) * (1 - lisse(6.5, 9.5, a))
	if eclat > 0.03 then
		render.SetMaterial(LUEUR)
		render.DrawSprite(main, 34 * eclat * fin, 34 * eclat * fin, teinte(220 * eclat))
	end
end

-- ---------- le rideau de sable ----------
local function dessinerRideau()
	if not rideau then return end
	local a = CurTime() - rideau.t
	if a > 7 then rideau = nil return end
	local e = repere()
	render.SetMaterial(MAT_GRAIN)
	for i, g in ipairs(rideau.grains) do
		local monte = lisse(0, 1.6, a - g.retard) * (1 - 0.75 * lisse(4, 6.5, a - g.retard))
		if monte > 0.02 then
			local flotte = math.sin(a * 1.7 + i) * 9
			local pos = e:LocalToWorld(Vector(rideau.x + rideau.cx * (g.u + flotte), rideau.y + rideau.cy * (g.u + flotte),
				6 + g.h * monte))
			render.DrawSprite(pos, g.r, g.r * 0.85, teinte(70 * monte * (1 - lisse(5, 7, a)), 148, 148, 158))
		end
	end
end

hook.Add("PostDrawTranslucentRenderables", "varen_acteurs_dessin", garde("dessin", function(prof, ciel)
	if prof or ciel or not repere() or not (prise or rideau) then return end
	render.OverrideDepthEnable(true, false)
	dessinerRideau()
	render.OverrideDepthEnable(false, false)
	dessinerPrise()
end))

-- ---------- les souvenirs dans la lune (unités du disque : -1 à 1) ----------
local function trait(l, x1, y1, x2, y2, w1, w2) l[#l + 1] = { x1, y1, x2, y2, w1, w2 or w1 } end
local SOUVENIRS = {}
do
	local l = {}                                  -- l'enfant au bâton
	trait(l, -0.1, -0.5, -0.04, -0.2, 0.045) trait(l, 0.1, -0.5, 0.02, -0.2, 0.045)
	trait(l, -0.01, -0.22, 0, 0.06, 0.09, 0.07) trait(l, 0, 0.14, 0, 0.17, 0.09)
	trait(l, 0, 0.02, 0.17, -0.04, 0.035) trait(l, 0, 0.02, -0.13, -0.14, 0.032)
	trait(l, 0.1, -0.12, 0.45, 0.3, 0.016)
	SOUVENIRS[1] = l
	l = {}                                        -- le maître, la lame levée
	trait(l, -0.2, -0.62, -0.06, -0.12, 0.06) trait(l, 0.24, -0.62, 0.06, -0.12, 0.06)
	trait(l, 0, -0.18, 0.01, 0.28, 0.1, 0.15) trait(l, -0.16, 0.0, 0.05, -0.55, 0.05, 0.12)
	trait(l, 0.01, 0.43, 0.01, 0.45, 0.095) trait(l, 0.12, 0.27, 0.3, 0.4, 0.045)
	trait(l, 0.3, 0.4, 0.3, 0.52, 0.035) trait(l, 0.3, 0.5, -0.12, 0.84, 0.018, 0.004)
	trait(l, 0.22, 0.47, 0.38, 0.55, 0.018) trait(l, -0.1, 0.26, -0.22, 0.02, 0.045)
	SOUVENIRS[2] = l
	l = {}                                        -- le premier masque : l'ovale, puis les trous en clair
	trait(l, 0, 0.08, 0, -0.1, 0.34, 0.2) trait(l, 0, -0.14, 0, -0.38, 0.19, 0.07)
	local clair = {}
	trait(clair, -0.19, 0.12, -0.07, 0.07, 0.05, 0.025) trait(clair, 0.19, 0.12, 0.07, 0.07, 0.05, 0.025)
	for i = -2, 2 do trait(clair, i * 0.055, -0.2, i * 0.047, -0.31, 0.012) end
	trait(clair, 0.06, 0.42, 0.01, 0.22, 0.004, 0.012)
	SOUVENIRS[3], SOUVENIRS.clair = l, clair
end
-- un trait à bouts ronds : un quadrilatère et deux disques
local function peindreTraits(l, c, droite, haut, rayon, r, v, b, a)
	render.SetColorMaterial()
	mesh.Begin(MATERIAL_QUADS, #l * (1 + 2 * 12))
	local function point(x, y)
		mesh.Position(c + droite * (x * rayon) + haut * (y * rayon))
		mesh.Color(r, v, b, a)
		mesh.AdvanceVertex()
	end
	for _, s in ipairs(l) do
		local dx, dy = s[3] - s[1], s[4] - s[2]
		local long = math.max(math.sqrt(dx * dx + dy * dy), 0.0001)
		local px, py = -dy / long, dx / long
		point(s[1] + px * s[5], s[2] + py * s[5]) point(s[3] + px * s[6], s[4] + py * s[6])
		point(s[3] - px * s[6], s[4] - py * s[6]) point(s[1] - px * s[5], s[2] - py * s[5])
		for _, bout in ipairs({ { s[1], s[2], s[5] }, { s[3], s[4], s[6] } }) do
			for i = 0, 11 do
				local u, w = i / 12 * math.pi * 2, (i + 1) / 12 * math.pi * 2
				point(bout[1], bout[2]) point(bout[1] + math.cos(u) * bout[3], bout[2] + math.sin(u) * bout[3])
				point(bout[1] + math.cos(w) * bout[3], bout[2] + math.sin(w) * bout[3]) point(bout[1], bout[2])
			end
		end
	end
	mesh.End()
end
hook.Add("VarenLuneDessinee", "varen_acteurs_souvenir", garde("souvenir", function(c, droite, haut, _, rayon)
	if not souvenir then return end
	local a = CurTime() - souvenir.t
	if a > 7 then souvenir = nil return end
	local n = lisse(0, 1.4, a) * (1 - lisse(5, 7, a))
	render.CullMode(MATERIAL_CULLMODE_NONE)
	-- au pochoir : chaque point n'est peint qu'une fois, les bouts ronds ne se marquent pas les uns sur les autres
	render.SetStencilEnable(true)
	render.ClearStencil()
	render.SetStencilWriteMask(255) render.SetStencilTestMask(255) render.SetStencilReferenceValue(1)
	render.SetStencilCompareFunction(STENCIL_NOTEQUAL)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCIL_KEEP) render.SetStencilZFailOperation(STENCIL_KEEP)
	peindreTraits(SOUVENIRS[souvenir.n], c, droite, haut, rayon, 22, 24, 38, 225 * n)
	render.SetStencilEnable(false)
	if souvenir.n == 3 then peindreTraits(SOUVENIRS.clair, c, droite, haut, rayon, 214, 220, 236, 235 * n) end
end))

-- ---------- les effets reçus ----------
local function sonA(chemin, volume, hauteur, age)
	if age <= 1 and repere() then LocalPlayer():EmitSound(chemin, 75, hauteur, volume, CHAN_STATIC) end
end
local EFFETS = {}
EFFETS.ombre = function(_, _, n, joueur) ombre = n == 1 and IsValid(joueur) and joueur or nil end
EFFETS.hollow = function(_, _, n, joueur) hollow = n == 1 and IsValid(joueur) and joueur or nil end
EFFETS.defait = function(age, _, _, joueur)
	varen = IsValid(joueur) and joueur or LocalPlayer()
	local liste_ = {}
	for i = 1, FILS do
		local g = (i * 0.618) % 1
		local h = (i * 0.754877) % 1
		liste_[i] = { d = Vector(math.cos(i * 2.4) * 55 * h, math.sin(i * 2.4) * 55 * h, 8 + 100 * g),
			courbe = Vector(math.cos(i * 1.7) * 260 * g, math.sin(i * 1.7) * 200, 90 + 240 * h),
			retard = i / FILS * 3.6, duree = 2.1 + 1.2 * h }
	end
	prise = { t = CurTime() - age, fils = liste_ }
	sonA("physics/metal/metal_solid_impact_bullet4.wav", 1, 78, age)
end
EFFETS.voile = function(age, c)                  -- à mi-chemin entre Varen (x, y) et la silhouette (x2, y2)
	local dx, dy = c.x2 - c.x, c.y2 - c.y
	local long = math.sqrt(dx * dx + dy * dy)
	if long < 1 then dx, dy, long = 0, 1, 1 end
	local d = math.min(long * 0.5, 420)
	local grains = {}
	for i = 1, 170 do
		local g, h = (i * 0.618) % 1, (i * 0.754877) % 1
		grains[i] = { u = (g - 0.5) * 760, h = 10 + 170 * h * h, r = 22 + 46 * ((i * 0.377) % 1), retard = 1.2 * math.abs(g - 0.5) }
	end
	rideau = { t = CurTime() - age, x = c.x + dx / long * d, y = c.y + dy / long * d, cx = -dy / long, cy = dx / long, grains = grains }
	sonA("ambient/wind/wind_snippet1.wav", 1, 75, age)
end
EFFETS.souvenir = function(age, _, n)
	souvenir = { t = CurTime() - age, n = math.Clamp(n or 1, 1, 3) }
	sonA("physics/glass/glass_impact_bullet1.wav", 0.8, 135, age)
end

local function toutEteindre()
	ombre, hollow, varen, prise, rideau, souvenir = nil, nil, nil, nil, nil, nil
	panne = {}
	suivreArme()
end
hook.Add("VarenEffet", "varen_acteurs", function(nom, age, _, c, n, joueur)
	if nom == "rien" then toutEteindre() return end   -- le serveur renvoie ensuite l'ombre et le Hollow choisis
	local f = EFFETS[nom]
	if f then f(age, c, n, joueur) end
end)
hook.Add("VarenTout", "varen_acteurs", toutEteindre)

concommand.Add("varen_acteurs_diag", function()
	local pannes = table.GetKeys(panne)
	print(string.format("[varen_acteurs] %s : ombre %s, Hollow %s, lame prise %s, pannes %s", VERSION,
		IsValid(ombre) and ombre:Nick() or "personne", IsValid(hollow) and hollow:Nick() or "personne",
		tostring(prise ~= nil), #pannes > 0 and table.concat(pannes, " ") or "aucune"))
end)
if VarenSecours then VarenSecours.inscrire("acteurs", function() toutEteindre() end) end
print("[varen_acteurs] chargé " .. VERSION)
