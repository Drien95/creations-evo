-- Liberación de Varen : l'urgence. Serveur. « varen_stop_tout » (MJ) : le duel s'arrête, tous les joueurs figés par la
-- scène sont libérés, les effets s'éteignent, les solides de scénario s'en vont, et chaque client rend tout chez lui.
-- Le build reste. La commande marche même si un autre module de la scène est tombé : chaque étape est isolée.

local VS = VarenServeur
util.AddNetworkString("varen_urgence")

local function liberer()
	local n = 0
	for _, p in ipairs(player.GetAll()) do
		if p.varenFige then                       -- seulement ceux que la scène a figés
			p:Freeze(false)
			p:SetMoveType(MOVETYPE_WALK)
			p.varenFige = nil
			n = n + 1
		end
	end
	return n
end

concommand.Add("varen_stop_tout", VS.reservee(function(mj)
	local rates = {}
	local function essayer(nom, f)
		local ok, err = pcall(f)
		if not ok then rates[#rates + 1] = nom .. " (" .. tostring(err) .. ")" end
	end
	essayer("scénario et duel", function() hook.Run("VarenUrgenceServeur") end)
	essayer("effets", function() VS.lancer(mj, "rien", -1) end)
	essayer("solides", function() VS.solides(nil, 0) end)
	local libres = 0
	essayer("joueurs", function() libres = liberer() end)
	net.Start("varen_urgence")
	net.Broadcast()
	VS.dire(mj, "urgence : tout est rendu chez tous, " .. libres .. " joueur(s) encore figé(s) libéré(s), le build reste"
		.. (#rates > 0 and (". Ratés : " .. table.concat(rates, " ; ")) or ""))
end))
hook.Add("ShutDown", "varen_secours_serveur", liberer)
print("[varen_secours_serveur] chargé v1")
