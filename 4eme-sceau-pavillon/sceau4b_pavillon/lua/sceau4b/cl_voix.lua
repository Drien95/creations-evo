-- Client : sous-titres des voix, FORMAT IDENTIQUE à la scène 1 du 4ème sceau (sceau4 cl_effets.lua : police sceau4_indice, bandeau,
-- répliques de Kuga) : Georgia max(22, 3 % de la hauteur), lignes coupées à 55 % de la largeur, voile noir dégradé (alpha 165) pleine
-- largeur dans le tiers bas (y = 72 %), texte centré, interligne 1,25, fondu 0,8 s en entrée et 1,5 s en sortie, affiché
-- duree + 1,5 s puis 1,5 s de fondu, départ 0,2 s après l'ordre (même départ que le son). Les répliques sont entre « ».
-- Couleurs : ivoire de la scène 1 (232,224,208) pour la narration ; Reiga garde son bleu clair. Son : sound/sceau4b/voix_<id>.mp3
-- joué comme la voix de Kuga de la scène 1 (sound.Play à 130 dB, sur toute la place) s'il existe ; sinon aucun son.
local COULEUR = { n = { 232, 224, 208 }, r = { 150, 200, 255 } }
local cur   -- { lignes, kind, t, duree }
local degrade_h, degrade_b = Material("vgui/gradient-u"), Material("vgui/gradient-d")
surface.CreateFont("sceau4b_indice", { font = "Georgia", size = math.max(22, math.floor(ScrH() * 0.03)), extended = true })

local function couper(texte, largeur)
	surface.SetFont("sceau4b_indice")
	local lignes, l = {}, ""
	for mot in string.gmatch(texte, "%S+") do
		local essai = l == "" and mot or l .. " " .. mot
		if l ~= "" and surface.GetTextSize(essai) > largeur then
			lignes[#lignes + 1], l = l, mot
		else
			l = essai
		end
	end
	lignes[#lignes + 1] = l
	return lignes
end

-- texte ivoire sur voile sombre, dans le tiers bas (même tracé que la scène 1)
local function bandeau(lignes, k, y, c)
	surface.SetFont("sceau4b_indice")
	local _, h = surface.GetTextSize("Ag")
	local haut, bloc = ScrH() * y, #lignes * h * 1.25
	surface.SetDrawColor(0, 0, 0, 165 * k)
	surface.SetMaterial(degrade_b)
	surface.DrawTexturedRect(0, haut - h * 2, ScrW(), h * 2)
	surface.DrawRect(0, haut, ScrW(), bloc)
	surface.SetMaterial(degrade_h)
	surface.DrawTexturedRect(0, haut + bloc, ScrW(), h * 2)
	for i, l in ipairs(lignes) do
		draw.SimpleText(l, "sceau4b_indice", ScrW() / 2, haut + (i - 1) * h * 1.25, Color(c[1], c[2], c[3], 255 * k), TEXT_ALIGN_CENTER)
	end
end

-- sous-titre à l'écran (même bandeau que les voix) : texte, genre « n » ou « r », durée de lecture en secondes
function SCEAU4B.sousTitre(texte, kind, duree)
	local lignes = {}
	for morceau in string.gmatch(texte, "[^\n]+") do
		for _, l in ipairs(couper(morceau, ScrW() * 0.55)) do lignes[#lignes + 1] = l end
	end
	cur = { lignes = lignes, kind = kind, t = CurTime(), duree = duree }
end

net.Receive("sceau4b_voix", function()
	local id = net.ReadString()
	local v = SCEAU4B.VOIX[id]
	if id == "effacer" or not v then
		cur = nil
		timer.Remove("sceau4b_voix_son")
		return
	end
	local texte = v[2]
	if v[1] == "r" and not string.StartWith(texte, "«") then texte = "« " .. texte .. " »" end
	SCEAU4B.sousTitre(texte, v[1], SCEAU4B.voixDuree(v[2]))
	local nom = "sceau4b/voix_" .. id .. ".mp3"
	local e = SCEAU4B.etat
	if file.Exists("sound/" .. nom, "GAME") and e and e.pose and SCEAU4B.dedans then
		timer.Create("sceau4b_voix_son", 0.2, 1, function() sound.Play(nom, e.origine + Vector(0, 0, 900), 130, 100, 1) end)
	end
end)

SCEAU4B.hookZone("HUDPaint", "sceau4b_voix", function()
	if not cur then return end
	local t = CurTime() - cur.t - 0.2                 -- même départ que le son
	local fin = cur.duree + 1.5
	if t > fin + 1.5 then cur = nil return end
	if t < 0 then return end
	bandeau(cur.lignes, math.min(1, t / 0.8, (fin + 1.5 - t) / 1.5), 0.72, COULEUR[cur.kind] or COULEUR.n)
end)
