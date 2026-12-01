-- Liberación de Varen, P3 : surface dessinée des Ruines. Client seulement, 0 prop.
-- Forme : varen_p3_forme.lua (commune avec la collision). Même roche que la Dalle, lumière de lune peinte par sommet.
-- Console : varen_ruines <0|1|2|3>   varen_ruines_diag

local F = VarenP3.forme
local ECHELLE_PIERRE = 210
local QUADS_PAR_LOT = 3900
local VERSION = 12
local sommets, ancre_ = nil, nil
local TEINTE_METAL = { 150, 158, 178 }              -- acier terni : l'argent vif reste aux lignes
local TEINTE_PIERRE = { 236, 235, 252 }            -- au ton des rochers de la Dalle
local BRUME = { 22, 23, 30 }                        -- couleur de l'horizon du ciel peint
local LUNE = Vector(-0.42, 0.55, 0.72):GetNormalized()
local LUNE_METAL = Vector(0.1, 0.8, 0.59):GetNormalized()
local ECLAT_METAL = Vector(0.34, 0.72, 0.6):GetNormalized()
local BLANC = CreateMaterial("varen_p3_metal", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$nocull"] = 1 })
local REFLET = Material("sprites/light_glow02_add")
local VOILE = CreateMaterial("varen_p3_voile", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1,
	["$vertexalpha"] = 1, ["$translucent"] = 1, ["$decal"] = 1, ["$nocull"] = 1 })

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function bruit3(p)
	return 0.5 * math.sin(p.x / 41 + 1.7 * math.sin(p.z / 57)) + 0.3 * math.sin(p.y / 29 + 2.1 * math.sin((p.x + p.z) / 47))
		+ 0.2 * math.sin((p.z + p.y) / 17 + 1.3 * math.sin(p.x / 23))
end

-- lumière d'un sommet : lune de trois quarts, liseré sur le flanc tourné vers l'axe, ombre au pied
local function lumiere(p, n)
	local axe = p.x > 0 and -1 or 1
	local k = 0.52 + 0.62 * math.max(0, n:Dot(LUNE)) + 0.12 * math.max(0, n.z)
		+ 0.30 * math.max(0, n.x * axe) ^ 3
	k = k * (0.62 + 0.38 * lisse(-2, 58, p.z))
	return k * (1 + 0.14 * bruit3(p) + 0.07 * bruit3(p * 3.7))
end
local function couleur(p, n, kf)
	local k = lumiere(p, n) * kf
	local loin = 0.78 * lisse(1900, 3600, math.sqrt(p.x * p.x + p.y * p.y))
	return Lerp(loin, TEINTE_PIERRE[1] * k, BRUME[1]), Lerp(loin, TEINTE_PIERRE[2] * k, BRUME[2]),
		Lerp(loin, TEINTE_PIERRE[3] * k, BRUME[3])
end

local MAT = nil
local function materiau()
	if MAT then return MAT end
	for _, nom in ipairs({ "nature/rockfloor005a", "nature/rockwall012a", "nature/rockfloor003a", "vgui/white" }) do
		local m = CreateMaterial("varen_p3_" .. string.gsub(nom, "%W", "_"), "UnlitGeneric",
			{ ["$basetexture"] = nom, ["$vertexcolor"] = 1, ["$nocull"] = 1 })
		local tex = m:GetTexture("$basetexture")
		if not m:IsError() and tex and not tex:IsError() then
			print("[varen_ruines] pierre : " .. nom)
			MAT = m
			return MAT
		end
	end
end

-- UV plaquées selon la direction dominante de la face
local function uv(p, n)
	local ax, ay, az = math.abs(n.x), math.abs(n.y), math.abs(n.z)
	if az >= ax and az >= ay then return p.x / ECHELLE_PIERRE, p.y / ECHELLE_PIERRE end
	if ax >= ay then return p.y / ECHELLE_PIERRE, p.z / ECHELLE_PIERRE end
	return p.x / ECHELLE_PIERRE, p.z / ECHELLE_PIERRE
end

VarenP3.pierre = { materiau = materiau, uv = uv, couleur = couleur }   -- la même pierre pour les éclats de dalle
local choix, maillages, mini, maxi = F.CHOIX, nil, nil, nil
local panne = false
local mesure = { images = 0, ms = 0 }
local lames, eclat = nil, nil
local voiles = {}
local function detruire()
	for _, m in ipairs(maillages or {}) do m:Destroy() end
	if lames then lames:Destroy() lames = nil end
	for _, m in ipairs(voiles) do m:Destroy() end
	voiles = {}
	maillages = nil
end

local function construire()
	local solides = F.plan(choix)
	eclat, sommets = F.eclat, F.sommets
	local quads, metal = {}, {}
	for _, s in ipairs(solides) do
		local cible = s.genre == "lame" and metal or quads
		for _, f in ipairs(s.faces) do cible[#cible + 1] = f end
	end
	if #metal > 0 then
		lames = Mesh()
		mesh.Begin(lames, MATERIAL_QUADS, #metal)
		for _, f in ipairs(metal) do
			for i = 1, 4 do
				local n = f.ns and f.ns[i] or f.n
				local k = (0.24 + 0.46 * math.max(0, n:Dot(LUNE_METAL)) + 0.7 * math.abs(n:Dot(ECLAT_METAL)) ^ 12
					+ 0.1 * math.max(0, n.z)) * ((i >= 3 and f.ks) or f.k)
				mesh.Position(f.pts[i] or f.pts[3])
				mesh.Color(math.Clamp(TEINTE_METAL[1] * k, 0, 255), math.Clamp(TEINTE_METAL[2] * k, 0, 255),
					math.Clamp(TEINTE_METAL[3] * k, 0, 255), 255)
				mesh.AdvanceVertex()
			end
		end
		mesh.End()
	end
	local liste = {}
	mini, maxi = Vector(1e9, 1e9, 1e9), Vector(-1e9, -1e9, -1e9)
	for debut = 1, #quads, QUADS_PAR_LOT do
		local nb = math.min(QUADS_PAR_LOT, #quads - debut + 1)
		local m = Mesh()
		mesh.Begin(m, MATERIAL_QUADS, nb)
		for q = debut, debut + nb - 1 do
			local f = quads[q]
			for i = 1, 4 do
				local p = f.pts[i] or f.pts[3]          -- un triangle est un quad au dernier point répété
				local u, v = uv(p, f.n)
				local k = (i >= 3 and f.ks) or f.k
				local r, g, b = couleur(p, f.n, k)
				mesh.Position(p)
				mesh.TexCoord(0, u, v)
				mesh.Color(math.Clamp(r, 0, 255), math.Clamp(g, 0, 255), math.Clamp(b, 0, 255), 255)
				mesh.AdvanceVertex()
				mini.x, mini.y, mini.z = math.min(mini.x, p.x), math.min(mini.y, p.y), math.min(mini.z, p.z)
				maxi.x, maxi.y, maxi.z = math.max(maxi.x, p.x), math.max(maxi.y, p.y), math.max(maxi.z, p.z)
			end
		end
		mesh.End()
		liste[#liste + 1] = m
		local v = Mesh()                                -- voile : calme le brun de la roche, au ton de la Dalle
		mesh.Begin(v, MATERIAL_QUADS, nb)
		for q = debut, debut + nb - 1 do
			local f = quads[q]
			for i = 1, 4 do
				local p = f.pts[i] or f.pts[3]
				local k = math.Clamp(lumiere(p, f.n) * ((i >= 3 and f.ks) or f.k), 0, 1.5)
				local loin = 0.78 * lisse(1900, 3600, math.sqrt(p.x * p.x + p.y * p.y))
				mesh.Position(p)
				mesh.Color(Lerp(loin, 104 * k, BRUME[1]), Lerp(loin, 106 * k, BRUME[2]), Lerp(loin, 122 * k, BRUME[3]), 116)
				mesh.AdvanceVertex()
			end
		end
		mesh.End()
		voiles[#voiles + 1] = v
	end
	print(string.format("[varen_ruines] v" .. VERSION .. " silhouette %d : %d solides, %d quads, %d maillages, z de %.0f à %.0f",
		choix, #solides, #quads, #liste, mini.z, maxi.z))
	return liste
end

local matrice = Matrix()
local function dessiner(prof, ciel)
	if prof or ciel or choix == 0 or not VarenP1 then return end
	local ancre = VarenP1.repere()
	if not IsValid(ancre) then return end
	local mat = materiau()
	if not mat then return end
	if not maillages then
		local debut = SysTime()
		maillages = construire()
		print(string.format("[varen_ruines] construites en %.0f ms", (SysTime() - debut) * 1000))
	end
	local debut = SysTime()
	matrice:Identity()
	matrice:SetTranslation(ancre:GetPos())
	matrice:SetAngles(ancre:GetAngles())
	render.FogMode(MATERIAL_FOG_NONE)
	cam.PushModelMatrix(matrice)
	render.SetMaterial(mat)
	for _, m in ipairs(maillages) do m:Draw() end
	render.SetMaterial(VOILE)
	for _, m in ipairs(voiles) do m:Draw() end
	local rapiere = not (VarenScene and VarenScene.etat() == 5)    -- « La faim » : la rapière brisée n'y est pas
	if lames and rapiere then
		render.SetMaterial(BLANC)
		lames:Draw()
	end
	cam.PopModelMatrix()
	-- un reflet de lune bref, seulement pour qui regarde depuis le côté de la lame (jamais depuis l'arrivée)
	if eclat and rapiere and ancre:WorldToLocal(EyePos()).y > eclat.y + 60 then
		local f = math.max(0, math.sin(CurTime() * 1.25)) ^ 14
		if f > 0.02 then
			render.SetMaterial(REFLET)
			render.DrawSprite(ancre:LocalToWorld(eclat), 26 * f, 26 * f, Color(214, 228, 255, 255 * f))
		end
	end
	mesure.images, mesure.ms = mesure.images + 1, mesure.ms + (SysTime() - debut) * 1000
end

hook.Add("PostDrawOpaqueRenderables", "varen_p3_ruines", function(prof, ciel)
	if panne then return end
	local ok, err = pcall(dessiner, prof, ciel)
	if not ok then
		panne = true
		print("[varen_ruines] arrêtées après une erreur : " .. tostring(err))
	end
end)

-- ---------- poussière : de temps en temps, un filet tombe d'un sommet brisé, poussé par le vent ----------
-- calculée d'après l'heure seule (rien à mémoriser, même image chez tous, rien à rattraper pour un arrivant)
-- halo rond du jeu, ajouté à l'image : la poussière se lit comme éclairée par la lune, jamais en tache sombre
local GRAIN = CreateMaterial("varen_p3_grain_halo", "UnlitGeneric", { ["$basetexture"] = "sprites/light_glow02",
	["$additive"] = 1, ["$translucent"] = 1, ["$vertexcolor"] = 1, ["$vertexalpha"] = 1 })
do
	local tex = GRAIN:GetTexture("$basetexture")
	print("[varen_ruines] grain de poussière : " .. ((tex and not tex:IsError()) and tex:GetName() or "TEXTURE ABSENTE"))
end
local GRAINS, DUREE, PORTEE = 46, 4.2, 2600
local poussiere = true
local function dessinerPoussiere()
	if not poussiere or not sommets then return end
	local oeil, t = ancre_:WorldToLocal(EyePos()), CurTime()
	if math.abs(oeil.x) > 3920 or math.abs(oeil.y) > 3960 or oeil.z < -200 or oeil.z > 1900 then return end
	render.SetMaterial(GRAIN)
	for i, s in ipairs(sommets) do
		if oeil:DistToSqr(s.pos) < PORTEE * PORTEE then
			local periode = 7.5 + (i * 3.7) % 5
			local depuis = (t + i * 5.3) % periode
			if depuis < DUREE + 2.4 then
				for g = 0, GRAINS - 1 do
					local age = depuis - g / GRAINS * DUREE
					if age > 0 and age < 2.4 then
						local u = age / 2.4
						local cote = math.sin(i * 2.1 + g * 1.7)
						local p = s.pos + Vector(s.r * 0.9 + 12 * age * age, cote * (4 + 9 * age) + 5 * math.sin(age * 2 + g), -40 * age - 34 * age * age)
						if p.z > 4 then
							local taille = 11 + 62 * u
							render.DrawSprite(ancre_:LocalToWorld(p), taille, taille, Color(158, 160, 182, 175 * math.sin(math.pi * u) ^ 0.7))
						end
					end
				end
			end
		end
	end
end
hook.Add("PostDrawTranslucentRenderables", "varen_p3_poussiere", function(prof, ciel)
	if prof or ciel or panne or choix == 0 or not VarenP1 then return end
	ancre_ = VarenP1.repere()
	if not IsValid(ancre_) then return end
	local ok, err = pcall(dessinerPoussiere)
	if not ok then
		poussiere = false
		print("[varen_ruines] poussière arrêtée après une erreur : " .. tostring(err))
	end
end)

concommand.Add("varen_ruines", function(_, _, args)
	local n = tonumber(args[1] or "")
	if n ~= 0 and n ~= 1 and n ~= 2 and n ~= 3 then
		print("varen_ruines <0|1|2|3> : éteint ou montre la silhouette choisie, chez toi")
		return
	end
	choix, panne = n, false
	detruire()
end)
concommand.Add("varen_ruines_diag", function()
	print(string.format("[varen_ruines] %s, dessin %.3f ms par image (processeur, %d images)",
		panne and "en panne" or ("silhouette " .. choix), mesure.ms / math.max(1, mesure.images), mesure.images))
	mesure.images, mesure.ms = 0, 0
end)
