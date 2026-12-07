-- ESSAI : le choix d'Iker. Le sol s'ouvre devant Colmillo ; « Avancer » (le vide porte, ils repartent côte à côte)
-- ou « Reculer » (le vide se referme, Colmillo se couche et attend). Tout est visuel, chez le joueur.
local EM = IKER_EM
local S = EM.S
local RAYON, FOND, N = 230, 700, 56
local MAT = CreateMaterial("iker_em_vide_v1", "UnlitGeneric", { ["$basetexture"] = "vgui/white", ["$vertexcolor"] = "1" })
local NOIR, BORD, CLAIR = Color(3, 5, 14), Color(60, 165, 255), Color(205, 244, 255)
-- strates : serrées en haut (c'est ce qu'on voit en biais), aplats alternés puis nuit
local PAROI = { Color(74, 92, 150), Color(30, 42, 88), Color(52, 68, 124), Color(18, 26, 62), Color(32, 42, 88), Color(10, 15, 40), Color(5, 8, 24), Color(2, 3, 10) }
local C -- état de la scène en cours

local function melange(i) return (math.sin(i * 91.7) * 43758.5453) % 1 end

-- sol AFFICHÉ du build quand le repère est connu (les traces ne voient pas le relief dessiné)
local function sol(p)
	local o = EM.origine_essai
	if o then
		local x, z = EM.apercu(o, p)
		return Vector(p.x, p.y, EM.sol_fin(o, x, z))
	end
	local tr = util.TraceLine({ start = p + Vector(0, 0, 160), endpos = p - Vector(0, 0, 500), filter = { LocalPlayer(), C and C.loup } })
	return tr.Hit and tr.HitPos or p
end

local function triangles(couleur, v)
	if #v == 0 then return end
	mesh.Begin(MATERIAL_TRIANGLES, #v / 3)
	for _, p in ipairs(v) do
		mesh.Position(p)
		mesh.Color(couleur.r, couleur.g, couleur.b, 255)
		mesh.AdvanceVertex()
	end
	mesh.End()
end

local function deux_sens(v, a, b, c)
	v[#v + 1], v[#v + 2], v[#v + 3] = a, b, c
	v[#v + 1], v[#v + 2], v[#v + 3] = a, c, b
end

local function quad(v, a, b, c, d)
	deux_sens(v, a, b, c)
	deux_sens(v, a, c, d)
end

-- point du bord : angle i, fraction f du rayon courant ; bord dentelé, posé sur le sol affiché
local function point(i, f, haut)
	local a = i / N * math.pi * 2
	local r = C.r * f * (0.86 + 0.28 * melange(i % N))
	return sol(C.centre + Vector(math.cos(a) * r, math.sin(a) * r, 0)) + Vector(0, 0, haut)
end

local function mesurer()
	if C.mesure == C.r then return end
	C.mesure = C.r
	C.anneaux = {}
	for k, f in ipairs({ 0.2, 0.4, 0.6, 0.8, 1, 1.07, 1.16 }) do
		local a = {}
		for i = 0, N do a[i] = point(i, f, 9) end
		C.anneaux[k] = a
	end
end

local function dessiner_masque()
	local v = {}
	for i = 0, N - 1 do
		deux_sens(v, sol(C.centre) + Vector(0, 0, 9), C.anneaux[1][i], C.anneaux[1][i + 1])
		for k = 1, 4 do quad(v, C.anneaux[k][i], C.anneaux[k + 1][i], C.anneaux[k + 1][i + 1], C.anneaux[k][i + 1]) end
	end
	triangles(NOIR, v)
end

local function dessiner_puits()
	local bord = C.anneaux[5]
	local function a_la_profondeur(i, k)
		local u = (k / #PAROI) ^ 1.8
		local dent = k > 0 and k < #PAROI and melange(i % N + k * 7) or 0
		local p = LerpVector(u * 0.3 + dent * 0.07, bord[i % N], C.centre)
		return Vector(p.x, p.y, bord[i % N].z - FOND * u - dent * (8 + k * 5))
	end
	for k = 1, #PAROI do
		local v, ligne = {}, {}
		for i = 0, N - 1 do
			quad(v, a_la_profondeur(i, k - 1), a_la_profondeur(i + 1, k - 1), a_la_profondeur(i + 1, k), a_la_profondeur(i, k))
			if k > 1 then -- arête de strate, claire puis éteinte
				local ep = Vector(0, 0, math.max(1.5, 6 - k * 0.6) * (0.4 + melange(i + k * 13)))
				quad(ligne, a_la_profondeur(i, k - 1), a_la_profondeur(i + 1, k - 1),
					a_la_profondeur(i + 1, k - 1) - ep, a_la_profondeur(i, k - 1) - ep)
			end
		end
		triangles(PAROI[k], v)
		triangles(Color(math.max(8, 110 - k * 16), math.max(20, 200 - k * 25), math.max(45, 255 - k * 26)), ligne)
	end
	-- éclats de glace qui tombent sans fin dans le vide
	local eclats = {}
	for i = 1, 55 do
		local u = (CurTime() * (0.08 + melange(i) * 0.1) + melange(i + 31)) % 1
		local a, r = i * 2.4, C.r * 0.7 * math.sqrt(melange(i + 57)) * (1 - u * 0.4)
		local p = C.centre + Vector(math.cos(a) * r, math.sin(a) * r, -20 - u * 320)
		local t = (3 + melange(i + 3) * 5) * (1 - u)
		quad(eclats, p + Vector(0, 0, t * 2.4), p + Vector(t, 0, 0), p - Vector(0, 0, t * 2.4), p - Vector(t, 0, 0))
		quad(eclats, p + Vector(0, 0, t * 2.4), p + Vector(0, t, 0), p - Vector(0, 0, t * 2.4), p - Vector(0, t, 0))
	end
	triangles(CLAIR, eclats)
	local v = {}
	local milieu = C.centre - Vector(0, 0, FOND)
	for i = 0, N - 1 do deux_sens(v, milieu, a_la_profondeur(i, #PAROI), a_la_profondeur(i + 1, #PAROI)) end
	triangles(NOIR, v)
end

local function dessiner_levres()
	local clair, bleu, encre = {}, {}, {}
	local a, b, c = C.anneaux[5], C.anneaux[6], C.anneaux[7]
	for i = 0, N - 1 do
		local m0, m1 = LerpVector(0.45, a[i], b[i]), LerpVector(0.45, a[i + 1], b[i + 1])
		quad(clair, a[i], m0, m1, a[i + 1])
		quad(bleu, m0, b[i], b[i + 1], m1)
		local pointe = melange(i) > 0.7 and LerpVector(1 + melange(i + 3) * 2.2, b[i], c[i]) or c[i]
		quad(encre, b[i], pointe, c[i + 1], b[i + 1])
		if melange(i + 11) > 0.78 then -- fissure qui file hors du trou
			local dehors = (c[i] - C.centre) * (1.35 + melange(i + 5) * 0.4)
			local bout = sol(C.centre + Vector(dehors.x, dehors.y, 0)) + Vector(0, 0, 9)
			local travers = (bout - c[i]):GetNormalized():Cross(Vector(0, 0, 1)) * 5
			deux_sens(encre, c[i] - travers, bout, c[i] + travers)
			deux_sens(bleu, c[i] - travers * 0.4 + Vector(0, 0, 0.6), LerpVector(0.7, c[i], bout), c[i] + travers * 0.4 + Vector(0, 0, 0.6))
		end
	end
	triangles(CLAIR, clair)
	triangles(BORD, bleu)
	triangles(NOIR, encre)
end

-- ---------- le décor de pierre (cl_rochers) ----------
local R = include("iker_em/cl_rochers.lua")
local HAUT = Vector(0, 0, 1)

local function liberer_decor()
	for _, liste in ipairs({ C.dalles, C.parois, C.flottants, C.cristaux, C.plaques }) do
		for _, o in ipairs(liste or {}) do R.liberer(o.r) end
	end
end

-- axe : direction du « haut » du rocher
local function angle_de(axe, tour)
	local a = axe:Angle()
	a:RotateAroundAxis(a:Right(), -90)
	a:RotateAroundAxis(axe, tour)
	return a
end

local function sculpter(avant)
	C.dalles, C.parois, C.flottants, C.cristaux = {}, {}, {}, {}
	local face = math.atan2(avant.y, avant.x) -- côté du joueur : pierres basses, pour voir le vide
	local function autour(i, n, decal)
		local a = i / n * math.pi * 2 + (R.alea(i + decal) - 0.5) * 0.25
		local dehors = Vector(math.cos(a), math.sin(a), 0)
		local cote = math.Clamp((1 - dehors:Dot(avant)) * 0.75, 0.12, 1)
		return dehors, cote, a - face
	end
	for i = 1, 36 do -- dalles soulevées tout autour, penchées vers l'extérieur
		local dehors, cote = autour(i, 36, 3)
		local h = (30 + 80 * R.alea(i + 40) ^ 1.6) * cote + 10
		local bloc = i % 2 == 0 -- un sur deux : bloc massif comme les rochers du build, sinon éclat dressé
		local large = (bloc and 22 or 11) + (bloc and 18 or 12) * R.alea(i + 50)
		if bloc then h = h * 0.6 end
		local axe = (HAUT + dehors * (0.35 + 0.6 * R.alea(i + 60))):GetNormalized()
		local p = sol(C.centre + dehors * (RAYON * (1.02 + 0.14 * R.alea(i + 70))))
		C.dalles[#C.dalles + 1] = { r = R.rocher(i, Vector(large, large * 0.75, h), bloc and 0.1 or 0.55, R.PIERRE, (-dehors + Vector(0, 0, -0.35)):GetNormalized(), 2.4),
			p = p + HAUT * (h * 0.25), h = h, ang = angle_de(axe, R.alea(i + 80) * 360), retard = R.alea(i + 90) * 0.5 }
		if i % 3 == 0 then -- cristaux de givre au pied, comme les flammes des loups
			for k = -1, 1 do
				local l = (14 + 20 * R.alea(i * 5 + k)) * (0.5 + cote * 0.5)
				local ax = (HAUT + dehors * 0.2 + dehors:Cross(HAUT) * (k * 0.55)):GetNormalized()
				C.cristaux[#C.cristaux + 1] = { r = R.rocher(i * 11 + k, Vector(l * 0.22, l * 0.22, l), 0.8, R.GIVRE, nil, 1.6),
					p = p - dehors * 16 + dehors:Cross(HAUT) * (k * 9) + HAUT * (l * 0.45), h = l, ang = angle_de(ax, 0), retard = 0.35 }
			end
		end
	end
	for i = 1, 48 do -- éperons des parois, étagés dans le puits
		local a = i * 2.4
		local dehors = Vector(math.cos(a), math.sin(a), 0)
		local u = R.alea(i + 200)
		local prof = 30 + u * 360
		local l = 32 + 52 * R.alea(i + 210)
		local ax = (-dehors + HAUT * (0.5 + R.alea(i + 220))):GetNormalized()
		C.parois[#C.parois + 1] = { r = R.rocher(i + 300, Vector(l * 0.4, l * 0.36, l), 0.7, R.PIERRE, Vector(0, 0, -1), 2),
			p = C.centre + dehors * (RAYON * (0.9 - u * 0.3)) - HAUT * prof, ang = angle_de(ax, i * 40) }
	end
	for i = 1, 28 do -- roches qui flottent dans et au-dessus du vide
		local a, d = i * 2.4, RAYON * (0.35 + 0.75 * R.alea(i + 400))
		local t = 5 + 17 * R.alea(i + 410) ^ 2
		local z = i <= 15 and 20 + 90 * R.alea(i + 420) or -30 - 130 * R.alea(i + 420)
		local p = C.centre + Vector(math.cos(a) * d, math.sin(a) * d, z)
		C.flottants[#C.flottants + 1] = { r = R.rocher(i + 500, Vector(t, t * 0.85, t * 1.15), 0, R.PIERRE, -HAUT, 1.5), p = p, i = i }
	end
	for _, q in ipairs(C.plaques) do -- les pas : pierres plates coiffées de givre
		q.r = R.rocher(q.graine, Vector(19, 16, 7), 0, { R.PIERRE[2], R.GIVRE[1], R.GIVRE[2], R.GIVRE[3] }, nil, 2.4)
	end
end

local function ouverture() return math.Clamp(C.r / RAYON, 0, 1) end

local function dessiner_parois()
	render.SetMaterial(R.mat)
	for _, o in ipairs(C.parois) do R.poser(o.r, o.p, o.ang, ouverture()) end
end

local function dessiner_decor()
	local k = ouverture()
	render.SetMaterial(R.mat)
	for _, liste in ipairs({ C.dalles, C.cristaux }) do
		for _, o in ipairs(liste) do -- jaillissent avec dépassement, rentrent à la fermeture
			local v = math.Clamp((k - o.retard * 0.6) / 0.4, 0, 1)
			local jet = v * (1 + 0.45 * math.sin(v * math.pi))
			if v > 0 then R.poser(o.r, o.p - HAUT * (o.h * 1.1 * (1 - jet)), o.ang, 1) end
		end
	end
	local t = CurTime()
	for _, o in ipairs(C.flottants) do
		R.poser(o.r, o.p + HAUT * (math.sin(t * 0.9 + o.i * 1.7) * 7), Angle(o.i * 33 + t * 9, o.i * 71 + t * 13, o.i * 17), k)
	end
	for i, q in ipairs(C.plaques) do
		if q.vue then
			local v = math.min(1, (t - q.vue) / 0.4)
			R.poser(q.r, q.p - HAUT * (10 + 60 * (1 - v) ^ 2), Angle(0, i * 47, 0), 0.4 + 0.6 * v)
		end
	end
end

local function dessiner()
	if not C or C.r < 3 then return end
	mesurer()
	render.SetMaterial(MAT)
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(2)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.OverrideColorWriteEnable(true, false)
	render.OverrideDepthEnable(true, false)
	dessiner_masque()
	render.OverrideDepthEnable(false, false)
	render.OverrideColorWriteEnable(false, false)
	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)
	render.ClearBuffersObeyStencil(3, 5, 14, 255, true)
	render.SetMaterial(MAT)
	dessiner_puits()
	dessiner_parois()
	render.SetStencilEnable(false)
	render.SetMaterial(MAT)
	dessiner_levres()
	dessiner_decor()
end

local function dire(texte, duree, voix)
	C.replique, C.dite, C.jusqu = texte, CurTime(), CurTime() + duree
	if voix then EM.voix(voix) end
end

net.Receive("iker_em_suite", function()
	if not C or not C.demande or C.repondu then return end
	C.repondu, C.replique = true, nil
	C.t0 = CurTime() - 7
end)

local function oter_boutons()
	if IsValid(C and C.boutons) then
		C.boutons:Remove()
		gui.EnableScreenClicker(false)
	end
end

local function choisir(quoi)
	if not C or C.choix then return end
	oter_boutons()
	C.choix, C.t0 = quoi, CurTime()
	if not EM.spectateur() then
		net.Start("iker_em_choix")
		net.WriteBool(quoi == "avancer")
		net.SendToServer()
	end
	if quoi == "avancer" then
		dire("Cesse de ruser. Tu n’as jamais chassé seul.", 7, "c7_6")
	else
		dire("Je t’attendrai encore.", 7, "n_3")
	end
end

-- les deux chemins : Colmillo dit où chacun mène, et son bouton paraît avec sa phrase
local CHEMINS = {
	{ "avancer", "Avancer", "Marcher avec lui, au-dessus du vide", "Avance, et nous chasserons ensemble. Le vide te portera.", "n_4", 10 },
	{ "reculer", "Reculer", "Rester seul. Le vide se referme", "Recule, et garde ta ruse. Mais tu resteras seul.", "n_5", 16 },
}

local function bouton(P, i, c)
	local b = vgui.Create("DButton", P)
	b:SetText("")
	b:SetSize(ScrW() * 0.26, ScrH() * 0.085)
	b:SetPos((i - 1) * ScrW() * 0.30, 0)
	b.Paint = function(me, w, h)
		surface.SetDrawColor(9, 8, 7, 235)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(me:IsHovered() and Color(230, 217, 184) or Color(109, 96, 70))
		surface.DrawOutlinedRect(0, 0, w, h, 1)
		surface.DrawOutlinedRect(4, 4, w - 8, h - 8, 1)
		draw.SimpleText(c[2], "iker_em_voix", w / 2, h * 0.34, Color(235, 222, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(c[3], "iker_em_petit", w / 2, h * 0.7, Color(176, 165, 140), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	b.DoClick = function() choisir(c[1]) end
	b:SetAlpha(0)
	b:AlphaTo(255, 1)
end

local function guider(t)
	for i, c in ipairs(CHEMINS) do
		if t > c[6] and not C.montres[i] then
			C.montres[i] = true
			if not C.boutons and not EM.spectateur() then
				C.boutons = vgui.Create("DPanel")
				C.boutons:SetPaintBackground(false)
				C.boutons:SetSize(ScrW() * 0.56, ScrH() * 0.085)
				C.boutons:SetPos(ScrW() * 0.22, ScrH() * 0.62)
				gui.EnableScreenClicker(true)
			end
			if C.boutons then bouton(C.boutons, i, c) end
			dire(c[4], 6, c[5])
		end
	end
end

local function pose(nom, cycle, allure)
	local n = C.loup:LookupSequence(nom)
	if C.loup:GetSequence() ~= n then C.loup:ResetSequence(n) end
	C.loup:SetPoseParameter("allure", allure or 0)
	C.loup:SetCycle(cycle)
end

-- Colmillo marche au côté droit du joueur ; il ne tourne qu'en marchant
local function accompagner(dt)
	local ply = EM.sujet()
	local cible = ply:GetPos() + Angle(0, ply:EyeAngles().y, 0):Right() * 210
	local d = cible - C.loup:GetPos()
	d.z = 0
	local dist = d:Length()
	if dist < 90 then C.marche = false elseif dist > 140 then C.marche = true end
	if not C.marche then return pose("repos", (CurTime() * 0.25) % 1) end
	local v = math.Clamp(dist * 0.8, 60, 200)
	C.yaw.y = math.ApproachAngle(C.yaw.y, d:Angle().y, 100 * dt)
	C.loup:SetAngles(C.yaw)
	C.loup:SetPos(sol(C.loup:GetPos() + C.yaw:Forward() * v * dt))
	C.ph = (C.ph + v * dt / (S.foulee(v / 3.1) * 3.1)) % 1
	pose("allure", C.ph, 1)
end

-- la réplique du chemin dite, le trou noir s'ouvre et avale tout
local function trou_noir(depuis)
	if C.avale or CurTime() - depuis < 8 then return end
	C.avale = true
	if not EM.spectateur() then
		net.Start("iker_em_trou")
		net.SendToServer()
	end
	EM.frere_lancer()
end

local function penser()
	if not C or not IsValid(C.loup) then return EM.choix_oter() end
	local t, dt = CurTime() - C.t0, FrameTime()
	if C.replique and CurTime() > C.jusqu then C.replique = nil end
	if not C.choix then
		pose("repos", (CurTime() * 0.25) % 1)
		if t > 3 and not C.parle then
			C.parle = true
			dire("Tu m’as cherché dans les autres. J’étais là, contre toi.", 6, "c7_5")
		end
		if t > 7 and not C.repondu then -- sa dernière question : le maître de jeu décide quand le trou s'ouvre
			if not C.demande then
				C.demande = true
				dire("Tu sais, maintenant. Pourquoi es-tu revenu ?", 36000, "q_5")
			end
			pose("repos", (CurTime() * 0.25) % 1)
		elseif t > 7 then
			C.sans_aura()
			C.r = RAYON * math.min(1, (t - 7) / 1.8)
			guider(t)
		else
			pose("repos", (CurTime() * 0.25) % 1)
		end
	elseif C.choix == "avancer" then
		for _, q in ipairs(C.plaques) do
			if not q.vue and EM.sujet():GetPos():DistToSqr(q.p) < 95 * 95 then q.vue = CurTime() end
		end
		if not C.ensemble and (EM.sujet():GetPos():Distance(C.loup:GetPos()) < 260 or t > 40) then
			C.ensemble = CurTime()
			dire("Caza, Colmillo.", 6, "c7_7")
		end
		if C.ensemble then
			C.r = RAYON * math.max(0, 1 - (CurTime() - C.ensemble) / 2)
			if C.r < 3 then for _, q in ipairs(C.plaques) do q.vue = nil end end
			accompagner(dt)
			trou_noir(C.ensemble)
		else
			pose("repos", (CurTime() * 0.25) % 1)
		end
	else -- reculer
		trou_noir(C.t0)
		C.r = RAYON * math.max(0, 1 - t / 2)
		if t < 1 then
			pose("repos", (CurTime() * 0.25) % 1)
		elseif t < 2.6 then
			pose("coucher", math.min(1, (t - 1) / 1.6))
		else
			pose("couche", (CurTime() * 0.25) % 1)
		end
	end
end

function EM.choix_oter()
	oter_boutons()
	if C then liberer_decor() end
	hook.Remove("Think", "iker_em_choix")
	hook.Remove("PostDrawTranslucentRenderables", "iker_em_choix")
	hook.Remove("HUDPaint", "iker_em_choix")
	C = nil
end

-- loup arrivé en « fin », regardant « yaw » ; sans_aura() éteint son aura quand le sol s'ouvre
function EM.choix_lancer(loup, fin, yaw, sans_aura)
	EM.choix_oter()
	C = { loup = loup, yaw = Angle(0, yaw.y, 0), sans_aura = sans_aura, t0 = CurTime(), r = 0, ph = 0, plaques = {}, montres = {} }
	local avant = yaw:Forward()
	C.centre = sol(fin + avant * 430)
	for k = 0, 9 do
		local p = sol(C.centre + avant * (RAYON * 0.9 - k * 46) + yaw:Right() * (k % 2 == 0 and 17 or -17))
		C.plaques[#C.plaques + 1] = { p = p + Vector(0, 0, 13), graine = 600 + k }
	end
	sculpter(avant)
	hook.Add("Think", "iker_em_choix", penser)
	hook.Add("PostDrawTranslucentRenderables", "iker_em_choix", function(profondeur, ciel)
		if not profondeur and not ciel then dessiner() end
	end)
	hook.Add("HUDPaint", "iker_em_choix", function()
		if C and C.replique then
			EM.replique(C.replique, 255 * math.Clamp(math.min(CurTime() - C.dite, C.jusqu - CurTime()) / 1.2, 0, 1))
		end
	end)
end

net.Receive("iker_em_choix_test", function() choisir(net.ReadBool() and "avancer" or "reculer") end)
