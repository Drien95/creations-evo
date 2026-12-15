-- Serveur : signes des 3 vagues. MJ : sceau4b_vague <0|1|2|3> (0 = calme).
local function regler(n)
	SetGlobalInt("sceau4b_vague", n)
	SetGlobalFloat("sceau4b_vague_t", CurTime())
end

concommand.Add("sceau4b_vague", function(p, _, args)
	if not SCEAU4B.autorise(p) then return end
	if not SCEAU4B.etat.pose then return SCEAU4B.repond(p, "décor non posé.") end
	local n = tonumber(args[1])
	if not n or n ~= math.floor(n) or n < 0 or n > 3 then return SCEAU4B.repond(p, "usage : sceau4b_vague <0|1|2|3>") end
	regler(n)
	-- l'horloge du récit : vague 1 au soir, vague 2 de nuit, vague 3 dans le noir (la lumière baisse côté client)
	if n == 1 then SCEAU4B.heureVers(0.5) elseif n >= 2 then SCEAU4B.heureVers(0.75) end
	SCEAU4B.repond(p, n == 0 and "vagues : calme." or "vague " .. n .. ".")
end)

-- vague 1 : le bassin bat, les ondes se suivent
timer.Create("sceau4b_vague_ondes", 1.2, 0, function()
	if GetGlobalInt("sceau4b_vague", 0) == 1 and SCEAU4B.etat.pose then SCEAU4B.onde(0, 0, 2) end
end)

hook.Add("PostCleanupMap", "sceau4b_ambiance", function() regler(0) end)
