-- Où en est la scène, pour que le panneau du maître de jeu montre quoi faire ensuite. Lecture seule : ne change rien.
-- Publié dans GetGlobalString("iker_etape") ; les phrases et les boutons sont dans iker_panneau_cl.lua.

-- le premier état vrai l'emporte : ce qui se joue d'abord, puis ce qui reste à préparer
local function etape()
	local jeu = IKER_EM and IKER_EM.etat and IKER_EM.etat()
	if jeu and jeu ~= "fin" then return jeu end
	if CurTime() < (IKER_GENJUTSU_JUSQUA or 0) then return "genjutsu" end
	local qui = IKER_CIBLE and IKER_CIBLE()
	local repere = IKER_REPERE_POS and IKER_REPERE_POS()
	-- la grotte flotte au-dessus du décor
	if IsValid(qui) and repere and qui:GetPos().z > repere.z + 1200 then return "grotte" end
	if jeu == "fin" then return "fin" end
	if #ents.FindByClass("iker_solide") == 0 then return "solide" end
	if not IsValid(qui) then return "marquer" end
	if GetGlobalInt("iker_scene", 0) == 0 then return "scene" end
	return "lancer"
end

timer.Create("iker_etape", 0.5, 0, function() SetGlobalString("iker_etape", etape()) end)
