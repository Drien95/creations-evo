-- Liberación de Varen : les replis. Client seulement.
--   1. la caméra du duel résiste à un addon de 3e personne : pendant la cinématique, les autres CalcView et
--      ShouldDrawLocalPlayer sont enveloppés. L'enveloppe rend la main à l'original dès que la cinématique cesse :
--      même si la remise en place échouait, l'addon marcherait comme avant.
--   2. « varen_stop_tout » (MJ, chez tous) et « varen_stop_local » (chacun chez soi) rendent tout : caméra, HUD, corps,
--      os, armes, cosmétiques, effets d'écran.
-- Console (chez soi) : varen_stop_local   varen_secours_diag

VarenSecours = VarenSecours or {}
local S = VarenSecours
S.enveloppes = S.enveloppes or {}      -- { evenement, id, original, enveloppe }
S.restaurations = S.restaurations or {}     -- nom -> fonction qui rend ce qu'un module tient
S.joueurs = S.joueurs or {}            -- joueurs dont le dessin a été touché
S.prise = false

local EVENEMENTS = { "CalcView", "ShouldDrawLocalPlayer" }

local function aNous(id) return isstring(id) and string.sub(id, 1, 6) == "varen_" end
local function deja(evenement, id, f)
	for _, e in ipairs(S.enveloppes) do
		if e.evenement == evenement and e.id == id and e.enveloppe == f then return true end
	end
	return false
end
local function envelopper()
	for _, evenement in ipairs(EVENEMENTS) do
		for id, f in pairs(table.Copy(hook.GetTable()[evenement] or {})) do
			if not aNous(id) and isfunction(f) and not deja(evenement, id, f) then
				local original = f
				local function enveloppe(...)
					if VarenSecours.prise then return end
					return original(...)
				end
				S.enveloppes[#S.enveloppes + 1] = { evenement = evenement, id = id, original = original, enveloppe = enveloppe }
				hook.Add(evenement, id, enveloppe)
			end
		end
	end
end
local function deballer()
	for i = #S.enveloppes, 1, -1 do
		local e = S.enveloppes[i]
		local la = (hook.GetTable()[e.evenement] or {})[e.id]
		if la == e.enveloppe then hook.Add(e.evenement, e.id, e.original) end   -- remplacé entre-temps : on n'y touche pas
		table.remove(S.enveloppes, i)
	end
end

-- « vrai » tant que ma caméra de cinématique doit l'emporter
local prochaine = 0
function S.camera(voulue)
	if voulue then
		S.prise = true
		if RealTime() >= prochaine then
			prochaine = RealTime() + 0.5          -- un addon qui repose son hook en route est repris
			local ok, err = pcall(envelopper)
			if not ok then print("[varen_secours] caméra des autres addons non neutralisée : " .. tostring(err)) end
		end
	elseif S.prise or #S.enveloppes > 0 then
		S.prise, prochaine = false, 0
		local ok, err = pcall(deballer)
		if not ok then print("[varen_secours] remise en place : " .. tostring(err)) end
	end
end

function S.inscrire(nom, f) S.restaurations[nom] = f end
function S.toucher(p) if IsValid(p) then S.joueurs[p] = true end end

local OS_TOUCHES = { "Pelvis", "Spine2", "Head1", "R_UpperArm", "R_Forearm", "R_Hand", "L_UpperArm", "L_Forearm", "L_Hand",
	"R_Thigh", "R_Calf", "L_Thigh", "L_Calf" }
for f = 0, 4 do
	for _, bout in ipairs({ "", "1", "2" }) do
		OS_TOUCHES[#OS_TOUCHES + 1] = "R_Finger" .. f .. bout
		OS_TOUCHES[#OS_TOUCHES + 1] = "L_Finger" .. f .. bout
	end
end
-- le dernier filet : chaque joueur que la scène a touché retrouve ses os, sa boîte et son arme, même si le module
-- qui les tenait a perdu son état
local function nettoyer(p)
	local zero = Angle(0, 0, 0)
	for _, nom in ipairs(OS_TOUCHES) do
		local i = p:LookupBone("ValveBiped.Bip01_" .. nom)
		if i then
			p:ManipulateBoneAngles(i, zero, false)
			if nom == "Pelvis" then p:ManipulateBonePosition(i, Vector(0, 0, 0), false) end
		end
	end
	p:SetRenderOrigin(nil)
	local mini, maxi = p:GetModelRenderBounds()
	if mini then p:SetRenderBounds(mini, maxi) end
	local arme = p:GetActiveWeapon()
	if IsValid(arme) then arme:SetNoDraw(false) end
	p:InvalidateBoneCache()
end

function S.toutRendre()
	local rates = {}
	for nom, f in pairs(S.restaurations) do
		local ok, err = pcall(f)
		if not ok then rates[#rates + 1] = nom .. " (" .. tostring(err) .. ")" end
	end
	S.camera(false)
	for p in pairs(S.joueurs) do
		if IsValid(p) then
			local ok, err = pcall(nettoyer, p)
			if not ok then rates[#rates + 1] = "corps (" .. tostring(err) .. ")" end
		end
		S.joueurs[p] = nil
	end
	print("[varen_secours] tout rendu chez moi" .. (#rates > 0 and (" ; ratés : " .. table.concat(rates, " ; ")) or ""))
end

net.Receive("varen_urgence", function() S.toutRendre() end)
concommand.Add("varen_stop_local", function() S.toutRendre() end)
concommand.Add("varen_secours_diag", function()
	local manips = 0
	for _, p in ipairs(player.GetAll()) do
		for i = 0, p:GetBoneCount() - 1 do
			local a = p:GetManipulateBoneAngles(i)
			if a.p ~= 0 or a.y ~= 0 or a.r ~= 0 or p:GetManipulateBonePosition(i):LengthSqr() > 0 then manips = manips + 1 end
		end
	end
	print(string.format("[varen_secours] caméra prise %s, hooks enveloppés %d, os manipulés %d, HUD nu %s, cosmétiques masqués %d",
		tostring(S.prise), #S.enveloppes, manips, tostring(VarenDuelHud and VarenDuelHud.nu()),
		VarenCosmetiques and table.Count(VarenCosmetiques.masques) or 0))
end)
hook.Add("ShutDown", "varen_secours_fin", function() S.camera(false) end)
print("[varen_secours] chargé v1")
