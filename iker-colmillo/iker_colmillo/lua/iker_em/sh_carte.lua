-- Le terrain du build d'Iker (lecture seule de iker_scene/sh_donnees) : hauteur, cases libres, chemins.
-- Coordonnées relatives au repère : x, y comme le monde ; hauteur au-dessus du sol de la carte.
-- O : surface réellement affichée et obstacles du build (sh_obstacles, cuit hors jeu)
return function(D, O)
	local C = {}
	local floor, ceil, abs, max, min, sqrt, huge = math.floor, math.ceil, math.abs, math.max, math.min, math.sqrt, math.huge
	local demi = D.demi
	local m = O and O.n or D.m
	local pas = 2 * demi / (m - 1)
	local pas_haut = 2 * demi / (D.m - 1)
	local MARCHE = 30                    -- dénivelé franchissable d'une case à la voisine
	local CORPS = 2                      -- demi-largeur du corps, en cases ajoutées autour des obstacles
	local libre, serre = {}, {}          -- libre : le corps peut y être ; serre : libre mais contre un obstacle

	local function haut(i, j) return D.haut[j * D.m + i + 1] end
	local function hauteur(x, y)
		local u = max(0, min(D.m - 1.001, (x + demi) / pas_haut))
		local v = max(0, min(D.m - 1.001, (y + demi) / pas_haut))
		local i, j = floor(u), floor(v)
		local fx, fy = u - i, v - j
		local a, c = haut(i, j), haut(i + 1, j + 1)
		if fy <= fx then
			local b = haut(i + 1, j)
			return a + (b - a) * fx + (c - b) * fy
		end
		local d = haut(i, j + 1)
		return a + (c - d) * fx + (d - a) * fy
	end
	local niveau = {}                    -- hauteur du sol de chaque case
	for j = 0, m - 1 do
		local ligne = O.lignes[j + 1]
		for i = 0, m - 1 do
			local c = ligne:byte(i + 1)
			if c == 126 then c = 92 end                -- "\\" est écrit "~"
			local relief = c ~= 33 and (c - O.base) * O.unite - O.creux or 0
			niveau[j * m + i] = hauteur(i * pas - demi, j * pas - demi) + relief
		end
	end
	local function haut_case(i, j) return niveau[j * m + i] end

	for j = 0, m - 1 do
		for i = 0, m - 1 do libre[j * m + i] = i > 1 and j > 1 and i < m - 2 and j < m - 2 end
	end

	local brut = {}                      -- obstacle affiché, sans la marge du corps
	for j = 0, m - 1 do
		local ligne = O.lignes[j + 1]
		for i = 0, m - 1 do
			if ligne:byte(i + 1) == 33 then
				brut[j * m + i] = true
				for b = max(0, j - CORPS), min(m - 1, j + CORPS) do
					for a = max(0, i - CORPS), min(m - 1, i + CORPS) do libre[b * m + a] = false end
				end
			end
		end
	end
	for j = 1, m - 2 do
		for i = 1, m - 2 do
			local k = j * m + i
			if libre[k] and not (libre[k - 1] and libre[k + 1] and libre[k - m] and libre[k + m]) then serre[k] = true end
		end
	end

	local function case(x, y)
		local i = floor((x + demi) / pas + 0.5)
		local j = floor((y + demi) / pas + 0.5)
		return max(0, min(m - 1, i)), max(0, min(m - 1, j))
	end

	-- hauteur de la surface AFFICHÉE (interpolée), relative au sol de la carte
	function C.hauteur(x, y)
		local u = max(0, min(m - 1.001, (x + demi) / pas))
		local v = max(0, min(m - 1.001, (y + demi) / pas))
		local i, j = floor(u), floor(v)
		local fx, fy = u - i, v - j
		local k = j * m + i
		local bas = niveau[k] + (niveau[k + 1] - niveau[k]) * fx
		local haut_ = niveau[k + m] + (niveau[k + m + 1] - niveau[k + m]) * fx
		return bas + (haut_ - bas) * fy
	end

	-- aucun obstacle affiché à moins de r unités (carré) : place pour un loup couché, quel que soit son cap
	function C.degage(x, y, r)
		local i, j = case(x, y)
		local n = ceil(r / pas)
		for b = max(0, j - n), min(m - 1, j + n) do
			for a = max(0, i - n), min(m - 1, i + n) do
				if brut[b * m + a] then return false end
			end
		end
		return true
	end

	-- place de couchage : au sol, à distance du décor (corps + jeu), surface presque horizontale
	function C.au_repos(x, y)
		if not C.degage(x, y, 82) then return false end
		local gx = (C.hauteur(x + 40, y) - C.hauteur(x - 40, y)) / 80
		local gy = (C.hauteur(x, y + 40) - C.hauteur(x, y - 40)) / 80
		return gx * gx + gy * gy < 0.5625          -- pente sous 37° (normale.z > 0,8)
	end

	function C.dedans(x, y)
		local i, j = case(x, y)
		return brut[j * m + i] == true
	end

	function C.libre(x, y)
		local i, j = case(x, y)
		return libre[j * m + i] == true
	end

	local function franchit(k, n)
		return libre[n] and abs(niveau[n] - niveau[k]) <= MARCHE
	end

	-- la ligne droite se parcourt-elle sans obstacle ni marche trop haute ?
	function C.droit(x0, y0, x1, y1)
		local d = sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
		local n = ceil(d / (pas * 0.5))
		local i, j = case(x0, y0)
		local avant = j * m + i
		for s = 1, n do
			i, j = case(x0 + (x1 - x0) * s / n, y0 + (y1 - y0) * s / n)
			local k = j * m + i
			if k ~= avant and not franchit(avant, k) then return false end
			avant = k
		end
		return true
	end

	-- case libre et dégagée la plus proche d'un point (recherche en carrés, bornée)
	function C.proche(x, y)
		local ci, cj = case(x, y)
		for r = 0, 120 do
			local mieux, dm = nil, huge
			for j = max(0, cj - r), min(m - 1, cj + r) do
				for i = max(0, ci - r), min(m - 1, ci + r) do
					local k = j * m + i
					if libre[k] and not serre[k] then
						local px, py = i * pas - demi, j * pas - demi
						local d = (px - x) ^ 2 + (py - y) ^ 2
						if d < dm then mieux, dm = { px, py }, d end
					end
				end
			end
			if mieux then return mieux[1], mieux[2] end
		end
		return x, y
	end

	local VOISINS = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.414 }, { 1, -1, 1.414 }, { -1, 1, 1.414 }, { -1, -1, 1.414 } }

	-- tas binaire minimal
	local function pousser(t, f, k)
		local n = #t + 1
		while n > 1 do
			local p = floor(n / 2)
			if t[p][1] <= f then break end
			t[n], n = t[p], p
		end
		t[n] = { f, k }
	end
	local function tirer(t)
		local tete, fin = t[1], t[#t]
		t[#t] = nil
		local n, taille = 1, #t
		while taille > 0 do
			local e = n * 2
			if e > taille then break end
			if e < taille and t[e + 1][1] < t[e][1] then e = e + 1 end
			if t[e][1] >= fin[1] then break end
			t[n], n = t[e], e
		end
		if taille > 0 then t[n] = fin end
		return tete[2]
	end

	-- A* : liste de points { x, y } jusqu'au but, redressée ; nil si aucun passage
	function C.chemin(x0, y0, x1, y1)
		local si, sj = case(x0, y0)
		local bi, bj = case(C.proche(x1, y1))
		local depart, but = sj * m + si, bj * m + bi
		local cout, parent, fait, tas = { [depart] = 0 }, {}, {}, {}
		pousser(tas, 0, depart)
		local trouve = false
		while #tas > 0 do
			local k = tirer(tas)
			if k == but then trouve = true break end
			if not fait[k] then
				fait[k] = true
				local i, j = k % m, floor(k / m)
				for _, v in ipairs(VOISINS) do
					local a, b = i + v[1], j + v[2]
					if a >= 0 and a < m and b >= 0 and b < m then
						local n = b * m + a
						if not fait[n] and franchit(k, n) and (v[3] == 1 or (libre[j * m + a] and libre[b * m + i])) then
							local c = cout[k] + v[3] * (serre[n] and 3 or 1)
							if not cout[n] or c < cout[n] then
								cout[n], parent[n] = c, k
								pousser(tas, c + sqrt((a - bi) ^ 2 + (b - bj) ^ 2), n)
							end
						end
					end
				end
			end
		end
		if not trouve then return nil end
		local brut, k = {}, but
		while k and k ~= depart do
			table.insert(brut, 1, { (k % m) * pas - demi, floor(k / m) * pas - demi })
			k = parent[k]
		end
		local route, x, y = {}, x0, y0
		local n = 1
		while n <= #brut do
			local loin = n
			while loin < #brut and loin - n < 48 and C.droit(x, y, brut[loin + 1][1], brut[loin + 1][2]) do loin = loin + 1 end
			route[#route + 1] = brut[loin]
			x, y, n = brut[loin][1], brut[loin][2], loin + 1
		end
		return route
	end

	return C
end
