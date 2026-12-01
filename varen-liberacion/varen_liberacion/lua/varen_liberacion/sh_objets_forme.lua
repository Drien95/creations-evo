-- Liberación de Varen : formes des objets de scénario (0 prop). Commun serveur et clients : le dessin et la collision
-- lisent la même table. Râteliers d'épées (état 2, des deux côtés de la piste), éclats de dalle (état 5, le long de la fente).

VarenObjets = VarenObjets or {}
local F = {}
VarenObjets.forme = F

F.SOL = 3.75                                     -- dessus de la dalle, depuis le repère

-- face de 3 ou 4 points, normale tournée à l'opposé du centre ; k : coefficient de teinte
local function face(liste, pts, centre, k)
	local n = (pts[2] - pts[1]):Cross(pts[3] - pts[1])
	if n:LengthSqr() < 1e-9 and pts[4] then n = (pts[3] - pts[1]):Cross(pts[4] - pts[1]) end
	if n:LengthSqr() < 1e-9 then return end
	n:Normalize()
	local milieu = Vector(0, 0, 0)
	for _, p in ipairs(pts) do milieu:Add(p) end
	milieu:Div(#pts)
	if n:Dot(milieu - centre) < 0 then n:Mul(-1) end
	liste[#liste + 1] = { pts = pts, n = n, k = k or 1 }
end
-- boîte droite entre deux coins
local function boite(liste, x0, y0, z0, x1, y1, z1, k)
	local c = Vector((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	local function v(i, j, l) return Vector(i == 0 and x0 or x1, j == 0 and y0 or y1, l == 0 and z0 or z1) end
	for _, f in ipairs({
		{ v(0, 0, 0), v(0, 1, 0), v(0, 1, 1), v(0, 0, 1) }, { v(1, 0, 0), v(1, 1, 0), v(1, 1, 1), v(1, 0, 1) },
		{ v(0, 0, 0), v(1, 0, 0), v(1, 0, 1), v(0, 0, 1) }, { v(0, 1, 0), v(1, 1, 0), v(1, 1, 1), v(0, 1, 1) },
		{ v(0, 0, 1), v(1, 0, 1), v(1, 1, 1), v(0, 1, 1) }, { v(0, 0, 0), v(1, 0, 0), v(1, 1, 0), v(0, 1, 0) } }) do
		face(liste, f, c, k)
	end
end
local function courbe(a, b, c, d, u)             -- Bézier cubique
	local v = 1 - u
	return a * (v * v * v) + b * (3 * v * v * u) + c * (3 * v * u * u) + d * (u * u * u)
end
local function reunir(solides)
	local faces = {}
	for _, s in ipairs(solides) do
		for _, f in ipairs(s.faces) do faces[#faces + 1] = f end
	end
	return faces
end

-- une épée entière, pointe à l'origine, axe vers le haut, quillons sur y. La garde est celle de la rapière brisée
-- (mêmes cotes, mêmes tubes) ; « corbeille » : branche de garde et anneau de côté, une épée sur deux.
local ECH = 1.15
function F.epee(corbeille)
	local tube, lame = VarenP3.forme.tube, VarenP3.forme.lame
	local liste = {}
	local H, T = Vector(0, 0, 1), Vector(0, 1, 0)
	local N = T:Cross(H)
	local function P(t, h, n) return (T * t + H * (h + 14) + N * (n or 0)) * ECH end
	local function R(t, h, n, r, k) return { P(t, h, n), r * ECH, r * ECH, k } end
	lame(liste, { { P(0, -14), 0.05 * ECH, 0.04 * ECH }, { P(0, -8), 0.85 * ECH, 0.22 * ECH }, { P(0, 8), 1.18 * ECH, 0.3 * ECH },
		{ P(0, 26), 1.42 * ECH, 0.36 * ECH } }, T, 1)
	lame(liste, { { P(0, 26), 1.25 * ECH, 0.55 * ECH }, { P(0, 32), 1.25 * ECH, 0.55 * ECH } }, T, 0.8)      -- ricasso
	local q = {}                                    -- quillons en S, une boule à chaque bout
	for i = -8, 8 do
		local u = i / 8
		q[#q + 1] = R(u * 9.5, 32 + 2.2 * u * math.abs(u) ^ 1.5, 0, 0.5 - 0.1 * math.abs(u), 0.85)
	end
	tube(liste, q, N, 8, 1)
	for _, c in ipairs({ -1, 1 }) do
		local h = 32 + 2.2 * c
		tube(liste, { R(c * 9.2, h, 0, 0.2), R(c * 9.9, h + c * 0.2, 0, 0.9), R(c * 10.7, h + c * 0.45, 0, 0.8),
			R(c * 11.1, h + c * 0.6, 0, 0.1) }, N, 8, 0.9)
		local pas = {}                               -- pas d'âne : du quillon au bas du ricasso
		for i = 0, 10 do
			local u = i / 10
			pas[#pas + 1] = R(c * (3.6 - 2.5 * u ^ 2 + 1.1 * math.sin(math.pi * u)), 32 - 6 * u, 0, 0.34)
		end
		tube(liste, pas, N, 6, 0.85)
	end
	if corbeille then
		local anneau = {}
		for i = 0, 16 do
			local a = math.pi * i / 16
			anneau[#anneau + 1] = R(-3.6 * math.cos(a), 31.6, 4.2 * math.sin(a), 0.36)
		end
		tube(liste, anneau, H, 6, 0.9)
		local garde = {}
		for i = 0, 18 do
			local u = i / 18
			local v = 1 - u
			garde[#garde + 1] = R(v ^ 3 * 3 + 3 * v * v * u * 7.6 + 3 * v * u * u * 6.4 + u ^ 3 * 1.1,
				v ^ 3 * 32.2 + 3 * v * v * u * 33.5 + 3 * v * u * u * 44.5 + u ^ 3 * 45, 0, 0.38)
		end
		tube(liste, garde, N, 6, 0.9)
	end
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
	return reunir(liste)
end

-- le râtelier, long sur y, les épées du côté +x : montants tournés, pieds en sabre, deux lisses rondes, une fourche
-- par épée, jambes de force cintrées. Rend le bois puis les ferrures.
F.PLACES = { -54, -27, 0, 27, 54 }
function F.bati()
	local tube = VarenP3.forme.tube
	local bois, fer = {}, {}
	local X, Y, Z = Vector(1, 0, 0), Vector(0, 1, 0), Vector(0, 0, 1)
	local function profil(y, anneaux, liste)        -- pièce tournée debout : { hauteur, rayon }
		local ch = {}
		for _, a in ipairs(anneaux) do ch[#ch + 1] = { Vector(0, y, a[1]), a[2], a[2] } end
		tube(liste, ch, X, 12, 1)
	end
	local function cintre(liste, a, b, c, d, r0, r1, large, k)
		local ch = {}
		for i = 0, 10 do
			local r = Lerp(i / 10, r0, r1)
			ch[#ch + 1] = { courbe(a, b, c, d, i / 10), r, r }
		end
		tube(liste, ch, large, 8, k or 1)
	end
	for _, cote in ipairs({ -1, 1 }) do
		local y = 77 * cote
		profil(y, { { 0.4, 0.2 }, { 1, 3.6 }, { 4, 3.5 }, { 5.5, 2.2 }, { 8, 3.4 }, { 10.5, 2.1 }, { 22, 2.5 }, { 33, 3.3 },
			{ 39, 3.4 }, { 42, 2.1 }, { 48, 2.6 }, { 51, 3.3 }, { 52.5, 1.5 }, { 54, 2.5 }, { 56.5, 3 }, { 59, 2.1 },
			{ 61, 0.9 }, { 63.5, 0.2 } }, bois)
		for _, z in ipairs({ 10.5, 42, 52.5 }) do      -- bagues de fer aux gorges
			profil(y, { { z - 1.1, 1.6 }, { z - 0.8, 2.75 }, { z + 0.8, 2.75 }, { z + 1.1, 1.6 } }, fer)
		end
		for _, s in ipairs({ -1, 1 }) do               -- pieds en sabre, finis par une boule
			cintre(bois, Vector(0, y, 15), Vector(s * 4, y, 4), Vector(s * 9, y, 1.2), Vector(s * 18, y, 2.2), 2.4, 1.2, Y)
			tube(fer, { { Vector(s * 17.2, y, 2.2), 0.2, 0.2 }, { Vector(s * 18.2, y, 2.3), 1.9, 1.9 },
				{ Vector(s * 19.8, y, 2.6), 1.7, 1.7 }, { Vector(s * 20.9, y, 2.8), 0.2, 0.2 } }, Y, 8, 1)
		end
		cintre(bois, Vector(0, y, 17), Vector(0, y - cote * 3, 29), Vector(0, y - cote * 10, 34), Vector(0, y - cote * 22, 35.4),
			1.5, 1, X, 0.85)                              -- jambe de force
	end
	local function ronde(x, z, rx, rz)              -- lisse tournée : renflée près des bouts et au milieu
		local ch = {}
		for i = 0, 26 do
			local u = i / 26
			local gonfle = 1 + 0.28 * math.exp(-((u - 0.5) / 0.04) ^ 2)
				+ 0.35 * (math.exp(-((u - 0.04) / 0.025) ^ 2) + math.exp(-((u - 0.96) / 0.025) ^ 2))
			ch[#ch + 1] = { Vector(x, -77 + 154 * u, z), rx * gonfle, rz * gonfle }
		end
		tube(bois, ch, X, 10, 1)
	end
	ronde(0, 36, 2.3, 2.1)                           -- la lisse qui porte les lames, sous les gardes
	ronde(0, 9, 1.6, 1.5)
	ronde(7.6, 1.5, 2.4, 1.5)                        -- le sabot où les pointes sont plantées
	for _, y in ipairs({ -74, 74 }) do
		cintre(bois, Vector(0, y, 9), Vector(3, y, 7), Vector(5, y, 3), Vector(7.6, y, 1.5), 1.3, 1.5, Y)
	end
	for _, y in ipairs(F.PLACES) do
		local ch = {}                                 -- fourche de fer en U autour de la lame
		for i = 0, 14 do
			local a = math.pi * i / 14
			ch[#ch + 1] = { Vector(1.8 + 3.9 * math.sin(a), y - 2.7 * math.cos(a), 36.2 + 0.8 * math.sin(a)), 0.5, 0.5 }
		end
		tube(fer, ch, Z, 6, 1)
		local virole = {}                             -- et sa virole dans le sabot
		for i = 0, 16 do
			local a = math.pi * 2 * i / 16
			virole[#virole + 1] = { Vector(7.6 + 2.5 * math.cos(a), y + 2.5 * math.sin(a), 2.9), 0.45, 0.45 }
		end
		tube(fer, virole, Z, 6, 0.9)
	end
	return reunir(bois), reunir(fer)
end

-- six râteliers, de chaque côté de la piste ; « vers » : le côté de la piste (+1 ou -1 en x)
F.RATELIERS = {}
for i, y in ipairs({ -820, 60, 940 }) do
	for _, cote in ipairs({ -1, 1 }) do
		F.RATELIERS[#F.RATELIERS + 1] = { x = cote * 385, y = y, vers = -cote, rang = i }
	end
end
-- cinq épées par râtelier, appuyées sur la traverse haute, côté piste
F.EPEES = {}
for r, R in ipairs(F.RATELIERS) do
	for k = -2, 2 do
		-- appuyées dans leur fourche, la pointe dans le sabot : à peine un souffle de désordre
		F.EPEES[#F.EPEES + 1] = { ratelier = r, x = R.x + R.vers * 7.6, y = R.y + k * 27,
			penche = -R.vers * 7, roulis = ((r * 5 + k * 7) % 5 - 2) * 0.5, haut = ((r + k * 2) % 3) * 0.5 + 0.6,
			corbeille = (r + k) % 2 == 0 }
	end
end
-- l'ordre des chutes (touches de l'escrimeur) : en alternant les côtés, du milieu vers les bouts
F.CHUTES = { 13, 18, 8, 23, 3, 28, 16, 12, 22, 4, 27, 9 }

function F.coquesRateliers()
	local l = {}
	for _, R in ipairs(F.RATELIERS) do
		local c = {}
		for _, x in ipairs({ -15, 15 }) do
			for _, y in ipairs({ -80, 80 }) do
				c[#c + 1] = Vector(R.x + x, R.y + y, F.SOL)
				c[#c + 1] = Vector(R.x + x * 0.6, R.y + y, F.SOL + 66)
			end
		end
		l[#l + 1] = c
	end
	return l
end

-- éclats de dalle : des plaques de pierre ébréchées (le bloc des ruines), soulevées d'un bord de part et d'autre
-- de la fente, avec leurs débris au pied
local ECLATS = nil
function F.eclats()
	if ECLATS then return ECLATS end
	local R3 = VarenP3.forme
	local graine = 0.529
	local function alea(a, b) graine = (graine * 9301 + 0.49297) % 1 return a + (b - a) * graine end
	R3.semer(77003)
	ECLATS = {}
	local y, cote = 1780, 1
	while y > -1250 do
		cote = -cote
		local cx = cote * alea(84, 128)
		local dehors = alea(0, 1) > 0.25 and cote or -cote       -- le bord soulevé, le plus souvent loin de la fente
		local rx, ry, leve = alea(17, 28), alea(20, 36), alea(7, 15) + (y > 400 and alea(0, 14) or 0)
		local pente = math.deg(math.atan(leve / (2 * rx))) * -dehors
		local solides = {}
		R3.bloc(solides, Vector(cx, y, F.SOL + leve * 0.42), rx, ry, 4.2, Angle(pente, alea(-28, 28), alea(-6, 6)), 11, 1)
		R3.bloc(solides, Vector(cx - dehors * rx * 0.2, y + alea(-ry, ry) * 0.5, F.SOL + 1.5), rx * 0.45, ry * 0.4, 3,
			Angle(alea(-12, 12), alea(0, 180), alea(-12, 12)), 5, 0.9)                         -- la cale dessous
		for _ = 1, 3 do
			local t = alea(2.4, 5.5)
			R3.bloc(solides, Vector(cx + dehors * (rx + alea(2, 20)) * (alea(0, 1) > 0.3 and 1 or -1), y + alea(-ry, ry) * 1.2,
				F.SOL + t * 0.5), t, t * alea(0.8, 1.6), t * 0.7, Angle(alea(-35, 35), alea(0, 180), alea(-35, 35)), t * 0.55, 0.95)
		end
		local e = { faces = {}, coques = {}, y = y, leve = leve }
		for _, s in ipairs(solides) do
			for _, f in ipairs(s.faces) do e.faces[#e.faces + 1] = f end
			e.coques[#e.coques + 1] = s.coque
		end
		ECLATS[#ECLATS + 1] = e
		y = y - alea(95, 175)
	end
	return ECLATS
end
function F.coquesEclats()
	local l = {}
	for _, e in ipairs(F.eclats()) do
		for _, c in ipairs(e.coques) do l[#l + 1] = c end
	end
	return l
end
