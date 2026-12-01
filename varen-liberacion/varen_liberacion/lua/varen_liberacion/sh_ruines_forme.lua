-- Liberación de Varen, P3 Ruines : forme des colonnes, blocs et de la rapière brisée. Commun serveur et clients, 0 prop.
-- Chaque solide porte ses faces (dessin) et sa coque (collision), sorties des mêmes points.
-- Repère : celui de la dalle (x latéral, y vers la lune, z depuis le centre de la plaque repère).

VarenP3 = VarenP3 or {}
local F = {}
VarenP3.forme = F

local SOL = -0.75                    -- dessus du sable
local CANNELURES = 16
local PAR_CANNELURE = 3
local COTES = CANNELURES * PAR_CANNELURE
local COTES_COQUE = 10

-- hasard à graine : même ruine chez le serveur et chez tous les joueurs
local graine = 1
local pris, attente = {}, {}           -- disques occupés { x, y, rayon } et gravats à poser en dernier
local function alea(a, b)
	graine = (graine * 16807) % 2147483647
	return a + (b - a) * (graine / 2147483647)
end

-- hauteur du sable dessiné en (x, y) : la grille relevée au banc pour la collision (talus du bord compris)
local GRILLE = nil
function F.sol(x, y)
	local D = VarenP1Collision
	if not D then return SOL end
	if not GRILLE then
		GRILLE = {}
		for w in string.gmatch(D.hauteurs, "%S+") do GRILLE[#GRILLE + 1] = tonumber(w) end
	end
	local i = math.Clamp(math.floor((x - D.x0) / D.pas + 0.5), 0, D.nx)
	local j = math.Clamp(math.floor((y - D.y0) / D.pas + 0.5), 0, D.ny)
	local h = GRILLE[j * (D.nx + 1) + i + 1]
	return (h and h > -50) and h or SOL
end

local function repereAxe(axe)        -- deux vecteurs en travers de l'axe
	local ref = math.abs(axe.z) < 0.9 and Vector(0, 0, 1) or Vector(1, 0, 0)
	local u = ref:Cross(axe):GetNormalized()
	return u, axe:Cross(u):GetNormalized()
end

local function nouveau(liste, genre)
	local s = { genre = genre, faces = {}, coque = {} }
	liste[#liste + 1] = s
	return s
end

-- face de 3 ou 4 points ; la normale est orientée à l'opposé du centre donné ; k = coefficient de teinte
local function face(s, pts, centre, k, ks)
	local n = (pts[2] - pts[1]):Cross(pts[3] - pts[1])
	if n:LengthSqr() < 1e-6 and pts[4] then n = (pts[3] - pts[1]):Cross(pts[4] - pts[1]) end
	if n:LengthSqr() < 1e-6 then return end
	n:Normalize()
	local milieu = Vector(0, 0, 0)
	for _, p in ipairs(pts) do milieu:Add(p) end
	milieu:Div(#pts)
	if n:Dot(milieu - centre) < 0 then n:Mul(-1) end
	s.faces[#s.faces + 1] = { pts = pts, n = n, k = k or 1, ks = ks }
end

-- bloc de pierre : boîte aux coins ébréchés. c centre, dim demi-tailles, ang orientation, brut = amplitude d'ébréchure
function F.bloc(liste, c, dx, dy, dz, ang, brut, k)
	local s = nouveau(liste, "bloc")
	local A, B, C = ang:Forward(), -ang:Right(), ang:Up()
	local coins = {}
	for i = 0, 7 do
		local sx = (i % 2 == 0) and -1 or 1
		local sy = (math.floor(i / 2) % 2 == 0) and -1 or 1
		local sz = (i < 4) and -1 or 1
		coins[i] = c + A * (sx * (dx - alea(0, brut))) + B * (sy * (dy - alea(0, brut))) + C * (sz * (dz - alea(0, brut)))
		s.coque[#s.coque + 1] = coins[i]
	end
	for _, q in ipairs({ { 0, 1, 3, 2 }, { 4, 5, 7, 6 }, { 0, 1, 5, 4 }, { 2, 3, 7, 6 }, { 0, 2, 6, 4 }, { 1, 3, 7, 5 } }) do
		local a, b, d, e = coins[q[1]], coins[q[2]], coins[q[3]], coins[q[4]]
		-- face découpée en 3 x 3 pour que la lumière par sommet donne des taches dans la pierre
		local function pt(u, v) return LerpVector(v, LerpVector(u, a, b), LerpVector(u, e, d)) end
		for i = 0, 2 do
			for j = 0, 2 do
				face(s, { pt(i / 3, j / 3), pt((i + 1) / 3, j / 3), pt((i + 1) / 3, (j + 1) / 3), pt(i / 3, (j + 1) / 3) }, c, k)
			end
		end
	end
	return s
end

-- tambour cannelé le long de « axe », du point « pied ». casse0, casse1 = hauteur des dents au début et à la fin
function F.tambour(liste, pied, axe, long, r0, r1, vrille, casse0, casse1, biseau)
	local s = nouveau(liste, "fut")
	local u, v = repereAxe(axe)
	local centre = pied + axe * (long / 2)
	local pente0, pente1 = alea(0, 6.283), alea(0, 6.283)
	local dents0, dents1 = {}, {}
	for i = 0, COTES - 1 do
		local a = i / COTES * 6.283185
		dents0[i] = casse0 > 0 and casse0 * (0.55 + 0.45 * math.sin(a - pente0)) + alea(0, casse0 * 0.28) or 0
		dents1[i] = casse1 > 0 and casse1 * (0.55 + 0.45 * math.sin(a - pente1)) + alea(0, casse1 * 0.28) or 0
	end
	if biseau then                       -- grand biseau franc, avec des échardes
		for i = 0, COTES - 1 do
			local a = i / COTES * 6.283185
			local pente = (0.5 + 0.5 * math.cos(a - biseau.cap)) ^ biseau.forme
			local echarde = (math.floor(i / 2 + biseau.cran) % biseau.pas == 0) and biseau.haut * 0.17 or 0
			dents1[i] = biseau.haut * (pente - 0.5) + echarde + (dents1[i] % 9)
		end
	end
	local eclats = {}                    -- épaufrures : creux locaux sur le fût
	for e = 1, 3 do eclats[e] = { a = alea(0, 6.283), t = alea(0, 1), r = alea(4, 11), l = alea(0.25, 0.7) } end

	local function rayon(i, t)
		local r = Lerp(t, r0, r1)
		local m = i % PAR_CANNELURE
		if m ~= 0 then r = r - r * 0.075 end             -- creux de la cannelure, arête vive entre deux
		local a = i / COTES * 6.283185
		for _, e in ipairs(eclats) do
			local da = math.abs((a - e.a + 3.14159) % 6.28318 - 3.14159) / e.l
			local dt = math.abs(t - e.t) * long / (e.r * 3)
			if da < 1 and dt < 1 then r = r - e.r * (1 - da) * (1 - dt) end
		end
		return r
	end
	local nb = math.max(2, math.ceil(long / 26))
	local anneaux = {}
	local function anneau(t, retrait, bout, k)
		local pts = {}
		for i = 0, COTES - 1 do
			local a = i / COTES * 6.283185 + vrille
			local d = t * long
			if bout == 0 then d = d + dents0[i] elseif bout == 1 then d = d - dents1[i] end
			local r = rayon(i, t) - retrait
			pts[i] = pied + axe * d + u * (math.cos(a) * r) + v * (math.sin(a) * r)
		end
		anneaux[#anneaux + 1] = { pts = pts, k = k }
	end
	-- joint : petit chanfrein sombre à chaque bout entier
	if casse0 == 0 then anneau(0, 3.2, nil, 0.45) anneau(2.6 / long, 0, nil, 1) else anneau(0, 0, 0, 1) end
	for j = 1, nb - 1 do
		local t = j / nb
		local dent = math.max(casse0, casse1)
		if t * long > (casse0 > 0 and casse0 * 1.35 or 5) and (1 - t) * long > (biseau and biseau.haut * 0.7 + 10 or casse1 > 0 and casse1 * 1.35 or 5)
			or dent == 0 then
			anneau(t, 0, nil, 1)
		end
	end
	if casse1 == 0 then anneau(1 - 2.6 / long, 0, nil, 1) anneau(1, 3.2, nil, 0.45) else anneau(1, 0, 1, 1) end

	for j = 1, #anneaux - 1 do
		local a, b = anneaux[j], anneaux[j + 1]
		for i = 0, COTES - 1 do
			local n = (i + 1) % COTES
			local creux = (i % PAR_CANNELURE == 1) and 0.86 or 1
			face(s, { a.pts[i], a.pts[n], b.pts[n], b.pts[i] }, centre, creux * a.k, creux * b.k)
		end
	end
	for bout, a in ipairs({ anneaux[1], anneaux[#anneaux] }) do    -- les deux bouts, en éventail
		local casse = bout == 1 and casse0 or casse1
		local c = Vector(0, 0, 0)
		for i = 0, COTES - 1 do c:Add(a.pts[i]) end
		c:Div(COTES)
		if casse > 0 then c:Add(axe * ((bout == 1 and 1 or -1) * alea(-0.3, 0.2) * math.min(casse, 34))) end
		if casse > 0 then
			local sens, mi = axe * (bout == 1 and 1 or -1), {}
			for i = 0, COTES - 1, PAR_CANNELURE do
				mi[i] = LerpVector(alea(0.3, 0.62), c, a.pts[i]) + sens * (alea(-0.55, 0.3) * math.min(casse, 34))
			end
			for i = 0, COTES - 1, PAR_CANNELURE do
				local j = (i + PAR_CANNELURE) % COTES
				local ton = alea(0.7, 1.15)
				face(s, { c, mi[i], mi[j] }, centre, ton * alea(0.85, 1.15))
				for m = 0, PAR_CANNELURE - 1 do
					face(s, { mi[i], a.pts[i + m], a.pts[(i + m + 1) % COTES] }, centre, ton)
				end
				face(s, { mi[i], a.pts[j], mi[j] }, centre, ton * 0.9)
			end
		else
			for i = 0, COTES - 1 do
				face(s, { c, a.pts[i], a.pts[(i + 1) % COTES] }, centre, 0.8)
			end
		end
	end
	for i = 0, COTES_COQUE - 1 do        -- coque : prisme à 10 pans, les dents comptées à mi-hauteur
		local a = i / COTES_COQUE * 6.283185 + vrille
		local k = math.floor(i * COTES / COTES_COQUE)
		local d0, d1 = dents0[k] * 0.5, long - dents1[k] * 0.5
		s.coque[#s.coque + 1] = pied + axe * d0 + u * (math.cos(a) * r0 * 0.97) + v * (math.sin(a) * r0 * 0.97)
		s.coque[#s.coque + 1] = pied + axe * d1 + u * (math.cos(a) * r1 * 0.97) + v * (math.sin(a) * r1 * 0.97)
	end
	return s
end

-- colonne dressée : socle carré, tambours empilés (un peu désaxés), chapiteau ou sommet brisé
local ENFOUI = 26
function F.colonne(liste, x, y, haut, r, chapiteau)
	local lacet = alea(-12, 12)
	pris[#pris + 1] = { x, y, r * 1.75 }
	F.bloc(liste, Vector(x, y, SOL + 1), r * 1.42, r * 1.42, ENFOUI * 0.75, Angle(alea(-1.5, 1.5), lacet, alea(-1.5, 1.5)), 7)
	F.tambour(liste, Vector(x, y, SOL + 17), Vector(0, 0, 1), 17, r * 1.2, r * 1.04, 0, 0, 0)
	local z, reste = SOL + 33, haut - 33
	local penche = Vector(alea(-0.012, 0.012), alea(-0.012, 0.012), 1):GetNormalized()
	local pos = Vector(x, y, z)
	while reste > 6 do
		local h = alea(72, 104)
		local dernier = reste - h < 46
		if dernier then h = reste end
		local t0, t1 = 1 - 0.16 * (pos.z - z) / 520, 1 - 0.16 * (pos.z - z + h) / 520
		local casse = (dernier and not chapiteau) and math.min(h * 0.62, alea(22, 52)) or 0
		local biseau = nil
		if casse > 0 then
			local function de(k) local v = math.sin(x * 12.9898 + y * 78.233 + k * 37.719) * 43758.5453 return v - math.floor(v) end
			biseau = { haut = math.min(h * 1.3, r * (1.15 + 0.85 * de(1))), cap = de(2) * 6.283, forme = 0.8 + 1.4 * de(3),
				cran = math.floor(de(4) * 7), pas = 4 + math.floor(de(5) * 4) }
		end
		F.tambour(liste, pos, penche, h, r * t0, r * t1, alea(-0.03, 0.03), 0, casse, biseau)
		pos = pos + penche * h + Vector(alea(-2.2, 2.2), alea(-2.2, 2.2), 0)
		if dernier and not chapiteau then F.sommets[#F.sommets + 1] = { pos = pos - Vector(0, 0, 10 + biseau.haut * 0.3), r = r } end
		reste = reste - h
	end
	if chapiteau then
		local rh = r * (1 - 0.16 * (pos.z - z) / 520)
		F.tambour(liste, pos, penche, 20, rh * 1.04, rh * 1.3, 0, 0, 0)
		local suite = graine
		F.tambour(liste, pos + penche * 18, penche, 22, rh * 1.3, rh * 1.55, 0, 0, 0)
		graine = suite
		F.bloc(liste, pos + penche * 58, r * 1.56, r * 1.56, 19, Angle(0, lacet, 0), math.abs(y) < 200 and 17 or 8)
	end
end

-- colonne tombée : tambours couchés à la suite depuis (x, y), cap en degrés, qui s'écartent en s'éloignant
function F.tombee(liste, x, y, cap, r, longueurs)
	local d = Vector(x, y, 0)
	for i, l in ipairs(longueurs) do
		local a = math.rad(cap + alea(-1, 1) * (i - 1) * 5)
		local axe = Vector(math.cos(a), math.sin(a), alea(-0.03, 0.03)):GetNormalized()
		local pied = Vector(d.x, d.y, SOL + r * alea(0.55, 0.78))
		F.tambour(liste, pied, axe, l, r * (1 - 0.025 * i), r * (1 - 0.025 * i), alea(0, 0.4),
			i == 1 and 20 or 0, i == #longueurs and 22 or 0)
		for t = 0, l, 40 do pris[#pris + 1] = { pied.x + axe.x * t, pied.y + axe.y * t, r + 6 } end
		d = pied + axe * (l + alea(3, 22))
	end
end

-- ---------- rien ne se chevauche ----------
local ROCS, ROCS_DE = {}, nil          -- boîtes au sol des rochers de la Dalle (relevé du banc)
local function rochers()
	if ROCS_DE == VarenP1Collision then return ROCS end
	ROCS_DE, ROCS = VarenP1Collision, {}
	for _, texte in ipairs(ROCS_DE and ROCS_DE.rocs or {}) do
		local x0, x1, y0, y1 = 1e9, -1e9, 1e9, -1e9
		for x, y in string.gmatch(texte, "([%-%d%.]+),([%-%d%.]+),[%-%d%.]+") do
			x, y = tonumber(x), tonumber(y)
			x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, y), math.max(y1, y)
		end
		ROCS[#ROCS + 1] = { x0, x1, y0, y1 }
	end
	return ROCS
end
F.rochers = rochers

local function libre(x, y, r)
	for _, c in ipairs(rochers()) do
		local dx = math.max(c[1] - x, 0, x - c[2])
		local dy = math.max(c[3] - y, 0, y - c[4])
		if dx * dx + dy * dy < r * r then return false end
	end
	for _, c in ipairs(pris) do
		if (x - c[1]) ^ 2 + (y - c[2]) ^ 2 < (r + c[3]) ^ 2 then return false end
	end
	return true
end

-- blocs tombés au pied d'une colonne, à moitié pris dans le sable
local function poserGravats(liste, x, y, rayon, n, taille)
	local poses = 0
	for essai = 1, n * 5 do
		if poses >= n then break end
		local a = alea(0, 6.283)
		local d = alea(rayon, rayon * 2.1)
		local t = taille * alea(0.55, 1.25)
		local px, py = x + math.cos(a) * d, y + math.sin(a) * d
		if libre(px, py, t * 1.6) then
			poses = poses + 1
			pris[#pris + 1] = { px, py, t * 1.6 }
			F.bloc(liste, Vector(px, py, F.sol(px, py) + t * alea(0.1, 0.4)),
				t * alea(1, 1.8), t * alea(0.8, 1.3), t * alea(0.55, 0.9),
				Angle(alea(-24, 24), alea(0, 360), alea(-24, 24)), t * 0.4)
		end
	end
end
function F.gravats(liste, x, y, rayon, n, taille) attente[#attente + 1] = { x, y, rayon, n, taille } end

-- morceaux de fût couchés dans le sens de la chute, enfouis au quart ; leur hasard est à part
function F.chute(liste, x, y, cap, r, longueurs)
	local suite = graine
	graine = math.floor(math.abs(x * 31 + y * 17)) + 7
	local a = math.rad(cap)
	local dir = Vector(math.cos(a), math.sin(a), 0)
	local d = Vector(x, y, 0)
	for i, l in ipairs(longueurs) do
		local tourne = math.rad(cap + (i - 1) * alea(-9, 9))
		local axe = Vector(math.cos(tourne), math.sin(tourne), 0)
		local z0, z1 = F.sol(d.x, d.y), F.sol(d.x + axe.x * l, d.y + axe.y * l)
		axe = Vector(axe.x, axe.y, math.Clamp((z1 - z0) / l, -0.12, 0.12)):GetNormalized()
		local pied = Vector(d.x, d.y, z0 + r * 0.52)
		F.tambour(liste, pied, axe, l, r, r * 0.97, alea(0, 0.4), i > 1 and 9 or 0, i == #longueurs and 24 or 8)
		for s = 0, l, 40 do pris[#pris + 1] = { pied.x + axe.x * s, pied.y + axe.y * s, r + 4 } end
		d = pied + axe * l + dir * alea(14, 34)
	end
	graine = suite
end

-- ---------- la rapière brisée ----------
-- surface à section ovale le long d'un chemin : { point, rayon sur « large », rayon en travers } ; normales lissées
local function tube(liste, chemin, large, pans, k)
	local s = nouveau(liste, "lame")
	local anneaux = {}
	for i, c in ipairs(chemin) do
		local axe = ((chemin[i + 1] or c)[1] - (chemin[i - 1] or c)[1]):GetNormalized()
		local u = (large - axe * large:Dot(axe)):GetNormalized()
		local v = axe:Cross(u)
		local pts, ns = {}, {}
		for j = 0, pans - 1 do
			local a = j / pans * 6.283185
			pts[j] = c[1] + u * (math.cos(a) * c[2]) + v * (math.sin(a) * c[3])
			ns[j] = (u * (math.cos(a) * c[3]) + v * (math.sin(a) * c[2])):GetNormalized()
		end
		anneaux[i] = { pts = pts, ns = ns, k = c[4] or 1 }
	end
	for i = 1, #anneaux - 1 do
		local a, b = anneaux[i], anneaux[i + 1]
		for j = 0, pans - 1 do
			local m = (j + 1) % pans
			s.faces[#s.faces + 1] = { pts = { a.pts[j], a.pts[m], b.pts[m], b.pts[j] }, ns = { a.ns[j], a.ns[m], b.ns[m], b.ns[j] },
				n = a.ns[j], k = k * a.k, ks = k * b.k }
		end
	end
end

-- lame : section en losange aplati, faces franches ; { point, demi-largeur, demi-épaisseur }
local function lame(liste, chemin, large, k)
	local s = nouveau(liste, "lame")
	local function section(i)
		local c = chemin[i]
		local axe = ((chemin[i + 1] or c)[1] - (chemin[i - 1] or c)[1]):GetNormalized()
		local u = (large - axe * large:Dot(axe)):GetNormalized()
		local v = axe:Cross(u)
		return { c[1] + u * c[2], c[1] + v * c[3], c[1] - u * c[2], c[1] - v * c[3] }
	end
	for i = 1, #chemin - 1 do
		local p, q = section(i), section(i + 1)
		local centre = (chemin[i][1] + chemin[i + 1][1]) / 2
		for j = 1, 4 do
			local n = j % 4 + 1
			face(s, { p[j], p[n], q[n], q[j] }, centre, k * (j % 2 == 1 and 1.08 or 0.86))
		end
	end
end

function F.semer(n) graine = n end   -- un autre décor qui reprend F.bloc sème son propre hasard
F.tube, F.lame = tube, lame          -- les deux outils de la rapière servent aussi aux râteliers (varen_objets_forme.lua)

-- la moitié à la garde est plantée dans le sable, l'autre est couchée à côté ; rien ne touche la pierre
function F.rapiere(liste, x, y)
	local ECH = 1.45
	local sol = F.sol(x, y)
	local H = Vector(0.24, 0.05, 1):GetNormalized()                       -- l'axe, un peu penché
	local T = (Vector(1, 0, 0) - H * H.x):GetNormalized()                 -- les quillons, face au bout de la piste
	local N = T:Cross(H)
	if N.y < 0 then N = -N end
	local O = Vector(x, y, sol)
	local function P(t, h, n) return O + (T * t + H * h + N * (n or 0)) * ECH end
	local function R(t, h, n, r, k) return { P(t, h, n), r * ECH, r * ECH, k } end
	lame(liste, { { P(0, -5), 1.15 * ECH, 0.28 * ECH }, { P(0, 12), 1.28 * ECH, 0.32 * ECH },
		{ P(0, 26), 1.42 * ECH, 0.36 * ECH } }, T, 1)
	lame(liste, { { P(0, 26), 1.25 * ECH, 0.55 * ECH }, { P(0, 32), 1.25 * ECH, 0.55 * ECH } }, T, 0.8)      -- ricasso
	-- quillons en S, une boule à chaque bout
	local q = {}
	for i = -8, 8 do
		local u = i / 8
		q[#q + 1] = R(u * 9.5, 32 + 2.2 * u * math.abs(u) ^ 1.5, 0, 0.5 - 0.1 * math.abs(u), 0.85)
	end
	tube(liste, q, N, 8, 1)
	for _, c in ipairs({ -1, 1 }) do
		local h = 32 + 2.2 * c
		tube(liste, { R(c * 9.2, h, 0, 0.2), R(c * 9.9, h + c * 0.2, 0, 0.9), R(c * 10.7, h + c * 0.45, 0, 0.8), R(c * 11.1, h + c * 0.6, 0, 0.1) }, N, 8, 0.9)
		local pas = {}                                  -- pas d'âne : du quillon au bas du ricasso
		for i = 0, 10 do
			local u = i / 10
			pas[#pas + 1] = R(c * (3.6 - 2.5 * u ^ 2 + 1.1 * math.sin(math.pi * u)), 32 - 6 * u, 0, 0.34)
		end
		tube(liste, pas, N, 6, 0.85)
	end
	local anneau = {}                                   -- anneau de côté : part et revient sur les quillons
	for i = 0, 16 do
		local a = math.pi * i / 16
		anneau[#anneau + 1] = R(-3.6 * math.cos(a), 31.6, 4.2 * math.sin(a), 0.36)
	end
	tube(liste, anneau, H, 6, 0.9)
	local garde = {}                                    -- branche de garde : du quillon au pommeau
	for i = 0, 18 do
		local u = i / 18
		local v = 1 - u
		garde[#garde + 1] = R(v ^ 3 * 3 + 3 * v * v * u * 7.6 + 3 * v * u * u * 6.4 + u ^ 3 * 1.1,
			v ^ 3 * 32.2 + 3 * v * v * u * 33.5 + 3 * v * u * u * 44.5 + u ^ 3 * 45, 0, 0.38)
	end
	tube(liste, garde, N, 6, 0.9)
	local fusee = { R(0, 32.3, 0, 0.5, 0.9), R(0, 33, 0, 1.15, 0.9) }       -- poignée au fil tressé
	for i = 0, 18 do
		local u = i / 18
		local creux = i % 2 == 0
		fusee[#fusee + 1] = R(0, 33.2 + 10.6 * u, 0, (creux and 0.88 or 1.04) - 0.14 * u, creux and 0.3 or 0.5)
	end
	fusee[#fusee + 1] = R(0, 44.2, 0, 1.05, 0.9)
	tube(liste, fusee, T, 10, 0.9)
	tube(liste, { R(0, 44, 0, 0.9), R(0, 44.8, 0, 1.45), R(0, 46, 0, 2), R(0, 47.2, 0, 1.65), R(0, 48, 0, 0.7),
		R(0, 48.7, 0, 0.62), R(0, 49.2, 0, 0.1) }, T, 10, 0.95)
	local coque = nouveau(liste, "invisible")           -- une seule coque pour la moitié dressée
	for _, d in ipairs({ P(0, 0), P(0, 49) }) do
		for _, o in ipairs({ T * 5, -T * 5, N * 3, -N * 3 }) do coque.coque[#coque.coque + 1] = d + o end
	end
	-- l'autre moitié, à plat sur le sable (pas de coque : 1 u d'épaisseur), pointe vers le bout de la piste
	local dir = Vector(0.9, 0.44, 0):GetNormalized()
	local plat = Vector(-dir.y, dir.x, 0)
	local chemin = {}
	for i = 0, 6 do
		local u = i / 6
		local c = Vector(x + 20, y + 12, 0) + dir * (46 * u)
		c.z = F.sol(c.x, c.y) + 1.4
		local w = u < 0.8 and Lerp(u / 0.8, 1.5, 1.1) or Lerp((u - 0.8) / 0.2, 1.1, 0.05)
		chemin[#chemin + 1] = { c, w * ECH, 0.34 * ECH }
	end
	lame(liste, chemin, plat, 1.05)
	lame(liste, { { chemin[1][1] - dir * 4 + plat * 1.3, 0.08, 0.05 }, { chemin[1][1], 1.5 * ECH, 0.34 * ECH } }, plat, 0.9)  -- cassure
	F.eclat = P(0, 33)                                  -- reflet de lune (dessiné côté joueur)
end

-- ---------- les trois silhouettes ----------
local R = 46
local GRAND = 1.2                    -- échelle des colonnes face à la dalle de 1 900 x 3 800 u
local function colonnes(liste, table_)
	for _, c in ipairs(table_) do
		F.colonne(liste, c[1], c[2], c[3] * GRAND, (c[5] or R) * GRAND, c[4])
		F.gravats(liste, c[1], c[2], 100, 3, 26)
	end
end
local function lointaines(liste)
	for _, c in ipairs({ { -2450, 250, 300 }, { 2500, 700, 410 }, { -2750, 1500, 430 }, { 2800, 1900, 240 },
		{ -3050, 2600, 330 }, { 3000, -300, 340 } }) do
		F.colonne(liste, c[1], c[2], c[3] * GRAND, 42 * GRAND, false)
	end
end
-- la colonne couchée en travers qui cache la rapière depuis l'arrivée
local function colonneDeLaRapiere(liste, x, y, cap)
	F.tombee(liste, x, y, cap, R, { 118, 96, 88 })
end

F.CHUTES = { { -1655, -68, 155, 66, { 150, 105 } }, { 1655, -38, 25, 66, { 140, 100 } }, { 1490, 730, 25, 56, { 125, 90 } }, { -1520, 720, 155, 56, { 130, 85 } } }
local PLANS = {
	-- S1 « vis-à-vis » : quatre paires régulières, cassées à des hauteurs inégales
	function(liste)
		colonnes(liste, { { -1350, -100, 480, true }, { 1380, -60, 290 }, { -1300, 720, 200 }, { 1340, 740, 500, true },
			{ -1390, 1500, 420 }, { 1300, 1480, 350 }, { -1330, 2150, 300 }, { 1360, 2160, 170 } })
		colonneDeLaRapiere(liste, -1290, 1030, 8)
		F.tombee(liste, 1270, 150, 205, R, { 90, 104 })
		F.gravats(liste, -1150, 200, 60, 4, 22)
		F.gravats(liste, 1180, 1100, 90, 5, 24)
		lointaines(liste)
	end,
	-- S2 « fuite vers la lune » : hautes et écartées à l'arrivée, plus basses et resserrées vers la dune
	function(liste)
		colonnes(liste, { { -1480, -150, 580, true, 54 }, { 1480, -120, 540, false, 54 }, { -1370, 650, 440, true },
			{ 1340, 660, 400 }, { -1330, 1565, 310 }, { 1360, 1440, 280, true }, { -1060, 2130, 190, false, 40 },
			{ 1070, 2140, 160, false, 40 } })
		F.tombee(liste, -1290, 1290, 3, 52, { 118, 96, 88 })     -- elle cache la rapière depuis l'arrivée
		pris[#pris + 1] = { -1110, 1385, 55 }                     -- la place de la rapière, sans gravats
		F.rapiere(liste, -1130, 1378)
		F.tombee(liste, 1260, 300, 20, R, { 96, 88 })
		F.gravats(liste, -1300, 250, 70, 4, 26)
		F.gravats(liste, 1230, 1050, 90, 5, 22)
		lointaines(liste)
		for _, c in ipairs(F.CHUTES) do F.chute(liste, c[1], c[2], c[3], c[4], c[5]) end
	end,
	-- S3 « temple effondré » : un portique encore debout à gauche, un géant seul à droite, le reste à terre
	function(liste)
		colonnes(liste, { { -1360, 420, 470, true }, { -1360, 760, 470, true }, { -1360, 1100, 360 },
			{ 1300, 1380, 620, false, 60 }, { 1420, 100, 230 }, { -1420, 1850, 190 }, { 1330, 2150, 300 } })
		F.bloc(liste, Vector(-1360, 590, 632), 62, 236, 30, Angle(0, 0, 0), 11)       -- architrave sur deux chapiteaux
		F.bloc(liste, Vector(-1150, 1010, 24), 150, 44, 28, Angle(-9, 66, 7), 13)     -- l'autre morceau, tombé
		colonneDeLaRapiere(liste, -1275, 1420, 4)
		F.tombee(liste, 1230, 480, 188, 54, { 130, 92, 110, 74 })
		F.tombee(liste, 1420, 920, 112, R, { 84, 96 })
		F.gravats(liste, 1180, 700, 80, 7, 28)
		F.gravats(liste, -1200, 250, 90, 6, 24)
		lointaines(liste)
	end,
}

function F.plan(n)
	graine = 20261201 + 977 * n
	F.eclat, F.sommets = nil, {}
	pris, attente = {}, {}
	local liste = {}
	PLANS[n](liste)
	for _, g in ipairs(attente) do poserGravats(liste, g[1], g[2], g[3], g[4], g[5]) end
	return liste
end
F.CHOIX = 2                          -- S2, choisie par l'auteur le 01/12/2026
