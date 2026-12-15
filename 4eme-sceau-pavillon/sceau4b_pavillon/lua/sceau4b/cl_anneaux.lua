-- Client : les 3 anneaux découpés en débris (composantes soudées), qui tournent, s'emballent puis éclatent.
local CENTRE = SCEAU4B.ANNEAUX_C
local G = 600
local byte, V = string.byte, Vector
local tris, debris, halo = {}, nil, nil
-- par anneau (intérieur, méridien, extérieur) : degrés par seconde de phase sur chaque axe
local AXES = { { -4, 11, 6 }, { 1.5, -8, 2.5 }, { 1.2, 5, 0.8 } }

function SCEAU4B.anneauxVider()
	for _, l in ipairs({ debris or {}, halo and { halo } or {} }) do
		for _, d in ipairs(l) do
			for _, x in ipairs(d.mesh) do x[1]:Destroy() end
		end
	end
	tris, debris, halo = {}, nil, nil
end

-- appelé par cl_decor : un triangle des anneaux (données, décalage du premier sommet, échelle inverse, matériau)
function SCEAU4B.anneauTri(t) tris[#tris + 1] = t end

local function sommet(s, o, inv)
	local a, b, c, d, e, f = byte(s, o, o + 5)
	local x, y, z = a + b * 256, c + d * 256, e + f * 256
	if x >= 32768 then x = x - 65536 end
	if y >= 32768 then y = y - 65536 end
	if z >= 32768 then z = z - 65536 end
	return x * inv, y * inv, z * inv
end

local function composantes()
	local par = {}
	local function racine(k)
		while par[k] ~= k do
			par[k] = par[par[k]]
			k = par[k]
		end
		return k
	end
	for _, t in ipairs(tris) do
		local premier
		t.pts = {}
		for i = 0, 2 do
			local x, y, z = sommet(t.s, t.o + i * 18, t.inv)
			t.pts[i + 1] = V(x, y, z)
			local k = math.Round(x / 2) .. " " .. math.Round(y / 2) .. " " .. math.Round(z / 2)
			par[k] = par[k] or k
			if premier then par[racine(k)] = racine(premier) else premier = k end
		end
		t.k = premier
	end
	local comps, plats = {}, {}
	for _, t in ipairs(tris) do
		local plat = t.lanterne and math.abs(t.pts[1].z - 980) < 0.6 and math.abs(t.pts[2].z - 980) < 0.6 and math.abs(t.pts[3].z - 980) < 0.6
		if plat then
			plats[#plats + 1] = t
		else
			local r = racine(t.k)
			local c = comps[r]
			if not c then
				c = { tris = {}, somme = V(), n = 0, pierre = false }
				comps[r] = c
			end
			c.tris[#c.tris + 1] = t
			c.somme:Add(t.pts[1] + t.pts[2] + t.pts[3])
			c.n = c.n + 3
			c.pierre = c.pierre or not t.lanterne
		end
	end
	return comps, plats
end

local function batir(liste, c)
	local parMat, sortie = {}, {}
	for _, t in ipairs(liste) do
		parMat[t.mat] = parMat[t.mat] or {}
		table.insert(parMat[t.mat], t)
	end
	for mat, l in pairs(parMat) do
		local msh = Mesh(mat)
		mesh.Begin(msh, MATERIAL_TRIANGLES, #l)
		for _, t in ipairs(l) do
			for i = 0, 2 do SCEAU4B.sommetMesh(t.s, t.o + i * 18, t.inv, c) end
		end
		mesh.End()
		sortie[#sortie + 1] = { msh, mat }
	end
	return sortie
end

-- les filets lumineux non soudés suivent la pierre la plus proche
local function rattacher(comps)
	local pierres, seuls = {}, {}
	for _, c in pairs(comps) do
		c.c = c.somme / c.n
		table.insert(c.pierre and pierres or seuls, c)
	end
	if #pierres == 0 then return seuls end
	for _, l in ipairs(seuls) do
		local mieux, dist
		for _, p in ipairs(pierres) do
			local d = p.c:DistToSqr(l.c)
			if not dist or d < dist then mieux, dist = p, d end
		end
		table.Add(mieux.tris, l.tris)
	end
	return pierres
end

function SCEAU4B.anneauxBatir()
	if #tris == 0 then return end
	local comps, plats = composantes()
	local liste = {}
	for _, c in ipairs(rattacher(comps)) do
		local d = c.c:Distance(CENTRE)
		liste[#liste + 1] = { c = c.c, anneau = d < 290 and 1 or d < 390 and 2 or 3, mesh = batir(c.tris, c.c) }
	end
	table.sort(liste, function(a, b) return a.c.x * 7 + a.c.y * 3 + a.c.z < b.c.x * 7 + b.c.y * 3 + b.c.z end)
	debris = liste
	if #plats > 0 then halo = { c = CENTRE, mesh = batir(plats, CENTRE) } end
	print(string.format("[sceau4b] anneaux : %d débris, %d triangles.", #liste, #tris))
	tris = {}
end

local function angle(anneau, phase)
	local a = AXES[anneau]
	return Angle(a[1] * phase % 360, a[2] * phase % 360, a[3] * phase % 360)
end

-- (15/12) aucune allocation par image : une matrice par débris (d.M), un Angle et un Vector de travail réutilisés
local ANG, TV = Angle(), V()
local sin, cos = math.sin, math.cos
local function matriceRonde(d, phase, tx, ty, tz)
	local m = d.M
	if not m then m = Matrix() d.M = m end
	if not d.dc then d.dc = d.c - CENTRE end
	local a = AXES[d.anneau]
	ANG:SetUnpacked(a[1] * phase % 360, a[2] * phase % 360, a[3] * phase % 360)
	m:Identity()
	if tx then TV:SetUnpacked(tx, ty, tz) m:SetTranslation(TV) end      -- tremblement : décalage en repère monde, avant le reste
	m:Translate(CENTRE)
	m:Rotate(ANG)
	m:Translate(d.dc)
	return m
end

-- hauteur du sol de la scène sous un point (coques seulement ; rien = le débris part dans l'eau)
local function sol(origine, x, y)
	-- les coques loin du joueur sont non solides (sh_activation) : les rendre solides le temps de cette trace
	SCEAU4B.coquesActiverPres(origine.x + x, origine.y + y, origine.z, 40)
	local tr = util.TraceLine({ start = origine + V(x, y, 600), endpos = origine + V(x, y, -390), ignoreworld = true,
		filter = function(e) return e:GetClass() == SCEAU4B.CLASSE end })
	return tr.Hit and (tr.HitPos.z - origine.z + 10) or -420
end

local function hasard(k, mini, maxi, n) return util.SharedRandom("sceau4b_deb" .. k, mini, maxi, n) end

-- trajectoire calculée une fois : jamais plus loin que 520 u de l'axe, donc jamais vers le temple (602 u)
local function lancer(origine, boum)
	local phase = SCEAU4B.phase(boum)
	for k, d in ipairs(debris) do
		local p = matriceRonde(d, phase):GetTranslation()
		local r0, th0 = math.sqrt(p.x * p.x + p.y * p.y), math.atan2(p.y, p.x)
		local r1, th1 = hasard(k, 60, 440, 1), th0 + hasard(k, -0.6, 0.6, 2)
		local vz = hasard(k, 60, 460, 3)
		local bas = sol(origine, math.cos(th1) * r1, math.sin(th1) * r1)
		d.vol = { r0 = r0, th0 = th0, r1 = r1, th1 = th1, z0 = p.z, vz = vz, bas = bas,
			bosse = math.max(0, 520 - math.max(r0, r1)) * hasard(k, 0.3, 1, 4),
			T = (vz + math.sqrt(vz * vz + 2 * G * math.max(p.z - bas, 1))) / G,
			a0 = angle(d.anneau, phase), tour = V(hasard(k, -220, 220, 5), hasard(k, -220, 220, 6), hasard(k, -220, 220, 7)) }
	end
	debris.boum = boum
end

local function matriceVol(d, s)
	local v = d.vol
	s = math.min(s, v.T)
	local u = s / v.T
	local r = v.r0 + (v.r1 - v.r0) * u + v.bosse * sin(math.pi * u)
	local th = v.th0 + (v.th1 - v.th0) * u
	local m = d.M
	if not m then m = Matrix() d.M = m end
	m:Identity()
	TV:SetUnpacked(cos(th) * r, sin(th) * r, math.max(v.z0 + v.vz * s - G / 2 * s * s, v.bas))
	m:SetTranslation(TV)
	local a = v.a0
	ANG:SetUnpacked(a.p + v.tour.x * s, a.y + v.tour.y * s, a.r + v.tour.z * s)
	m:Rotate(ANG)
	return m
end

local function dessinerPiece(p, m)
	cam.PushModelMatrix(m, true)
	for _, x in ipairs(p.mesh) do
		render.SetMaterial(x[2])
		x[1]:Draw()
	end
	cam.PopModelMatrix()
end

-- appelé par cl_decor.dessiner : sert au décor et à son reflet dans l'eau.
-- Les matrices ne dépendent que du temps : calculées une fois par image, le reflet (2e appel) les réutilise.
local imageM, halM = -1, nil
local function majMatrices(t)
	local boum = GetGlobalFloat("sceau4b_boum", 0)
	if boum > 0 and t >= boum then
		if debris.boum ~= boum then lancer(SCEAU4B.etat.origine, boum) end
		for _, d in ipairs(debris) do matriceVol(d, t - boum) end
		halM = nil
		return
	end
	local phase = SCEAU4B.phase(t)
	local acc = GetGlobalFloat("sceau4b_acc", 0)
	local tremble = acc > 0 and math.Clamp((t - acc - 7) / 7, 0, 1) ^ 2 * 7 or 0
	for k, d in ipairs(debris) do
		if tremble > 0 then
			matriceRonde(d, phase, sin(t * 47 + k) * tremble, sin(t * 53 + k * 2) * tremble, sin(t * 61 + k * 3) * tremble)
		else
			matriceRonde(d, phase)
		end
	end
	if halo then
		local m = halo.M
		if not m then m = Matrix() halo.M = m end
		m:Identity()
		m:Translate(CENTRE)
		ANG:SetUnpacked(0, phase * 14 % 360, 0)
		m:Rotate(ANG)
		halM = m
	else
		halM = nil
	end
end

function SCEAU4B.anneauxDessiner()
	if not debris then return end
	local f = FrameNumber()
	if f ~= imageM then
		imageM = f
		majMatrices(CurTime())
	end
	for _, d in ipairs(debris) do dessinerPiece(d, d.M) end
	if halM then dessinerPiece(halo, halM) end
end
