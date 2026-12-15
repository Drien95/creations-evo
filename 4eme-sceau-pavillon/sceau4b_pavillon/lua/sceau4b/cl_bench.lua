-- Banc de mesure GLOBALE (15/12) : le vrai temps d'image (CPU + GPU + moteur), pas le temps Lua de sceau4b_perf.
--   sceau4b_bench [secondes]   scène posée, joueur IMMOBILE : mesure ~3 s par configuration (tout activé, chaque module coupé seul,
--                              décor seul, tout coupé), tableau trié par « ms gagnées en coupant le module ».
--                              Console + data/sceau4b_bench.txt. L'état d'origine est remis à la fin (ou à sceau4b_bench stop).
--   sceau4b_pics [secondes]    pendant que TU joues (60 s par défaut) : journal horodaté des à-coups (image > 1,5 x la moyenne
--                              glissante) avec ce qui s'est passé juste avant (GC, reconstruction, net, son, matériau).
--                              Console + data/sceau4b_pics.txt.
--   sceau4b_phys               entités physiques de la scène (actives / endormies).
-- Les coupures passent par SCEAU4B.coupe (flags) et les convars habituelles (sceau4b_isoler). Rien ne tourne hors commande.
local C = SCEAU4B.coupe
local DUREE, CHAUFFE, ATTENTE = 3, 0.7, 5

-- (nom affiché, convars à mettre à 0, flag de SCEAU4B.coupe)
local MODULES = {
	{ "ciel", cv = "sceau4b_ciel" },
	{ "eau (miroir+voile+ondes)", cv = "sceau4b_eau" },
	{ "miroir de l'eau (décor redessiné)", flag = "miroir" },
	{ "ondes et vagues", cv = "sceau4b_ondes" },
	{ "ambiance", cv = "sceau4b_ambiance" },
	{ "vent", cv = "sceau4b_vent" },
	{ "lanternes (dessin)", flag = "lanternes" },
	{ "filaments", cv = "sceau4b_filaments" },
	{ "bassin (arcs)", cv = "sceau4b_bassin_arcs" },
	{ "contour", cv = "sceau4b_contour", seulSiActif = true },
	{ "anneaux", flag = "anneaux" },
	{ "dlights", flag = "dlights" },
	{ "décor près des lanternes", flag = "clusters" },
	{ "décor lointain", flag = "libres" },
	{ "sons", cv = "sceau4b_sons" },
}

local B                      -- état du banc
local sauv = {}              -- valeurs d'origine
local orig = {}              -- fonctions enveloppées par les sondes

-- ------------------------------------------------------------------------------------------------ sondes (net, son, matériau)
local function poserSondes()
	if orig.net then return end
	orig.net, orig.play, orig.cree, orig.mat = net.Incoming, sound.Play, CreateSound, Material
	local vus = {}
	net.Incoming = function(len, client)
		local nom = util.NetworkIDToString(net.ReadHeader())
		if not nom then return end
		SCEAU4B.evt(string.format("net %s (%d bits)", nom, len))
		local f = net.Receivers[nom:lower()]
		if f then f(len - 16, client) end
	end
	sound.Play = function(n, ...) SCEAU4B.evt("sound.Play " .. tostring(n)) return orig.play(n, ...) end
	CreateSound = function(e, n, ...) SCEAU4B.evt("CreateSound " .. tostring(n)) return orig.cree(e, n, ...) end
	Material = function(n, ...)
		if not vus[n] then vus[n] = true SCEAU4B.evt("matériau chargé " .. tostring(n)) end
		return orig.mat(n, ...)
	end
end
local function retirerSondes()
	if not orig.net then return end
	net.Incoming, sound.Play, CreateSound, Material = orig.net, orig.play, orig.cree, orig.mat
	orig = {}
end

-- ------------------------------------------------------------------------------------------------ journal des pics
local ema, koPrec, tPrec, pics = nil, 0, 0, {}
local function classer(p)
	if p.gc then return "ramasse-miettes" end
	for _, e in ipairs(p.evts) do
		if e:find("reconstruction", 1, true) then return "reconstruction" end
	end
	for _, e in ipairs(p.evts) do
		if e:find("son", 1, true) or e:find("Sound", 1, true) then return "son" end
	end
	for _, e in ipairs(p.evts) do
		if e:find("matériau", 1, true) then return "matériau" end
	end
	for _, e in ipairs(p.evts) do
		if e:find("net ", 1, true) then return "net" end
	end
	return "inconnu (moteur/GPU/autre addon)"
end

local function noterPic(dt, t, tref, ctx)
	ema = ema and (ema * 0.95 + dt * 0.05) or dt
	local ko = collectgarbage("count")
	local gc = ko < koPrec - 200
	local dko = ko - koPrec
	koPrec = ko
	if dt > 1.5 * ema and dt - ema > 0.002 then
		local evts = {}
		for _, e in ipairs(SCEAU4B.evtListe) do
			if e.t >= tPrec - 0.001 and e.t <= t then evts[#evts + 1] = e.txt end
		end
		local lp = LocalPlayer()
		pics[#pics + 1] = { t = t - tref, dt = dt, ctx = ctx, gc = gc, dko = dko, evts = evts,
			vit = IsValid(lp) and lp:GetVelocity():Length() or 0, ent = #ents.GetAll(),
			etat = SCEAU4B.picEtat or "?", p150 = SCEAU4B.picP150 or -1, p300 = SCEAU4B.picP300 or -1 }
		return true
	end
end

local function ecrirePics(titre, tampon, moy)
	table.sort(tampon, function(a, b) return a.dt > b.dt end)
	local causes, lignes = {}, { titre }
	for _, p in ipairs(tampon) do
		local c = classer(p)
		causes[c] = (causes[c] or 0) + 1
	end
	local liste = {}
	for c, n in pairs(causes) do liste[#liste + 1] = { c, n } end
	table.sort(liste, function(a, b) return a[2] > b[2] end)
	lignes[#lignes + 1] = string.format("%d pics (image > 1,5 x la moyenne glissante et > +2 ms), moyenne %.2f ms ; causes :", #tampon, moy * 1000)
	for _, x in ipairs(liste) do lignes[#lignes + 1] = string.format("  %-34s %d", x[1], x[2]) end
	lignes[#lignes + 1] = "20 PLUS GROS PICS (t en s, image en ms, contexte, GC si la mémoire Lua a chuté, vitesse du joueur, événements juste avant) :"
	for k = 1, math.min(20, #tampon) do
		local p = tampon[k]
		lignes[#lignes + 1] = string.format("  %2d. t=%6.2f  %5.1f ms  [%s]  %s  vitesse %.0f  %s coques<150u:%d <300u:%d  événements : %s", k, p.t, p.dt * 1000, p.ctx or "-",
			p.gc and string.format("GC (%+.0f Ko)", p.dko) or string.format("Lua %+.0f Ko", p.dko), p.vit, p.etat or "?", p.p150 or -1, p.p300 or -1,
			#p.evts > 0 and table.concat(p.evts, " | ") or "aucun -> moteur/GPU/autre addon")
	end
	return table.concat(lignes, "\n") .. "\n"
end

-- ------------------------------------------------------------------------------------------------ statistiques d'une série d'images
local function stats(dts, duree)
	local n, somme = #dts, 0
	for i = 1, n do somme = somme + dts[i] end
	local moy = somme / math.max(n, 1)
	local s = {}
	for i = 1, n do s[i] = dts[i] end
	table.sort(s)
	local function pct(p) return s[math.max(1, math.min(n, math.ceil(p * n)))] or 0 end
	local var, hautes = 0, 0
	for i = 1, n do
		var = var + (dts[i] - moy) ^ 2
		if dts[i] > 1.5 * moy then hautes = hautes + 1 end
	end
	return { n = n, moy = moy * 1000, p95 = pct(0.95) * 1000, p99 = pct(0.99) * 1000, pire = (s[n] or 0) * 1000,
		sd = math.sqrt(var / math.max(n, 1)) * 1000, hautes = hautes / math.max(duree, 1e-3), ips = n / math.max(duree, 1e-3) }
end

-- ------------------------------------------------------------------------------------------------ coupures
local function enregistrerEtat()
	sauv = { flags = {}, cv = {}, fps = GetConVar("fps_max") and GetConVar("fps_max"):GetString() or nil }
	for k, v in pairs(C) do sauv.flags[k] = v end
	for _, m in ipairs(MODULES) do
		if m.cv then
			local c = GetConVar(m.cv)
			sauv.cv[m.cv] = c and c:GetInt() or 1
		end
	end
end

local function appliquer(coupes)            -- coupes[nom de module] = true : module coupé ; le reste revient à l'état d'origine
	for _, m in ipairs(MODULES) do
		local off = coupes[m[1]]
		if m.cv then
			local c = GetConVar(m.cv)
			if c then c:SetInt(off and 0 or sauv.cv[m.cv]) end
		else
			C[m.flag] = off or sauv.flags[m.flag]
		end
	end
end

local function restaurer()
	if sauv.cv then
		for nom, v in pairs(sauv.cv) do
			local c = GetConVar(nom)
			if c then c:SetInt(v) end
		end
		for _, m in ipairs(MODULES) do if m.flag then C[m.flag] = sauv.flags[m.flag] end end
	end
	if sauv.fps then RunConsoleCommand("fps_max", sauv.fps) end
	sauv = {}
end

local function toutSauf(garde)
	local t = {}
	for _, m in ipairs(MODULES) do
		if not (garde and garde[m[1]]) then t[m[1]] = true end
	end
	return t
end

local function construireFile()
	local q = { { nom = "A  tout activé (référence)", off = {}, ref = true } }
	for _, m in ipairs(MODULES) do
		local actif = true
		if m.seulSiActif then local c = GetConVar(m.cv) actif = c and c:GetBool() end
		if actif then q[#q + 1] = { nom = "B  sans " .. m[1], off = { [m[1]] = true }, module = true } end
	end
	q[#q + 1] = { nom = "C  tout coupé SAUF le décor", off = toutSauf({ ["décor près des lanternes"] = true, ["décor lointain"] = true }) }
	q[#q + 1] = { nom = "D  tout coupé (monde nu)", off = toutSauf() }
	q[#q + 1] = { nom = "A' tout activé (contrôle de dérive)", off = {}, ref = true }
	return q
end

-- ------------------------------------------------------------------------------------------------ rapport
local function pad(s, n) return s .. string.rep(" ", math.max(0, n - #s)) end

local function rapport()
	local res = B.res
	local refs, sA = {}, 0
	for _, r in ipairs(res) do if r.cfg.ref then refs[#refs + 1] = r sA = sA + r.s.moy end end
	local A = sA / math.max(#refs, 1)
	local bruit = #refs >= 2 and math.abs(refs[1].s.moy - refs[#refs].s.moy) or 0
	local lignes = {}
	local function L(s) lignes[#lignes + 1] = s end
	local nmat, nmesh, ntri = SCEAU4B.decorInfo and SCEAU4B.decorInfo() or 0, 0, 0
	if SCEAU4B.decorInfo then nmat, nmesh, ntri = SCEAU4B.decorInfo() end
	local voix, boucles = 0, 0
	if SCEAU4B.sonsInfo then voix, boucles = SCEAU4B.sonsInfo() end
	local vs = GetConVar("mat_vsync")
	L(string.format("sceau4b_bench : %d configurations x %.1f s, qualité %d, %dx%d", #res, B.duree, SCEAU4B.P.id, ScrW(), ScrH()))
	L(string.format("référence A = %.2f ms/image (%.0f i/s) ; BRUIT de mesure (écart entre les deux A) = %.2f ms : un gain sous cette valeur n'est pas fiable", A, 1000 / A, bruit))
	L(string.format("fps_max d'origine %s (mis à 0 pendant le banc), mat_vsync %s%s", tostring(B.fps0), vs and vs:GetString() or "?",
		(vs and vs:GetBool()) and "  <- VSYNC ACTIF : l'image est calée sur l'écran, les ms sont arrondies à 1/Hz ; coupe mat_vsync pour un banc fiable" or ""))
	L(string.format("décor : %d triangles fusionnés au total en %d maillages, %d matériaux ; sons : %d voix de boucle sur %d boucles actives", ntri, nmesh, nmat, voix, boucles))
	L("")
	L(pad("configuration", 44) .. "  ms/im    p95    p99   pire  ecart-t  >1,5x/s   i/s   GAIN ms  draws  tris(k)  miroir(k) sprites dlights  bougé")
	local tri = {}
	for _, r in ipairs(res) do
		if r.cfg.module then tri[#tri + 1] = r end
	end
	table.sort(tri, function(a, b) return (A - a.s.moy) > (A - b.s.moy) end)
	local function ligne(r, gain)
		local s = r.s
		L(string.format("%s %6.2f %6.2f %6.2f %6.1f %7.2f %8.1f %6.0f %9s %6.0f %8.0f %9.0f %7.0f %7.1f  %s", pad(r.cfg.nom, 44), s.moy, s.p95, s.p99, s.pire,
			s.sd, s.hautes, s.ips, gain and string.format("%+.2f", gain) or "-", r.nm, r.nt / 1000, r.ntm / 1000, r.ns, r.nd, r.bouge and "OUI" or "non"))
	end
	for _, r in ipairs(res) do if r.cfg.ref then ligne(r) end end
	L(string.rep("-", 150))
	L("TRIÉ PAR GAIN (ms gagnées par image en coupant le module seul ; coût GLOBAL réel, GPU compris) :")
	for _, r in ipairs(tri) do ligne(r, A - r.s.moy) end
	L(string.rep("-", 150))
	for _, r in ipairs(res) do
		if not r.cfg.ref and not r.cfg.module then ligne(r, A - r.s.moy) end
	end
	L("")
	L("LECTURE : GAIN = coût du module (ms par image) ; 'C' = ce que coûte le décor seul ; 'D' = plancher du moteur (monde nu, jeu + autres addons).")
	L("            ecart-t = écart-type du temps d'image (la régularité) ; >1,5x/s = images plus longues que 1,5 x la moyenne, par seconde (micro-saccades).")
	L("            draws/tris/sprites/dlights : par image ; tris = triangles du décor fusionné (miroir compris), miroir = la part dessinée dans le reflet.")
	local txt = table.concat(lignes, "\n") .. "\n"
	if #pics > 0 then
		txt = txt .. "\n" .. ecrirePics("JOURNAL DES PICS PENDANT LE BANC", pics, A / 1000)
	end
	return txt
end

-- ------------------------------------------------------------------------------------------------ boucle d'images
local function finir(raison)
	hook.Remove("PostRender", "sceau4b_bench")
	retirerSondes()
	restaurer()
	local ok, txt = pcall(rapport)
	if not ok then txt = "rapport impossible : " .. tostring(txt) end
	if raison then txt = "(" .. raison .. ")\n" .. txt end
	file.Write("sceau4b_bench.txt", txt)
	print("[sceau4b]\n" .. txt)
	print("[sceau4b] écrit dans garrysmod/data/sceau4b_bench.txt ; état d'origine remis. Colle le tableau à Claude.")
	B = nil
end

local function ouvrirConfig(cfg)
	appliquer(cfg.off)
	B.cfg, B.phase, B.tFin = cfg, "chauffe", SysTime() + CHAUFFE
end

local function etapeBench()
	local t = SysTime()
	if FrameNumber() == B.image then return end
	B.image = FrameNumber()
	local dt = t - (B.tPrec or t)
	B.tPrec = t
	if B.phase == "attente" then
		if t >= B.tDebut then B.phase = "suite" end
		return
	end
	if B.phase == "suite" then
		B.i = B.i + 1
		local cfg = B.file[B.i]
		if not cfg then return finir() end
		return ouvrirConfig(cfg)
	end
	if B.phase == "chauffe" then
		if t >= B.tFin then
			B.phase, B.tFin, B.dts = "mesure", t + B.duree, {}
			B.nm0, B.nt0, B.ntm0, B.ns0, B.nd0 = SCEAU4B.nm, SCEAU4B.nt, SCEAU4B.ntm, SCEAU4B.ns, SCEAU4B.nd
			B.pos0, B.ang0, B.tDeb = EyePos(), EyeAngles(), t
		end
		return
	end
	B.dts[#B.dts + 1] = dt
	noterPic(dt, t, B.t00, B.cfg.nom)
	tPrec = t
	if t < B.tFin then return end
	local n = math.max(#B.dts, 1)
	local lp = EyeAngles()
	B.res[#B.res + 1] = { cfg = B.cfg, s = stats(B.dts, t - B.tDeb), nm = (SCEAU4B.nm - B.nm0) / n, nt = (SCEAU4B.nt - B.nt0) / n,
		ntm = (SCEAU4B.ntm - B.ntm0) / n, ns = (SCEAU4B.ns - B.ns0) / n, nd = (SCEAU4B.nd - B.nd0) / n,
		bouge = EyePos():Distance(B.pos0) > 4 or math.abs(math.AngleDifference(lp.y, B.ang0.y)) > 2 or math.abs(math.AngleDifference(lp.p, B.ang0.p)) > 2 }
	print(string.format("[sceau4b] bench %d/%d  %-44s %.2f ms", B.i, #B.file, B.cfg.nom, B.res[#B.res].s.moy))
	B.phase = "suite"
end

concommand.Add("sceau4b_bench", function(_, _, args)
	if args[1] == "stop" then
		if B then finir("interrompu") else print("[sceau4b] aucun banc en cours") end
		return
	end
	if B or P2 then return print("[sceau4b] une mesure est déjà en cours (sceau4b_bench stop)") end
	local e = SCEAU4B.etat
	if not (e and e.pose) then return print("[sceau4b] la scène n'est pas posée (sceau4b_poser ici)") end
	local duree = math.Clamp(tonumber(args[1]) or DUREE, 1, 10)
	enregistrerEtat()
	pics, ema, koPrec = {}, nil, collectgarbage("count")
	local fps0 = sauv.fps
	RunConsoleCommand("fps_max", "0")
	B = { duree = duree, file = construireFile(), i = 0, res = {}, phase = "attente", tDebut = SysTime() + ATTENTE, t00 = SysTime(), fps0 = fps0 }
	poserSondes()
	hook.Add("PostRender", "sceau4b_bench", etapeBench)
	print(string.format("[sceau4b] sceau4b_bench : %d configurations x %.1f s (~%.0f s). FERME LA CONSOLE, reste IMMOBILE, ne touche à rien. Début dans %d s.",
		#B.file, duree, #B.file * (duree + CHAUFFE) + ATTENTE, ATTENTE))
end)

-- ------------------------------------------------------------------------------------------------ sceau4b_pics : à-coups pendant le jeu
local P2
-- état du joueur et coques de collision proches (10 Hz : la grille est lue, rien n'est alloué sauf le comptage)
local function majEtat(t)
	local lp = LocalPlayer()
	if not IsValid(lp) or (SCEAU4B.picT or 0) > t - 0.1 then return end
	SCEAU4B.picT = t
	SCEAU4B.picEtat = lp:GetMoveType() == MOVETYPE_NOCLIP and "noclip" or (lp:OnGround() and "sol" or "air")
	local p = lp:GetPos()
	SCEAU4B.picP150 = SCEAU4B.coquesPres(p, 150)
	SCEAU4B.picP300 = SCEAU4B.coquesPres(p, 300)
end

local function tableEtats(agg, moy)
	local L = { "PAR ÉTAT DU JOUEUR (au sol / en l'air / noclip) : images, temps d'image moyen, pics, pics > 40 ms, part des images" }
	local total = 0
	for _, a in pairs(agg) do total = total + a.n end
	for _, k in ipairs({ "sol", "air", "noclip", "?" }) do
		local a = agg[k]
		if a then
			L[#L + 1] = string.format("  %-7s %5d images (%2.0f %%)  moy %6.2f ms  pics %3d (%.1f/s)  > 40 ms : %d", k, a.n, a.n / total * 100, a.somme / a.n * 1000, a.pics, a.pics / math.max(a.somme, 0.001), a.gros)
		end
	end
	L[#L + 1] = "PAR NOMBRE DE COQUES À MOINS DE 300 u : images, moyenne, pics par seconde de jeu dans la tranche"
	for _, k in ipairs({ "0-9", "10-29", "30-79", "80+" }) do
		local a = agg["c" .. k]
		if a then L[#L + 1] = string.format("  %-7s %5d images  moy %6.2f ms  pics %3d (%.1f/s)  > 40 ms : %d", k, a.n, a.somme / a.n * 1000, a.pics, a.pics / math.max(a.somme, 0.001), a.gros) end
	end
	-- verdict : à pied (sol + air) contre noclip, et par tranche de coques proches
	local function fus(...)
		local r = { n = 0, somme = 0, pics = 0, gros = 0 }
		for _, k in ipairs({ ... }) do
			local a = agg[k]
			if a then r.n, r.somme, r.pics, r.gros = r.n + a.n, r.somme + a.somme, r.pics + a.pics, r.gros + a.gros end
		end
		return r
	end
	local function ps(a) return a.n > 0 and string.format("%.1f pics/s, %d > 40 ms (%d images, moy %.2f ms)", a.pics / math.max(a.somme, 0.001), a.gros, a.n, a.somme / a.n * 1000) or "aucune image" end
	local pied, nc = fus("sol", "air"), fus("noclip")
	local tr = {}
	for _, k in ipairs({ "0-9", "10-29", "30-79", "80+" }) do
		local a = agg["c" .. k]
		if a then tr[#tr + 1] = string.format("%s coques proches : %.1f/s", k, a.pics / math.max(a.somme, 0.001)) end
	end
	local cible = pied.n > 0 and pied.pics / math.max(pied.somme, 0.001) < 1.5 and pied.gros == 0
	L[#L + 1] = string.format("VERDICT : À PIED %s ; NOCLIP %s ; par tranche : %s ; cible (à pied < 1,5 pic/s et 0 pic > 40 ms) : %s",
		ps(pied), ps(nc), #tr > 0 and table.concat(tr, " ; ") or "-", pied.n == 0 and "pas de marche à pied dans cette mesure" or (cible and "ATTEINTE" or "NON atteinte"))
	if SCEAU4B.coquesDiag then L[#L + 1] = SCEAU4B.coquesDiag() end
	return table.concat(L, "\n") .. "\n"
end

local function ajouter(agg, k, dt, pic)
	local a = agg[k]
	if not a then a = { n = 0, somme = 0, pics = 0, gros = 0 } agg[k] = a end
	a.n, a.somme = a.n + 1, a.somme + dt
	if pic then a.pics = a.pics + 1 end
	if dt > 0.04 then a.gros = a.gros + 1 end
end

local function tranche(n) return n < 10 and "c0-9" or n < 30 and "c10-29" or n < 80 and "c30-79" or "c80+" end

-- sceau4b_pics [s] [parcours] [noclip] : « parcours » = la marche est automatique (même circuit, même vitesse d'une mesure à l'autre) ;
-- « noclip » = rappel de l'étiquette dans le fichier. Test de contrôle : une mesure à pied, une en noclip (le tableau « par état » tranche).
concommand.Add("sceau4b_pics", function(_, _, args)
	if P2 or B then return print("[sceau4b] une mesure est déjà en cours") end
	local duree, parcours, noclip = 60, false, false
	local coupes = {}                 -- coupe=ambiance,eau : modules coupés pendant la mesure (chasse au fond de pics), remis à la fin
	for _, a in ipairs(args) do
		if a == "parcours" then parcours = true elseif a == "noclip" then noclip = true elseif tonumber(a) then duree = tonumber(a)
		elseif string.sub(a, 1, 6) == "coupe=" then
			for mot in string.gmatch(string.sub(a, 7), "[^,]+") do
				for _, m in ipairs(MODULES) do
					if string.find(m[1], mot, 1, true) then coupes[m[1]] = true end
				end
			end
		end
	end
	duree = math.Clamp(duree, 5, 300)
	local noms = {}
	for n in pairs(coupes) do noms[#noms + 1] = n end
	if #noms > 0 then
		enregistrerEtat()
		appliquer(coupes)
		print("[sceau4b] sceau4b_pics : modules COUPÉS pendant la mesure : " .. table.concat(noms, ", "))
	end
	pics, ema, koPrec, tPrec = {}, nil, collectgarbage("count"), SysTime()
	P2 = { fin = SysTime() + duree, t00 = SysTime(), dts = {}, tPrec = SysTime(), agg = {} }
	SCEAU4B.picT, SCEAU4B.picEtat, SCEAU4B.picP150, SCEAU4B.picP300 = 0, nil, nil, nil
	SCEAU4B.coquesPres(LocalPlayer():GetPos(), 1)       -- construit la grille avant la mesure (sinon un faux pic à t = 0)
	SCEAU4B.mvRaz()
	SCEAU4B.mesureMv = true
	RunConsoleCommand("sceau4b_mouv_sv", "1")
	poserSondes()
	if parcours then
		local yaw = LocalPlayer():EyeAngles().y
		hook.Add("CreateMove", "sceau4b_pics_parcours", function(cmd)
			yaw = yaw + 20 * FrameTime()                  -- 20 degrés par seconde : un tour en 18 s
			cmd:SetViewAngles(Angle(0, yaw, 0))
			cmd:SetForwardMove(10000)                     -- plafonné par le moteur à la vitesse de marche
			cmd:SetSideMove(0)
		end)
	end
	print(string.format("[sceau4b] sceau4b_pics : %d s%s. %s Le journal des à-coups s'affiche à la fin.", duree, noclip and " (mesure NOCLIP)" or "",
		parcours and "MARCHE AUTOMATIQUE (ne touche à rien, pas de saut) : si tu touches une paroi, la mesure reste valable." or "JOUE normalement (bouge, tourne, vise l'eau)."))
	hook.Add("PostRender", "sceau4b_pics", function()
		local t = SysTime()
		local dt = t - P2.tPrec
		P2.tPrec = t
		P2.dts[#P2.dts + 1] = dt
		majEtat(t)
		local pic = noterPic(dt, t, P2.t00, "jeu") or false
		ajouter(P2.agg, SCEAU4B.picEtat or "?", dt, pic)
		ajouter(P2.agg, tranche(SCEAU4B.picP300 or 0), dt, pic)
		tPrec = t
		if t < P2.fin then return end
		hook.Remove("PostRender", "sceau4b_pics")
		hook.Remove("CreateMove", "sceau4b_pics_parcours")
		retirerSondes()
		SCEAU4B.mesureMv = false
		if #noms > 0 then restaurer() end
		local mv = SCEAU4B.mv
		local s = stats(P2.dts, t - P2.t00)
		local txt = string.format("sceau4b_pics : %.0f s%s%s, %d images, moyenne %.2f ms (%.0f i/s), p95 %.2f, p99 %.2f, pire %.0f ms, écart-type %.2f, %.1f images > 1,5 x la moyenne par s, qualité %d\n",
			t - P2.t00, parcours and " (parcours automatique)" or "", noclip and " [NOCLIP]" or "", s.n, s.moy, s.ips, s.p95, s.p99, s.pire, s.sd, s.hautes, SCEAU4B.P.id)
		if #noms > 0 then txt = txt .. "MODULES COUPÉS : " .. table.concat(noms, ", ") .. "\n" end
		txt = txt .. tableEtats(P2.agg, s.moy)
		txt = txt .. string.format("NOS HOOKS DE MOUVEMENT, CLIENT : SetupMove %.3f ms/appel moyen (pire %.3f, %d appels) ; FinishMove %.3f ms/appel moyen (pire %.3f, %d appels) ; total %.1f ms sur %.0f s. (Aucun CalcView / PlayerTick / StartCommand à nous hors bots : rien d'autre à mesurer.)\n",
			mv.setup / math.max(mv.nS, 1) * 1000, mv.pireS * 1000, mv.nS, mv.finish / math.max(mv.nF, 1) * 1000, mv.pireF * 1000, mv.nF, (mv.setup + mv.finish) * 1000, t - P2.t00)
		local _, tot = SCEAU4B.coquesPres(LocalPlayer():GetPos(), 1)
		txt = txt .. string.format("COQUES DE COLLISION : %s au total ; entités %d (voir sceau4b_phys)\n", tostring(tot), #ents.FindByClass(SCEAU4B.CLASSE))
		txt = ecrirePics(txt, pics, s.moy / 1000)
		file.Append("sceau4b_pics.txt", txt .. "\n")
		print("[sceau4b]\n" .. txt)
		RunConsoleCommand("sceau4b_mouv_sv", "0")      -- la ligne SERVEUR s'affiche juste après (même console en solo)
		P2 = nil
	end)
end)

-- ------------------------------------------------------------------------------------------------ sceau4b_phys
concommand.Add("sceau4b_phys", function()
	local tot, mobiles, eveilles = 0, 0, 0
	for _, e in ipairs(ents.FindByClass(SCEAU4B.CLASSE)) do
		tot = tot + 1
		local p = e:GetPhysicsObject()
		if IsValid(p) then
			if p:IsMotionEnabled() then mobiles = mobiles + 1 end
			if not p:IsAsleep() then eveilles = eveilles + 1 end
		end
	end
	print(string.format("[sceau4b] entités de coques : %d, mouvement activé %d, éveillées %d (statiques = 0 coût de simulation) ; entités totales %d",
		tot, mobiles, eveilles, #ents.GetAll()))
end)

hook.Add("ShutDown", "sceau4b_bench_fin", function() if B then restaurer() end end)
