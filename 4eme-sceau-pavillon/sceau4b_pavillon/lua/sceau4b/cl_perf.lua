-- Client : profileur sceau4b_perf + visibilité (cône de vue) partagée. Rien ne tourne hors mesure (un test de booléen).
--   sceau4b_perf  : 6 s de mesure, temps CPU Lua moyen par image et par MODULE (hors temps GPU), nombre de draw calls de maillage,
--                   de sprites/rubans comptés et de lumières dynamiques. Tableau dans la console et dans data/sceau4b_perf.txt.
-- Le temps est EXCLUSIF (un module imbriqué dans un autre n'est compté qu'une fois).
local P = { actif = false }
local pile, tdeb, n = {}, {}, 0
local cumul, appels, trame, pires = {}, {}, {}, {}
local alloc, gcMarque = {}, 0                 -- Ko alloués (Lua) par module pendant la mesure ; dernier collectgarbage("count")
SCEAU4B.nm, SCEAU4B.ns, SCEAU4B.nd = 0, 0, 0      -- maillages dessinés, sprites/rubans, lumières dynamiques (cumulés pendant la mesure)

local MODULE = {
	sceau4b_decor = "décor", sceau4b_ciel = "ciel", sceau4b_eclats = "ciel", sceau4b_ambiance_lumieres = "ambiance",
	sceau4b_ambiance = "ambiance", sceau4b_etincelles = "lanternes", sceau4b_vent = "vent", sceau4b_filaments = "filaments",
	sceau4b_bassin = "bassin", sceau4b_viser = "viser", sceau4b_eau_arme = "eau", sceau4b_souffle = "souffle",
	sceau4b_pupitre = "filaments", sceau4b_sons = "sons",
}
function SCEAU4B.moduleDe(nom) return MODULE[nom] or "divers" end

function SCEAU4B.pe(nom)
	if not P.actif then return end
	local t = SysTime()
	local ko = collectgarbage("count")
	if n > 0 and ko > gcMarque then alloc[pile[n]] = (alloc[pile[n]] or 0) + ko - gcMarque end
	gcMarque = ko
	if n > 0 then
		cumul[pile[n]] = (cumul[pile[n]] or 0) + (t - tdeb[n])
		trame[pile[n]] = (trame[pile[n]] or 0) + (t - tdeb[n])
	end
	n = n + 1
	pile[n], tdeb[n] = nom, t
	appels[nom] = (appels[nom] or 0) + 1
end

function SCEAU4B.px()
	if not P.actif or n == 0 then return end
	local t = SysTime()
	local ko = collectgarbage("count")
	if ko > gcMarque then alloc[pile[n]] = (alloc[pile[n]] or 0) + ko - gcMarque end
	gcMarque = ko
	cumul[pile[n]] = (cumul[pile[n]] or 0) + (t - tdeb[n])
	trame[pile[n]] = (trame[pile[n]] or 0) + (t - tdeb[n])
	n = n - 1
	if n > 0 then tdeb[n] = t end
end


-- ------------------------------------------------------------ reconstructions (pics de mémoire/temps ponctuels)
-- chaque module qui rebâtit des maillages appelle SCEAU4B.reconNote(nom, ms, Ko alloués) ; sceau4b_perf liste ceux de la mesure
local recon = SCEAU4B.reconListe or {}
SCEAU4B.reconListe = recon
-- journal d'événements horodatés (reconstructions, net, sons, matériaux) lu par sceau4b_bench et sceau4b_pics
local EVT = SCEAU4B.evtListe or {}
SCEAU4B.evtListe = EVT
function SCEAU4B.evt(txt)
	EVT[#EVT + 1] = { t = SysTime(), txt = txt }
	if #EVT > 120 then table.remove(EVT, 1) end
end
function SCEAU4B.reconNote(nom, ms, ko)
	SCEAU4B.evt(string.format("reconstruction %s %.1f ms", nom, ms))
	recon[#recon + 1] = { nom = nom, ms = ms, ko = ko, t = SysTime() }
	if #recon > 16 then table.remove(recon, 1) end
end

-- ------------------------------------------------------------ ramasse-miettes : sceau4b_gc 0|1|2
--   0 = défaut du moteur ; 1 = pauses espacées (setpause/setstepmul 400 : cycles ~2x plus rares, tas plus gros) ;
--   2 = GC arrêté et relancé par petits pas (~0,3 ms par image), un cycle seulement quand le tas a grossi de 20 %.
-- Actif SEULEMENT pendant que la scène est posée ; les valeurs d'origine sont remises à la dépose, au rechargement, à la fermeture,
-- et si le tas Lua dépasse GC_MAX Ko (repli automatique sur 0 jusqu'à la prochaine commande).
local cvGC = CreateClientConVar("sceau4b_gc", "1", true, false, "Ramasse-miettes pendant la scène : 0 moteur, 1 pauses espacées, 2 petits pas", 0, 2)
local GC_MAX, GC_BUDGET = 150000, 0.0003
local G = SCEAU4B.gcEtat or { mode = 0, cycles = 0, base = 0, enCours = false, repli = false }
SCEAU4B.gcEtat = G
local function gcRestaurer()
	if G.mode == 2 then collectgarbage("restart") end
	if G.mode ~= 0 and G.pause0 then
		collectgarbage("setpause", G.pause0)
		collectgarbage("setstepmul", G.mul0)
	end
	G.mode, G.enCours = 0, false
end
if SCEAU4B.gcRestaurer then SCEAU4B.gcRestaurer() end       -- rechargement à chaud : on repart des valeurs d'origine
SCEAU4B.gcRestaurer = gcRestaurer
local function gcAppliquer(mode)
	if mode == G.mode then return end
	local avant = G.mode
	gcRestaurer()
	if mode == 0 then return end
	G.pause0, G.mul0 = collectgarbage("setpause", 400), collectgarbage("setstepmul", 400)     -- renvoient les anciennes valeurs
	if mode == 1 then return end
	collectgarbage("setpause", G.pause0)                                                        -- mode 2 : pas d'espacement, GC arrêté
	collectgarbage("setstepmul", G.mul0)
	collectgarbage("stop")
	G.base, G.enCours = 0, false
end
function SCEAU4B.gcAppliquer(mode)
	gcAppliquer(mode)
	G.mode = mode
end
cvars.AddChangeCallback("sceau4b_gc", function() G.repli = false end, "sceau4b_gc_repli")
hook.Add("Think", "sceau4b_gc", function()
	local e = SCEAU4B.etat
	local voulu = (e and e.pose and not G.repli) and cvGC:GetInt() or 0
	if voulu ~= G.mode then SCEAU4B.gcAppliquer(voulu) end
	if G.mode == 0 then return end
	local ko = collectgarbage("count")
	if ko > GC_MAX then
		G.repli = true
		SCEAU4B.gcAppliquer(0)
		collectgarbage("collect")
		print(string.format("[sceau4b] sceau4b_gc : tas Lua %.0f Mo > %.0f Mo, retour au ramasse-miettes du moteur (relancer avec sceau4b_gc %d)", ko / 1024, GC_MAX / 1024, cvGC:GetInt()))
		return
	end
	if G.mode == 2 and (G.enCours or ko > G.base * 1.2) then
		G.enCours = true
		local fin = SysTime() + GC_BUDGET
		repeat
			if collectgarbage("step", 2) then      -- cycle terminé
				G.enCours, G.base, G.cycles = false, collectgarbage("count"), G.cycles + 1
				break
			end
		until SysTime() >= fin
	end
end)
hook.Add("ShutDown", "sceau4b_gc", function() gcRestaurer() end)

concommand.Add("sceau4b_perf", function()
	if P.actif then return print("[sceau4b] mesure déjà en cours") end
	cumul, appels, trame, pires, n = {}, {}, {}, {}, 0
	alloc, gcMarque = {}, collectgarbage("count")
	SCEAU4B.nm, SCEAU4B.ns, SCEAU4B.nd = 0, 0, 0
	local images, somme, pire, fin = 0, 0, 0, SysTime() + 6
	local debut, pires5, gcCycles, gcLibere, ko0, nLongues = SysTime(), {}, 0, 0, collectgarbage("count"), 0
	local koDebut, cyclesDebut = ko0, G.cycles
	P.actif = true
	print("[sceau4b] sceau4b_perf : mesure sur 6 s, ne touche à rien...")
	hook.Add("PostRender", "sceau4b_perf_mesure", function()
		local ft, ko = RealFrameTime(), collectgarbage("count")
		images, somme, pire = images + 1, somme + ft, math.max(pire, ft)
		local lent, lentV, lua = "-", 0, 0
		for nom, v in pairs(trame) do
			if v > (pires[nom] or 0) then pires[nom] = v end
			if v > lentV then lent, lentV = nom, v end
			lua = lua + v
			trame[nom] = nil
		end
		if ko < ko0 - 100 then gcCycles, gcLibere = gcCycles + 1, gcLibere + ko0 - ko end   -- la mémoire Lua a baissé : le ramasse-miettes a tourné
		if ft > 0.03 then nLongues = nLongues + 1 end
		if ft > (pires5[#pires5] and pires5[#pires5].ft or 0) or #pires5 < 5 then
			pires5[#pires5 + 1] = { ft = ft, i = images, t = SysTime() - debut, mod = lent, modms = lentV * 1000, lua = lua * 1000, ko = ko, d = ko - ko0 }
			table.sort(pires5, function(a, b) return a.ft > b.ft end)
			pires5[6] = nil
		end
		ko0 = ko
		if SysTime() < fin then return end
		hook.Remove("PostRender", "sceau4b_perf_mesure")
		P.actif = false
		local liste, total = {}, 0
		for nom, s in pairs(cumul) do
			liste[#liste + 1] = { nom, s / images * 1000, (appels[nom] or 0) / images, (pires[nom] or 0) * 1000 }
			total = total + s / images * 1000
		end
		table.sort(liste, function(a, b) return a[2] > b[2] end)
		local moy = somme / math.max(images, 1)
		local lignes = { string.format("sceau4b_perf : %d images en 6 s = %.1f i/s, image moyenne %.2f ms, pire %.0f ms, qualité %d (client %s)",
			images, images / math.max(somme, 1e-3), moy * 1000, pire * 1000, SCEAU4B.P.id, GetConVar("sceau4b_qualite") and GetConVar("sceau4b_qualite"):GetString() or "?") }
		lignes[#lignes + 1] = string.format("%-12s %10s %8s %10s %10s %10s", "module", "ms/image", "% image", "appels/im.", "pire ms", "Ko/image")
		local koTot = 0
		for _, l in ipairs(liste) do
			local ko = (alloc[l[1]] or 0) / images
			koTot = koTot + ko
			lignes[#lignes + 1] = string.format("%-12s %10.3f %7.1f%% %10.1f %10.2f %10.1f", l[1], l[2], l[2] / math.max(moy * 1000, 1e-3) * 100, l[3], l[4], ko)
		end
		lignes[#lignes + 1] = string.format("%-12s %10.3f ms CPU Lua au total (le reste de l'image = moteur, GPU, autres addons)", "TOTAL", total)
		lignes[#lignes + 1] = string.format("par image : %.0f draw calls de maillage, %.0f sprites/rubans, %.1f lumières dynamiques", SCEAU4B.nm / images, SCEAU4B.ns / images, SCEAU4B.nd / images)
		lignes[#lignes + 1] = string.format("mémoire Lua : %.0f Ko/image alloués par nos modules, ramasse-miettes : %d passes en 6 s (%.1f/s), %.0f Ko libérés, %d images > 30 ms",
			koTot, gcCycles, gcCycles / 6, gcLibere, nLongues)
		local pause, mul = collectgarbage("setpause", 200), collectgarbage("setstepmul", 200)
		collectgarbage("setpause", pause)
		collectgarbage("setstepmul", mul)
		lignes[#lignes + 1] = string.format("ramasse-miettes : sceau4b_gc %d actif=%d (pause %d, stepmul %d), tas Lua %.0f -> %.0f Ko (%.0f Mo), cycles manuels (mode 2) : %d",
			cvGC:GetInt(), G.mode, pause, mul, koDebut, collectgarbage("count"), collectgarbage("count") / 1024, G.cycles - cyclesDebut)
		local nr = 0
		for _, x in ipairs(recon) do
			if x.t >= debut then
				nr = nr + 1
				lignes[#lignes + 1] = string.format("  reconstruction pendant la mesure : %s %.1f ms, %+.0f Ko (t=%.1f s)", x.nom, x.ms, x.ko, x.t - debut)
			end
		end
		if nr == 0 then
			local d = recon[#recon]
			lignes[#lignes + 1] = d and string.format("  aucune reconstruction pendant la mesure (la dernière : %s %.1f ms, %+.0f Ko, il y a %.0f s)", d.nom, d.ms, d.ko, SysTime() - d.t)
				or "  aucune reconstruction de maillage depuis le chargement"
		end
		lignes[#lignes + 1] = "5 PIRES IMAGES (temps d'image ; n° d'image depuis le début de la mesure, t en s ; module le plus lent de l'image ; total Lua de l'image ; mémoire Lua en Ko et variation)"
		for k, x in ipairs(pires5) do
			lignes[#lignes + 1] = string.format("  %d. %.0f ms  image %d (t=%.2f s)  module %s %.1f ms  Lua total %.1f ms  mémoire %.0f Ko (%+.0f)%s", k, x.ft * 1000, x.i, x.t,
				x.mod, x.modms, x.lua, x.ko, x.d, x.i <= 3 and "  <- PREMIÈRES IMAGES : fermeture de la console, pas la scène" or (x.lua < x.ft * 500 and "  <- hors de nos modules (moteur, son, réseau, autre addon)" or ""))
		end
		local txt = table.concat(lignes, "\n") .. "\n"
		file.Append("sceau4b_perf.txt", txt .. "\n")
		print("[sceau4b]\n" .. txt)
	end)
end)

-- ------------------------------------------------------------ visibilité
-- Cône de vue de l'image (demi-angle de la diagonale + 12 deg de marge). sphereVue : la sphère (centre, rayon) touche-t-elle le cône ?
-- Toutes les coordonnées doivent être dans le même repère (oeil d, regard unitaire f). Photos du banc (SCEAU4B.photo) : tout est visible.
local imageVue, cosD, sinD = -1, 0, 1
local sqrt = math.sqrt
function SCEAU4B.majVue()
	if imageVue == FrameNumber() then return end
	imageVue = FrameNumber()
	local lp = LocalPlayer()
	local fov = IsValid(lp) and lp:GetFOV() or 90
	local tv = math.tan(math.rad(fov) / 2) * 0.75
	local th = tv * ScrW() / math.max(ScrH(), 1)
	local demi = math.min(math.atan(sqrt(tv * tv + th * th)) + math.rad(12), math.rad(88))
	cosD, sinD = math.cos(demi), math.sin(demi)
end

function SCEAU4B.sphereVue(cx, cy, cz, r, dx, dy, dz, fx, fy, fz)
	if SCEAU4B.photo then return true end
	local vx, vy, vz = cx - dx, cy - dy, cz - dz
	local d2 = vx * vx + vy * vy + vz * vz
	if d2 <= r * r then return true end
	local d = sqrt(d2)
	local s = r / d
	return (vx * fx + vy * fy + vz * fz) / d >= cosD * sqrt(1 - s * s) - sinD * s
end
