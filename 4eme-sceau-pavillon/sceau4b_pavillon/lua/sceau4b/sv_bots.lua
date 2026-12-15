-- Serveur : bots de test de charge (80 joueurs). Réservé au MJ / console. Rien ne tourne tant qu'aucun bot n'existe.
--   sceau4b_bots N   : ajoute des bots (au plus 79 au total) autour de toi, répartis dans un rayon de 900 u ; ils marchent au hasard
--   sceau4b_bots 0   : retire tous les bots de test
-- Le solo n'a qu'une place : lance d'abord un serveur local à 80 places (voir sceau4b_bots sans argument).
local PREFIXE = "S4B_bot_"
local RAYON, MAX_TOTAL = 900, 79

local function bots()
	local liste = {}
	for _, p in ipairs(player.GetBots()) do
		if p.sceau4b_bot then liste[#liste + 1] = p end
	end
	return liste
end

local function retirerTous()
	local n = 0
	for _, p in ipairs(bots()) do
		p:Kick("test de charge terminé")
		n = n + 1
	end
	hook.Remove("StartCommand", "sceau4b_bots")
	timer.Remove("sceau4b_bots_cap")
	return n
end

-- marche au hasard : cap tiré toutes les 1,5 à 3,5 s (par bot), un saut de temps en temps ; aucun travail côté addon en dehors de ça
local function marcher(p, cmd)
	if not p.sceau4b_bot or not p:IsBot() then return end
	local t = CurTime()
	if t >= (p.sceau4b_cap_fin or 0) then
		p.sceau4b_cap_fin = t + 1.5 + math.random() * 2
		p.sceau4b_cap = Angle(0, math.random() * 360, 0)
		p.sceau4b_saut = math.random() < 0.2
	end
	cmd:ClearMovement()
	cmd:ClearButtons()
	cmd:SetViewAngles(p.sceau4b_cap or angle_zero)
	cmd:SetForwardMove(p:GetWalkSpeed())
	if p.sceau4b_saut then cmd:SetButtons(IN_JUMP) end
end

concommand.Add("sceau4b_bots", function(p, _, args)
	if not SCEAU4B.autorise(p) then return end
	local n = tonumber(args[1])
	if not n then
		return SCEAU4B.repond(p, string.format("bots : %d actuellement (places du serveur : %d). Usage : sceau4b_bots <N> | 0 pour les retirer. Pour 80 places : « maxplayers 80 » puis « map gm_flatgrass » dans la console, puis recharger l'addon et reposer le décor.",
			#bots(), game.MaxPlayers()))
	end
	if n <= 0 then return SCEAU4B.repond(p, retirerTous() .. " bot(s) retiré(s).") end
	local libres = game.MaxPlayers() - #player.GetAll()
	n = math.min(math.floor(n), MAX_TOTAL - #bots(), libres)
	if n <= 0 then
		return SCEAU4B.repond(p, string.format("aucune place libre pour un bot (places %d, joueurs %d). Passe en serveur local multijoueur : maxplayers 80 puis map.", game.MaxPlayers(), #player.GetAll()))
	end
	local base = IsValid(p) and p:GetPos() or (SCEAU4B.etat.origine or vector_origin)
	local faits = 0
	for i = 1, n do
		local b = player.CreateNextBot(PREFIXE .. (#bots() + 1))
		if not IsValid(b) then break end
		b.sceau4b_bot = true
		local a = math.random() * math.pi * 2
		local r = math.sqrt(math.random()) * RAYON
		b:SetPos(base + Vector(math.cos(a) * r, math.sin(a) * r, 8))
		faits = faits + 1
	end
	hook.Add("StartCommand", "sceau4b_bots", marcher)
	SCEAU4B.repond(p, string.format("%d bot(s) ajouté(s) (%d au total). Mesure : sceau4b_perf côté client (6 s) ; côté serveur : status / net_graph 4 / « sv_stats » ; retirer : sceau4b_bots 0.", faits, #bots()))
end)

hook.Add("ShutDown", "sceau4b_bots_fin", retirerTous)
