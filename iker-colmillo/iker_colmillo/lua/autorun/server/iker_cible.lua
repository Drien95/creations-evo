-- Marquer Iker : seul lui vit le genjutsu d'entrée (donc le TP dans la grotte). Les autres voient le décor.
-- Console (admin) : iker_cible <SteamID | SteamID64>    iker_cible 0 (plus personne de marqué, tout le monde
-- retrouve le genjutsu)    iker_cible (affiche qui est marqué)
local cible = "" -- SteamID64

local function repondre(ply, texte)
	if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, "[iker_cible] " .. texte) end
	print("[iker_cible] " .. texte)
end

local function appliquer(p)
	local lui = cible == "" or p:SteamID64() == cible
	p:ConCommand("iker_genjutsu_auto " .. (lui and "1" or "0"))
end

local function marque()
	for _, p in ipairs(player.GetAll()) do
		if p:SteamID64() == cible then return p end
	end
end

IKER_CIBLE = marque -- le joueur marqué, ou nil (iker_lancer)

concommand.Add("iker_cible", function(ply, _, _, ligne)
	if IsValid(ply) and not ply:IsAdmin() then return repondre(ply, "réservé aux admins") end
	-- la console coupe un SteamID à chaque « : » : on reprend la ligne entière
	local texte = string.upper(string.Trim(string.Replace(ligne or "", '"', "")))
	if texte == "" then
		local p = marque()
		return repondre(ply, cible == "" and "personne de marqué" or "marqué : " .. (p and p:Nick() or cible .. " (absent)"))
	end
	if texte ~= "0" then
		local id = string.match(texte, "^STEAM_[0-5]:[01]:%d+$") and util.SteamIDTo64(texte)
			or string.match(texte, "^7656%d%d%d%d%d%d%d%d%d%d%d%d%d$")
		if not id then return repondre(ply, "SteamID attendu (STEAM_0:1:123 ou 7656…), reçu : " .. texte) end
		cible = id
	else
		cible = ""
	end
	for _, p in ipairs(player.GetAll()) do appliquer(p) end
	SetGlobalString("iker_regard", cible) -- le loup le fixe, lui
	local p = marque()
	repondre(ply, cible == "" and "marque retirée" or "marqué : " .. (p and p:Nick() or cible .. " (pas encore connecté)"))
end)

hook.Add("PlayerInitialSpawn", "iker_cible", function(p)
	timer.Simple(5, function() if IsValid(p) and cible ~= "" then appliquer(p) end end)
end)
