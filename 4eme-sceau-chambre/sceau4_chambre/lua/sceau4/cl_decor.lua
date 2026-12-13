-- Client : décor en IMesh (chargé petit à petit), rochers mobiles, objets à états, ciel et lointain au pochoir.
local BOITE_X, BOITE_Y, BOITE_Z = 4047, 4146, 1950
local TRIS_PAR_MESH = 1500
local ECH_UV = 1 / 400
local K_CIEL = 0.25          -- homothétie de centre l'œil : même image, à portée du plan lointain

SCEAU4.etat = SCEAU4.etat or { pose = false, station = {}, visions = {}, objets = {}, manif = {} }
local meshes = {}            -- nom -> { {mesh, mat}, ... }
local charge, fil = 0, nil
local materiaux = {}
local cv_lum = CreateClientConVar("sceau4_lumiere", "1", true, false, "Luminosité du décor", 0.3, 3)

local function materiau(nom)
	local m = materiaux[nom]
	if not m then
		m = Material("sceau4/" .. nom)
		if m:IsError() then print("[sceau4] matériau absent : " .. nom) end
		materiaux[nom] = m
	end
	return m
end
SCEAU4.materiau = materiau

local function detruire()
	for _, l in pairs(meshes) do
		for _, x in ipairs(l) do x[1]:Destroy() end
	end
	meshes, charge, fil = {}, 0, nil
end
SCEAU4.detruire = detruire

local byte, sub = string.byte, string.sub
local V = Vector

-- construit un IMesh à partir de la liste des décalages de triangles
local function batir(s, debuts, i1, i2, inv, mat)
	local msh = Mesh(mat)
	mesh.Begin(msh, MATERIAL_TRIANGLES, i2 - i1 + 1)
	local pos, nrm = V(), V()
	for t = i1, i2 do
		local base = debuts[t]
		for k = 0, 2 do
			local a, b, c, d, e, f, nx, ny, nz, tx, ty, tz, sg, u1, u2, v1, v2, col = byte(s, base + k * 18, base + k * 18 + 17)
			local x, y, z = a + b * 256, c + d * 256, e + f * 256
			if x >= 32768 then x = x - 65536 end
			if y >= 32768 then y = y - 65536 end
			if z >= 32768 then z = z - 65536 end
			if nx > 127 then nx = nx - 256 end
			if ny > 127 then ny = ny - 256 end
			if nz > 127 then nz = nz - 256 end
			if tx > 127 then tx = tx - 256 end
			if ty > 127 then ty = ty - 256 end
			if tz > 127 then tz = tz - 256 end
			if sg > 127 then sg = -1 else sg = 1 end
			local u, v = u1 + u2 * 256, v1 + v2 * 256
			if u >= 32768 then u = u - 65536 end
			if v >= 32768 then v = v - 65536 end
			pos:SetUnpacked(x * inv, y * inv, z * inv)
			nrm:SetUnpacked(nx / 127, ny / 127, nz / 127)
			mesh.Position(pos)
			mesh.Normal(nrm)
			mesh.TexCoord(0, u * ECH_UV, v * ECH_UV)
			mesh.Color(col, col, col, 255)
			mesh.UserData(tx / 127, ty / 127, tz / 127, sg)
			mesh.AdvanceVertex()
		end
	end
	mesh.End()
	return msh
end

local function centre2(s, base)
	local x, y, z = 0, 0, 0
	for k = 0, 2 do
		local i = base + k * 18
		x, y, z = x + SCEAU4.i16(s, i), y + SCEAU4.i16(s, i + 2), z + SCEAU4.i16(s, i + 4)
	end
	return x * x + y * y + z * z
end

-- trier : du plus loin au plus près de l'origine (lointain dessiné sans écrire la profondeur)
local function charger(nom, dat, trier)
	local s = SCEAU4.lire(dat or nom)
	if not s then return end
	local nmat, echelle = byte(s, 1), 0
	local b1, b2, b3, b4 = byte(s, 4, 7)
	local e = (b4 % 128) * 2 + math.floor(b3 / 128)
	echelle = e == 0 and 0 or (1 + ((b3 % 128) * 65536 + b2 * 256 + b1) / 8388608) * 2 ^ (e - 127)
	local i, liste = 8, {}
	meshes[dat or nom] = liste
	for _ = 1, nmat do
		local n = byte(s, i)
		local mat = materiau(sub(s, i + 1, i + n))
		i = i + 1 + n
		local a, b, c, d = byte(s, i, i + 3)
		local nv = a + b * 256 + c * 65536 + d * 16777216
		i = i + 4
		local debuts = {}
		for t = 1, nv / 3 do debuts[t] = i + (t - 1) * 54 end
		coroutine.yield()
		if trier then
			local dist = {}
			for t = 1, #debuts do dist[debuts[t]] = centre2(s, debuts[t]) end
			table.sort(debuts, function(x, y) return dist[x] > dist[y] end)
		end
		for t = 1, #debuts, TRIS_PAR_MESH do
			liste[#liste + 1] = { batir(s, debuts, t, math.min(#debuts, t + TRIS_PAR_MESH - 1), 1 / echelle, mat), mat }
			coroutine.yield()
		end
		i = i + nv * 18
	end
end

local function lister()
	local l = {}
	for _, p in ipairs(SCEAU4.pieces) do
		l[#l + 1] = { p.nom, nil, p.salle == "ciel" or p.salle == "ile" }
		if p.lod then l[#l + 1] = { p.nom, p.nom .. "_lod" } end
	end
	for _, m in ipairs(SCEAU4.mobiles) do l[#l + 1] = { m.nom } end
	for _, o in ipairs(SCEAU4.objets) do l[#l + 1] = { o.nom } end
	return l
end

local function toutCharger()
	local depart, palier = SysTime(), 0
	local l = lister()
	for k, x in ipairs(l) do
		charger(x[1], x[2], x[3])
		charge = k / #l
		if math.floor(charge * 4) > palier then
			palier = math.floor(charge * 4)
			print(string.format("[sceau4] affichage %d %% (%.1f s)", palier * 25, SysTime() - depart))
		end
		coroutine.yield()
	end
	charge = 1
	print(string.format("[sceau4] décor chargé en %.1f s, pire image %.0f ms.", SysTime() - depart, SCEAU4.pire * 1000))
end

hook.Add("Think", "sceau4_charge", function()
	if not SCEAU4.etat.pose then
		if fil or charge > 0 then detruire() end
		return
	end
	if charge == 0 and not fil then fil = coroutine.create(toutCharger) end
	if not fil then return end
	SCEAU4.pire = math.max(SCEAU4.pire or 0, RealFrameTime())
	local fin = SysTime() + 0.004
	repeat
		local ok, err = coroutine.resume(fil)
		if not ok then
			ErrorNoHalt("[sceau4] chargement : " .. tostring(err) .. "\n")
			fil, charge = nil, 1
		elseif coroutine.status(fil) == "dead" then
			fil = nil
		end
	until not fil or SysTime() > fin
end)

------------------------------------------------------------------ lumière
local LUM = {
	[BOX_TOP] = { 0.78, 0.82, 0.96 }, [BOX_BOTTOM] = { 0.2, 0.2, 0.26 },
	[BOX_FRONT] = { 0.62, 0.63, 0.74 }, [BOX_BACK] = { 0.3, 0.31, 0.42 },
	[BOX_RIGHT] = { 0.4, 0.41, 0.52 }, [BOX_LEFT] = { 0.46, 0.47, 0.58 },
}

local function eclairer()
	local k = cv_lum:GetFloat() * (SCEAU4.assombrir or 1)
	render.SuppressEngineLighting(true)
	render.SetLocalModelLights()
	for face, c in pairs(LUM) do render.SetModelLighting(face, c[1] * k, c[2] * k, c[3] * k) end
end

------------------------------------------------------------------ dessin
local function dessiner(liste, matrice)
	if not liste then return end
	if matrice then cam.PushModelMatrix(matrice) end
	for _, x in ipairs(liste) do
		render.SetMaterial(x[2])
		x[1]:Draw()
	end
	if matrice then cam.PopModelMatrix() end
end

local function translation(v)
	local m = Matrix()
	m:SetTranslation(v)
	return m
end

-- position de l'œil par rapport à l'origine, ou nil s'il est hors de la boîte
local function dedans(oeil)
	if not SCEAU4.etat.pose then return end
	local d = oeil - SCEAU4.etat.origine
	if math.abs(d.x) > BOITE_X or math.abs(d.y) > BOITE_Y or d.z < -200 or d.z > BOITE_Z then return end
	return d
end
SCEAU4.dedans = dedans

local function salleDe(d)
	if d.z > 640 and d.z < 1520 then
		if d.y > -2940 and d.y < -1580 and ((d.x > -2940 and d.x < -1260) or (d.x > 1460 and d.x < 3190)) then return "briefing" end
		if d.x > -3900 and d.x < -2700 and d.y > 2650 and d.y < 3850 then return "reflet" end
	end
end

local function visible(p, d, avant)
	local a, b = p.bornes[1], p.bornes[2]
	local dx = math.max(a[1] - d.x, 0, d.x - b[1])
	local dy = math.max(a[2] - d.y, 0, d.y - b[2])
	local dz = math.max(a[3] - d.z, 0, d.z - b[3])
	local dist = dx * dx + dy * dy + dz * dz
	if dist > 4e4 then
		local loin = (avant.x > 0 and b[1] or a[1]) - d.x
		local s = loin * avant.x + ((avant.y > 0 and b[2] or a[2]) - d.y) * avant.y + ((avant.z > 0 and b[3] or a[3]) - d.z) * avant.z
		if s < 0 then return end
	end
	return dist
end

local function decor(d, salle)
	local base = translation(SCEAU4.etat.origine)
	local avant = EyeVector()
	cam.PushModelMatrix(base)
	for _, p in ipairs(SCEAU4.pieces) do
		if p.salle == salle then
			local dist = visible(p, d, avant)
			if dist then dessiner(meshes[(p.lod and dist > 9e6) and (p.nom .. "_lod") or p.nom]) end
		end
	end
	if not salle then
		for _, o in ipairs(SCEAU4.objets) do
			if SCEAU4.etat.objets[o.nom] then dessiner(meshes[o.nom]) end
		end
	end
	cam.PopModelMatrix()
	if salle then return end
	local t = SCEAU4.etat.ciel and CurTime() or 0
	for k, m in ipairs(SCEAU4.mobiles) do
		local c = m.centre
		local place = translation(SCEAU4.etat.origine + Vector(c[1], c[2], c[3]))
		if t > 0 then
			place:Translate(SCEAU4.houle(k, t))
			place:Rotate(SCEAU4.roulis(k, t))
		end
		dessiner(meshes[m.nom], place)
	end
end

------------------------------------------------------------------ ciel
local COINS = {}
do
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = 0, 1 do COINS[x .. "," .. y .. "," .. z] = Vector(x * BOITE_X, y * BOITE_Y, z * (BOITE_Z + 250) - 200 * (1 - z)) end
		end
	end
end
local FACES = {}
do
	local function q(a, b, c, d) FACES[#FACES + 1] = { COINS[a], COINS[b], COINS[c], COINS[d] } end
	q("-1,-1,0", "1,-1,0", "1,-1,1", "-1,-1,1")
	q("1,1,0", "-1,1,0", "-1,1,1", "1,1,1")
	q("-1,1,0", "-1,-1,0", "-1,-1,1", "-1,1,1")
	q("1,-1,0", "1,1,0", "1,1,1", "1,-1,1")
	q("-1,-1,1", "1,-1,1", "1,1,1", "-1,1,1")
end

local function marquer(origine)
	render.SetColorMaterial()
	cam.PushModelMatrix(translation(origine))
	for _, f in ipairs(FACES) do
		render.DrawQuad(f[1], f[2], f[3], f[4])
		render.DrawQuad(f[4], f[3], f[2], f[1])
	end
	cam.PopModelMatrix()
end

local glisse = Matrix()
local function contenuCiel(oeil, origine)
	local autour = Matrix()
	autour:SetTranslation(oeil + (origine - oeil) * K_CIEL)
	autour:Scale(Vector(K_CIEL, K_CIEL, K_CIEL))
	render.OverrideDepthEnable(true, false)
	local strie = materiau("ciel_strie")
	glisse:SetTranslation(Vector((CurTime() * 0.0025) % 1, 0, 0))
	strie:SetMatrix("$basetexturetransform", glisse)   -- les nuages peints défilent
	dessiner(meshes.ciel, autour)
	dessiner(meshes.loin, autour)
	local t = SCEAU4.etat.ciel and CurTime() or 0
	local k = 0
	for _, p in ipairs(SCEAU4.pieces) do
		if p.salle == "ile" then
			k = k + 1
			local derive = Vector(math.sin(t * 0.018 + k * 2.1) * 1500, math.cos(t * 0.015 + k * 1.3) * 1500, math.sin(t * 0.05 + k) * 320)
			local m = Matrix()
			m:Set(autour)
			m:Translate(derive)
			if p.centre then              -- rotation lente autour de son propre centre
				local c = Vector(p.centre[1], p.centre[2], p.centre[3])
				m:Translate(c)
				m:Rotate(Angle(math.sin(t * 0.04 + k) * 5, (t * (k % 2 == 0 and 0.8 or -0.8)) % 360, 0))
				m:Translate(-c)
			end
			dessiner(meshes[p.nom], m)
			-- un morceau se détache de temps en temps et tombe
			local cycle = (t + k * 7.3) % (31 + k * 3)
			if t > 0 and cycle < 9 and p.centre then
				local mob = SCEAU4.mobiles[(math.floor((t + k * 7.3) / (31 + k * 3)) + k) % #SCEAU4.mobiles + 1]
				local chute = Matrix()
				chute:Set(autour)
				chute:Translate(Vector(p.centre[1], p.centre[2], p.centre[3] - 900 - 55 * cycle * cycle) + derive)
				chute:Rotate(Angle(cycle * 23, cycle * 11, cycle * 17))
				chute:Scale(Vector(2.5, 2.5, 2.5))
				dessiner(mob and meshes[mob.nom], chute)
			end
		end
	end
	render.OverrideDepthEnable(false)
end

local function ciel(oeil)
	local origine = SCEAU4.etat.origine
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(1)
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)
	render.SetStencilZFailOperation(STENCILOPERATION_KEEP)
	render.SetStencilPassOperation(STENCILOPERATION_REPLACE)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.OverrideColorWriteEnable(true, false)
	render.OverrideDepthEnable(true, false)
	marquer(origine)
	render.OverrideDepthEnable(false)
	render.OverrideColorWriteEnable(false)
	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)
	render.SetStencilPassOperation(STENCILOPERATION_KEEP)
	render.ClearBuffersObeyStencil(0, 0, 0, 255, true)
	contenuCiel(oeil, origine)
	render.SetStencilEnable(false)
end

hook.Add("PostDrawOpaqueRenderables", "sceau4_decor", function(profondeur, fondCiel, ciel3d)
	if fondCiel or ciel3d or charge <= 0 then return end
	local oeil = EyePos()
	local d = dedans(oeil)
	if not d then return end
	local salle = salleDe(d)
	render.FogMode(MATERIAL_FOG_NONE)
	eclairer()
	decor(d, salle)
	if not salle and not profondeur then ciel(oeil) end
	render.SuppressEngineLighting(false)
end)

------------------------------------------------------------------ état
net.Receive("sceau4_etat", function()
	SCEAU4.etat = net.ReadTable()
	if SCEAU4.surEtat then SCEAU4.surEtat() end
end)
local function demander()
	net.Start("sceau4_etat")
	net.SendToServer()
end
hook.Add("InitPostEntity", "sceau4_etat", demander)
if IsValid(LocalPlayer()) then demander() end
hook.Add("ShutDown", "sceau4_fin", detruire)

concommand.Add("sceau4_diag", function()
	local n, tris = 0, 0
	for _, l in pairs(meshes) do n = n + #l end
	for _, p in ipairs(SCEAU4.pieces) do tris = tris + p.tri end
	local d = SCEAU4.etat.pose and dedans(EyePos())
	print(string.format("[sceau4] posé=%s chargé=%d%% mesh=%d tri=%d dans la boîte=%s coques=%d ips=%d",
		tostring(SCEAU4.etat.pose), charge * 100, n, tris, tostring(d and true or false),
		#ents.FindByClass(SCEAU4.CLASSE), 1 / math.max(RealFrameTime(), 0.001)))
end)
