-- Partagé : « sol visible » = les triangles à peu près horizontaux du décor, lus dans les mêmes données que l'affichage
-- (data_static/sceau4b/<morceau>.dat). Sert aux tests de lévitation (client) et de props qui traversent (serveur) :
--   SCEAU4B.solVisible(x, y, zmax) -> z du plus haut triangle visible sous zmax en (x, y), et le nom de sa pièce
--   SCEAU4B.solPoints(zone)        -> centres de triangles de la zone (coordonnées du décor, relatives à l'origine)
-- Coordonnées du décor (relatives au repère), jamais du monde. Construit à la demande (quelques secondes), une seule fois.
local byte, sub, floor = string.byte, string.sub, math.floor
local CASE = 64
local SEUIL_NZ = 0.6
local EXCLUS = { boite = true, lointain = true, anneau_pylones = true }   -- pas de sol praticable
local MATERIAUX_VOLANTS = { lanterne = true, papier = true }

local grille, parPiece, nomPiece

SCEAU4B.ZONES = {
	plateforme = { pieces = { "plateforme" } },
	chaussees = { pieces = { "chaussee_r", "chaussee_h" } },
	parvis_rukongai = { pieces = { "parvis_r" } },
	parvis_hueco = { pieces = { "parvis_h" } },
	galerie = { pieces = { "galerie" } },
	terrasse = { pieces = { "terrasse" } },
	escalier_ponton = { pieces = { "escalier_ponton" } },
	poste = { pieces = { "poste_chaussee" } },
	pupitres = { pupitres = 260 },        -- tout sol visible à moins de 260 u (à plat) d'un pupitre
}
SCEAU4B.ZONES_ORDRE = { "plateforme", "chaussees", "parvis_rukongai", "parvis_hueco", "galerie", "terrasse", "escalier_ponton", "poste", "pupitres" }

local function echelle(s)
	local b1, b2, b3, b4 = byte(s, 4, 7)
	local expo = (b4 % 128) * 2 + floor(b3 / 128)
	return expo == 0 and 0 or (1 + ((b3 % 128) * 65536 + b2 * 256 + b1) / 8388608) * 2 ^ (expo - 127)
end

local function sommet(s, o, inv)
	local a, b, c, d, e, f = byte(s, o, o + 5)
	local x, y, z = a + b * 256, c + d * 256, e + f * 256
	if x >= 32768 then x = x - 65536 end
	if y >= 32768 then y = y - 65536 end
	if z >= 32768 then z = z - 65536 end
	return x * inv, y * inv, z * inv
end

local function ranger(tri, piece)
	local x0, x1 = math.min(tri[1], tri[4], tri[7]), math.max(tri[1], tri[4], tri[7])
	local y0, y1 = math.min(tri[2], tri[5], tri[8]), math.max(tri[2], tri[5], tri[8])
	for gx = floor(x0 / CASE), floor(x1 / CASE) do
		for gy = floor(y0 / CASE), floor(y1 / CASE) do
			local k = gx * 65536 + gy
			local l = grille[k]
			if not l then l = {} grille[k] = l end
			l[#l + 1] = tri
		end
	end
	local p = parPiece[piece]
	if not p then p = {} parPiece[piece] = p end
	if (x1 - x0) * (y1 - y0) > 150 then p[#p + 1] = tri end    -- centres de départ : des triangles assez grands
end

local function lireMorceau(m)
	local s = SCEAU4B.lire(m.nom)
	if not s then return end
	local inv = 1 / echelle(s)
	local i = 8
	for _ = 1, byte(s, 1) do
		local n = byte(s, i)
		local mat = sub(s, i + 1, i + n)
		i = i + 1 + n
		local a, b, c, d = byte(s, i, i + 3)
		local nv = a + b * 256 + c * 65536 + d * 16777216
		i = i + 4
		if not MATERIAUX_VOLANTS[mat] then
			for t = 0, nv / 3 - 1 do
				local o = i + t * 54
				local ax, ay, az = sommet(s, o, inv)
				local bx, by, bz = sommet(s, o + 18, inv)
				local cx, cy, cz = sommet(s, o + 36, inv)
				local nx, ny, nz = (by - ay) * (cz - az) - (bz - az) * (cy - ay), (bz - az) * (cx - ax) - (bx - ax) * (cz - az),
					(bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
				local l = math.sqrt(nx * nx + ny * ny + nz * nz)
				if l > 1e-6 and math.abs(nz) / l >= SEUIL_NZ and not SCEAU4B.estAnneau(ax, ay, az) then
					ranger({ ax, ay, az, bx, by, bz, cx, cy, cz, m.piece }, m.piece)
				end
			end
		end
		i = i + nv * 18
	end
end

local function construire()
	if grille then return end
	local t0 = SysTime()
	grille, parPiece = {}, {}
	local n = 0
	for _, m in ipairs(SCEAU4B.morceaux) do
		if not m.vide and not EXCLUS[m.piece] and string.sub(m.piece, 1, 7) ~= "chambre" then lireMorceau(m) n = n + 1 end
	end
	local total = 0
	for _, l in pairs(parPiece) do total = total + #l end
	print(string.format("[sceau4b] sol visible : %d morceaux lus en %.1f s (%d triangles de départ)", n, SysTime() - t0, total))
end
SCEAU4B.solConstruire = construire

function SCEAU4B.solVisible(x, y, zmax)
	construire()
	local l = grille[floor(x / CASE) * 65536 + floor(y / CASE)]
	if not l then return nil end
	local meilleur, piece = -1e9, nil
	for i = 1, #l do
		local t = l[i]
		local ax, ay = t[1], t[2]
		local v0x, v0y, v1x, v1y = t[7] - ax, t[8] - ay, t[4] - ax, t[5] - ay
		local d00, d01, d11 = v0x * v0x + v0y * v0y, v0x * v1x + v0y * v1y, v1x * v1x + v1y * v1y
		local den = d00 * d11 - d01 * d01
		if den > 1e-6 then
			local v2x, v2y = x - ax, y - ay
			local d02, d12 = v0x * v2x + v0y * v2y, v1x * v2x + v1y * v2y
			local u, v = (d11 * d02 - d01 * d12) / den, (d00 * d12 - d01 * d02) / den
			if u >= -0.001 and v >= -0.001 and u + v <= 1.001 then
				local z = t[3] + u * (t[9] - t[3]) + v * (t[6] - t[3])
				if z <= zmax and z > meilleur then meilleur, piece = z, t[10] end
			end
		end
	end
	if not piece then return nil end
	return meilleur, piece
end

-- centres de triangles d'une zone : { { x, y, z }, ... } (coordonnées du décor)
function SCEAU4B.solPoints(zone)
	construire()
	local def = SCEAU4B.ZONES[zone]
	local liste = {}
	if not def then return liste end
	local function centre(t) return { (t[1] + t[4] + t[7]) / 3, (t[2] + t[5] + t[8]) / 3, (t[3] + t[6] + t[9]) / 3 } end
	if def.pieces then
		for _, p in ipairs(def.pieces) do
			for _, t in ipairs(parPiece[p] or {}) do liste[#liste + 1] = centre(t) end
		end
	else
		local r2 = def.pupitres * def.pupitres
		for _, pu in ipairs(SCEAU4B.PUPITRES) do
			for _, l in pairs(parPiece) do
				for _, t in ipairs(l) do
					local c = centre(t)
					local dx, dy = c[1] - pu.pos.x, c[2] - pu.pos.y
					if dx * dx + dy * dy < r2 and math.abs(c[3] - pu.pos.z) < 80 then liste[#liste + 1] = c end
				end
			end
		end
	end
	return liste
end
