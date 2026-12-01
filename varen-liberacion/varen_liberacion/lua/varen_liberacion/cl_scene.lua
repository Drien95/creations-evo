-- Liberación de Varen : la scène côté écran. État joué, lune du scénario, vent, étalonnage, effets d'écran.
-- Client seulement, 0 prop. Aucun CalcView : tout est peint par-dessus l'image, en 1re comme en 3e personne.
-- Étalonnage et vent : tous ceux qui sont dans la boîte. Effets d'écran : Varen seul (le MJ les voit avec varen_pov).
-- Console : varen_scene_diag

local VERSION = "v1"
local LEVER = 45                       -- un noir tenu se lève seul après ce délai : personne ne reste aveugle

VarenScene = VarenScene or {}
local etat = 0
local lune = { grossit = {}, voile = {}, faim = nil, descend = nil, blanche = nil }
local ecran = nil                      -- un seul effet d'écran à la fois : { nom, t, duree, blanc }
local luneEcran = { x = 0, y = 0, r = 0, image = -1 }
local ambiance, vent, pov = 0, nil, false
local clos, ouvert = nil, nil          -- le cercle : instant de fermeture, instant de la retombée
local panne = {}

local function lisse(a, b, t) t = math.Clamp((t - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function repere() return VarenP1 and VarenP1.repere() or nil end
local function garde(nom, f)
	return function(...)
		if panne[nom] then return end
		local ok, err = pcall(f, ...)
		if not ok then
			panne[nom] = true
			print("[varen_scene] " .. nom .. " arrêté après une erreur : " .. tostring(err))
		end
	end
end

function VarenScene.etat() return etat end

-- grosseur, abaissement (sur la direction), voile (0 à 0,8), blancheur (0 à 1)
function VarenScene.lune()
	local t = CurTime()
	local grosseur, bas, voile, blanc = 1, 0, 0, 0
	for _, debut in ipairs(lune.grossit) do grosseur = grosseur + 0.045 * lisse(0, 10, t - debut) end
	for _, debut in ipairs(lune.voile) do voile = voile + 0.22 * lisse(0, 4, t - debut) end
	if lune.faim then
		local k = lisse(0, 6, t - lune.faim)
		grosseur, bas = grosseur + 0.16 * k, bas + 0.035 * k
	end
	if lune.descend then bas = bas + 0.1 * lisse(0, 14, t - lune.descend) end
	local b = lune.blanche
	if b then
		local a = t - b.t
		blanc = lisse(0, 0.5, a) * (1 - lisse(b.duree * 0.6, b.duree, a))
		if a > b.duree then lune.blanche = nil end
	end
	return grosseur, bas, math.min(voile, 0.8), blanc
end

-- ---------- sons (jeu de base, jamais de musique) ----------
local SONS = {
	vent = "ambient/wind/wind_rooftop1.wav",
	lame = "physics/metal/metal_solid_impact_bullet4.wav",
	faim = "ambient/atmosphere/cave_hit1.wav",
	souffle = "ambient/wind/wind_snippet1.wav",
}
local function son(nom, volume, hauteur, age)
	if (age or 0) > 1 or not repere() or not IsValid(LocalPlayer()) then return end
	LocalPlayer():EmitSound(SONS[nom], 75, hauteur or 100, volume or 1, CHAN_STATIC)
end
local ventVolume = -1
local function souffler()
	local niveau = repere() and ambiance or 0
	local volume = niveau == 0 and 0 or (niveau == 1 and 0.16 or 0.34)
	if volume == ventVolume or not IsValid(LocalPlayer()) then return end
	ventVolume = volume
	if volume == 0 then
		if vent then vent:FadeOut(0.8) vent = nil end
		return
	end
	local hauteur = niveau == 2 and 55 or 72
	if not vent then
		vent = CreateSound(LocalPlayer(), SONS.vent)
		vent:PlayEx(0, hauteur)
	end
	vent:ChangeVolume(volume, 1.2)
	vent:ChangePitch(hauteur, 1.2)
end
hook.Add("Think", "varen_scene_vent", garde("vent", souffler))

-- ---------- les effets reçus ----------
local function pourMoi(cible) return pov or (IsValid(cible) and cible == LocalPlayer()) end
local function poserEcran(nom, age, duree)
	local blancAvant = ecran and ecran.nom == "trait"       -- le réveil de la lame part du blanc déjà là
	ecran = { nom = nom, t = CurTime() - age, duree = duree, blanc = blancAvant }
end

local EFFETS = {}
EFFETS.etat = function(_, n) etat = math.max(n or 0, 0) end
EFFETS.ambiance = function(_, n) ambiance = math.Clamp(n or 0, 0, 2) end
EFFETS.lunegrossit = function(age) lune.grossit[#lune.grossit + 1] = CurTime() - age end
EFFETS.lunevoile = function(age) lune.voile[#lune.voile + 1] = CurTime() - age end
EFFETS.lunefaim = function(age) lune.faim = CurTime() - age end
EFFETS.lunedescend = function(age) lune.descend = CurTime() - age end
EFFETS.luneblanche = function(age, n) lune.blanche = { t = CurTime() - age, duree = math.max(n or 6, 2) } end
EFFETS.cercle = function(age) clos, ouvert = CurTime() - age, nil end
EFFETS.retombee = function(age) ouvert = CurTime() - age end
EFFETS.grondement = function(age) son("faim", 0.9, 50, age) son("souffle", 1, 45, age) end
EFFETS.ouverture = function(age, n, cible)
	if age < n and pourMoi(cible) then poserEcran("ouverture", age, n) end
end
EFFETS.trait = function(age, _, cible)
	if not pourMoi(cible) then return end
	poserEcran("trait", age, LEVER)
	son("lame", 1, 135, age)
end
EFFETS.reveil = function(age, _, cible) if pourMoi(cible) then poserEcran("reveil", age, LEVER) end end
EFFETS.fin = function(age, _, cible) if pourMoi(cible) then poserEcran("fin", age, LEVER) end end
EFFETS.pulse = function(age, _, cible)
	son("faim", 1, 42, age)
	if age < 6 and pourMoi(cible) then poserEcran("pulse", age, 6) end
end

local function toutEteindre()
	lune = { grossit = {}, voile = {} }
	ecran, ambiance, clos, ouvert = nil, 0, nil, nil
	panne = {}
	souffler()
end
hook.Add("VarenEffet", "varen_scene", function(nom, age, _, _, n, cible)
	if nom == "rien" then toutEteindre() etat = 0 return end
	local f = EFFETS[nom]
	if f then f(age, n, cible) end
end)
hook.Add("VarenTout", "varen_scene", function() toutEteindre() etat = 0 end)

-- ---------- sur le disque de la lune : voile, blancheur ; position à l'écran pour l'ouverture ----------
local MAT_APLAT = CreateMaterial("varen_scene_aplat_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$nocull"] = 1, ["$translucent"] = 1 })
local MAT_ADD = CreateMaterial("varen_scene_lumiere_" .. VERSION, "UnlitGeneric",
	{ ["$basetexture"] = "color/white", ["$vertexcolor"] = 1, ["$vertexalpha"] = 1, ["$nocull"] = 1, ["$additive"] = 1 })

local function disque(mat, c, droite, haut, rayon, r, v, b, a)
	if a <= 1 then return end
	render.SetMaterial(mat)
	mesh.Begin(MATERIAL_QUADS, 64)
	for i = 0, 63 do
		local u, w = i / 64 * math.pi * 2, (i + 1) / 64 * math.pi * 2
		for _, s in ipairs({ { u, 0 }, { u, 1 }, { w, 1 }, { w, 0 } }) do
			mesh.Position(c + (droite * math.cos(s[1]) + haut * math.sin(s[1])) * (rayon * s[2]))
			mesh.Color(r, v, b, a)
			mesh.AdvanceVertex()
		end
	end
	mesh.End()
end
hook.Add("VarenLuneDessinee", "varen_scene_lune", garde("lune", function(c, droite, haut, _, rayon)
	local _, _, voile, blanc = VarenScene.lune()
	disque(MAT_APLAT, c, droite, haut, rayon * 1.01, 8, 10, 18, 255 * voile)
	disque(MAT_ADD, c, droite, haut, rayon, 235, 240, 255, 105 * blanc)
	if ecran and ecran.nom == "ouverture" then
		local centre, bord = c:ToScreen(), (c + droite * rayon):ToScreen()
		luneEcran.x, luneEcran.y, luneEcran.image = centre.x, centre.y, FrameNumber()
		luneEcran.r = math.sqrt((bord.x - centre.x) ^ 2 + (bord.y - centre.y) ^ 2)
		luneEcran.vue = centre.visible
	end
end))

-- ---------- effets d'écran ----------
local function aplat(r, v, b, a)
	if a <= 0.004 then return end
	surface.SetDrawColor(r, v, b, math.min(a, 1) * 255)
	surface.DrawRect(0, 0, ScrW(), ScrH())
end
-- noir percé d'un trou rond et fondu : dedans « a0 », dehors « a1 »
local function noirPerce(x, y, r, a0, a1)
	local loin = (ScrW() + ScrH()) * 2
	local cercles = { { 0, a0 }, { r * 1.15, a0 }, { r * 2.1, a1 }, { loin, a1 } }
	render.SetMaterial(MAT_APLAT)
	mesh.Begin(MATERIAL_QUADS, 72 * 3)
	for i = 0, 71 do
		local u, w = i / 72 * math.pi * 2, (i + 1) / 72 * math.pi * 2
		for k = 1, 3 do
			local p, q = cercles[k], cercles[k + 1]
			for _, s in ipairs({ { u, p }, { u, q }, { w, q }, { w, p } }) do
				mesh.Position(Vector(x + math.cos(s[1]) * s[2][1], y + math.sin(s[1]) * s[2][1], 0))
				mesh.Color(0, 0, 0, 255 * s[2][2])
				mesh.AdvanceVertex()
			end
		end
	end
	mesh.End()
end

local ECRANS = {}
-- 15 s : noir ; la lune apparaît seule (2 à 6 s) ; puis le sable se dessine sous elle
ECRANS.ouverture = function(a, e)
	local monde = 1 - lisse(e.duree * 0.45, e.duree, a)
	local disqueLune = 1 - lisse(2, 6.5, a)
	if luneEcran.image >= FrameNumber() - 2 and luneEcran.vue then
		noirPerce(luneEcran.x, luneEcran.y, luneEcran.r, math.min(disqueLune, monde), monde)
	else
		aplat(0, 0, 0, monde)
	end
end
-- un seul trait d'argent traverse tout l'écran, puis le blanc
ECRANS.trait = function(a)
	local L, H = ScrW(), ScrH()
	local avance = lisse(0, 0.14, a)
	local blanc = lisse(0.6, 0.95, a)
	if a < 1 then
		local y = H * 0.52
		for _, couche in ipairs({ { 22, 40 }, { 9, 90 }, { 2.5, 255 } }) do
			local e = math.max(1, couche[1] * H / 1080)
			surface.SetDrawColor(224, 234, 255, couche[2])
			surface.DrawRect(0, y - e / 2, L * avance, e)
		end
	end
	aplat(238, 242, 252, blanc)
end
-- blanc, qui retombe en noir ; le noir tient, puis se lève seul
ECRANS.reveil = function(a, e)
	local blanc = (e.blanc and 1 or lisse(0, 0.35, a)) * (1 - lisse(0.5, 3.5, a))
	local noir = lisse(0.5, 3.2, a) * (1 - lisse(LEVER - 3, LEVER, a))
	aplat(0, 0, 0, noir)
	aplat(238, 242, 252, blanc)
end
ECRANS.fin = function(a) aplat(0, 0, 0, lisse(0, 4, a) * (1 - lisse(LEVER - 3, LEVER, a))) end
-- l'instinct : trois pulsations au noir, le noir, puis le réveil
ECRANS.pulse = function(a)
	local noir
	if a < 3 then noir = math.abs(math.sin(a * math.pi)) ^ 3 * (0.45 + 0.17 * a)
	else noir = lisse(3, 3.4, a) * (1 - lisse(4.8, 6, a)) end
	aplat(0, 0, 0, noir)
end

hook.Add("RenderScreenspaceEffects", "varen_scene_ecran", garde("ecran", function()
	if not repere() then return end                           -- hors boîte : l'image du jeu, intacte
	-- « au-delà, tout s'assombrit » : l'image entière s'enfonce dans le noir quand le cercle se ferme (une ombre
	-- dessinée au sol se battait avec le sable, un voile debout faisait un dôme devant la lune)
	local nuit = clos and lisse(0, 8, CurTime() - clos) * (ouvert and (1 - lisse(0, 3, CurTime() - ouvert)) or 1) or 0
	if VarenEncre then VarenEncre.dessiner(nuit) end          -- étalonnage encre, sous les effets d'écran
	if not ecran then return end
	local a = CurTime() - ecran.t
	if a > ecran.duree then ecran = nil return end
	cam.Start2D()
	ECRANS[ecran.nom](a, ecran)
	cam.End2D()
end))

concommand.Add("varen_pov_cl", function()
	pov = not pov
	if not pov then ecran = nil end
	print("[varen_scene] vue de Varen : " .. (pov and "tu vois ses effets d'écran" or "coupée"))
end)
concommand.Add("varen_scene_diag", function()
	local grosseur, bas, voile, blanc = VarenScene.lune()
	local absents = {}
	for nom, chemin in pairs(SONS) do
		if not file.Exists("sound/" .. chemin, "GAME") then absents[#absents + 1] = nom end
	end
	local pannes = table.GetKeys(panne)
	print(string.format("[varen_scene] %s : état %d, vent %d, écran %s, lune x%.2f bas %.3f voile %.2f blanc %.2f, boîte %s",
		VERSION, etat, ambiance, ecran and ecran.nom or "aucun", grosseur, bas, voile, blanc, tostring(repere() ~= nil)))
	print("[varen_scene] sons absents : " .. (#absents > 0 and table.concat(absents, " ") or "aucun")
		.. " ; pannes : " .. (#pannes > 0 and table.concat(pannes, " ") or "aucune"))
end)
hook.Add("ShutDown", "varen_scene_fin", function() if vent then vent:Stop() end end)
if VarenSecours then VarenSecours.inscrire("scene", function() toutEteindre() etat = 0 end) end
print("[varen_scene] chargé " .. VERSION)
