-- Rochers dans la DA des loups : facettes en aplats, contour noir (coque inversée), reflet bleu venu du vide.
local MAT = CreateMaterial("iker_em_roche_v1", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$vertexcolor"] = "1" })
local NOIR = Color(3, 5, 14)

-- tons proches des rochers pâles du build, ombres bleu nuit comme les loups
local PIERRE = { Color(24, 28, 50), Color(54, 62, 92), Color(106, 114, 138), Color(172, 174, 184) }
local GIVRE = { Color(26, 112, 232), Color(70, 176, 255), Color(160, 228, 255), Color(236, 252, 255) }

local function alea(i) return (math.sin(i * 127.1) * 43758.5453) % 1 end

local ICO, FACES = {}, {}
do
	local t = (1 + math.sqrt(5)) / 2
	for _, v in ipairs({ { -1, t, 0 }, { 1, t, 0 }, { -1, -t, 0 }, { 1, -t, 0 }, { 0, -1, t }, { 0, 1, t },
		{ 0, -1, -t }, { 0, 1, -t }, { t, 0, -1 }, { t, 0, 1 }, { -t, 0, -1 }, { -t, 0, 1 } }) do
		ICO[#ICO + 1] = Vector(v[1], v[2], v[3]):GetNormalized()
	end
	local base = { 1, 12, 6, 1, 6, 2, 1, 2, 8, 1, 8, 11, 1, 11, 12, 2, 6, 10, 6, 12, 5, 12, 11, 3, 11, 8, 7, 8, 2, 9,
		4, 10, 5, 4, 5, 3, 4, 3, 7, 4, 7, 9, 4, 9, 10, 5, 10, 6, 3, 5, 12, 7, 3, 11, 9, 7, 8, 10, 9, 2 }
	local milieux = {}
	local function milieu(a, b)
		local cle = math.min(a, b) * 100 + math.max(a, b)
		if not milieux[cle] then
			ICO[#ICO + 1] = (ICO[a] + ICO[b]):GetNormalized()
			milieux[cle] = #ICO
		end
		return milieux[cle]
	end
	for i = 1, #base, 3 do -- une subdivision : 80 facettes
		local a, b, c = base[i], base[i + 1], base[i + 2]
		local ab, bc, ca = milieu(a, b), milieu(b, c), milieu(c, a)
		for _, f in ipairs({ { a, ab, ca }, { b, bc, ab }, { c, ca, bc }, { ab, bc, ca } }) do FACES[#FACES + 1] = f end
	end
end

local function construire(triangles)
	local m = Mesh()
	mesh.Begin(m, MATERIAL_TRIANGLES, #triangles)
	for _, t in ipairs(triangles) do
		for k = 1, 3 do
			mesh.Position(t[k])
			mesh.Color(t.c.r, t.c.g, t.c.b, 255)
			mesh.AdvanceVertex()
		end
	end
	mesh.End()
	return m
end

-- rocher : dim = demi-tailles, pointe > 0 effile le haut ; lueur = direction d'où vient le reflet bleu
local function rocher(graine, dim, pointe, tons, lueur, encre)
	local sommets = {}
	for i, v in ipairs(ICO) do
		local r = 0.68 + 0.55 * alea(graine * 31 + i)
		local z = v.z * r
		local s = pointe > 0 and math.max(0.05, 1 - pointe * math.max(0, v.z + 0.25)) or 1
		local haut = (pointe > 0 and v.z > 0.85) and 1.25 or 1
		sommets[i] = Vector(v.x * r * dim.x * s, v.y * r * dim.y * s, z * dim.z * haut)
	end
	local corps, coque = {}, {}
	local soleil = Vector(-0.45, 0.3, 0.84):GetNormalized()
	for i, f in ipairs(FACES) do
		local a, b, c = sommets[f[1]], sommets[f[2]], sommets[f[3]]
		local n = (b - a):Cross(c - a):GetNormalized()
		if n:Dot(a + b + c) < 0 then n, b, c = -n, c, b end
		local jour = n:Dot(soleil) + (alea(graine + i * 7) - 0.5) * 0.35
		local couleur = tons[jour > 0.65 and 4 or jour > 0.25 and 3 or jour > -0.25 and 2 or 1]
		if lueur then
			local reflet = n:Dot(lueur)
			if reflet > 0.78 then couleur = GIVRE[2] elseif reflet > 0.55 then couleur = GIVRE[1] end
		end
		corps[#corps + 1] = { a, c, b, c = couleur } -- face avant = sens horaire vu de dehors
		local function gonfle(p) return p + p:GetNormalized() * encre end
		coque[#coque + 1] = { gonfle(a), gonfle(b), gonfle(c), c = NOIR }
	end
	return { corps = construire(corps), coque = construire(coque) }
end

local MATRICE = Matrix()
local function poser(r, pos, ang, ech)
	MATRICE:Identity()
	MATRICE:SetTranslation(pos)
	MATRICE:SetAngles(ang)
	MATRICE:Scale(Vector(ech, ech, ech))
	cam.PushModelMatrix(MATRICE)
	r.coque:Draw()
	r.corps:Draw()
	cam.PopModelMatrix()
end

local function liberer(r)
	r.coque:Destroy()
	r.corps:Destroy()
end

return { rocher = rocher, poser = poser, liberer = liberer, mat = MAT, alea = alea, PIERRE = PIERRE, GIVRE = GIVRE }
