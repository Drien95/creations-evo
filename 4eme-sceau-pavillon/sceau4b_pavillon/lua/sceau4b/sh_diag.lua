-- Partagé : diagnostic du sol sous les pieds (lévitation).
--   sceau4b_diag_sol             : une ligne client (ce que CE client voit sous ses pieds), puis une ligne serveur
--   sceau4b_diag_sol_suivi 1|0   : suivi chaque seconde, client contre serveur ; les écarts sont marqués « ANOMALIE »
--                                   et recopiés dans data/sceau4b_diag_sol.txt
--   sceau4b_diag_sol_sv          : ligne serveur seule
-- Le client envoie ce qu'il voit (position, au sol, pas de marche, trace vers le bas, coques solides sous les pieds),
-- le serveur répond avec les mêmes mesures et l'écart de position : rien n'est écrit dans le tchat.
local CLASSE = SCEAU4B.CLASSE
local MINS, MAXS = Vector(-16, -16, 0), Vector(16, 16, 72)

-- nombre de coques (entités de coques) solides / non solides dans la boîte sous les pieds
function SCEAU4B.coquesSousPieds(pos)
	local solides, vides = 0, 0
	for _, e in ipairs(ents.FindInBox(pos + Vector(-40, -40, -80), pos + Vector(40, 40, 8))) do
		if IsValid(e) and e:GetClass() == CLASSE then
			if bit.band(e:GetSolidFlags(), FSOLID_NOT_SOLID) ~= 0 then vides = vides + 1 else solides = solides + 1 end
		end
	end
	return solides, vides
end

-- mesures de CE côté pour un joueur : { ground, step, z (relatif), traceZ (relatif), visZ (relatif ou nil), solides, vides }
function SCEAU4B.mesureSol(p)
	local o = (SCEAU4B.etat and SCEAU4B.etat.origine) or vector_origin
	local pos = p:GetPos()
	local tr = util.TraceHull({ start = pos + Vector(0, 0, 40), endpos = pos - Vector(0, 0, 200), mins = MINS, maxs = MAXS,
		filter = p, mask = MASK_PLAYERSOLID })
	local vis = SCEAU4B.solVisible(pos.x - o.x, pos.y - o.y, pos.z - o.z + 40)
	local s, v = SCEAU4B.coquesSousPieds(pos)
	return { ground = p:OnGround(), step = p:GetStepSize(), z = pos.z - o.z, traceZ = tr.HitPos.z - o.z, visZ = vis,
		solides = s, vides = v, pos = pos, vit = p:GetVelocity():Length2D() }
end

local function texte(c, m)
	return string.format("%s : sol %s, pas %d, pieds z %.1f, trace z %.1f, sol visible %s, coques solides %d / non solides %d",
		c, m.ground and "oui" or "NON", m.step, m.z, m.traceZ, m.visZ and string.format("%.1f", m.visZ) or "aucun", m.solides, m.vides)
end

if SERVER then
	util.AddNetworkString("sceau4b_dsol_q")
	util.AddNetworkString("sceau4b_dsol_r")

	concommand.Add("sceau4b_diag_sol_sv", function(p)
		if not IsValid(p) or not SCEAU4B.autorise(p) then return end
		SCEAU4B.repond(p, texte("serveur", SCEAU4B.mesureSol(p)))
	end)

	net.Receive("sceau4b_dsol_q", function(_, p)
		if not IsValid(p) or not SCEAU4B.autorise(p) then return end
		local posC, solC = net.ReadVector(), net.ReadBool()
		local m = SCEAU4B.mesureSol(p)
		net.Start("sceau4b_dsol_r")
		net.WriteBool(m.ground)
		net.WriteUInt(m.step, 8)
		net.WriteFloat(m.z)
		net.WriteFloat(m.traceZ)
		net.WriteFloat(m.visZ or -99999)
		net.WriteUInt(math.min(m.solides, 255), 8)
		net.WriteUInt(math.min(m.vides, 255), 8)
		net.WriteFloat(m.pos:Distance(posC))
		net.WriteBool(solC)
		net.Send(p)
	end)
	return
end

local suivi = false
local anomalies, secondes = 0, 0
local dernierClient

local function ecrire(ligne)
	file.Append("sceau4b_diag_sol.txt", os.date("%H:%M:%S ") .. ligne .. "\n")
end

local function verdict(c, s, ecart, ground)
	local liste = {}
	if c.step ~= s.step then liste[#liste + 1] = string.format("pas de marche client %d / serveur %d", c.step, s.step) end
	if ground ~= s.ground and math.abs(c.vit or 0) < 5 then liste[#liste + 1] = "client et serveur ne sont pas d'accord sur le sol" end
	if not c.ground and s.ground then liste[#liste + 1] = "CLIENT EN L'AIR alors que le serveur est au sol" end
	if c.visZ and math.abs(c.traceZ - c.visZ) > 6 and c.z - c.visZ < 30 then
		liste[#liste + 1] = string.format("trace client %.1f u d'écart au sol visible", c.traceZ - c.visZ)
	end
	if s.visZ and math.abs(s.traceZ - s.visZ) > 6 and s.z - s.visZ < 30 then
		liste[#liste + 1] = string.format("trace serveur %.1f u d'écart au sol visible", s.traceZ - s.visZ)
	end
	if c.visZ and c.z - c.visZ < 30 and c.solides == 0 then liste[#liste + 1] = "AUCUNE coque solide côté client sous les pieds" end
	if s.visZ and s.z - s.visZ < 30 and s.solides == 0 then liste[#liste + 1] = "AUCUNE coque solide côté serveur sous les pieds" end
	if (c.vit or 0) < 20 and ecart > 24 then liste[#liste + 1] = string.format("position client / serveur : %.0f u d'écart à l'arrêt", ecart) end
	return liste
end

local function lireReponse()
	local s = { ground = net.ReadBool(), step = net.ReadUInt(8), z = net.ReadFloat(), traceZ = net.ReadFloat() }
	local v = net.ReadFloat()
	s.visZ = v > -99990 and v or nil
	s.solides, s.vides = net.ReadUInt(8), net.ReadUInt(8)
	local ecart, groundClient = net.ReadFloat(), net.ReadBool()
	return s, ecart, groundClient
end

net.Receive("sceau4b_dsol_r", function()
	local c = dernierClient
	if not c then return end
	local s, ecart, groundClient = lireReponse()
	if not suivi then
		print("[sceau4b] " .. texte("client", c))
		print("[sceau4b] " .. texte("serveur", s) .. string.format(" ; écart de position %.0f u", ecart))
		return
	end
	secondes = secondes + 1
	local liste = verdict(c, s, ecart, groundClient)
	local ligne = string.format("[sceau4b] suivi %3d s | client %s pas %d z %.1f trace %.1f | serveur %s pas %d z %.1f trace %.1f | visible %s | coques c %d s %d | ecart %.0f u%s",
		secondes, c.ground and "SOL" or "AIR", c.step, c.z, c.traceZ, s.ground and "SOL" or "AIR", s.step, s.z, s.traceZ,
		c.visZ and string.format("%.1f", c.visZ) or "-", c.solides, s.solides, ecart, #liste > 0 and (" | ANOMALIE : " .. table.concat(liste, " ; ")) or "")
	print(ligne)
	if #liste > 0 then
		anomalies = anomalies + 1
		ecrire(ligne)
	end
end)

local function envoyer()
	local p = LocalPlayer()
	if not IsValid(p) or not p:Alive() then return end
	dernierClient = SCEAU4B.mesureSol(p)
	net.Start("sceau4b_dsol_q")
	net.WriteVector(p:GetPos())
	net.WriteBool(p:OnGround())
	net.SendToServer()
end

concommand.Add("sceau4b_diag_sol", function()
	if not (SCEAU4B.etat and SCEAU4B.etat.pose) then return print("[sceau4b] décor non posé.") end
	suivi = false
	envoyer()
end)

concommand.Add("sceau4b_diag_sol_suivi", function(_, _, args)
	local veut = args[1] ~= "0"
	timer.Remove("sceau4b_diag_sol_suivi")
	if not veut then
		if suivi then print(string.format("[sceau4b] suivi du sol arrêté : %d anomalie(s) sur %d s (détail dans data/sceau4b_diag_sol.txt).", anomalies, secondes)) end
		suivi = false
		return
	end
	if not (SCEAU4B.etat and SCEAU4B.etat.pose) then return print("[sceau4b] décor non posé.") end
	SCEAU4B.solConstruire()
	suivi, anomalies, secondes = true, 0, 0
	timer.Create("sceau4b_diag_sol_suivi", 1, 0, envoyer)
	print("[sceau4b] suivi du sol : une ligne par seconde (sceau4b_diag_sol_suivi 0 pour arrêter).")
end)
