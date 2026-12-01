-- Liberación de Varen, duel : l'écran nu pendant la cinématique, chez les deux duellistes seulement. Client seulement.
-- Aucun hook d'un autre addon n'est retiré ni remplacé :
--   1. les éléments du jeu et tout ce qui dessine dans HUDPaint sont refusés par HUDShouldDraw (sans état : rien à rendre) ;
--   2. les panneaux vgui visibles sont masqués, notés, et SEULS ceux-là sont réaffichés ;
-- une surveillance à chaque image les rend dès que le duel cesse, pour quelque raison que ce soit.
-- Le chat reste affiché (le MJ parle). Console (chez soi) : varen_duel_chat <0|1>

VarenDuelHud = VarenDuelHud or {}
-- rejoué à chaud : les panneaux déjà masqués restent connus de la nouvelle version
VarenDuelHud.masques = VarenDuelHud.masques or {}
local masques = VarenDuelHud.masques
local nu = false
local avecChat = true
local prochain = 0

local function estChat(panneau)
	local nom = string.lower(tostring(panneau:GetName()) .. " " .. tostring(panneau:GetClassName()))
	return string.find(nom, "chat", 1, true) ~= nil
end
local function masquerSous(parent)
	if not IsValid(parent) then return end
	for _, p in ipairs(parent:GetChildren()) do
		if IsValid(p) and p:IsVisible() and not (avecChat and estChat(p)) then
			p:SetVisible(false)
			masques[p] = true
		end
	end
end
local function rendre()
	for p in pairs(masques) do
		if IsValid(p) then p:SetVisible(true) end
		masques[p] = nil
	end
end

-- appelée à chaque image par le duel avec « vrai » tant que ma cinématique joue
function VarenDuelHud.regler(voulu)
	if voulu then
		if not nu then nu, prochain = true, 0 end
	elseif nu or next(masques) then
		nu = false
		rendre()
	end
end
function VarenDuelHud.nu() return nu end
function VarenDuelHud.nombre() return table.Count(masques) end

hook.Add("Think", "varen_duel_hud_panneaux", function()
	if not nu then return end
	if RealTime() < prochain then return end
	prochain = RealTime() + 0.25                 -- un panneau qu'un addon rouvre en cours de route est repris
	local ok, err = pcall(function()
		masquerSous(vgui.GetWorldPanel())
		masquerSous(GetHUDPanel())
	end)
	if not ok then
		VarenDuelHud.regler(false)
		print("[varen_duel] panneaux rendus après une erreur : " .. tostring(err))
	end
end)

local GARDES = { CHudMessage = true }
hook.Add("HUDShouldDraw", "varen_duel_hud", function(nom)
	if not nu then return end
	if avecChat and nom == "CHudChat" then return end
	if GARDES[nom] then return end
	return false
end)
-- ce que le mode de jeu dessine hors de ces éléments
for _, nom in ipairs({ "HUDDrawTargetID", "HUDDrawPickupHistory", "DrawDeathNotice", "HUDWeaponPickedUp", "HUDItemPickedUp" }) do
	hook.Add(nom, "varen_duel_hud", function() if nu then return false end end)
end
hook.Add("ShutDown", "varen_duel_hud_fin", rendre)

concommand.Add("varen_duel_chat", function(_, _, args)
	local v = tonumber(args[1] or "")
	if v ~= 0 and v ~= 1 then print("varen_duel_chat <0|1> : le chat pendant la cinématique ; ici " .. (avecChat and 1 or 0)) return end
	avecChat = v == 1
	if nu then rendre() prochain = 0 end
end)
if VarenSecours then VarenSecours.inscrire("hud", function() VarenDuelHud.regler(false) end) end
print("[varen_duel_hud] chargé v1")
