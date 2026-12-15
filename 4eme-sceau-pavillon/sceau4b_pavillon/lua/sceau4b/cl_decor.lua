-- Client : décor en IMesh chargé petit à petit, révélé morceau par morceau au rythme du serveur.
local TRIS_PAR_MESH = 1500
local ECH_UV = 1 / 400
SCEAU4B.etat = SCEAU4B.etat or { pose = false, revele = 0 }
local meshes, charge, fil = {}, 0, nil
local descs, fusion, attente = {}, nil, false   -- descs : (morceau, matériau) lus ; fusion : décor fusionné prêt (nil = dessin par morceau)
local nFus = 0
SCEAU4B.nt, SCEAU4B.ntm = 0, 0     -- triangles du décor fusionné dessinés (cumul ; ntm = part dans le miroir), lus par sceau4b_bench
local dessines = 0                -- maillages dessinés à la dernière image (diagnostic sceau4b_zone)
local materiaux = {}
-- animation « à la peinture » : nuages, eau, brume avancent par saccades de 12 images par seconde (sceau4b_12ips 0/1)
local cv12 = CreateClientConVar("sceau4b_12ips", "0", true, false, "Nuages, eau et brume à 12 images par seconde", 0, 1)
-- v2 (15/12) : non prouvé en jeu, la valeur « 1 » sauvegardée par l'ancienne version est remise à 0 une fois
if cookie.GetNumber("sceau4b_12ips_v2", 0) ~= 1 then
	cookie.Set("sceau4b_12ips_v2", "1")
	cv12:SetInt(0)
end
function SCEAU4B.ips12() return cv12:GetBool() end
function SCEAU4B.t12()
	local t = CurTime()
	if cv12:GetBool() then return math.floor(t * 12) / 12 end
	return t
end
local cv_lum = CreateClientConVar("sceau4b_lumiere", "1", true, false, "Luminosité du décor", 0.3, 3)

local function materiau(nom)
	local m = materiaux[nom]
	if not m then
		m = Material("sceau4b/" .. nom)
		if m:IsError() then print("[sceau4b] matériau absent : " .. nom) end
		materiaux[nom] = m
	end
	return m
end

local function detruire()
	for _, l in pairs(meshes) do
		for _, x in ipairs(l) do x[1]:Destroy() end
	end
	if fusion then
		for _, g in ipairs(fusion.libres) do g.mesh:Destroy() end
		for _, c in ipairs(fusion.clusters) do
			for _, g in ipairs(c.groupes) do g.mesh:Destroy() end
		end
	end
	SCEAU4B.lanternesDetruire()
	SCEAU4B.contourDetruire()
	SCEAU4B.anneauxVider()
	meshes, charge, fil = {}, 0, nil
	descs, fusion, attente, nFus = {}, nil, false, 0
end

local byte, sub = string.byte, string.sub
local V = Vector

local pos, nrm = V(), V()
-- Matériaux dont les plans horizontaux se voient DU DESSUS mais ont leurs normales stockées vers le bas (joints de mousse de la
-- plateforme, z = -2 : mesuré dans les données, 121 triangles sur 141). Avec $nocull, la face vue est éclairée par la normale du bas
-- (lumière du dessous 0,22) : noir-vert. On retourne la normale (et le signe de tangente) au chargement.
local VUS_DU_DESSUS = { joint_mousse = true }
local retourne = false
-- un sommet des données (18 octets à la position o) envoyé au mesh en cours, décalé de -c
local function sommetMesh(s, o, inv, c)
	local a, b, c1, d, e, f, nx, ny, nz, tx, ty, tz, sg, u1, u2, v1, v2, col = byte(s, o, o + 17)
	local x, y, z = a + b * 256, c1 + d * 256, e + f * 256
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
	if retourne and nz < -64 and nx > -64 and nx < 64 and ny > -64 and ny < 64 then nx, ny, nz, sg = -nx, -ny, -nz, -sg end
	local u, v = u1 + u2 * 256, v1 + v2 * 256
	if u >= 32768 then u = u - 65536 end
	if v >= 32768 then v = v - 65536 end
	pos:SetUnpacked(x * inv, y * inv, z * inv)
	if c then pos:Sub(c) end
	nrm:SetUnpacked(nx / 127, ny / 127, nz / 127)
	mesh.Position(pos)
	mesh.Normal(nrm)
	mesh.TexCoord(0, u * ECH_UV, v * ECH_UV)
	mesh.Color(col, col, col, 255)
	mesh.UserData(tx / 127, ty / 127, tz / 127, sg)
	mesh.AdvanceVertex()
end
SCEAU4B.sommetMesh = sommetMesh

-- offs : position des sommets dans les données
local function batir(s, offs, de, nv, inv, mat)
	local msh = Mesh(mat)
	mesh.Begin(msh, MATERIAL_TRIANGLES, nv / 3)
	for k = 1, nv do sommetMesh(s, offs[de + k], inv) end
	mesh.End()
	return msh
end

-- sommets du décor fixe ; les triangles des anneaux partent dans cl_anneaux (ils bougent)
local function trier(s, i, nv, inv, mat, lanterne, papier, mobiles)
	local offs = {}
	for t = 0, nv / 3 - 1 do
		local o, anneau = i + t * 54, false
		if mobiles then
			local x, y, z = 0, 0, 0
			for k = 0, 2 do
				local a, b, c, d, e, f = byte(s, o + k * 18, o + k * 18 + 5)
				local px, py, pz = a + b * 256, c + d * 256, e + f * 256
				x = x + (px >= 32768 and px - 65536 or px)
				y = y + (py >= 32768 and py - 65536 or py)
				z = z + (pz >= 32768 and pz - 65536 or pz)
			end
			anneau = SCEAU4B.estAnneau(x * inv / 3, y * inv / 3, z * inv / 3)
		end
		if anneau then
			SCEAU4B.anneauTri({ s = s, o = o, inv = inv, mat = mat, lanterne = lanterne })
		else
			local l = (lanterne or papier) and SCEAU4B.lanterneTri(s, o, inv, papier)
			if l then          -- verre et papier d'une lanterne : mesh à part, qui se balance (cl_lanternes)
				l.tris[#l.tris + 1] = { s = s, o = o, inv = inv, mat = mat }
			else
				local n = #offs
				offs[n + 1], offs[n + 2], offs[n + 3] = o, o + 18, o + 36
			end
		end
	end
	return offs
end

local function charger(m, legacy)
	local nom = m.nom
	local s = SCEAU4B.lire(nom)
	if not s then return end
	local nmat = byte(s, 1)
	local b1, b2, b3, b4 = byte(s, 4, 7)
	local expo = (b4 % 128) * 2 + math.floor(b3 / 128)
	local echelle = expo == 0 and 0 or (1 + ((b3 % 128) * 65536 + b2 * 256 + b1) / 8388608) * 2 ^ (expo - 127)
	local i, liste = 8, {}
	meshes[nom] = liste
	local mobiles = string.sub(nom, 1, 13) == "anneau_pylone"
	for _ = 1, nmat do
		local n = byte(s, i)
		local nomMat = sub(s, i + 1, i + n)
		local mat = materiau(nomMat)
		i = i + 1 + n
		local a, b, c, d = byte(s, i, i + 3)
		local nv = a + b * 256 + c * 65536 + d * 16777216
		i = i + 4
		-- les racines de la falaise nord (matériau planche) flottent devant la paroi : retirées à l'affichage
		local racines = nomMat == "planche" and string.sub(nom, 1, 12) == "falaise_nord"
		local offs = racines and {} or trier(s, i, nv, 1 / echelle, mat, nomMat == "lanterne", nomMat == "papier", mobiles)
		SCEAU4B.contourAjouter(nom, s, offs, 1 / echelle, nomMat)
		if #offs > 0 then
			descs[#descs + 1] = { nom = nom, piece = m.piece, mat = mat, nomMat = nomMat, s = s, offs = offs, inv = 1 / echelle,
				ret = VUS_DU_DESSUS[nomMat] == true }
		end
		for fait = 0, legacy and #offs - 1 or -1, TRIS_PAR_MESH * 3 do
			local lot = math.min(TRIS_PAR_MESH * 3, #offs - fait)
			retourne = VUS_DU_DESSUS[nomMat] == true
			local msh = batir(s, offs, fait, lot, 1 / echelle, mat)
			retourne = false
			liste[#liste + 1] = { msh, mat }
			coroutine.yield()
		end
		i = i + nv * 18
	end
end

-- ---------------------------------------------------------------------------------------------------------- fusion du décor
-- (15/12) Un draw call par (matériau x paquet) au lieu d'un par (morceau x matériau). Tout le décor FIXE est refondu en gros maillages :
--  * triangles à plus de LIT u de toute lanterne : un seul jeu de maillages par matériau (« libres »), rangés par cases de CASE u ;
--  * triangles près d'une lanterne : rangés par GROUPE de 4 lanternes voisines (cluster) et par matériau ; un cluster = un réglage de
--    lumières locales, puis ses maillages. Un triangle va au cluster qui l'éclaire le plus (limite connue : près d'une frontière entre
--    deux clusters il perd la lumière de la lanterne de l'autre).
-- La fusion attend que la pose soit finie (pendant la pose, dessin par morceau, révélé un à un). Construction étalée (coroutine).
local CASE, TRIS_MAX, LIT, CLUSTER = 1500, 3000, 260, 4
local sqrt, floor, max, min = math.sqrt, math.floor, math.max, math.min

local function lanternesGrouper()
	local L, libre, clusters = SCEAU4B.lanternes, {}, {}
	for i = 1, #L do libre[i] = true end
	local reste = #L
	while reste > 0 do
		local g
		for i = 1, #L do
			if libre[i] and (not g or L[i].p.x < L[g].p.x or (L[i].p.x == L[g].p.x and L[i].p.y < L[g].p.y)) then g = i end
		end
		local cand = {}
		for i = 1, #L do
			if libre[i] then cand[#cand + 1] = { i, L[i].p:DistToSqr(L[g].p) } end
		end
		table.sort(cand, function(a, b) return a[2] < b[2] end)
		local c = { lampes = {}, groupes = {} }
		clusters[#clusters + 1] = c
		for k = 1, min(CLUSTER, #cand) do
			local i = cand[k][1]
			libre[i], reste, L[i].cl = nil, reste - 1, #clusters
			c.lampes[k] = L[i]
		end
	end
	return clusters
end

local function pos3(s, o, inv)
	local a, b, c, d, e, f = byte(s, o, o + 5)
	local x, y, z = a + b * 256, c + d * 256, e + f * 256
	if x >= 32768 then x = x - 65536 end
	if y >= 32768 then y = y - 65536 end
	if z >= 32768 then z = z - 65536 end
	return x * inv, y * inv, z * inv
end

local function fuser()
	local t0 = SysTime()
	local L, clusters = SCEAU4B.lanternes, nil
	clusters = lanternesGrouper()
	local parNom = {}
	for _, m in ipairs(SCEAU4B.morceaux) do parNom[m.nom] = m end
	local TD, TK, CX, CY, CZ, RT = {}, {}, {}, {}, {}, {}
	local toitZ = 1e9
	local G, ordre, candDe, acc, nt, LIT2 = {}, {}, {}, {}, 0, LIT * LIT
	for di = 1, #descs do
		local d = descs[di]
		local cand = candDe[d.nom]
		if not cand then
			cand = {}
			local a, b = parNom[d.nom].bornes[1], parNom[d.nom].bornes[2]
			for _, l in ipairs(L) do
				local p = l.p
				local dx, dy, dz = max(a[1] - p.x, 0, p.x - b[1]), max(a[2] - p.y, 0, p.y - b[2]), max(a[3] - p.z, 0, p.z - b[3])
				if dx * dx + dy * dy + dz * dz < LIT2 then cand[#cand + 1] = l end
			end
			candDe[d.nom] = cand
		end
		local offs, s, inv, noms = d.offs, d.s, d.inv, {}
		local toit = d.piece == "galerie" and d.nomMat == "tuile"
		for k = 1, #offs, 3 do
			local x1, y1, z1 = pos3(s, offs[k], inv)
			local x2, y2, z2 = pos3(s, offs[k + 1], inv)
			local x3, y3, z3 = pos3(s, offs[k + 2], inv)
			local cx, cy, cz = (x1 + x2 + x3) / 3, (y1 + y2 + y3) / 3, (z1 + z2 + z3) / 3
			local cl
			if #cand > 0 then
				local best = 0
				for _, l in ipairs(cand) do
					local p = l.p
					local d1 = (x1 - p.x) ^ 2 + (y1 - p.y) ^ 2 + (z1 - p.z) ^ 2
					local d2 = (x2 - p.x) ^ 2 + (y2 - p.y) ^ 2 + (z2 - p.z) ^ 2
					local d3 = (x3 - p.x) ^ 2 + (y3 - p.y) ^ 2 + (z3 - p.z) ^ 2
					local dm = min(d1, d2, d3)
					if dm < LIT2 then
						local v = (acc[l.cl] or 0) + 1 - sqrt(dm) / LIT
						acc[l.cl] = v
						if v > best then best, cl = v, l.cl end
					end
				end
				for _, l in ipairs(cand) do acc[l.cl] = nil end
			end
			local cle = noms[cl or 0]
			if not cle then
				cle = (cl and ("L" .. cl) or "U") .. "|" .. d.nomMat .. (toit and "|t" or "")
				noms[cl or 0] = cle
			end
			local g = G[cle]
			if not g then
				g = { mat = d.mat, toit = toit, cl = cl, cells = {}, codes = {} }
				G[cle] = g
				ordre[#ordre + 1] = cle
			end
			if toit and cz < toitZ then toitZ = cz end
			nt = nt + 1
			TD[nt], TK[nt], CX[nt], CY[nt], CZ[nt] = di, k, cx, cy, cz
			RT[nt] = sqrt(max((x1 - cx) ^ 2 + (y1 - cy) ^ 2 + (z1 - cz) ^ 2, (x2 - cx) ^ 2 + (y2 - cy) ^ 2 + (z2 - cz) ^ 2,
				(x3 - cx) ^ 2 + (y3 - cy) ^ 2 + (z3 - cz) ^ 2))
			local code = ((floor(cx / CASE) + 64) * 128 + floor(cy / CASE) + 64) * 128 + floor(cz / CASE) + 64
			local lst = g.cells[code]
			if not lst then
				lst = {}
				g.cells[code] = lst
				g.codes[#g.codes + 1] = code
			end
			lst[#lst + 1] = nt
			if nt % 2500 == 0 then coroutine.yield() end
		end
	end
	table.sort(ordre)
	local sortie = { libres = {}, clusters = clusters }
	SCEAU4B.toitZ = toitZ
	local nmesh = 0
	local function batirPaquet(g, liste, n)
		local x0, y0, z0, x1, y1, z1 = 1e9, 1e9, 1e9, -1e9, -1e9, -1e9
		for i = 1, n do
			local t = liste[i]
			x0, y0, z0 = min(x0, CX[t]), min(y0, CY[t]), min(z0, CZ[t])
			x1, y1, z1 = max(x1, CX[t]), max(y1, CY[t]), max(z1, CZ[t])
		end
		local cx, cy, cz, r = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, 0
		for i = 1, n do
			local t = liste[i]
			r = max(r, sqrt((CX[t] - cx) ^ 2 + (CY[t] - cy) ^ 2 + (CZ[t] - cz) ^ 2) + RT[t])
		end
		local msh = Mesh(g.mat)
		mesh.Begin(msh, MATERIAL_TRIANGLES, n)
		for i = 1, n do
			local t = liste[i]
			local d = descs[TD[t]]
			local k, offs = TK[t], d.offs
			retourne = d.ret
			sommetMesh(d.s, offs[k], d.inv)
			sommetMesh(d.s, offs[k + 1], d.inv)
			sommetMesh(d.s, offs[k + 2], d.inv)
		end
		retourne = false
		mesh.End()
		local e = { mesh = msh, mat = g.mat, toit = g.toit, cs = { cx, cy, cz, r }, n = n }
		if g.cl then
			local c = clusters[g.cl].groupes
			c[#c + 1] = e
		else
			sortie.libres[#sortie.libres + 1] = e
		end
		nmesh = nmesh + 1
		coroutine.yield()
	end
	for _, cle in ipairs(ordre) do
		local g = G[cle]
		table.sort(g.codes)
		local paquet, n = {}, 0
		for _, code in ipairs(g.codes) do
			for _, t in ipairs(g.cells[code]) do
				n = n + 1
				paquet[n] = t
				if n == TRIS_MAX then
					batirPaquet(g, paquet, n)
					paquet, n = {}, 0
				end
			end
		end
		if n > 0 then batirPaquet(g, paquet, n) end
	end
	-- clusters sans triangle : retirés
	local gardes = {}
	for _, c in ipairs(clusters) do
		if #c.groupes > 0 then gardes[#gardes + 1] = c end
	end
	sortie.clusters = gardes
	for _, l in pairs(meshes) do
		for _, x in ipairs(l) do x[1]:Destroy() end
	end
	meshes, descs = {}, {}
	nFus = nmesh
	fusion = sortie
	print(string.format("[sceau4b] décor fusionné : %d triangles, %d maillages (%d libres, %d clusters de lanternes) en %.1f s.",
		nt, nmesh, #sortie.libres, #gardes, SysTime() - t0))
end

local function toutCharger()
	local depart, n = SysTime(), #SCEAU4B.morceaux
	SCEAU4B.lanternesVider()
	-- pose déjà finie : pas de dessin par morceau, on fusionne tout de suite ; sinon on dessine par morceau (révélation) puis on fusionne
	local legacy = (SCEAU4B.etat.revele or 0) < n
	for k, m in ipairs(SCEAU4B.morceaux) do
		if not m.vide and SCEAU4B.retenu(m) then charger(m, legacy) end
		charge = k / n
		coroutine.yield()
	end
	SCEAU4B.anneauxBatir()
	SCEAU4B.lanternesBatir()
	charge = 1
	print(string.format("[sceau4b] décor chargé en %.1f s, pire image %.0f ms.", SysTime() - depart, (SCEAU4B.pire or 0) * 1000))
	if (SCEAU4B.etat.revele or 0) < n then
		attente = true
		coroutine.yield("attente")          -- la pose n'est pas finie : Think reprend ici quand tout est révélé
	end
	fuser()
end

-- (construits, dessinés à la dernière image, chargé 0..1) : le décor reste en mémoire quelle que soit la zone
local function compter()
	local n = nFus
	for _, l in pairs(meshes) do n = n + #l end
	return n
end
function SCEAU4B.decorStat() return compter(), dessines, charge end
-- (matériaux chargés, maillages fusionnés, triangles fusionnés au total) pour sceau4b_bench
function SCEAU4B.decorInfo()
	local nmat, ntri, nmesh = 0, 0, 0
	for _ in pairs(materiaux) do nmat = nmat + 1 end
	if fusion then
		local function ajouter(e) ntri, nmesh = ntri + (e.n or 0), nmesh + 1 end
		for _, g in ipairs(fusion.libres) do ajouter(g) end
		for _, c in ipairs(fusion.clusters) do for _, g in ipairs(c.groupes) do ajouter(g) end end
	end
	return nmat, nmesh, ntri
end

hook.Add("Think", "sceau4b_charge", function()
	if not SCEAU4B.etat.pose then
		if fil or charge > 0 then detruire() end
		return
	end
	-- auto-réparation : « chargé » mais plus aucun maillage en mémoire (ne doit jamais arriver) : on reconstruit
	if charge >= 1 and not fil and compter() == 0 and #SCEAU4B.morceaux > 0 then
		print("[sceau4b] décor chargé mais vide : reconstruction")
		detruire()
	end
	if charge == 0 and not fil then
		SCEAU4B.pire = 0
		fil = coroutine.create(toutCharger)
	end
	if not fil then return end
	if attente then
		if (SCEAU4B.etat.revele or 0) < #SCEAU4B.morceaux then return end
		attente = false
	end
	SCEAU4B.pire = math.max(SCEAU4B.pire or 0, RealFrameTime())
	local fin = SysTime() + 0.004
	repeat
		local ok, res = coroutine.resume(fil)
		if not ok then
			ErrorNoHalt("[sceau4b] chargement : " .. tostring(res) .. "\n")
			fil, charge = nil, 1
		elseif coroutine.status(fil) == "dead" then
			fil = nil
		elseif res == "attente" then
			break
		end
	until not fil or SysTime() > fin
end)

local LUM = {
	[BOX_TOP] = { 0.78, 0.82, 0.96 }, [BOX_BOTTOM] = { 0.22, 0.22, 0.28 },
	[BOX_FRONT] = { 0.62, 0.63, 0.74 }, [BOX_BACK] = { 0.34, 0.35, 0.46 },
	[BOX_RIGHT] = { 0.46, 0.47, 0.58 }, [BOX_LEFT] = { 0.5, 0.51, 0.62 },
}

-- visible : sphère englobante du morceau (précalculée) contre le cône de vue (cl_perf), et, dans le miroir, limitée à `lim` u de l'oeil
local sqrt = math.sqrt
local function visible(m, d, avant, lim)
	local c = m.cs
	if not c then
		local a, b = m.bornes[1], m.bornes[2]
		local cx, cy, cz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2
		local ex, ey, ez = b[1] - cx, b[2] - cy, b[3] - cz
		c = { cx, cy, cz, sqrt(ex * ex + ey * ey + ez * ez) }
		m.cs = c
	end
	if lim < 1e8 then
		local ex, ey, ez, r = c[1] - d.x, c[2] - d.y, c[3] - d.z, lim + c[4]
		if ex * ex + ey * ey + ez * ez > r * r then return false end
	end
	return SCEAU4B.sphereVue(c[1], c[2], c[3], c[4], d.x, d.y, d.z, avant.x, avant.y, avant.z)
end

-- toit de la galerie : disparaît quand on le regarde d'en haut ou de loin vers le bas (il cachait la plateforme)
-- 15/12 : l'ancienne règle (oeil z > 450 ou regard à plus de 25 deg vers le bas, où que l'on soit) faisait disparaître le toit en
-- s'approchant (parvis z jusqu'à 612 juste à côté de la galerie, pente descendante en marchant). Désormais : seulement si l'oeil
-- est AU-DESSUS du dessous du toit (on le surplombe), ou, en hauteur (z > 200), si le regard plonge. Cause estimée, non mesurée.
local function sansToitPour(dz, avz)
	local zt = SCEAU4B.toitZ or 450
	return dz > zt - 30 or (dz > 200 and avz < -0.42)
end
local function toitMasque(m, d, avant)
	return m.piece == "galerie" and sansToitPour(d.z, avant.z)
end

-- diagnostic : sceau4b_toit (à lancer près du bâtiment) : pourquoi le toit est dessiné ou non
concommand.Add("sceau4b_toit", function()
	local e = SCEAU4B.etat
	if not (e and e.pose) then return print("[sceau4b] toit : décor non posé.") end
	local d, av = EyePos() - e.origine, EyeVector()
	local n, nv = 0, 0
	if fusion then
		local function cpt(g)
			if g.toit then
				n = n + 1
				if visible(g, d, av, 1e9) then nv = nv + 1 end
			end
		end
		for _, g in ipairs(fusion.libres) do cpt(g) end
		for _, c in ipairs(fusion.clusters) do for _, g in ipairs(c.groupes) do cpt(g) end end
	end
	print(string.format("[sceau4b] toit : oeil (%.0f %.0f %.0f) regard z %.2f ; dessous du toit z %s ; masqué = %s ; groupes de toit %d, dans le cône %d",
		d.x, d.y, d.z, av.z, tostring(SCEAU4B.toitZ), tostring(sansToitPour(d.z, av.z)), n, nv))
end)

local reflet = false   -- dans le miroir : pas de lumières de lanterne (positions non retournées)

-- décor fusionné : les maillages « libres » d'abord (rangés par matériau : un seul SetMaterial par matériau), puis chaque cluster de
-- lanternes avec ses lumières locales. Dans le miroir : aucune lumière locale.
local LAMPE_ON = 0.02     -- une lanterne dont la flamme est sous ce seuil n'éclaire rien : pas de lumière locale à régler
local function dessinerFusion(d, avant, lim)
	local f = fusion
	local sansToit = sansToitPour(d.z, avant.z)
	local nm, cur = 0, nil
	local SetMaterial, libres = render.SetMaterial, f.libres
	local seuil = reflet and (SCEAU4B.ZEAU or -326.5) or nil     -- miroir : tout ce qui est entièrement sous la surface n'a pas de reflet
	if not reflet and SCEAU4B.vaciller then SCEAU4B.vaciller() end
	render.SetLocalModelLights()
	local coupe, nt = SCEAU4B.coupe, 0
	for i = 1, coupe.libres and 0 or #libres do
		local g = libres[i]
		local cs = g.cs
		if not (sansToit and g.toit) and not (seuil and cs[3] + cs[4] < seuil) and visible(g, d, avant, lim) then
			if g.mat ~= cur then SetMaterial(g.mat) cur = g.mat end
			g.mesh:Draw()
			nm = nm + 1
			nt = nt + g.n
		end
	end
	local clusters, origine = f.clusters, SCEAU4B.etat.origine
	if coupe.clusters then clusters = {} end
	local eclaire = false          -- des lumières locales sont-elles réglées en ce moment ?
	for i = 1, #clusters do
		local c = clusters[i]
		local gr, prete = c.groupes, false
		for k = 1, #gr do
			local g = gr[k]
			local cs = g.cs
			if not (sansToit and g.toit) and not (seuil and cs[3] + cs[4] < seuil) and visible(g, d, avant, lim) then
				if not prete then
					prete = true
					if not reflet then
						-- lanternes éteintes (jour) : aucune lumière ; l'état « lumières » n'est touché que s'il change
						local lp, on = c.lampes, false
						for q = 1, #lp do
							if lp[q].f > LAMPE_ON then on = true break end
						end
						if on then
							SCEAU4B.eclairerListe(lp, origine)
							eclaire = true
						elseif eclaire then
							render.SetLocalModelLights()
							eclaire = false
						end
					end
				end
				SetMaterial(g.mat)
				g.mesh:Draw()
				nm = nm + 1
				nt = nt + g.n
			end
		end
	end
	SCEAU4B.nt = SCEAU4B.nt + nt
	if reflet then SCEAU4B.ntm = SCEAU4B.ntm + nt end
	return nm
end

-- avant la fin de la pose (révélation morceau par morceau) : un maillage par (morceau, matériau)
local function dessinerMorceaux(d, avant, lim)
	local nm = 0
	for i = 1, math.min(SCEAU4B.etat.revele, #SCEAU4B.morceaux) do
		local m = SCEAU4B.morceaux[i]
		local liste = meshes[m.nom]
		if liste and SCEAU4B.retenu(m) and visible(m, d, avant, lim) then
			if not reflet then SCEAU4B.eclairer(m, SCEAU4B.etat.origine) end
			local sansToit = toitMasque(m, d, avant)
			for _, x in ipairs(liste) do
				if not (sansToit and x[2] == materiaux.tuile) then
					render.SetMaterial(x[2])
					x[1]:Draw()
					nm = nm + 1
				end
			end
			if not reflet then dessines = dessines + #liste end
		end
	end
	return nm
end

-- contour : seulement s'il est activé (sinon aucun appel, aucun coût)
local function dessinerContours(d, avant, lim)
	SCEAU4B.contourDebut()
	for i = 1, math.min(SCEAU4B.etat.revele, #SCEAU4B.morceaux) do
		local m = SCEAU4B.morceaux[i]
		if SCEAU4B.retenu(m) and not toitMasque(m, d, avant) and visible(m, d, avant, lim) then SCEAU4B.contourDessiner(m, d) end
	end
	SCEAU4B.contourFin()
end

local function dessiner(d, avant)
	local pe, px = SCEAU4B.pe, SCEAU4B.px
	pe("décor")
	SCEAU4B.majVue()
	local lim = reflet and SCEAU4B.P.miroirDecor or 1e9
	local nm
	if fusion then
		nm = dessinerFusion(d, avant, lim)
		if not reflet then dessines = nm end
	else
		nm = dessinerMorceaux(d, avant, lim)
	end
	SCEAU4B.nm = SCEAU4B.nm + nm
	if not reflet and SCEAU4B.contourActif() then
		pe("contour")
		dessinerContours(d, avant, lim)
		px()
	end
	render.SetLocalModelLights()
	pe("lanternes")
	if not SCEAU4B.coupe.lanternes then SCEAU4B.lanternesDessiner(reflet) end
	px()
	if not SCEAU4B.coupe.anneaux then SCEAU4B.anneauxDessiner() end
	px()
end

local BASE = Matrix()
SCEAU4B.hookZone("PostDrawOpaqueRenderables", "sceau4b_decor", function(_, fondCiel, ciel3d)
	local e = SCEAU4B.etat
	if fondCiel or ciel3d or not e.pose or charge <= 0 then return end
	local d, avant = EyePos() - e.origine, EyeVector()
	dessines = 0
	render.FogMode(MATERIAL_FOG_NONE)
	local k = cv_lum:GetFloat() * (SCEAU4B.clarte or 1)
	render.SuppressEngineLighting(true)
	render.SetLocalModelLights()
	local t = SCEAU4B.heure().decor
	local kr, kg, kb = k * t[1], k * t[2], k * t[3]
	for face, c in pairs(LUM) do render.SetModelLighting(face, c[1] * kr, c[2] * kg, c[3] * kb) end
	BASE:SetTranslation(e.origine)
	cam.PushModelMatrix(BASE)
	dessiner(d, avant)
	cam.PopModelMatrix()
	if SCEAU4B.eau then
		for face, c in pairs(LUM) do   -- reflet : normales retournées, dessus et dessous échangés
			local f = face == BOX_TOP and BOX_BOTTOM or face == BOX_BOTTOM and BOX_TOP or face
			render.SetModelLighting(f, c[1] * kr, c[2] * kg, c[3] * kb)
		end
		reflet = true
		SCEAU4B.pe("eau")
		SCEAU4B.eau(e, d, avant, dessiner)
		SCEAU4B.px()
		reflet = false
	end
	render.SuppressEngineLighting(false)
end)

net.Receive("sceau4b_etat", function() SCEAU4B.etat = net.ReadTable() end)
local function demander()
	net.Start("sceau4b_etat")
	net.SendToServer()
end
hook.Add("InitPostEntity", "sceau4b_etat", demander)
if IsValid(LocalPlayer()) then demander() end
hook.Add("ShutDown", "sceau4b_fin", detruire)

concommand.Add("sceau4b_diag", function()
	local n = 0
	for _, l in pairs(meshes) do n = n + #l end
	print(string.format("[sceau4b] posé=%s révélé=%d/%d chargé=%d%% mesh=%d entités=%d ips=%d", tostring(SCEAU4B.etat.pose),
		SCEAU4B.etat.revele, #SCEAU4B.morceaux, charge * 100, n, #ents.FindByClass(SCEAU4B.CLASSE),
		1 / math.max(RealFrameTime(), 0.001)))
end)
