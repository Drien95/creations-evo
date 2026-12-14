-- Le hurlement qui fige le monde et fait éclater le croc (idée 6). Le serveur donne l'heure (iker_hurle,
-- iker_hurle 0) ; la fin de la cinématique l'appelle aussi (IKER_HURLE_LOCAL). Dessin et son côté client.
local CRI, FIGE, ECLATE, REPRISE = 2.2, 3.2, 6.5, 9.5
local MORCEAUX = 46

local function lisse(k) k = math.Clamp(k, 0, 1) return k * k * (3 - 2 * k) end

local local_debut
function IKER_HURLE_LOCAL(arret) local_debut = (not arret) and CurTime() or nil end

local vu, memo = -1, nil
local function temps()
	if vu ~= FrameNumber() then
		vu = FrameNumber()
		local debut = GetGlobalFloat("iker_hurle", 0)
		if debut == 0 then debut = local_debut end
		memo = debut and CurTime() >= debut and CurTime() - debut or nil
	end
	return memo
end

-- l'heure du décor : elle ralentit au cri, s'arrête, puis repart. Les brumes et les rubans la lisent.
local fige_a
function IKER_HEURE()
	local t = temps()
	if not t or t < CRI then fige_a = nil return CurTime() end
	local depuis = CurTime() - (t - CRI)                        -- instant du cri
	if t < FIGE then
		local k = (t - CRI) / (FIGE - CRI)
		return depuis + (FIGE - CRI) * (k - k * k / 2)
	end
	local arrete = depuis + (FIGE - CRI) / 2
	if t < REPRISE then return arrete end
	return arrete + (t - REPRISE) * 0.35                        -- il ne repart qu'au ralenti
end

-- les lignes de cassure : les arêtes que se partagent deux morceaux, en filets de lumière portés par le morceau
local trait = CreateMaterial("iker_hurle_trait", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$additive"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
local LARGE = 2.6
local function cassures(pos, germes, pause)
	local vues, bords = {}, {}
	local function cle(i) return math.floor(pos[i + 1] + 0.5) .. ":" .. math.floor(pos[i + 2] + 0.5) .. ":" .. math.floor(pos[i + 3] + 0.5) end
	for g, e in ipairs(germes) do
		bords[g] = {}
		for _, t in ipairs(e.tris) do
			if pause then pause() end
			for k = 0, 2 do
				local i, j = t * 9 + k * 3, t * 9 + (k + 1) % 3 * 3
				local a, b = cle(i), cle(j)
				local nom = a < b and a .. "/" .. b or b .. "/" .. a
				local autre = vues[nom]
				if autre and autre ~= g then bords[g][#bords[g] + 1] = { t, i, j } end
				vues[nom] = g
			end
		end
	end
	return bords
end
local function filets(pos, liste, milieu)
	if #liste == 0 then return nil end
	local n = math.min(#liste, 5000)
	local m = Mesh()
	mesh.Begin(m, MATERIAL_QUADS, n)
	for k = 1, n do
		local t, i, j = liste[k][1] * 9, liste[k][2], liste[k][3]
		local function v(o) return Vector(pos[o + 1], pos[o + 2], pos[o + 3]) end
		local normale = (v(t + 3) - v(t)):Cross(v(t + 6) - v(t)):GetNormalized()
		local a, b = v(i) - milieu, v(j) - milieu
		local cote = (b - a):Cross(normale):GetNormalized() * LARGE
		for _, signe in ipairs({ 1, -1 }) do                  -- deux faces : le sens des normales n'est pas garanti
			if signe == 1 then
				for _, p in ipairs({ a + cote, b + cote, b - cote, a - cote }) do
					mesh.Position(p + normale * 1.2) mesh.Color(190, 215, 255, 255) mesh.AdvanceVertex()
				end
			end
		end
	end
	mesh.End()
	return m
end

-- le croc découpé en morceaux : chaque triangle va au germe le plus proche
local eclats
local function decouper(pause)
	local texte = IKER_TEXTE and IKER_TEXTE("iker_croc_g5.txt") or ""
	local d = texte ~= "" and (pause and IKER_JSON(texte) or util.JSONToTable(texte, true))
	if not d then print("[iker_hurle] croc absent") return {} end
	local pos, uv, col, n = d.pos, d.uv, d.col, d.n
	local centres, bas, haut = {}, math.huge, -math.huge
	for t = 0, n - 1 do
		local i = t * 9
		local c = Vector((pos[i + 1] + pos[i + 4] + pos[i + 7]) / 3, (pos[i + 2] + pos[i + 5] + pos[i + 8]) / 3,
			(pos[i + 3] + pos[i + 6] + pos[i + 9]) / 3)
		centres[t + 1] = c
		bas, haut = math.min(bas, c.z), math.max(haut, c.z)
	end
	local germes = {}
	for g = 1, MORCEAUX do                                      -- germes répartis dans la hauteur, tirés pareil chez tous
		local t = math.floor(util.SharedRandom("iker_eclat", 0, 0.999, g) * n / MORCEAUX + (g - 1) * n / MORCEAUX)
		germes[g] = { c = centres[t % n + 1], tris = {} }
	end
	for t = 1, n do
		if pause and t % 20 == 0 then pause() end
		local c, mieux, dist = centres[t], 1, math.huge
		for g = 1, MORCEAUX do
			local k = germes[g].c
			local dx, dy, dz = c.x - k.x, c.y - k.y, (c.z - k.z) * 0.7
			local d2 = dx * dx + dy * dy + dz * dz
			if d2 < dist then mieux, dist = g, d2 end
		end
		local l = germes[mieux].tris
		l[#l + 1] = t - 1
	end
	local liste = {}
	local bords = cassures(pos, germes, pause)
	for g, e in ipairs(germes) do
		if #e.tris > 0 then
			local milieu = Vector()
			for _, t in ipairs(e.tris) do milieu:Add(centres[t + 1]) end
			milieu:Div(#e.tris)
			local m = Mesh()
			mesh.Begin(m, MATERIAL_TRIANGLES, #e.tris)
			for _, t in ipairs(e.tris) do
				for s = t * 3, t * 3 + 2 do
					mesh.Position(Vector(pos[s * 3 + 1], pos[s * 3 + 2], pos[s * 3 + 3]) - milieu)
					mesh.TexCoord(0, uv[s * 2 + 1], uv[s * 2 + 2])
					mesh.Color(col[s * 3 + 1], col[s * 3 + 2], col[s * 3 + 3], 255)
					mesh.AdvanceVertex()
				end
			end
			mesh.End()
			if pause then pause() end
			local function r(nom, a, b) return util.SharedRandom(nom, a, b, g) end
			local dehors = Vector(milieu.x, milieu.y, 0):GetNormalized()
			liste[#liste + 1] = { m = m, filets = filets(pos, bords[g], milieu), c = milieu, h = (milieu.z - bas) / math.max(1, haut - bas),
				v = dehors * r("iker_ev", 260, 900) + Vector(r("iker_ex", -200, 200), r("iker_ey", -200, 200), r("iker_ez", -80, 420)),
				rot = Angle(r("iker_rp", -90, 90), r("iker_ry", -90, 90), r("iker_rr", -90, 90)) }
		end
	end
	return liste
end

-- appelé par la scène à la place du croc : place = la matrice qu'aurait eue le croc (proche ou lointain)
function IKER_HURLE_CHARGER(pause)
	if not eclats then
		local prets = decouper(pause)
		eclats = eclats or prets
	end
end
local mat, local_m = Matrix(), Matrix()
local lumiere = CreateMaterial("iker_hurle_lumiere", "UnlitGeneric",
	{ ["$basetexture"] = "sprites/light_glow02", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$additive"] = 1, ["$translucent"] = 1 })
function IKER_CROC_BRISE(place, materiau)
	local t = temps()
	if not t or t < FIGE then return false end
	eclats = eclats or decouper()
	if #eclats == 0 then return false end
	local fente = math.Clamp((t - FIGE) / (ECLATE - FIGE), 0, 1)
	local apres = math.max(0, t - ECLATE)
	local vol = (1 - math.exp(-apres * 1.6)) / 1.6 + apres * 0.02        -- le souffle, puis ils restent suspendus
	render.SetMaterial(materiau)
	for _, e in ipairs(eclats) do
		-- les fentes montent du pied vers la pointe
		local ouvre = apres > 0 and 1 or lisse((fente * 1.5 - e.h * 0.9) / 0.6)
		local p = Vector(e.c.x * (1 + 0.16 * ouvre), e.c.y * (1 + 0.16 * ouvre), e.c.z * (1 + 0.025 * ouvre)) + e.v * vol
		p.z = p.z + math.sin(apres * 0.7 + e.h * 9) * 6 * math.min(1, apres)
		local_m:Identity()
		local_m:Translate(p)
		if apres > 0 then local_m:Rotate(e.rot * vol) end
		mat:Set(place)
		mat:Mul(local_m)
		cam.PushModelMatrix(mat)
		e.m:Draw()
		local feu = apres > 0 and math.exp(-apres * 0.8) or lisse(ouvre * 1.2)
		if e.filets and feu > 0.02 then
			trait:SetVector("$color2", Vector(feu, feu, feu))
			render.SetMaterial(trait)
			e.filets:Draw()
			render.SetMaterial(materiau)
		end
		cam.PopModelMatrix()
	end
	-- la lumière enfermée dans le croc, vue par les fentes puis libérée
	local force = apres > 0 and math.exp(-apres * 1.4) or lisse(fente * 1.4)
	if force > 0.02 then
		render.SetMaterial(lumiere)
		for i = 1, #eclats, 2 do
			local e = eclats[i]
			local p = place * Vector(e.c.x * 0.4, e.c.y * 0.4, e.c.z)
			local taille = 420 + 1100 * math.min(1, apres * 3)
			render.DrawSprite(p, taille, taille, Color(215, 225, 255, 255 * force))
		end
	end
	return true
end

-- grains suspendus : le sable arrêté en plein vol
local grains
local mat_grain = CreateMaterial("iker_hurle_grain", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$additive"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
local function cuire_grains()
	grains = Mesh()
	local N = 900
	mesh.Begin(grains, MATERIAL_TRIANGLES, N)
	for i = 1, N do
		local function r(nom, a, b) return util.SharedRandom(nom, a, b, i) end
		local a, d = r("iker_ga", 0, 6.283), 90 + 2200 * math.sqrt(r("iker_gd", 0, 1))
		local p = Vector(math.cos(a) * d, math.sin(a) * d, 20 + 520 * r("iker_gz", 0, 1) ^ 2)
		local e = r("iker_ge", 1.2, 4)
		for _, q in ipairs({ Vector(0, 0, e), Vector(e, 0, -e), Vector(-e * 0.5, e, -e * 0.5) }) do
			mesh.Position(p + q)
			mesh.Color(190, 200, 235, 150)
			mesh.AdvanceVertex()
		end
	end
	mesh.End()
end

local onde = CreateMaterial("iker_hurle_onde", "UnlitGeneric",
	{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$additive"] = 1, ["$translucent"] = 1, ["$nocull"] = 1 })
local SECTEURS = 64
local BANDES = { { 0.86, 0 }, { 0.985, 1 }, { 1.0, 0 } }                 -- bord extérieur net, traîne vers l'intérieur
local function anneau(o, droite, haut, r, force)
	render.SetMaterial(onde)
	mesh.Begin(MATERIAL_QUADS, 2 * SECTEURS)
	for i = 1, 2 do
		for j = 0, SECTEURS - 1 do
			for _, q in ipairs({ { i, j }, { i, j + 1 }, { i + 1, j + 1 }, { i + 1, j } }) do
				local b, a = BANDES[q[1]], q[2] / SECTEURS * math.pi * 2
				mesh.Position(o + (droite * math.cos(a) + haut * math.sin(a)) * (r * b[1]))
				mesh.Color(175, 190, 255, force * b[2])
				mesh.AdvanceVertex()
			end
		end
	end
	mesh.End()
end

-- ondes du cri : des sphères pâles qui partent du croc et traversent le joueur
local function pied_croc()
	local c = IKER_SCENE and IKER_SCENE()
	if not c then return nil end
	for _, q in ipairs(c.pieces) do
		if q.m == "croc" then return c.origine + Vector(q.p[1], q.p[2], q.p[3]), c end
	end
end

hook.Add("PostDrawTranslucentRenderables", "iker_hurle", function(prof, ciel)
	local t = temps()
	if prof or ciel or not t or IKER_GROTTE_ACTIVE then return end
	local pied, c = pied_croc()
	if not pied or not EyePos():WithinAABox(c.mins, c.maxs) then return end
	if t > CRI then
		if not grains then cuire_grains() end
		local m = Matrix()
		m:Translate(c.origine)
		local f = lisse((t - CRI) / 1.0) * (1 - lisse((t - REPRISE) / 5))
		if f > 0 then
			mat_grain:SetVector("$color2", Vector(f, f, f))
			render.SetMaterial(mat_grain)
			cam.PushModelMatrix(m)
			grains:Draw()
			cam.PopModelMatrix()
		end
	end
	local o = pied + Vector(0, 0, 600)
	local vers = (o - EyePos()):GetNormalized()
	local droite = vers:Cross(Vector(0, 0, 1)):GetNormalized()
	local haut = droite:Cross(vers)
	for i = 0, 3 do
		for _, depart in ipairs({ CRI + i * 0.28, ECLATE + i * 0.16 }) do
			local k = (t - depart) / 1.5
			if k > 0 and k < 1 then anneau(o, droite, haut, 200 + 4200 * k, 190 * (1 - k) ^ 1.5) end
		end
	end
end)

hook.Add("RenderScreenspaceEffects", "iker_hurle", function()
	local t = temps()
	if not t or IKER_GROTTE_ACTIVE then return end
	local _, c = pied_croc()
	if not c or not EyePos():WithinAABox(c.mins, c.maxs) then return end
	-- le monde perd ses couleurs tant qu'il est figé
	local fige = lisse((t - CRI) / 0.8) * (1 - lisse((t - REPRISE) / 3))
	local sombre = lisse(t / CRI) * (1 - lisse((t - CRI) / 0.4))
	if fige > 0 or sombre > 0 then
		DrawColorModify({ ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0.015 * fige,
			["$pp_colour_brightness"] = -0.07 * sombre, ["$pp_colour_contrast"] = 1 + 0.18 * fige,
			["$pp_colour_colour"] = 1 - 0.85 * fige, ["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0 })
	end
	local cri = t > CRI and t < CRI + 1.4 and 1 - (t - CRI) / 1.4 or 0
	if cri > 0 then
		DrawMotionBlur(1 - 0.7 * cri, 0.9 * cri, 0)
		util.ScreenShake(EyePos(), 14 * cri, 30, 0.1, 100)
	elseif t > FIGE and t < ECLATE then
		local k = (t - FIGE) / (ECLATE - FIGE)
		util.ScreenShake(EyePos(), 3 * k * k, 40, 0.1, 100)
	elseif t >= ECLATE and t < ECLATE + 1.6 then
		util.ScreenShake(EyePos(), 22 * (1 - (t - ECLATE) / 1.6), 25, 0.1, 100)
	end
	local blanc = t >= ECLATE and t < ECLATE + 0.9 and 235 * (1 - (t - ECLATE) / 0.9) ^ 2 or 0
	if blanc > 0 then
		cam.Start2D()
		surface.SetDrawColor(232, 236, 255, blanc)
		surface.DrawRect(0, 0, ScrW(), ScrH())
		cam.End2D()
	end
end)

local piste, voulu
local function arreter()
	voulu = nil
	if IsValid(piste) then piste:Stop() end
	piste = nil
end
hook.Add("Think", "iker_hurle", function()
	local t = temps()
	if not t or IKER_GROTTE_ACTIVE then arreter() return end
	if t >= 16 then return end
	local _, c = pied_croc()
	if not c or not LocalPlayer():EyePos():WithinAABox(c.mins, c.maxs) then arreter() return end
	if voulu then
		if IsValid(piste) then piste:SetVolume(GetConVar("volume"):GetFloat()) end
		return
	end
	voulu = true
	local depart = RealTime()
	sound.PlayFile("sound/iker/hurle.mp3", "noplay noblock", function(canal, _, err)
		if not IsValid(canal) then print("[iker_hurle] son illisible : " .. tostring(err)) return end
		if not voulu then canal:Stop() return end
		piste = canal
		canal:SetVolume(GetConVar("volume"):GetFloat())
		canal:SetTime(t + RealTime() - depart)
		canal:Play()
		print("[iker_hurle] son lancé")
	end)
end)
