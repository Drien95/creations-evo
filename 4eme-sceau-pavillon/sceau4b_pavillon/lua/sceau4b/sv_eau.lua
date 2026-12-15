-- Ondes de l'eau : un seul événement serveur (centre, force), chaque client dessine l'anneau.
util.AddNetworkString("sceau4b_onde")

function SCEAU4B.onde(x, y, force)
	if not SCEAU4B.etat.pose then return end
	net.Start("sceau4b_onde")
	net.WriteFloat(x)
	net.WriteFloat(y)
	net.WriteFloat(math.Clamp(force, 0.1, 3))
	local qui = SCEAU4B.destinataires()
	if #qui > 0 then net.Send(qui) else net.Abort() end
end

-- la goutte qui tombe du centre des anneaux dans le bassin : les clients la voient tomber, l'onde part à l'impact
timer.Create("sceau4b_goutte_bassin", SCEAU4B.GOUTTE_PERIODE, 0, function()
	if not SCEAU4B.etat.pose or GetGlobalString("sceau4b_fin", "") ~= "" then return end   -- à la fin : plus de gouttes régulières
	SetGlobalFloat("sceau4b_goutte", CurTime())
	timer.Simple(SCEAU4B.GOUTTE_CHUTE, function() SCEAU4B.onde(0, 0, 1) end)
end)

-- MJ : sceau4b_onde [x y force], coordonnées du décor
concommand.Add("sceau4b_onde", function(p, _, args)
	if IsValid(p) and not (p:IsAdmin() or p:IsListenServerHost()) then return end
	SCEAU4B.onde(tonumber(args[1]) or 0, tonumber(args[2]) or 0, tonumber(args[3]) or 2)
end)
