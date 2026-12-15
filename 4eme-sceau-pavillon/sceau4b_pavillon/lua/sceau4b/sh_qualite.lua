-- Niveaux de qualité (15/12, passe d'optimisation). sceau4b_qualite 1|2|3 (client, mémorisé) : 1 minimal, 2 équilibré (défaut), 3 complet
-- = le rendu validé. Le MJ peut imposer un niveau à tous : sceau4b_qualite_mj 1|2|3 (0 = chacun le sien).
-- SCEAU4B.P = paramètres du niveau en vigueur (relus à l'usage, jamais copiés : un changement se voit tout de suite).
SCEAU4B.QP = {
	[1] = { id = 1, dlights = 4, pendule = false, part = 0.3, lacCase = 0.3, vent = 4, spirales = 1, petales = false, pts = 9, fil = 14,
		miroirDecor = 0, miroirCiel = false, nuages = false, cielAz = 48, cielEl = 5, etoiles = 140, scint = false, etincelles = 0,
		eclats = false, porteeLanterne = 3000, lumieresPiece = 2, ondes = 6 },
	[2] = { id = 2, dlights = 6, pendule = true, part = 0.7, lacCase = 0.7, vent = 8, spirales = 2, petales = true, pts = 16, fil = 26,
		miroirDecor = 3000, miroirCiel = true, nuages = true, cielAz = 64, cielEl = 3, etoiles = 280, scint = true, etincelles = 8,
		eclats = true, porteeLanterne = 4500, lumieresPiece = 3, ondes = 14 },
	[3] = { id = 3, dlights = 8, pendule = true, part = 1, lacCase = 1, vent = 10, spirales = 2, petales = true, pts = 24, fil = 36,
		miroirDecor = 1e9, miroirCiel = true, nuages = true, cielAz = 96, cielEl = 2, etoiles = 420, scint = true, etincelles = 99,
		eclats = true, porteeLanterne = 6000, lumieresPiece = 4, ondes = 24 },
}
SCEAU4B.P = SCEAU4B.QP[2]

if SERVER then
	concommand.Add("sceau4b_qualite_mj", function(p, _, args)
		if not SCEAU4B.autorise(p) then return end
		local n = tonumber(args[1])
		if not n or n < 0 or n > 3 or n ~= math.floor(n) then return SCEAU4B.repond(p, "usage : sceau4b_qualite_mj <0 = chacun le sien, 1 minimal, 2 équilibré, 3 complet>") end
		SetGlobalInt("sceau4b_qualite_mj", n)
		SCEAU4B.repond(p, n == 0 and "qualité : chacun règle la sienne (sceau4b_qualite)." or ("qualité imposée à tous : niveau " .. n .. "."))
	end)
	return
end

local cv = CreateClientConVar("sceau4b_qualite", "2", true, false, "Qualité des effets : 1 minimal, 2 équilibré, 3 complet", 1, 3)
local function majP()
	local n = GetGlobalInt("sceau4b_qualite_mj", 0)
	if n < 1 or n > 3 then n = math.Clamp(math.floor(cv:GetInt()), 1, 3) end
	SCEAU4B.P = SCEAU4B.QP[n]
end
hook.Add("Think", "sceau4b_qualite", majP)
majP()
concommand.Add("sceau4b_qualite_info", function()
	print(string.format("[sceau4b] qualité en vigueur : %d (la tienne %d, imposée par le MJ %d)", SCEAU4B.P.id, cv:GetInt(), GetGlobalInt("sceau4b_qualite_mj", 0)))
end)
