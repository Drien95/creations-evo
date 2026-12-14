-- client : parois, peintures mises en cache, feux, textes et voix. Ne décide de rien : tout vient de l'entité du serveur.
return function(G)
	local peintures, PAS, W, H, LONG = G.peintures, G.PAS, G.W, G.H, G.LONG
	local roche = CreateMaterial("iker_grotte_roche", "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$nocull"] = 1 })
	local pigment = CreateMaterial("iker_grotte_pigment", "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$nocull"] = 1 })
	local toile = CreateMaterial("iker_grotte_toile", "UnlitGeneric",
		{ ["$basetexture"] = "vgui/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$nocull"] = 1 })
	local HALO = Material("sprites/light_glow02_add")
	local HAUT = Vector(0, 0, 1)
	local couleur = Vector()
	local construire_porche
	local vue                                            -- la grotte construite pour l'entité présente

	local function foyer(g, n) return G.centre(g, (n - 0.5) * PAS) + g.R * (-G.cote(n) * 95) + HAUT * 6 end

	local function teinte(g, p, n)
		local d = p:Distance(foyer(g, n) + HAUT * 60)
		local l = 0.10 + 0.90 * math.Clamp(1 - (d - 90) / 380, 0, 1) ^ 1.6
		local grain = 0.82 + 0.18 * math.sin(p.x * 0.11 + p.z * 0.07) * math.sin(p.y * 0.09 - p.z * 0.13) + 0.08 * math.sin(p.x * 0.37 + p.y * 0.29)
		l = l * grain
		return 118 * l, 84 * l, 60 * l
	end

	local function mailler(g, tris, n)
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, #tris / 3)
		for _, p in ipairs(tris) do
			local r, v, b = teinte(g, p, n)
			mesh.Position(p)
			mesh.Color(math.min(255, r), math.min(255, v), math.min(255, b), 255)
			mesh.AdvanceVertex()
		end
		mesh.End()
		return m
	end

	-- la grotte se construit en fond, quelques millisecondes par image (d'un bloc : 0,3 s de gel)
	local reprise = 0
	local function souffler()
		if SysTime() > reprise then coroutine.yield() end
	end

	local function construire_murs(g, ouvert, murs)
		local NA, DS = 40, 20
		for n = 1, 7 do
			local s0 = n == 1 and -220 or (n - 1) * PAS
			local s1 = n == 7 and LONG + 220 or n * PAS
			local tris = {}
			local function quad(a, b, c, d)
				for _, p in ipairs({ a, b, c, a, c, d }) do tris[#tris + 1] = p end
			end
			local m = math.ceil((s1 - s0) / DS)
			for i = 0, m - 1 do
				souffler()
				local u, v = s0 + (s1 - s0) * i / m, s0 + (s1 - s0) * (i + 1) / m
				for j = 0, NA - 1 do
					local a, b = math.pi * j / NA, math.pi * (j + 1) / NA
					quad(G.paroi(g, u, a, 0), G.paroi(g, v, a, 0), G.paroi(g, v, b, 0), G.paroi(g, u, b, 0))
				end
				for j = 0, 11 do                                            -- sol
					local function sol(s, k)
						local gauche, droite = G.paroi(g, s, math.pi, 0), G.paroi(g, s, 0, 0)
						local p = LerpVector(k / 12, gauche, droite)
						p.z = g.O.z + G.SOL + 0.5 + 0.5 * math.sin(s * 0.05 + k * 2.1)
						return p
					end
					quad(sol(u, j), sol(v, j), sol(v, j + 1), sol(u, j + 1))
				end
			end
			if n == 7 and ouvert then                             -- la dernière paroi, percée d'une porte
				for j = 0, NA - 1 do
					local a, b = math.pi * j / NA, math.pi * (j + 1) / NA
					quad(G.porte(g, a), G.porte(g, b), G.paroi(g, s1, b, 0), G.paroi(g, s1, a, 0))
				end
			end
			for _, bout in ipairs({ n == 1 and s0 or false, n == 7 and not ouvert and s1 or false }) do
				if bout then
					local milieu = G.centre(g, bout) + HAUT * 90
					for j = 0, NA - 1 do
						local a, b = G.paroi(g, bout, math.pi * j / NA, 0), G.paroi(g, bout, math.pi * (j + 1) / NA, 0)
						tris[#tris + 1], tris[#tris + 2], tris[#tris + 3] = milieu, a, b
					end
					local gauche, droite = G.paroi(g, bout, math.pi, 0), G.paroi(g, bout, 0, 0)
					tris[#tris + 1], tris[#tris + 2], tris[#tris + 3] = milieu, gauche, droite
				end
			end
			souffler()
			murs[n] = mailler(g, tris, n)
		end
	end

	-- table (u, v) -> point de la paroi, calculée une fois : plus aucun calcul de roche pendant le jeu
	local TU, TV, TP = -232, 0, 8
	local function table_paroi(g, sc, sens)
		local t = {}
		for i = 0, 58 do
			souffler()
			t[i] = {}
			for j = 0, 30 do
				local u, v = TU + i * TP, TV + j * TP
				local a = math.asin(math.Clamp(v / H, 0, 0.97) ^ (1 / 0.6))
				if sens < 0 then a = math.pi - a end
				t[i][j] = G.paroi(g, sc - sens * u, a, 3)
			end
		end
		return t
	end

	local echeance = 0                                     -- SysTime au-delà duquel le peintre rend la main

	-- q : x, y, z, r, v, b, a à la suite ; q.n = nombre de nombres écrits (le tableau est réutilisé)
	local function peintre(table_, q)
		local function poser(u, v, cr, cv, cb, al)
			local x = math.Clamp((u - TU) / TP, 0, 57.999)
			local y = math.Clamp((v - TV) / TP, 0, 29.999)
			local i, j = math.floor(x), math.floor(y)
			x, y = x - i, y - j
			local a, b, c, d = table_[i][j], table_[i + 1][j], table_[i][j + 1], table_[i + 1][j + 1]
			local e, f, g_, h = (1 - x) * (1 - y), x * (1 - y), (1 - x) * y, x * y
			local n = q.n
			q[n + 1] = a.x * e + b.x * f + c.x * g_ + d.x * h
			q[n + 2] = a.y * e + b.y * f + c.y * g_ + d.y * h
			q[n + 3] = a.z * e + b.z * f + c.z * g_ + d.z * h
			q[n + 4], q[n + 5], q[n + 6], q[n + 7] = cr, cv, cb, al
			q.n = n + 7
		end
		return function(pts, col, part, alpha)
			local al = math.Clamp(alpha, 0, 1) * 245
			if al < 6 then return end
			local reste = part * (#pts - 1)
			local nx0, ny0
			for i = 1, #pts - 1 do
				local f = math.min(1, reste - (i - 1))
				if f <= 0 then break end
				local a, b, c = pts[i], pts[i + 1], pts[i + 2]
				local bu, bv, bl = Lerp(f, a[1], b[1]), Lerp(f, a[2], b[2]), Lerp(f, a[3], b[3])
				local dx, dy = bu - a[1], bv - a[2]
				local m = math.max(math.sqrt(dx * dx + dy * dy), 0.0001)
				local nx, ny = -dy / m, dx / m
				local ex, ey = nx, ny
				if c and f >= 1 then                                        -- raccord : pas d'encoche aux coudes
					local cx, cy = c[1] - b[1], c[2] - b[2]
					local k = math.max(math.sqrt(cx * cx + cy * cy), 0.0001)
					local sx, sy = nx - cy / k, ny + cx / k
					local l = math.sqrt(sx * sx + sy * sy)
					if l > 0.5 then ex, ey = sx / l, sy / l end
				end
				local sx, sy = nx0 or nx, ny0 or ny
				nx0, ny0 = ex, ey
				local parts = math.max(1, math.ceil(m / 18))
				for j = 0, parts - 1 do
					local k0, k1 = j / parts, (j + 1) / parts
					local l0, l1 = Lerp(k0, a[3], bl) / 2, Lerp(k1, a[3], bl) / 2
					local u0, v0, u1, v1 = a[1] + dx * k0, a[2] + dy * k0, a[1] + dx * k1, a[2] + dy * k1
					local ax0, ay0, ax1, ay1 = Lerp(k0, sx, ex) * l0, Lerp(k0, sy, ey) * l0, Lerp(k1, sx, ex) * l1, Lerp(k1, sy, ey) * l1
					local grain = 0.86 + 0.14 * math.sin(i * 12.9 + j * 4.1 + a[1] * 0.7)
					local cr, cv, cb = math.min(255, col[1] * grain), math.min(255, col[2] * grain), math.min(255, col[3] * grain)
					poser(u0 + ax0, v0 + ay0, cr, cv, cb, al)
					poser(u1 + ax1, v1 + ay1, cr, cv, cb, al)
					poser(u1 - ax1, v1 - ay1, cr, cv, cb, al)
					poser(u0 - ax0, v0 - ay0, cr, cv, cb, al)
				end
				if SysTime() > echeance then coroutine.yield() end
			end
		end
	end

	local function detruire(p)
		if p.maille then p.maille:Destroy() p.maille = nil end
	end

	local sommets, point = { n = 0 }, Vector()
	local function mailler_toile(p)
		detruire(p)                                        -- l'ancienne image reste affichée jusqu'ici
		local n = math.min(sommets.n / 28, 8000)
		if n < 1 then return end
		p.maille = Mesh(toile)
		mesh.Begin(p.maille, MATERIAL_QUADS, n)
		for i = 0, n * 4 - 1 do
			local k = i * 7
			point:SetUnpacked(sommets[k + 1], sommets[k + 2], sommets[k + 3])
			mesh.Position(point)
			mesh.Color(sommets[k + 4], sommets[k + 5], sommets[k + 6], sommets[k + 7])
			mesh.AdvanceVertex()
		end
		mesh.End()
	end

	local function feu(e, n) return e["GetFeu" .. n](e) end

	local function courant(e)
		local n = 0
		for k = 1, 7 do if feu(e, k) ~= 0 then n = k end end
		return n
	end

	local function clarte(e, n, maintenant)
		local debut = feu(e, n)
		if debut == 0 then return 0 end
		local suivant = n < 7 and feu(e, n + 1) or 0
		local l = math.min(1, (maintenant - debut) / 2.5)
		if suivant ~= 0 then l = l * math.max(0.28, 1 - (maintenant - suivant) / 3) end
		return math.max(0, l) * (0.9 + 0.06 * math.sin(maintenant * 7 + n) + 0.04 * math.sin(maintenant * 17.3))
	end

	local function flammes(g, n, l, maintenant)
		local pied = foyer(g, n)
		render.SetMaterial(pigment)
		for i = 1, 14 do
			local k = (maintenant * (1.3 + i % 4 * 0.25) + i * 0.37) % 1
			local base = pied + Vector(math.sin(i * 2.4) * 13, math.cos(i * 1.7) * 13, 0)
			local pointe = base + Vector(math.sin(maintenant * 6 + i) * 5, math.cos(maintenant * 5 + i) * 5, (26 + i % 5 * 9) * (0.5 + k) * l)
			local travers = EyeAngles():Right() * (7 * (1 - k) + 2)
			local c = Color(255, 90 + 130 * (1 - k), 30, 200 * (1 - k) * l)
			render.DrawQuad(base - travers, base + travers, pointe, pointe, c)
		end
		render.SetMaterial(HALO)
		render.DrawSprite(pied + HAUT * 20, 190 * l, 170 * l, Color(255, 140, 50, 150 * l))
		for i = 1, 6 do                                                     -- braises qui montent
			local k = (maintenant * 0.35 + i / 6) % 1
			render.DrawSprite(pied + Vector(math.sin(i * 5 + maintenant) * 24 * k, math.cos(i * 3 + maintenant) * 24 * k, 20 + 190 * k),
				7 * (1 - k), 7 * (1 - k), Color(255, 170, 60, 255 * l))
		end
	end

	local tache                                            -- toile en cours de peinture : { co, p }

	local chantier                                          -- construction en cours : { co, v }
	local function abandonner()
		if not chantier then return end
		for _, m in pairs(chantier.v.murs) do m:Destroy() end
		if chantier.v.porche then chantier.v.porche:Destroy() end
		chantier = nil
	end

	local function liberer()
		if not vue then return end
		for _, m in ipairs(vue.murs) do m:Destroy() end
		if vue.porche then vue.porche:Destroy() end
		for _, toiles in ipairs({ vue.grandes, vue.petites }) do
			for _, p in ipairs(toiles) do detruire(p) end
		end
		if vue.son then vue.son:Stop() end
		if IsValid(vue.voix) then vue.voix:Stop() end
		vue, tache = nil, nil
		IKER_GROTTE_ACTIVE = false
	end

	-- la roche d'où l'on sort, côté tanière : la falaise s'avance jusqu'à la porte. Même texture, mêmes teintes et même
	-- brume qu'elle (sol du monde), et son arrière s'enfonce dans la paroi : rien de détaché
	local TUILE = 768
	function construire_porche(p)
		local F = Angle(0, G.SORTIE_CAP, 0):Forward()
		local R, O = Vector(F.y, -F.x, 0), p.sortie - HAUT * G.SOL
		local NA, PAR = 40, 6                                       -- arcs ; anneaux entre deux profils
		local PROFILS = { { 0, 1, 1 }, { -4, 1.45, 1.25 }, { -60, 2.3, 1.8 }, { -200, 3.1, 2.2 }, { -380, 3.5, 2.5 }, { -640, 3.3, 2.3 } }
		local anneaux = {}
		for k = 0, (#PROFILS - 1) * PAR do
			local i = math.min(math.floor(k / PAR) + 1, #PROFILS - 1)
			local t = k / PAR - (i - 1)
			local u, v = PROFILS[i], PROFILS[i + 1]
			local avant, large, haut = u[1] + (v[1] - u[1]) * t, u[2] + (v[2] - u[2]) * t, u[3] + (v[3] - u[3]) * t
			local relief = math.min(1, k / PAR)                     -- la porte reste nette, le relief monte derrière
			local anneau = {}
			for j = 0, NA do
				local a = math.pi * j / NA
				local b = 1 + relief * (0.08 * math.sin(j * 0.34 + k * 0.23) + 0.035 * math.sin(j * 0.9 - k * 0.5))
				local z = math.max(0, math.sin(a)) ^ 0.6 * G.PORTE_H * haut * b
				local q = O + F * (avant + relief * 10 * math.sin(j * 0.7 + k * 0.9)) + R * (math.cos(a) * G.PORTE_L * large * b)
				anneau[j] = q + HAUT * (G.SOL + z - (j % NA == 0 and 90 * relief or 0))
			end
			anneaux[k] = anneau
			souffler()
		end
		local tris = {}
		local function triangle(a, b, c, l)
			local n = (b - a):Cross(c - a)
			local x, y, z = math.abs(n.x), math.abs(n.y), math.abs(n.z)
			local long = math.max(math.sqrt(x * x + y * y + z * z), 0.001)
			local teinte = l * (0.75 + 0.55 * z / long)               -- les replats prennent la lumière, comme la falaise
			for _, q in ipairs({ a, b, c }) do
				local u, v
				if x >= y and x >= z then u, v = q.y, q.z elseif y >= z then u, v = q.x, q.z else u, v = q.x, q.y end
				tris[#tris + 1] = { q, u / TUILE, v / TUILE, teinte * (0.9 + 0.14 * math.sin(q.z * 0.045 + math.sin(q.x * 0.012) * 2) + 0.1 * math.sin(q.x * 0.017 + q.y * 0.023)) }
			end
		end
		local function quad(a, b, c, d, l) triangle(a, b, c, l) triangle(a, c, d, l) end
		for k = 0, #anneaux - 1 do
			souffler()
			for j = 0, NA - 1 do quad(anneaux[k][j], anneaux[k][j + 1], anneaux[k + 1][j + 1], anneaux[k + 1][j], 1) end
		end
		local fond = O - F * 150                                    -- l'obscurité dans la porte, vue de la tanière
		for j = 0, NA - 1 do triangle(fond, anneaux[0][j + 1] - F * 120, anneaux[0][j] - F * 120, 0) end
		for j = 0, NA - 1 do quad(anneaux[0][j], anneaux[0][j + 1], anneaux[0][j + 1] - F * 120, anneaux[0][j] - F * 120, 0.12) end
		local m = Mesh()
		mesh.Begin(m, MATERIAL_TRIANGLES, #tris / 3)
		for _, q in ipairs(tris) do
			mesh.Position(q[1])
			mesh.TexCoord(0, q[2], q[3])
			mesh.Color(math.min(255, 98 * q[4]), math.min(255, 110 * q[4]), math.min(255, 132 * q[4]), 255)
			mesh.AdvanceVertex()
		end
		mesh.End()
		return m
	end

	-- la tanière vue à travers la porte : la scène est redessinée, ramenée derrière la paroi, dans la seule ouverture
	local function fenetre(p, g)
		if (EyePos() - p.fenetre):Dot(g.F) >= 0 then return end
		local montrer = IKER_PORTE_DESSINER and (p.fenetre - EyePos()):Length() < 1400
		render.ClearStencil()
		render.SetStencilEnable(true)
		render.SetStencilWriteMask(255)
		render.SetStencilTestMask(255)
		render.SetStencilReferenceValue(1)
		render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
		render.SetStencilPassOperation(STENCILOPERATION_REPLACE)
		render.SetStencilFailOperation(STENCILOPERATION_KEEP)
		render.SetStencilZFailOperation(STENCILOPERATION_KEEP)
		render.SetMaterial(roche)                         -- sans élimination des faces : l'ordre des sommets n'importe pas
		render.OverrideColorWriteEnable(true, false)
		local milieu = p.fenetre + HAUT * 60
		mesh.Begin(MATERIAL_TRIANGLES, 29)
		for j = 0, 28 do
			local a = j < 28 and G.porte(g, math.pi * j / 28) or G.porte(g, math.pi)
			local b = j < 28 and G.porte(g, math.pi * (j + 1) / 28) or G.porte(g, 0)
			for _, q in ipairs({ milieu, a, b }) do
				mesh.Position(q)
				mesh.Color(0, 0, 0, 255)
				mesh.AdvanceVertex()
			end
		end
		mesh.End()
		render.OverrideColorWriteEnable(false)
		render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)
		render.SetStencilPassOperation(STENCILOPERATION_KEEP)
		render.ClearBuffersObeyStencil(0, 0, 0, 255, true)
		local avant_coupe = render.EnableClipping(true)
		render.PushCustomClipPlane(g.F, g.F:Dot(p.fenetre))
		local base = Matrix()                                          -- tanière vers grotte : l'inverse de la traversée
		base:Translate(p.seuil)
		base:Rotate(Angle(0, -p.delta, 0))
		base:Translate(-p.sortie)
		local oeil = G.vers_taniere(p, EyePos())
		local regard = G.tourner(EyeAngles():Forward(), p.delta)
		local ok, erreur = pcall(function()
			if montrer then IKER_PORTE_DESSINER(base, oeil, regard, p.delta) end
		end)
		if not ok then
			print("[iker_grotte] vue de la tanière coupée : " .. tostring(erreur))
			IKER_PORTE_DESSINER = nil
		end
		render.PopCustomClipPlane()
		render.EnableClipping(avant_coupe)
		render.SetStencilEnable(false)
	end

	local BUDGET_CHANTIER = 0.004                        -- secondes de construction par image au plus
	local function construire(v, g, ouvert)
		construire_murs(g, ouvert, v.murs)
		if v.passage then v.porche = construire_porche(v.passage) end
		for n = 1, 7 do
			local sc = (n - 0.5) * PAS
			v.grandes[n] = { table = table_paroi(g, sc, G.cote(n)), prochain = 0 }
			v.petites[n] = { table = table_paroi(g, sc, -G.cote(n)), prochain = 0 }
		end
	end

	-- lance ou poursuit la construction ; la vue n'est remplacée qu'une fois la nouvelle complète
	local function batir(e, scene)
		if chantier and (chantier.v.e ~= e or chantier.v.scene ~= scene) then abandonner() end
		if not chantier then
			local g = G.repere(e:GetPos(), e:GetCap())
			local sortie = e:GetSortie()
			local p = not sortie:IsZero() and G.passage(g, e:GetCap(), sortie) or nil
			local v = { e = e, scene = scene, g = g, passage = p, murs = {}, grandes = {}, petites = {}, dits = {} }
			local ouvert = p ~= nil and scene ~= 1               -- scène 1 : la dernière paroi reste pleine
			chantier = { v = v, co = coroutine.create(function() construire(v, g, ouvert) end) }
		end
		reprise = SysTime() + BUDGET_CHANTIER
		local ok, erreur = coroutine.resume(chantier.co)
		if not ok then
			if not chantier.signale then print("[iker_grotte] construction arrêtée : " .. tostring(erreur)) end
			chantier.signale = true                           -- gardé tel quel : pas de nouvel essai à chaque image
		elseif coroutine.status(chantier.co) == "dead" and not chantier.signale then
			local v = chantier.v
			chantier = nil
			liberer()
			vue = v
		end
	end

	local VIVANTES = { [2] = true, [3] = true, [6] = true }    -- chapitres qui bougent encore une fois peints
	local FIN_MAINS = 12
	local BUDGET = 0.0012                                       -- secondes de peinture par image au plus

	local function commencer(p, trace, fini, periode, maintenant)
		sommets.n = 0
		local sortie = peintre(p.table, sommets)
		tache = { co = coroutine.create(function() trace(sortie) end), p = p }
		p.fige, p.prochain = fini, maintenant + periode
	end

	-- choisit la toile à refaire ; rien à faire quand tout ce qu'on voit est figé
	local function choisir(maintenant, ici, courant_)
		local e = vue.e
		for n = 1, 7 do
			local debut, ecart = feu(e, n), math.abs(ici - (n - 0.5) * PAS)
			if debut ~= 0 and ecart < 1100 then
				local t = maintenant - debut
				local g, p = vue.grandes[n], vue.petites[n]
				local trace = t < peintures.duree[n]
				local vit = not trace and VIVANTES[n] and n == courant_ and ecart < 420
				if (trace or vit or not g.fige) and maintenant >= g.prochain then
					return commencer(g, function(q) peintures.dessiner(n, t, q) end, not trace,
						(vit or ecart < 600) and 1 / 10 or 1 / 3, maintenant)
				end
				if (t < FIN_MAINS or not p.fige) and maintenant >= p.prochain then
					return commencer(p, function(q) peintures.mains(t, q, n) end, t >= FIN_MAINS, 1 / 6, maintenant)
				end
			end
		end
	end

	local function entretenir(maintenant, ici, courant_)
		if not tache then choisir(maintenant, ici, courant_) end
		if not tache then return end
		echeance = SysTime() + BUDGET
		local ok, erreur = coroutine.resume(tache.co)
		if not ok then
			print("[iker_grotte] peinture abandonnée : " .. tostring(erreur))
			tache = nil
		elseif coroutine.status(tache.co) == "dead" then
			mailler_toile(tache.p)
			tache = nil
		end
	end

	local sans                                          -- poste coupé pendant la mesure
	local cout = { peindre = 0, total = 0 }
	local function traces()                              -- ce que coûte un déplacement contre la coque, en ms par trace
		local p = LocalPlayer():GetPos()
		local t0 = SysTime()
		for i = 1, 200 do
			util.TraceHull({ start = p, endpos = p + Vector(40 * math.sin(i), 40 * math.cos(i), -30), mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 72), filter = LocalPlayer() })
		end
		return (SysTime() - t0) * 1000 / 200
	end
	local function dessiner()
		local e, g = vue.e, vue.g
		local maintenant, ici = CurTime(), G.abscisse(g, EyePos())
		local dedans = G.dedans(g, EyePos())
		if not dedans then return end                     -- de dehors, la grotte ne se voit pas
		render.FogMode(MATERIAL_FOG_NONE)
		for n = 1, 7 do
			local b = math.max(0.06, clarte(e, n, maintenant))
			couleur:SetUnpacked(b, b, b)
			roche:SetVector("$color2", couleur)
			render.SetMaterial(roche)
			vue.murs[n]:Draw()
		end
		if vue.passage and GetGlobalInt("iker_scene", 0) ~= 1 then fenetre(vue.passage, g) end
		local t0 = SysTime()
		if sans ~= "peintures" then entretenir(maintenant, ici, courant(e)) end
		cout.peindre = math.max(cout.peindre, SysTime() - t0)
		cout.total = cout.total + SysTime() - t0
		for n = 1, 7 do
			if math.abs(ici - (n - 0.5) * PAS) < 1100 then
				local l = clarte(e, n, maintenant)
				for k, p in ipairs({ vue.grandes[n], vue.petites[n] }) do
					if p.maille and l > 0 then
						local b = k == 1 and l or l * 0.85
						couleur:SetUnpacked(b, b, b)
						toile:SetVector("$color2", couleur)
						render.SetMaterial(toile)
						p.maille:Draw()
					end
				end
			end
		end
		if sans == "flammes" then return end
		for n = 1, 7 do
			local l = clarte(e, n, maintenant)
			if l > 0 and math.abs(ici - (n - 0.5) * PAS) < 900 then flammes(g, n, l, maintenant) end
		end
	end

	-- enregistrements : iker_voix/c<chapitre>_<ligne>, dans sound/ (addon) ou data/ (essai)
	local function dire(n, i)
		for _, racine in ipairs({ "sound/", "data/" }) do
			for _, ext in ipairs({ ".mp3", ".wav", ".ogg" }) do
				local chemin = racine .. "iker_voix/c" .. n .. "_" .. i .. ext
				if file.Exists(chemin, "GAME") then
					sound.PlayFile(chemin, "", function(canal)
						if not IsValid(canal) then return end
						if not vue then canal:Stop() return end
						if IsValid(vue.voix) then vue.voix:Stop() end
						vue.voix = canal
					end)
					return
				end
			end
		end
	end

	local function jouer(nom, hauteur, volume)
		if file.Exists("sound/" .. nom, "GAME") then LocalPlayer():EmitSound(nom, 75, hauteur, volume) end
	end

	local function une_fois(cle)
		if vue.dits[cle] then return false end
		vue.dits[cle] = true
		return true
	end

	hook.Add("Think", "iker_grotte", function()
		local e = ents.FindByClass(G.CLASSE)[1]
		local scene = GetGlobalInt("iker_scene", 0)   -- scène 1 : la dernière paroi reste pleine
		if vue and (e ~= vue.e or not IsValid(vue.e)) then liberer() end
		if not IsValid(e) or not e:GetPrete() then abandonner() return end
		-- dès que la grotte existe, avant le premier feu : rien à construire quand le joueur y arrive
		if not vue or vue.scene ~= scene then batir(e, scene) elseif chantier then abandonner() end
		if courant(e) == 0 then return end
		local v = vue or chantier and chantier.v
		if not v then return end
		local dedans = G.dedans(v.g, EyePos())
		IKER_GROTTE_ACTIVE = dedans
		if not vue then return end
		if dedans and not vue.son then
			vue.son = CreateSound(LocalPlayer(), "ambient/fire/fire_small_loop1.wav")
			vue.son:PlayEx(0.5, 95)
		elseif not dedans and vue.son then
			vue.son:Stop()
			vue.son = nil
		end
		if not dedans or not vue then return end
		local n = courant(e)
		local t = CurTime() - feu(e, n)
		if t < 1 and une_fois("feu" .. n) then jouer("ambient/fire/gascan_ignite1.wav", 80, 0.7) end
		if n == 3 and t > 11 and t < 13 and une_fois("ombre") then jouer("ambient/atmosphere/terrain_rumble1.wav", 60, 0.8) end
		if ((n == 2 and t > 22) or (n == 7 and t > 29)) and t < 34 and une_fois("cri" .. n) then jouer("ambient/creatures/town_zombie_call1.wav", 60, 0.6) end
		for i, x in ipairs(peintures.textes[n]) do
			if t >= x[1] and t < x[1] + 1 and une_fois(n .. "_" .. i) then dire(n, i) end
		end
	end)

	surface.CreateFont("iker_grotte_texte", { font = "Trajan Pro", size = math.floor(ScrH() * 0.034), weight = 400, extended = true })

	hook.Add("HUDPaint", "iker_grotte", function()
		if not vue or not IsValid(vue.e) or not IKER_GROTTE_ACTIVE then return end
		local n = courant(vue.e)
		if n == 0 then return end
		local t = CurTime() - feu(vue.e, n)
		local ligne
		for _, x in ipairs(peintures.textes[n]) do
			if t >= x[1] and t < x[1] + 7.8 then ligne = x end
		end
		local texte, alpha
		if ligne then
			texte, alpha = ligne[2], 255 * math.min(1, (t - ligne[1]) / 1.2, (ligne[1] + 7.8 - t) / 1.2)
		elseif n < 7 and t > peintures.duree[n] then
			texte, alpha = "Avance vers l'obscurité.", 120 * math.min(1, (t - peintures.duree[n]) / 2)
		end
		if texte then
			draw.SimpleTextOutlined(texte, "iker_grotte_texte", ScrW() / 2, ScrH() * 0.84, Color(235, 222, 200, alpha),
				TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, Color(0, 0, 0, alpha * 0.8))
		end
	end)

	hook.Add("PostDrawOpaqueRenderables", "iker_grotte", function(prof, ciel)
		if prof or ciel or not vue or not IsValid(vue.e) then return end
		dessiner()
	end)
	-- mesure : se tenir dans la grotte puis iker_grotte_bench ; résultat dans data/iker_grotte_bench.txt
	concommand.Add("iker_grotte_bench", function()
		local postes = { "rien", "peintures", "flammes" }
		cout.peindre, cout.total = 0, 0
		local i, durees, t0, avant, lignes = 1, {}, SysTime(), nil, {}
		local function couper(p)
			sans = p
		end
		couper(postes[1])
		hook.Add("PostRender", "iker_grotte_bench", function()
			local t = SysTime()
			if avant and t - t0 > 1 then durees[#durees + 1] = t - avant end
			avant = t
			if t - t0 < 6 then return end
			table.sort(durees)
			local somme = 0
			for _, d in ipairs(durees) do somme = somme + d end
			lignes[#lignes + 1] = string.format("coupé %-10s : %.0f fps, 1%% bas %.0f, pire %.1f ms, dedans %s, Lua %.0f Ko",
				postes[i], #durees / math.max(somme, 1e-6), 1 / math.max(durees[math.ceil(#durees * 0.99)] or 1, 1e-6),
				(durees[#durees] or 0) * 1000, tostring(IKER_GROTTE_ACTIVE), collectgarbage("count"))
			lignes[#lignes + 1] = string.format("   peinture : %.2f ms par image en moyenne, pire %.2f ; trace joueur : %.3f ms",
				cout.total * 1000 / math.max(1, somme > 0 and #durees or 1), cout.peindre * 1000, traces())
			cout.peindre, cout.total = 0, 0
			i, durees, t0, avant = i + 1, {}, t, nil
			if postes[i] then couper(postes[i]) return end
			couper(nil)
			hook.Remove("PostRender", "iker_grotte_bench")
			file.Write("iker_grotte_bench.txt", table.concat(lignes, string.char(10)))
			print("[iker_grotte] mesure écrite")
		end)
	end)
	hook.Add("PostDrawOpaqueRenderables", "iker_grotte_porche", function(prof, ciel)
		if prof or ciel or not vue or not vue.porche or IKER_GROTTE_ACTIVE or not IsValid(vue.e) then return end
		if IKER_BROUILLARD then IKER_BROUILLARD(true) end
		render.SetMaterial(IKER_MAT_ROCHE and IKER_MAT_ROCHE() or roche)
		vue.porche:Draw()
		if IKER_BROUILLARD then IKER_BROUILLARD(false) end
	end)
	hook.Add("ShutDown", "iker_grotte", function() abandonner() liberer() end)
end
