-- Client : message « [E] Lire » / « [E] Bassin » et surbrillance légère de la cible détectée (même règle que le serveur : sh_viser.lua).
-- Calculé dans le hook de dessin avec l'oeil du rendu en cours (jamais mémorisé : rien ne peut rester collé).
local LUEUR = Material("sprites/light_glow02_add")
local MESSAGES = { pupitre = "[E] Lire" }
surface.CreateFont("sceau4b_viser", { font = "Georgia", size = math.max(22, math.floor(ScrH() * 0.03)), extended = true })

local cible, lueur = nil, 0   -- cible de l'image en cours ; lueur : fondu 0..1 de la surbrillance (affichage seulement)

local function viser()
	local e = SCEAU4B.etat
	if not e or not e.pose or e.revele < 1 or not IsValid(LocalPlayer()) or not LocalPlayer():Alive() then return nil end
	return SCEAU4B.viser(EyePos(), EyeVector(), e.origine)
end

local prochain = 0      -- la cible est recalculee a 10 Hz (la surbrillance, elle, se fond a chaque image)
SCEAU4B.hookZone("HUDPaint", "sceau4b_viser", function()
	local t = SysTime()
	if t >= prochain then
		prochain = t + 0.1
		cible = viser()
	end
	lueur = math.Approach(lueur, cible and 1 or 0, FrameTime() * 5)
	if not cible or cible.type == "bassin" then return end   -- aucun texte sur le bassin (décision d'Adrien) : l'action E marche, avec retour sonore et visuel
	draw.SimpleTextOutlined(MESSAGES[cible.type] or "[E]", "sceau4b_viser", ScrW() / 2, ScrH() * 0.58,
		Color(232, 224, 208, 255 * math.max(lueur, 0.01)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, Color(0, 0, 0, 200 * lueur))
end)

SCEAU4B.hookZone("PostDrawTranslucentRenderables", "sceau4b_viser", function(fond, ciel, ciel3d)
	if fond or ciel or ciel3d or not cible or cible.type == "bassin" or lueur <= 0 then return end
	local t = CurTime()
	render.SetMaterial(LUEUR)
	render.DrawSprite(cible.pos, 70 + 8 * math.sin(t * 3), 70 + 8 * math.sin(t * 3), Color(230, 235, 255, 150 * lueur))
end)
