-- cinématique pour tout le monde en même temps. Console (admin) : iker_cine_tous   iker_cine_tous 0 (arrêter)
local DELAI = 4                                   -- secondes laissées à chacun pour recevoir l'heure du départ
concommand.Add("iker_cine_tous", function(ply, _, args)
	if IsValid(ply) and not ply:IsAdmin() then return end
	SetGlobalFloat("iker_cine", args[1] == "0" and 0 or CurTime() + DELAI)
	print("[iker_cine_tous] " .. (args[1] == "0" and "arrêtée" or "départ dans " .. DELAI .. " s"))
end)
