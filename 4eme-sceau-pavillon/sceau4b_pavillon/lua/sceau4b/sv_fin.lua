-- Serveur : les trois fins. MJ : sceau4b_fin <stabiliser|relais|couper|reset>.
--   stabiliser : aube claire        relais : aube grise        couper : noir total (les lanternes s'éteignent une à une)
-- Les filaments se rétractent (client), le bassin prend son état final, les anneaux se calment, le temps glisse.
-- Dernier plan, 16 s plus tard : une seule goutte dans le bassin.
local DELAI_GOUTTE = 16
local MINUTEUR = "sceau4b_fin_goutte"

local FINS = {
	stabiliser = { bassin = "stabiliser", temps = "aube", texte = "fin : bassin stabilisé, aube claire." },
	relais = { bassin = "relayer", temps = "aube", texte = "fin : relais en place, aube grise." },
	couper = { bassin = "couper", temps = "nuit", texte = "fin : Kuga coupé, noir total." },
}

local function allerAu(temps)
	local ph = SCEAU4B.phaseJour()
	if temps == "nuit" then return SCEAU4B.heureVers(0.75) end
	if ph >= 0.2 then SCEAU4B.heureVers(1.0) end      -- l'aube : phase 0 (= 1) ; déjà le matin : on y reste
end

local function goutteFinale()
	if GetGlobalString("sceau4b_fin", "") == "" or not SCEAU4B.etat.pose then return end
	SetGlobalFloat("sceau4b_goutte", CurTime())
	timer.Simple(SCEAU4B.GOUTTE_CHUTE, function() SCEAU4B.onde(0, 0, 1) end)
end

concommand.Add("sceau4b_fin", function(p, _, args)
	if not SCEAU4B.autorise(p) then return end
	if not SCEAU4B.etat.pose then return SCEAU4B.repond(p, "décor non posé.") end
	local nom = string.lower(args[1] or "")
	timer.Remove(MINUTEUR)
	if nom == "reset" then
		SetGlobalString("sceau4b_fin", "")
		RunConsoleCommand("sceau4b_bassin", "reset")
		return SCEAU4B.repond(p, "fin annulée.")
	end
	local fin = FINS[nom]
	if not fin then return SCEAU4B.repond(p, "usage : sceau4b_fin <stabiliser|relais|couper|reset>") end
	SetGlobalString("sceau4b_fin", nom)
	SetGlobalFloat("sceau4b_fin_t", CurTime())
	RunConsoleCommand("sceau4b_bassin", fin.bassin)
	RunConsoleCommand("sceau4b_anneaux", "reset")
	allerAu(fin.temps)
	timer.Create(MINUTEUR, DELAI_GOUTTE, 1, goutteFinale)
	SCEAU4B.repond(p, fin.texte)
end)

hook.Add("PostCleanupMap", "sceau4b_fin", function() SetGlobalString("sceau4b_fin", "") end)
