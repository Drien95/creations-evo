-- Serveur : sceau4b_voix <id|effacer>. Valide l'id (liste fermée) et diffuse l'id seul : le texte vit côté client.
util.AddNetworkString("sceau4b_voix")

concommand.Add("sceau4b_voix", function(p, _, args)
	if not SCEAU4B.autorise(p) then return end
	local id = string.lower(args[1] or "")
	if id ~= "effacer" and not SCEAU4B.VOIX[id] then
		return SCEAU4B.repond(p, "usage : sceau4b_voix <n3|n6..n9|r1..r15|effacer>")
	end
	net.Start("sceau4b_voix")
	net.WriteString(id)
	local qui = SCEAU4B.destinataires()
	if #qui > 0 then net.Send(qui) else net.Abort() end
end)
