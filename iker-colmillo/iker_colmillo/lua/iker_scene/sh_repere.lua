-- Le build d'Iker se reconnaît à sa GRAVURE (3 marques sur le prop repère), plus au « premier prop posé ».
-- Le serveur cherche et publie la position (aucun souci de visibilité côté client) ; repère disparu = tout s'éteint.
-- Console (admin) : iker_stop (éteint tout, le build reste)   iker_effacer (2 fois en 10 s : éteint et retire le build)
local G = include("iker_scene/sh_gravure.lua")
local REPERE = "models/hunter/plates/plate1x1.mdl"
local MARQUES = {   -- gravure d'usine (outils/gravure.py), relative au prop repère
  { modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(-32.7, 19.5, 3.5), lacet = 14.9, couleur = { 52, 94, 61 } },
  { modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(21.6, 34.2, 3.5), lacet = 47.7, couleur = { 232, 221, 57 } },
  { modele = "models/hunter/plates/plate025x025.mdl", pos = Vector(-6.5, -1.2, 3.5), lacet = 41.5, couleur = { 101, 44, 238 } },
}

-- position du repère gravé, ou nil
function IKER_REPERE_POS()
	local v = GetGlobalVector("iker_repere", vector_origin)
	if v ~= vector_origin then return v end
end
if CLIENT then return end

local function chercher()
	local t = G.chercher(REPERE, MARQUES, 2)[1]
	return t and t.repere
end

local arret_en_cours = false
function IKER_ARRETER()
	if arret_en_cours then return end -- domaine.Fermer peut rappeler cette fonction
	arret_en_cours = true
	for _, nom in ipairs({ "iker_machoire", "iker_machoire_ouvre", "iker_trou", "iker_hurle", "iker_cine", "iker_echo" }) do
		SetGlobalFloat(nom, 0)
	end
	concommand.Run(NULL, "iker_genjutsu_grotte", { "0" })
	concommand.Run(NULL, "iker_grotte", { "0" })
	concommand.Run(NULL, "iker_solide", { "0" })
	if IKER_EM then concommand.Run(NULL, "iker_em_stop", {}) end -- le parcours et la fin (iker_echo_meute)
	if domaine and domaine.Fermer then domaine.Fermer() end
	for _, p in ipairs(player.GetAll()) do p:ConCommand("iker_genjutsu 0") end
	arret_en_cours = false
	print("[iker] tout est éteint")
end

local present = false
timer.Create("iker_repere", 0.5, 0, function()
	local r = chercher()
	SetGlobalVector("iker_repere", r and r:GetPos() or vector_origin)
	if present and not r then IKER_ARRETER() end
	present = r ~= nil
end)

local function repondre(ply, texte)
	if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, "[iker] " .. texte) end
	print("[iker] " .. texte)
end
local function admin(ply) return not IsValid(ply) or ply:IsAdmin() end

concommand.Add("iker_stop", function(ply)
	if not admin(ply) then return repondre(ply, "réservé aux admins") end
	IKER_ARRETER()
	repondre(ply, "tout est éteint (le build reste)")
end)

local confirme = 0
local function effacer(ply)
	if not admin(ply) then return repondre(ply, "réservé aux admins") end
	if CurTime() > confirme then
		confirme = CurTime() + 10
		return repondre(ply, "effacer le build d'Iker ? Retape la commande dans les 10 s")
	end
	confirme = 0
	IKER_ARRETER()
	local n = 0
	for _, t in ipairs(G.chercher(REPERE, MARQUES, 2)) do
		for _, marque in ipairs(MARQUES) do
			local e = G.trouverMarque(t.repere, marque)
			if e then e:Remove() n = n + 1 end
		end
		t.repere:Remove()
		n = n + 1
	end
	repondre(ply, "build effacé (" .. n .. " props)")
end
concommand.Add("iker_effacer", effacer)
