-- peintures des 7 chapitres de la grotte, en Lua pur (aussi lues hors jeu par compo/apercu_grotte.py)
-- repère d'une paroi : u vers la droite (-210..210), v la hauteur (20..200). Un seul outil : le trait à largeur variable.
local PEINTURES = (function()
	local sin, cos, pi, floor, max, min = math.sin, math.cos, math.pi, math.floor, math.max, math.min
	local OCRE, ROUGE, NOIR, CRAIE = { 190, 118, 48 }, { 150, 52, 30 }, { 16, 11, 9 }, { 218, 206, 180 }
	local AMBRE, BLEU, GIVRE = { 232, 160, 52 }, { 90, 175, 255 }, { 205, 235, 255 }
	local sortie, t = nil, 0

	local function part(debut, duree) return max(0, min(1, (t - debut) / (duree or 1))) end

	-- pts = { {u, v, largeur}, ... } ; tracé progressif entre debut et debut + duree
	local function trait(pts, col, debut, duree, alpha)
		local k = part(debut, duree)
		if k <= 0 then return end
		sortie(pts, col, k, alpha or 1)
	end
	local function ligne(u1, v1, u2, v2, l, col, debut, duree, alpha)
		trait({ { u1, v1, l }, { (u1 + u2) / 2, (v1 + v2) / 2, l * 1.15 }, { u2, v2, l * 0.7 } }, col, debut, duree, alpha)
	end
	local function rond(u, v, r, l, col, debut, duree, de, a)
		local pts = {}
		for i = 0, 20 do
			local x = (de or 0) + ((a or 2 * pi) - (de or 0)) * i / 20
			pts[#pts + 1] = { u + cos(x) * r, v + sin(x) * r, l }
		end
		trait(pts, col, debut, duree)
	end
	local function disque(u, v, r, col, debut, duree, alpha)
		local pts = {}
		for i = 0, 8 do
			local x = -r + 2 * r * i / 8
			pts[#pts + 1] = { u + x, v, 2 * math.sqrt(max(0, r * r - x * x)) + 0.4 }
		end
		trait(pts, col, debut, duree, alpha)
	end

	-- silhouette d'homme ; pas = phase de marche, bras = hauteur des mains (-1 bas, 1 levées)
	local function homme(u, v, h, col, debut, pas, bras, alpha)
		local s = h / 100
		local b = pas and sin(pas) * 13 or 7
		ligne(u, v + 46 * s, u - b * s, v, 6 * s, col, debut, 0.5, alpha)
		ligne(u, v + 46 * s, u + b * s, v, 6 * s, col, debut + 0.2, 0.5, alpha)
		trait({ { u, v + 44 * s, 8 * s }, { u, v + 60 * s, 11 * s }, { u, v + 74 * s, 17 * s } }, col, debut + 0.4, 0.5, alpha)
		local main = 52 + 36 * (bras or -0.3)
		ligne(u - 6 * s, v + 72 * s, u - 22 * s, v + main * s, 4.5 * s, col, debut + 0.7, 0.4, alpha)
		ligne(u + 6 * s, v + 72 * s, u + 22 * s, v + main * s, 4.5 * s, col, debut + 0.9, 0.4, alpha)
		disque(u, v + 88 * s, 9 * s, col, debut + 1.1, 0.4, alpha)
	end

	-- loup de profil ; d = sens (1 vers la droite), course = phase des pattes (nil = debout), hurle = tête levée
	local function loup(u, v, s, d, col, debut, course, hurle, alpha)
		local function p(x, y, l) return { u + x * s * d, v + y * s, l * s } end
		local bond = course and 3 * sin(course * 2) or 0
		trait({ p(-30, 38 + bond, 12), p(-18, 40 + bond, 23), p(0, 39 + bond, 17), p(16, 42 + bond, 25), p(27, 44 + bond, 19) }, col, debut, 1.0, alpha)
		if hurle then
			trait({ p(23, 46, 17), p(31, 60, 12), p(33, 70, 10) }, col, debut + 0.8, 0.4, alpha)
			trait({ p(33, 68, 12), p(38, 80, 7), p(42, 92, 2) }, col, debut + 1.1, 0.4, alpha)
			trait({ p(31, 70, 6), p(23, 76, 1) }, col, debut + 1.3, 0.2, alpha)
		else
			trait({ p(23, 46 + bond, 17), p(34, 54 + bond, 12) }, col, debut + 0.8, 0.4, alpha)
			trait({ p(34, 55 + bond, 14), p(45, 53 + bond, 8), p(56, 49 + bond, 3) }, col, debut + 1.1, 0.4, alpha)
			trait({ p(33, 60 + bond, 5), p(33, 72 + bond, 0.5) }, col, debut + 1.3, 0.2, alpha)
			trait({ p(39, 59 + bond, 4), p(43, 70 + bond, 0.5) }, col, debut + 1.4, 0.2, alpha)
		end
		trait({ p(-30, 40 + bond, 7), p(-44, 38 + bond + (course and 6 * sin(course) or -6), 10), p(-58, 34 + (course and 9 * sin(course - 1) or -14), 2) },
			col, debut + 1.2, 0.6, alpha)
		for i, patte in ipairs({ { 22, 0 }, { 16, 2.4 }, { -20, 3.9 }, { -27, 5.5 } }) do
			local x, a = patte[1], course and sin(course + patte[2]) or (i % 2 == 0 and 0.15 or -0.15)
			local leve = course and max(0, cos(course + patte[2])) * 9 or 0
			local arriere = x < 0 and -7 or 2
			trait({ p(x, 36 + bond, 10), p(x + a * 11 + arriere, 18 + leve * 0.6, 5), p(x + a * 20, leve, 3), p(x + a * 20 + 5, leve, 2) },
				col, debut + 1.0 + i * 0.15, 0.5, alpha)
		end
		disque(u + 42 * s * d, v + (hurle and 77 or 55 + bond) * s, 1.8 * s, NOIR, debut + 1.8, 0.2, alpha)
	end

	-- main en négatif : halo d'ocre soufflé autour de la roche nue
	local function main_(u, v, s, col, debut)
		local function doigt(x, y, x2, y2) ligne(u + x * s, v + y * s, u + x2 * s, v + y2 * s, 5.5 * s, col, debut, 0.8, 0.85) end
		disque(u, v, 10 * s, col, debut, 0.8, 0.85)
		doigt(-7, 4, -15, 18) doigt(-3, 7, -6, 27) doigt(2, 7, 3, 29) doigt(6, 5, 12, 24) doigt(8, -2, 19, 6)
	end

	local function sol(debut, v)
		trait({ { -205, v, 2 }, { -80, v + 4, 4 }, { 60, v - 3, 3 }, { 205, v + 2, 1.5 } }, ROUGE, debut, 2, 0.7)
	end

	-- 1. L'homme (40 s) : l'homme, sa famille, l'accident, le chagrin
	local function homme_d_affaires()
		sol(0.3, 52)
		for i = 0, 4 do                                                     -- la ville
			local x, h = -200 + i * 27, 60 + (i * 37 % 55)
			trait({ { x, 132, 2.5 }, { x, 132 + h, 2.5 }, { x + 19, 132 + h, 2.5 }, { x + 19, 132, 2.5 } }, OCRE, 1 + i * 0.5, 1.2, 0.75)
		end
		local loin = part(19, 2)
		homme(-150, 54, 82, OCRE, 3, t > 8 and t < 13 and t * 3 or nil)
		ligne(-132, 80, -132, 66, 11, NOIR, 4.6, 0.4)                       -- sa mallette
		homme(-92, 54, 74, ROUGE, 7, nil, 0.1, 1 - loin)
		homme(-58, 54, 46, ROUGE, 9, nil, 0.7, 1 - loin)
		homme(-30, 54, 38, ROUGE, 10.5, nil, 0.4, 1 - loin)
		local x = 150 - 175 * part(15, 4) ^ 2                               -- la voiture fonce vers eux
		trait({ { x - 36, 82, 22 }, { x - 12, 92, 34 }, { x + 18, 88, 30 }, { x + 38, 78, 18 } }, NOIR, 12.5, 1.5)
		rond(x - 22, 64, 11, 4, NOIR, 13.5, 0.8)
		rond(x + 24, 64, 11, 4, NOIR, 14, 0.8)
		for i = 0, 13 do                                                    -- le choc
			local a = i * 2 * pi / 14
			local r = 30 + 34 * (i % 2) + 12 * part(19, 3)
			trait({ { -58 + cos(a) * 14, 92 + sin(a) * 14, 5 }, { -58 + cos(a) * r, 92 + sin(a) * r, 2 } }, i % 2 == 0 and ROUGE or CRAIE, 19, 0.35, 1 - 0.85 * part(23, 4))
		end
		for i = 0, 2 do                                                     -- il reste devant trois formes couchées
			ligne(18 + i * 46, 57, 18 + i * 46 + 34 - i * 8, 59, 9, ROUGE, 23 + i * 0.8, 0.8)
		end
		homme(150, 54, 84, OCRE, 26, nil, -0.9)
		for i = 0, 6 do                                                     -- le chagrin tombe sur lui
			local x2 = 118 + i * 11
			ligne(x2, 196 - (i % 3) * 8, x2 - 3, 150 - (i % 2) * 12, 2.5, CRAIE, 29 + i * 0.5, 1.6, 0.55)
		end
		for i = 1, 5 do rond(150, 164, 5 * i, 2.5, NOIR, 33 + i * 0.7, 1.2) end
	end

	-- 2. La meute (40 s) : le vide s'ouvre, les loups viennent, ils chassent ensemble
	local function meute()
		sol(0.3, 40)
		local pts = {}
		for i = 0, 70 do
			local a, r = i * 0.34 + t * 0.12, i * 0.52
			pts[#pts + 1] = { -150 + cos(a) * r, 112 + sin(a) * r, 9 - i * 0.1 }
		end
		trait(pts, NOIR, 1, 5)
		disque(-150, 112, 10, NOIR, 5, 1)
		loup(-45, 52, 1.0, -1, OCRE, 8)
		local court = t > 22 and t * 7 or nil
		local av = court and (t - 22) * 9 or 0
		local function boucle(x) return ((x + av + 200) % 400) - 200 end
		loup(boucle(40), 48, 0.85, 1, AMBRE, 11, court)
		loup(boucle(122), 108, 0.7, 1, OCRE, 13, court and court + 1.7)
		loup(boucle(-20), 138, 0.6, 1, AMBRE, 15, court and court + 3.1)
		loup(boucle(165), 42, 0.65, 1, ROUGE, 17, court and court + 4.4)
		loup(boucle(-110), 40, 0.55, 1, OCRE, 19, court and court + 0.8)
		for i = 0, 1 do                                                     -- le gibier
			local x = boucle(182 - i * 70)
			trait({ { x - 18, 172 + i * 8, 14 }, { x + 8, 174 + i * 8, 18 }, { x + 20, 184 + i * 8, 6 } }, ROUGE, 24 + i, 1, 0.9)
			for j = 0, 3 do ligne(x - 16 + j * 10, 168 + i * 8, x - 20 + j * 11, 152 + i * 8, 2.5, ROUGE, 25 + i, 0.6) end
		end
		main_(-190, 182, 0.8, ROUGE, 30)
		main_(-160, 186, 0.8, OCRE, 31)
	end

	-- 3. Le festin (40 s) : une ombre sans visage dévore la meute, il reste seul
	local function festin()
		sol(0.3, 40)
		local positions = { { -150, 46 }, { -80, 62 }, { -20, 44 }, { 45, 58 }, { -115, 112 }, { -45, 120 } }
		local ombre = -300 + 330 * part(11, 18)
		for i, q in ipairs(positions) do
			local pris = part(14 + i * 2.2, 1.6)
			local x = q[1] + (ombre - q[1]) * pris * pris
			if pris < 1 then loup(x, q[2] + pris * 20, 0.62, 1, i % 2 == 0 and AMBRE or OCRE, 1 + i * 0.8, pris > 0 and t * 9 or nil, nil, 1 - pris) end
		end
		local m = 0.5 + 0.5 * sin(t * 2.2)
		if t > 11 then
			local x = max(-215, ombre - 40)
			for i = 0, 4 do                                                 -- la masse, sans visage
				disque(x + sin(t * 0.9 + i * 2) * 14 + i * 9 - 20, 130 + cos(t * 0.7 + i) * 12, 46 - i * 4, NOIR, 11 + i * 0.6, 1.5, 0.92)
			end
			for i = 0, 6 do                                                 -- sa gueule
				ligne(x + 8 + i * 8, 132 - 12 * m, x + 12 + i * 8, 112 - 12 * m, 6, CRAIE, 13 + i * 0.2, 0.3)
				ligne(x + 8 + i * 8, 90 + 10 * m, x + 12 + i * 8, 108 + 10 * m, 6, CRAIE, 13 + i * 0.2, 0.3)
			end
		end
		loup(160, 46, 0.55, -1, CRAIE, 30)                                  -- celui qui reste
		for i = 0, 5 do
			ligne(40 + i * 22, 30 + (i % 2) * 6, 46 + i * 22, 32 + (i % 2) * 6, 5, ROUGE, 33 + i * 0.4, 0.2)
		end
	end

	-- 4. Les quatre-vingts ans (40 s) : quatre-vingts entailles, une silhouette qui change lentement
	local function quatre_vingts_ans()
		for i = 0, 79 do
			local groupe, k = floor(i / 5), i % 5
			local x, y = -196 + (groupe % 8) * 52, 190 - floor(groupe / 8) * 34
			if k < 4 then ligne(x + k * 8, y, x + k * 8 + 2, y - 24, 3, CRAIE, 1 + i * 0.4, 0.3, 0.85)
			else ligne(x - 5, y - 18, x + 32, y - 6, 3, CRAIE, 1 + i * 0.4, 0.3, 0.85) end
		end
		sol(0.3, 36)
		for i = 0, 5 do                                                     -- d'étape en étape, de bête à homme
			local x, debut = -170 + i * 68, 4 + i * 5.5
			if i < 3 then
				loup(x, 38, 0.5 + i * 0.05, 1, OCRE, debut, nil, nil, 0.45 + i * 0.18)
			else
				homme(x, 38, 48 + (i - 3) * 11, OCRE, debut, nil, -0.7, 0.6 + (i - 3) * 0.2)
				disque(x, 38 + (48 + (i - 3) * 11) * 0.88, 5 + i - 3, CRAIE, debut + 1.4, 0.4)
			end
		end
	end

	-- 5. Le masque (35 s) : il y porte les mains, le fend et l'arrache
	local function masque()
		local arrache = part(20, 3)
		disque(0, 118, 46, NOIR, 1, 2)
		trait({ { 0, 40, 40 }, { 0, 70, 30 }, { 0, 88, 18 } }, NOIR, 2.5, 1.5)
		local function moitie(c)
			local dx, dy = c * 125 * arrache, 26 * arrache
			local function p(x, y, l) return { c * x + dx, y + dy, l } end
			trait({ p(2, 168, 6), p(26, 158, 9), p(40, 132, 10), p(30, 104, 9), p(16, 84, 7), p(3, 80, 4) }, CRAIE, 4, 3)
			trait({ p(4, 150, 24), p(20, 138, 30), p(24, 118, 22), p(12, 98, 14) }, CRAIE, 6, 2, 0.9)
			disque(c * 17 + dx, 128 + dy, 8, NOIR, 8, 0.6)
			for i = 0, 2 do trait({ p(5 + i * 6, 96, 4), p(7 + i * 6, 84, 0.5) }, NOIR, 8.5, 0.4) end
		end
		moitie(-1)
		moitie(1)
		for _, c in ipairs({ -1, 1 }) do                                    -- ses mains montent au masque
			local x = c * (96 - 54 * part(11, 4) + 125 * arrache)
			main_(x, 70 + 56 * part(11, 4), 1.25, ROUGE, 10)
			ligne(c * 40, 52, x, 62 + 56 * part(11, 4), 13, NOIR, 11, 1)
		end
		trait({ { -3, 170, 2 }, { 5, 148, 4 }, { -4, 126, 5 }, { 4, 104, 4 }, { -2, 80, 2 } }, ROUGE, 15, 4)
		for i = 0, 17 do                                                    -- les éclats
			local a, r = i * 2 * pi / 18, 40 + (30 + (i % 3) * 26) * part(20, 6)
			if t > 20 then ligne(cos(a) * r, 120 + sin(a) * r * 0.62, cos(a) * (r + 12), 120 + sin(a) * (r + 12) * 0.62, 5, i % 2 == 0 and CRAIE or ROUGE, 20, 0.5) end
		end
		disque(-9, 124, 3.5, AMBRE, 25, 1)
		disque(9, 124, 3.5, AMBRE, 25, 1)
	end

	-- 6. L'oubli (40 s) : réveil sans souvenirs, les autres, des fragments qui reviennent
	local function oubli()
		sol(0.3, 40)
		homme(-150, 42, 92, OCRE, 1)
		local efface = part(5, 6)
		for i = 0, 9 do                                                     -- autour de sa tête, tout est gratté
			ligne(-192 + i * 4, 168 - (i % 3) * 9, -118 + i * 3, 152 + (i % 4) * 11, 7, CRAIE, 5 + i * 0.5, 0.7, 0.4 * efface)
		end
		for i = 0, 3 do                                                     -- les siens du clan, masqués d'ombre
			local x = 10 + i * 56
			homme(x, 42, 76 - (i % 2) * 8, NOIR, 11 + i * 1.5, nil, -0.5)
			trait({ { x - 13, 100 - (i % 2) * 7, 3 }, { x, 130 - (i % 2) * 8, 9 }, { x + 13, 100 - (i % 2) * 7, 3 } }, NOIR, 13 + i * 1.5, 1)
			ligne(x + 22, 86, x + 40, 112, 4, CRAIE, 14 + i * 1.5, 0.5)
		end
		local flash = { { -85, 148 }, { -10, 168 }, { 85, 155 }, { 170, 172 } }
		for i, q in ipairs(flash) do                                        -- la mémoire revient par morceaux
			local vu = 0.35 + 0.65 * max(0, sin(t * 1.7 + i * 2))
			local debut = 21 + i * 3.5
			if i == 1 then loup(q[1], q[2] - 20, 0.42, 1, AMBRE, debut, t * 6, nil, vu)
			elseif i == 2 then rond(q[1], q[2], 17, 4, CRAIE, debut, 1) disque(q[1] - 6, q[2] + 3, 4, NOIR, debut + 1, 0.4) disque(q[1] + 6, q[2] + 3, 4, NOIR, debut + 1, 0.4)
			elseif i == 3 then loup(q[1], q[2] - 22, 0.42, -1, AMBRE, debut, nil, true, vu)
			else main_(q[1], q[2] - 8, 0.8, ROUGE, debut) end
		end
	end

	-- 7. La voix (50 s) : le frère perdu en bleu, le croc, la meute revient dans le givre
	local function voix()
		sol(0.3, 40)
		homme(-105, 42, 96, OCRE, 1, nil, t > 24 and 0.9 or -0.4)
		for i = 1, 5 do                                                     -- la voix
			local k = (t * 0.35 + i / 5) % 1
			if t > 5 and t < 24 then rond(40, 122, 12 + 120 * k, 3 * (1 - k) + 0.5, BLEU, 5, 0.1, pi * 0.72, pi * 1.28) end
		end
		loup(70, 44, 1.35, -1, BLEU, 10)
		disque(70 - 42 * 1.35, 44 + 55 * 1.35, 3.5, GIVRE, 15, 1)
		trait({ { 150, 42, 36 }, { 156, 90, 30 }, { 150, 135, 21 }, { 133, 170, 11 }, { 108, 192, 1 } }, CRAIE, 20, 4)
		trait({ { 145, 46, 7 }, { 149, 92, 6 }, { 143, 134, 4 }, { 128, 164, 1 } }, GIVRE, 24, 2)
		if t > 28 then                                                      -- la meute revient en givre
			for i = 0, 3 do
				loup(-185 + i * 62, 150 + (i % 2) * 16, 0.45, 1, GIVRE, 29 + i * 1.2, nil, true, 0.5)
			end
		end
		for i = 0, 26 do                                                    -- le givre gagne la paroi
			local x, y = -200 + (i * 83 % 400), 28 + (i * 47 % 175)
			local r = 5 + i % 4 * 2
			for j = 0, 2 do
				local a = j * pi / 3
				ligne(x - cos(a) * r, y - sin(a) * r, x + cos(a) * r, y + sin(a) * r, 1.4, GIVRE, 32 + i * 0.4, 0.8, 0.8)
			end
		end
	end

	return {
		dessiner = function(n, temps, sort)
			sortie, t = sort, temps
			local f = ({ homme_d_affaires, meute, festin, quatre_vingts_ans, masque, oubli, voix })[n]
			f()
		end,
		mains = function(temps, sort, graine)
			sortie, t = sort, temps
			for i = 0, 5 do
				main_(-190 + i * 76 + (i * 29 + graine * 17) % 30, 80 + (i * 53 + graine * 31) % 90, 0.75 + (i % 3) * 0.15,
					(i + graine) % 2 == 0 and ROUGE or OCRE, i * 1.3)
			end
		end,
		duree = { 50, 50, 50, 50, 50, 50, 58 },
		textes = {
			{ { 2, "Avant d'être un loup, il fut un homme. Un homme d'affaires." }, { 10, "Ses journées se comptaient en chiffres, en rendez-vous, en retards." }, { 18, "Il croyait avoir le temps. Les siens l'attendraient bien un soir de plus." }, { 26, "Puis il y eut l'accident. En un instant, plus personne ne l'attendait." }, { 34, "Il resta debout devant ce qui restait. Seul." }, { 42, "Le chagrin ne l'a pas brisé d'un coup. Il l'a rongé jusqu'à la mort." } },
			{ { 2, "La mort ne lui a pas rendu les siens. Elle n'a laissé qu'un trou." }, { 10, "Ce vide avait un nom : l'abandon." }, { 18, "Puis, dans la nuit blanche, des yeux se sont tournés vers lui." }, { 26, "Une meute. Ils ne lui ont rien demandé. Ils lui ont fait une place." }, { 34, "Il a couru avec eux, chassé avec eux, dormi contre leurs flancs." }, { 42, "Pour la première fois depuis sa mort, il n'était plus seul." } },
			{ { 2, "Mais au Hueco, rien de ce qui est chaud ne dure." }, { 10, "Une ombre avait faim. Elle voulait devenir plus grande." }, { 18, "Elle n'avait pas de haine. Seulement un appétit." }, { 26, "Un à un, les siens ont disparu dans sa gueule." }, { 34, "La meute s'est tue. La chasse s'est arrêtée." }, { 42, "Et lui, il est resté. Encore une fois, celui qui reste." } },
			{ { 2, "Quatre-vingts ans." }, { 10, "Quatre-vingts ans à marcher sur le sable, sans personne à ses côtés." }, { 18, "Les autres devenaient forts. Lui changeait à peine." }, { 26, "Il a appris à se taire, à observer, à ruser pour survivre." }, { 34, "Il a appris à ne rien montrer. Ni la faim, ni la peine." }, { 42, "Lentement, la bête a commencé à ressembler à un homme." } },
			{ { 2, "Sous le masque, quelque chose réclamait encore." }, { 10, "Une vengeance. Et quelqu'un à retrouver." }, { 18, "Personne ne l'a forcé. Personne ne le lui a demandé." }, { 26, "Il a posé ses propres mains sur son visage." }, { 34, "Et il a tiré, jusqu'à ce que l'os cède." }, { 42, "Le masque est tombé. Une part de lui est tombée avec." } },
			{ { 2, "Il s'est réveillé Arrancar, la tête vide." }, { 10, "Des assassins lui ont tendu la main. Il les a suivis." }, { 18, "Il ne savait pas quelles mains il servait. Il ne le sait toujours pas." }, { 26, "Certaines nuits, un hurlement lui revient. Une odeur. Un flanc chaud." }, { 34, "Il a trouvé un frère. Et il a peur que celui-là aussi s'en aille." }, { 42, "La mémoire revient par morceaux, et chaque morceau mord." } },
			{ { 2, "Et puis, une voix." }, { 10, "Elle ne vient pas du dehors. Elle vient de la lame." }, { 18, "Il la connaît. Il courait à côté d'elle." }, { 26, "Ce n'est pas un fantôme. C'est ce qu'il a gardé de sa meute." }, { 34, "Tu m'as cherché dans les autres. J'étais là, contre toi." }, { 42, "Cesse de ruser. Tu n'as jamais chassé seul." }, { 50, "Caza, Colmillo." } },
		},
	}
end)()
return PEINTURES
