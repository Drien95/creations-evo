-- Serveur : MJ, sceau4b_anneaux <lent|emballer|exploser|reset>. L'état tient dans deux flottants globaux.
local MINUTEUR = "sceau4b_boum"

local function regler(acc, boum)
	SetGlobalFloat("sceau4b_acc", acc)
	SetGlobalFloat("sceau4b_boum", boum)
	timer.Remove(MINUTEUR)
	if boum > 0 then
		timer.Create(MINUTEUR, math.max(boum - CurTime(), 0.01), 1, function() SCEAU4B.onde(0, 0, 3) end)
	end
end

local ORDRES = {
	lent = function() regler(0, 0) return "anneaux : rotation lente." end,
	reset = function() regler(0, 0) return "anneaux remis en place." end,
	emballer = function()
		if GetGlobalFloat("sceau4b_boum", 0) > 0 then return "déjà lancés : sceau4b_anneaux reset d'abord." end
		regler(CurTime(), CurTime() + SCEAU4B.DUREE_ACC)
		return "les anneaux s'emballent : explosion dans 14 s."
	end,
	exploser = function()
		local boum = GetGlobalFloat("sceau4b_boum", 0)
		if boum > 0 and boum <= CurTime() then return "déjà explosés : sceau4b_anneaux reset d'abord." end
		-- emballement en cours : acc avancé d'autant que l'explosion, la phase reste celle de la pleine vitesse
		regler(boum > 0 and CurTime() - SCEAU4B.DUREE_ACC or 0, CurTime())
		return "explosion des anneaux."
	end,
}

concommand.Add("sceau4b_anneaux", function(p, _, args)
	if not SCEAU4B.autorise(p) then return end
	if not SCEAU4B.etat.pose then return SCEAU4B.repond(p, "décor non posé.") end
	local ordre = ORDRES[args[1] or ""]
	if not ordre then return SCEAU4B.repond(p, "usage : sceau4b_anneaux lent|emballer|exploser|reset") end
	SCEAU4B.repond(p, ordre())
end)

hook.Add("PostCleanupMap", "sceau4b_anneaux", function() regler(0, 0) end)
