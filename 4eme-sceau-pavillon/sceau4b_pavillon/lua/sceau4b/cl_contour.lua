-- Client : contour noir très fin (coque inversée) sur les pièces proches et importantes.
-- sceau4b_contour 0/1 ; sceau4b_contour_dist (distance max, 3500 u par défaut) ; sceau4b_contour_epaisseur (u).
-- Une copie du décor gonflée le long de ses normales LISSÉES (sommets soudés par position), noire, vue de dos.
-- Les lanternes ont leur cadre dans galerie/terrasse/plateforme : elles sont contourées avec ; pas leur verre mobile.
local cv = CreateClientConVar("sceau4b_contour", "0", true, false, "Contour noir fin sur les props proches", 0, 1)
-- v2 (15/12) : le contour a rempli des pièces en noir ; la valeur « 1 » sauvegardée par l'ancienne version est remise à 0 une fois
if cookie.GetNumber("sceau4b_contour_v2", 0) ~= 1 then
	cookie.Set("sceau4b_contour_v2", "1")
	cv:SetInt(0)
end
local cv_dist = CreateClientConVar("sceau4b_contour_dist", "6000", true, false, "Distance max du contour", 500, 12000)
local cv_ep = CreateClientConVar("sceau4b_contour_epaisseur", "1.1", true, false, "Épaisseur du contour (u)", 0.3, 6)
local cv_budget = CreateClientConVar("sceau4b_contour_tris", "130000", true, false, "Budget de triangles des coques de contour", 1000, 400000)
-- v3 (15/12) : épaisseur 1,8 -> 1,1 et portée 3500 -> 6000 ; seules ces deux valeurs sont remises (l'interrupteur reste celui du joueur)
if cookie.GetNumber("sceau4b_contour_v3", 0) ~= 1 then
	cookie.Set("sceau4b_contour_v3", "1")
	cv_dist:SetInt(6000)
	cv_ep:SetFloat(1.1)
end
local V = Vector
local byte = string.byte
local PAR_MESH = 1500

local NOIR = CreateMaterial("sceau4b_contour_v1", "UnlitGeneric", { ["$basetexture"] = "color/white",
	["$color"] = "[0.015 0.015 0.025]", ["$vertexcolor"] = "0" })

-- TOUTES les pièces solides sauf le lointain (silhouettes), la boîte (vide) ; pièces de la chambre contourées aussi (dessinées si retenues)
local EXCLUES = { lointain = true, boite = true }
local SANS = { lanterne = true, papier = true, lumiere = true, miroir_noir = true, inscription = true,
	bassin_fond = true, bassin_fond_n = true, ciel = true, poussiere = true }
local MIN_TRIS = 6                      -- un matériau d'un morceau sous ce nombre de triangles = objet minuscule, sans contour
local construits = 0                    -- triangles de coques construits (budget)

local coques = {}                      -- nom du morceau -> liste de meshes
local pieceDe

local function cle(x, y, z)
	return ((math.floor(x / 3 + 0.5) + 2048) * 4096 + (math.floor(y / 3 + 0.5) + 2048)) * 4096 + (math.floor(z / 3 + 0.5) + 2048)
end

local function lire(s, o, inv)
	local x, y, z = SCEAU4B.i16(s, o) * inv, SCEAU4B.i16(s, o + 2) * inv, SCEAU4B.i16(s, o + 4) * inv
	local nx, ny, nz = byte(s, o + 6, o + 8)
	if nx > 127 then nx = nx - 256 end
	if ny > 127 then ny = ny - 256 end
	if nz > 127 then nz = nz - 256 end
	return x, y, z, nx / 127, ny / 127, nz / 127
end

-- appelé par cl_decor pour chaque matériau d'un morceau (offs : début de chaque sommet gardé dans le décor fixe)
function SCEAU4B.contourActif() return cv:GetBool() end

-- contour coupé (défaut) : rien n'est construit ni dessiné. Pour l'activer : sceau4b_contour 1 puis sceau4b_recharger
function SCEAU4B.contourAjouter(nom, s, offs, inv, nomMat)
	if not cv:GetBool() or SANS[nomMat] then return end
	if not pieceDe then
		pieceDe = {}
		for _, m in ipairs(SCEAU4B.morceaux) do pieceDe[m.nom] = m.piece end
	end
	local piece = pieceDe[nom]
	if not piece or EXCLUES[piece] or #offs < MIN_TRIS * 3 then return end
	if construits + #offs / 3 > cv_budget:GetInt() then
		SCEAU4B.contourSature = (SCEAU4B.contourSature or 0) + 1
		return
	end
	construits = construits + #offs / 3
	local somme = {}
	for i = 1, #offs do
		local x, y, z, nx, ny, nz = lire(s, offs[i], inv)
		local k = cle(x, y, z)
		local a = somme[k]
		if a then a[1], a[2], a[3] = a[1] + nx, a[2] + ny, a[3] + nz else somme[k] = { nx, ny, nz } end
	end
	local ep = cv_ep:GetFloat()                  -- épaisseur figée à la construction (sceau4b_recharger pour la changer)
	local liste = coques[nom] or {}
	coques[nom] = liste
	for de = 1, #offs, PAR_MESH * 3 do
		local fin = math.min(de + PAR_MESH * 3 - 1, #offs)
		local msh = Mesh(NOIR)
		mesh.Begin(msh, MATERIAL_TRIANGLES, (fin - de + 1) / 3)
		for i = de, fin, 3 do
			local p, n = {}, { 0, 0, 0 }
			for k = 0, 2 do
				local x, y, z, nx, ny, nz = lire(s, offs[i + k], inv)
				local a = somme[cle(x, y, z)]
				local l = math.sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
				if l < 1e-4 then l = 1 end
				p[k] = { x + a[1] / l * ep, y + a[2] / l * ep, z + a[3] / l * ep }
				n[1], n[2], n[3] = n[1] + nx, n[2] + ny, n[3] + nz
			end
			-- sens indépendant des données (le décor est en $nocull) : normale géométrique contre normale stockée.
			-- On veut un triangle horaire vu de l'extérieur : dessiné avec CullMode CW, seules les faces vues de dos restent.
			local ux, uy, uz = p[1][1] - p[0][1], p[1][2] - p[0][2], p[1][3] - p[0][3]
			local wx, wy, wz = p[2][1] - p[0][1], p[2][2] - p[0][2], p[2][3] - p[0][3]
			local d = (uy * wz - uz * wy) * n[1] + (uz * wx - ux * wz) * n[2] + (ux * wy - uy * wx) * n[3]
			local ordre = d > 0 and { 0, 2, 1 } or { 0, 1, 2 }
			for _, k in ipairs(ordre) do
				mesh.Position(V(p[k][1], p[k][2], p[k][3]))
				mesh.Color(0, 0, 0, 255)
				mesh.TexCoord(0, 0, 0)
				mesh.AdvanceVertex()
			end
		end
		mesh.End()
		liste[#liste + 1] = msh
		coroutine.yield()
	end
end

function SCEAU4B.contourDetruire()
	for _, l in pairs(coques) do
		for _, m in ipairs(l) do if IsValid(m) then m:Destroy() end end
	end
	coques, pieceDe, construits, SCEAU4B.contourSature = {}, nil, 0, nil
end

-- dessin du contour d'un morceau (appelé par cl_decor, pas dans le miroir)
local LIM2 = 0
function SCEAU4B.contourDebut()
	local lim = cv_dist:GetFloat()
	LIM2 = lim * lim
	render.SetMaterial(NOIR)
	render.CullMode(MATERIAL_CULLMODE_CW)
end
function SCEAU4B.contourFin() render.CullMode(MATERIAL_CULLMODE_CCW) end
function SCEAU4B.contourDessiner(m, d)
	local l = coques[m.nom]
	if not l then return end
	local a, b = m.bornes[1], m.bornes[2]
	local dx, dy, dz = math.max(a[1] - d.x, 0, d.x - b[1]), math.max(a[2] - d.y, 0, d.y - b[2]), math.max(a[3] - d.z, 0, d.z - b[3])
	if dx * dx + dy * dy + dz * dz > LIM2 then return end
	for i = 1, #l do l[i]:Draw() end
end

-- diagnostic : sceau4b_contour_diag
concommand.Add("sceau4b_contour_diag", function()
	local n, tris = 0, 0
	for _, l in pairs(coques) do n = n + #l end
	print(string.format("[sceau4b] contour : %s | %d maillages, %d triangles construits (budget %d), %d matériaux refusés par le budget | épaisseur %.2f | portée %.0f",
		cv:GetBool() and "actif" or "coupé", n, construits, cv_budget:GetInt(), SCEAU4B.contourSature or 0, cv_ep:GetFloat(), cv_dist:GetFloat()))
	local noms = {}
	for nom in pairs(coques) do noms[#noms + 1] = nom end
	table.sort(noms)
	print("[sceau4b] morceaux contourés : " .. table.concat(noms, " "))
end)

cvars.AddChangeCallback("sceau4b_contour", function(_, _, nouveau)
	if tostring(nouveau) == "1" then print("[sceau4b] contour : tapez sceau4b_recharger pour construire les coques (coupé = rien de construit).") end
end, "sceau4b_contour_info")
