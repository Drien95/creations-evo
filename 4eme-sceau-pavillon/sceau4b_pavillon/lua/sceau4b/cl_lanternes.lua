-- Client : lanternes pendulaires (balancement au gré du vent), étincelles et étoiles à quatre branches.
-- sceau4b_lanternes_vie 0/1 (0 = immobiles). Le verre et le papier d'une lanterne sont un mesh à part (cl_decor les trie),
-- accroché au sommet du verre ; le cadre reste fixe. Lumières et halos suivent via SCEAU4B.lanternePos.
local cv = CreateClientConVar("sceau4b_lanternes_vie", "1", true, false, "Les lanternes se balancent", 0, 1)
local V = Vector
local TRAIT = Material("trails/laser")
local LUEUR = Material("sprites/light_glow02_add")
local VENT = { x = math.cos(0.45), y = math.sin(0.45) }   -- direction du vent (la même que cl_vent)
local PORTEE_DESSIN = 6000
local PORTEE_ETINCELLES = 1500

local function graine(l) return math.sin(l.p.x * 0.0137 + l.p.y * 0.0071) * 10 end

-- une fois par image : la force de la rafale et le temps
local image, rafale, temps = -1, 0, 0
local oeilX, oeilY, oeilZ = 0, 0, 0       -- oeil relatif à l'origine du décor (une fois par image)
local function imageCourante()
	if image == FrameNumber() then return end
	image, temps = FrameNumber(), CurTime()
	rafale = SCEAU4B.rafale and SCEAU4B.rafale(temps) or 0.5
	local e = SCEAU4B.etat
	local eye = EyePos()
	if e and e.origine then oeilX, oeilY, oeilZ = eye.x - e.origine.x, eye.y - e.origine.y, eye.z - e.origine.z end
end
local GEL2 = 2500 * 2500                  -- au-delà : lanterne figée (sa dernière position), sans calcul de pendule

-- place la lanterne : l.pos (centre du mesh, relatif à l'origine du décor) et l.M (matrice de dessin)
local function placer(l)
	if l.img == FrameNumber() then return end
	l.img = FrameNumber()
	imageCourante()
	local pv = l.pv
	l.pos = l.pos or V()
	if not pv or not cv:GetBool() or not SCEAU4B.P.pendule then
		l.pos:SetUnpacked(l.p.x, l.p.y, l.p.z)
		if l.M then l.M:Identity() l.M:SetTranslation(l.p) end
		return
	end
	local ex, ey, ez = l.p.x - oeilX, l.p.y - oeilY, l.p.z - oeilZ
	if ex * ex + ey * ey + ez * ez > GEL2 and l.fige then return end
	l.fige = true
	local ph = l.graine
	local w = 2.6 + 0.5 * math.sin(ph)                       -- pulsation du pendule : lente, gracieuse
	local a1 = 0.035 + 0.09 * rafale + 0.045 * (0.5 + rafale) * math.sin(temps * w + ph)      -- le long du vent
	local a2 = 0.035 * (0.5 + rafale) * math.sin(temps * (w * 0.81) + ph * 2)                 -- en travers
	local tx, ty = VENT.x * a1 - VENT.y * a2, VENT.y * a1 + VENT.x * a2
	local th = math.sqrt(tx * tx + ty * ty)
	local c, s = math.cos(th), math.sin(th)
	local kx, ky = 0, 0
	if th > 1e-5 then kx, ky = ty / th, -tx / th end        -- axe = (ty, -tx, 0) / |t|
	local dz = l.p.z - pv.z                                  -- négatif : le corps pend sous le sommet
	l.pos:SetUnpacked(pv.x + ky * dz * s, pv.y - kx * dz * s, pv.z + dz * c)
	local m, u = l.M, 1 - c
	m:SetField(1, 1, c + u * kx * kx) m:SetField(1, 2, u * kx * ky) m:SetField(1, 3, s * ky)
	m:SetField(2, 1, u * kx * ky) m:SetField(2, 2, c + u * ky * ky) m:SetField(2, 3, -s * kx)
	m:SetField(3, 1, -s * ky) m:SetField(3, 2, s * kx) m:SetField(3, 3, c)
	m:SetTranslation(l.pos)
end

-- position de la lumière d'une lanterne (relative à l'origine du décor)
function SCEAU4B.lanternePos(l)
	if l.pv then placer(l) return l.pos end
	return l.p
end

function SCEAU4B.lanternesDetruire()
	for _, l in ipairs(SCEAU4B.lanternes) do
		for _, x in ipairs(l.meshes or {}) do if IsValid(x[1]) then x[1]:Destroy() end end
		l.meshes, l.pv, l.M = nil, nil, nil
	end
end

local function sommetMax(l)
	local zmax = -1e9
	for _, t in ipairs(l.tris) do
		for k = 0, 2 do zmax = math.max(zmax, SCEAU4B.i16(t.s, t.o + k * 18 + 4) * t.inv) end
	end
	return zmax
end

-- appelé par cl_decor (dans le fil de chargement) quand tout le décor est lu
function SCEAU4B.lanternesBatir()
	for _, l in ipairs(SCEAU4B.lanternes) do
		if #l.tris > 0 then
			l.pv = V(l.p.x, l.p.y, sommetMax(l))
			l.graine, l.M, l.meshes = graine(l), Matrix(), {}
			local parMat = {}
			for _, t in ipairs(l.tris) do
				parMat[t.mat] = parMat[t.mat] or {}
				table.insert(parMat[t.mat], t)
			end
			for mat, liste in pairs(parMat) do
				local msh = Mesh(mat)
				mesh.Begin(msh, MATERIAL_TRIANGLES, #liste)
				for _, t in ipairs(liste) do
					for k = 0, 2 do SCEAU4B.sommetMesh(t.s, t.o + k * 18, t.inv, l.p) end
				end
				mesh.End()
				l.meshes[#l.meshes + 1] = { msh, mat }
			end
			l.tris = {}                                        -- les données brutes ne servent plus
			coroutine.yield()
		end
	end
end

-- appelée par cl_decor, dans la matrice de l'origine du décor (et dans le miroir : reflet = true). Seules les lanternes proches et dans le
-- cône de vue sont placées et dessinées ; la lumière de chacune réutilise la même table.
local LUM1 = { { type = MATERIAL_LIGHT_POINT, color = V(), pos = V(), fiftyPercentDistance = 80, zeroPercentDistance = 320 } }
function SCEAU4B.lanternesDessiner(reflet)
	local e = SCEAU4B.etat
	if not e.origine then return end
	imageCourante()
	SCEAU4B.majVue()
	local P = SCEAU4B.P
	local portee2 = P.porteeLanterne * P.porteeLanterne
	local fv = EyeVector()
	local o, nm = e.origine, 0
	local L = LUM1[1]
	for _, l in ipairs(SCEAU4B.lanternes) do
		if l.meshes then
			local ex, ey, ez = l.p.x - oeilX, l.p.y - oeilY, l.p.z - oeilZ
			if ex * ex + ey * ey + ez * ez < portee2 and SCEAU4B.sphereVue(l.p.x, l.p.y, l.p.z, 80, oeilX, oeilY, oeilZ, fv.x, fv.y, fv.z) then
				placer(l)
				if reflet then
					render.SetLocalModelLights()
				else
					local k = 4 * (l.f or 1)
					L.color:SetUnpacked(k, k * 0.5, k * 0.16)
					L.pos:SetUnpacked(o.x + l.pos.x, o.y + l.pos.y, o.z + l.pos.z)
					render.SetLocalModelLights(LUM1)
				end
				cam.PushModelMatrix(l.M, true)
				render.SetColorModulation(1, 0.74 - 0.12 * math.min(l.f or 1, 1), 0.46 - 0.16 * math.min(l.f or 1, 1))   -- papier orangé chaud, pas blanc
				for _, x in ipairs(l.meshes) do
					render.SetMaterial(x[2])
					x[1]:Draw()
					nm = nm + 1
				end
				cam.PopModelMatrix()
			end
		end
	end
	render.SetColorModulation(1, 1, 1)
	SCEAU4B.nm = SCEAU4B.nm + nm
	render.SetLocalModelLights()
end

-- étoile à quatre branches, dessinée à plat face à la caméra (deux traits en croix) ; droite/haut calculés une fois par image
local EA, EB, ER, EU, eImage = V(), V(), V(), V(), -1
function SCEAU4B.etoile(p, taille, couleur)
	if eImage ~= FrameNumber() then
		eImage = FrameNumber()
		local ang = EyeAngles()
		ER, EU = ang:Right(), ang:Up()
	end
	render.SetMaterial(TRAIT)
	EA:SetUnpacked(p.x - ER.x * taille, p.y - ER.y * taille, p.z - ER.z * taille)
	EB:SetUnpacked(p.x + ER.x * taille, p.y + ER.y * taille, p.z + ER.z * taille)
	render.DrawBeam(EA, EB, taille * 0.2, 0, 1, couleur)
	EA:SetUnpacked(p.x - EU.x * taille, p.y - EU.y * taille, p.z - EU.z * taille)
	EB:SetUnpacked(p.x + EU.x * taille, p.y + EU.y * taille, p.z + EU.z * taille)
	render.DrawBeam(EA, EB, taille * 0.2, 0, 1, couleur)
	render.SetMaterial(LUEUR)
	SCEAU4B.ns = SCEAU4B.ns + 2
end

-- étincelles : quelques éclats par lanterne allumée, qui montent et filent avec le vent (au plus P.etincelles lanternes, dans le cône de vue)
local CE, CS, QV = Color(255, 205, 120, 255), Color(255, 225, 160, 255), V()
local cv_amb
SCEAU4B.hookZone("PostDrawTranslucentRenderables", "sceau4b_etincelles", function(fond, ciel, ciel3d)
	local e = SCEAU4B.etat
	local max = SCEAU4B.P.etincelles
	if fond or ciel or ciel3d or max <= 0 or not e.pose or e.revele < 1 or not cv:GetBool() then return end
	cv_amb = cv_amb or GetConVar("sceau4b_ambiance")
	if cv_amb and not cv_amb:GetBool() then return end
	imageCourante()
	SCEAU4B.majVue()
	local fv, o, n = EyeVector(), e.origine, 0
	render.SetMaterial(LUEUR)
	for _, l in ipairs(SCEAU4B.lanternes) do
		if l.pv and (l.f or 0) > 0.3 then
			local ex, ey, ez = l.p.x - oeilX, l.p.y - oeilY, l.p.z - oeilZ
			if ex * ex + ey * ey + ez * ez < PORTEE_ETINCELLES * PORTEE_ETINCELLES
				and SCEAU4B.sphereVue(l.p.x, l.p.y, l.p.z, 140, oeilX, oeilY, oeilZ, fv.x, fv.y, fv.z) then
				n = n + 1
				if n > max then break end
				placer(l)
				for j = 1, 2 do
					local u = (temps * (0.22 + 0.05 * j) + l.graine * 0.37 + j * 0.5) % 1
					local d = (30 + 90 * rafale) * u
					QV:SetUnpacked(o.x + l.pos.x + VENT.x * d + math.sin(u * 9 + j) * 6, o.y + l.pos.y + VENT.y * d + math.cos(u * 7 + j) * 6,
						o.z + l.pos.z + 8 + u * 85)
					local a = math.sin(math.pi * u) * math.min(l.f, 1)
					CE.a, CS.a = 235 * a, 255 * a
					SCEAU4B.etoile(QV, 5 + 2 * a, CE)
					render.DrawSprite(QV, 7 * a, 7 * a, CS)
					SCEAU4B.ns = SCEAU4B.ns + 1
				end
			end
		end
	end
end)
