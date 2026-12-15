-- Client : test de lévitation automatique.
--   sceau4b_levitation [zone|tout] [marche|course] [segments]    (MJ ; stop pour arrêter)
-- Pour chaque zone (SCEAU4B.ZONES) : tire des segments sur le sol visible (SCEAU4B.solPoints / solVisible), pose le MJ au départ
-- (commande serveur sceau4b_lev_tp), le fait marcher (ou courir) vers l'arrivée en simulant la touche avant, et mesure à chaque image :
--   * les images « en l'air » alors qu'on marche sur un sol continu (OnGround faux sans saut) ;
--   * l'écart entre les pieds et le sol visible (positif = on flotte au-dessus).
-- Verdict d'une zone : OK si l'écart max < 6 u et 0 % d'images en l'air. Rapport : console + data/sceau4b_levitation.txt.
-- Sans mode, les deux (marche puis course). Le MJ doit être au sol, hors noclip. Les segments bloqués (rambarde, prop) sont comptés à part.
local SEUIL_ECART, SEGMENTS_DEFAUT = 6, 4
local PAS_ECHANT = 32
local T                -- état du test (nil = repos)

-- petit générateur déterministe : mêmes segments à chaque essai, sans toucher au hasard du jeu
local graine = 20261215
local function alea()
	graine = (graine * 1103515245 + 12345) % 2147483648
	return graine / 2147483648
end

-- le sol est-il continu de a à b (par pas de 32 u, jamais plus de 20 u de marche vers le haut) ? renvoie la liste des z ou nil
local function cheminContinu(a, b)
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local d = math.sqrt(dx * dx + dy * dy)
	local n = math.max(1, math.floor(d / PAS_ECHANT))
	local zPrec = a[3]
	for i = 1, n do
		local z = SCEAU4B.solVisible(a[1] + dx * i / n, a[2] + dy * i / n, zPrec + 20)
		if not z or zPrec - z > 24 or math.abs(z - zPrec) > 20 then return false end
		zPrec = z
	end
	return true
end

local function tirerSegments(zone, n)
	local pts = SCEAU4B.solPoints(zone)
	local segs = {}
	if #pts < 2 then return segs end
	for _ = 1, n do
		for _ = 1, 80 do
			local a, b = pts[math.floor(alea() * #pts) + 1], pts[math.floor(alea() * #pts) + 1]
			local d = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
			if d > 160 and d < 700 and cheminContinu(a, b) then
				segs[#segs + 1] = { a = a, b = b, d = d }
				break
			end
		end
	end
	return segs
end

local function construireFile(zones, modes, n)
	local file = {}
	for _, mode in ipairs(modes) do
		for _, zone in ipairs(zones) do
			for i, s in ipairs(tirerSegments(zone, n)) do file[#file + 1] = { zone = zone, mode = mode, seg = s, i = i } end
		end
	end
	return file
end

local function resultatDe(zone, mode)
	local k = zone .. "/" .. mode
	local r = T.res[k]
	if not r then
		r = { zone = zone, mode = mode, segs = 0, images = 0, air = 0, ecart = 0, bloques = 0, maxAir = 0 }
		T.res[k] = r
		T.ordre[#T.ordre + 1] = k
	end
	return r
end

local function rapport(interrompu)
	local lignes = { "[sceau4b] LÉVITATION : rapport" .. (interrompu and " (INTERROMPU)" or "") }
	local tout = true
	for _, k in ipairs(T.ordre) do
		local r = T.res[k]
		local pct = r.images > 0 and r.air * 100 / r.images or 0
		local ok = r.images > 0 and r.ecart < SEUIL_ECART and r.air == 0
		tout = tout and ok
		lignes[#lignes + 1] = string.format("  %-16s %-7s : %s | segments %d (bloqués %d) | images %d | en l'air %.1f %% (max %d de suite) | écart max au sol visible %.1f u",
			r.zone, r.mode, ok and "OK     " or "ÉCHEC  ", r.segs, r.bloques, r.images, pct, r.maxAir, r.ecart)
	end
	lignes[#lignes + 1] = tout and "  VERDICT : OK partout (écart < 6 u, 0 % en l'air)." or "  VERDICT : ÉCHEC : au moins une zone lévite ou ne tient pas le sol."
	for _, l in ipairs(lignes) do print(l) end
	file.Write("sceau4b_levitation.txt", os.date("%d/%m/%Y %H:%M:%S\n") .. table.concat(lignes, "\n") .. "\n")
end

local function terminer(interrompu)
	if not T then return end
	hook.Remove("CreateMove", "sceau4b_lev")
	hook.Remove("Think", "sceau4b_lev")
	timer.Remove("sceau4b_lev_depart")
	local t = T
	if #t.ordre > 0 then rapport(interrompu) end
	T = nil
end

local function arreter(msg)
	if msg then print("[sceau4b] test de lévitation : " .. msg) end
	terminer(true)
end

local function origine() return SCEAU4B.etat and SCEAU4B.etat.origine end

-- phase « marche » : une image
local function echantillon(p, o)
	local s = T.cur
	local pos = p:GetPos()
	local dx, dy = pos.x - o.x - s.seg.b[1], pos.y - o.y - s.seg.b[2]
	local reste = math.sqrt(dx * dx + dy * dy)
	local t = CurTime() - s.t0
	local r = resultatDe(s.zone, s.mode)
	if t > 0.3 then
		r.images = r.images + 1
		if not p:OnGround() then
			r.air, s.suite = r.air + 1, (s.suite or 0) + 1
			r.maxAir = math.max(r.maxAir, s.suite)
		else
			s.suite = 0
		end
		local vz = SCEAU4B.solVisible(pos.x - o.x, pos.y - o.y, pos.z - o.z + 30)
		if vz and math.abs(pos.z - o.z - vz) < 100 then r.ecart = math.max(r.ecart, math.abs(pos.z - o.z - vz)) end
	end
	return reste, t, pos
end

local function suivantSegment()
	T.cur = nil
	T.phase = "attente"
	local s = table.remove(T.file, 1)
	if not s then return terminer(false) end
	T.cur = s
	local a = s.seg.a
	local yaw = math.deg(math.atan2(s.seg.b[2] - a[2], s.seg.b[1] - a[1]))
	s.yaw = yaw
	RunConsoleCommand("sceau4b_lev_tp", a[1], a[2], a[3], yaw)
	T.phase = "pose"
	T.tPose = CurTime()
end

local function finSegment(bloque)
	local r = resultatDe(T.cur.zone, T.cur.mode)
	r.segs = r.segs + 1
	if bloque then r.bloques = r.bloques + 1 end
	suivantSegment()
end

local function penser()
	local p, o = LocalPlayer(), origine()
	if not T or not IsValid(p) or not o then return end
	if not p:Alive() or p:GetMoveType() == MOVETYPE_NOCLIP then return arreter("interrompu (mort ou noclip).") end
	local s = T.cur
	if T.phase == "pose" then
		local a = s.seg.a
		local pos = p:GetPos()
		local proche = math.abs(pos.x - o.x - a[1]) < 40 and math.abs(pos.y - o.y - a[2]) < 40
		if proche and p:OnGround() and CurTime() - T.tPose > 0.8 then
			T.phase, s.t0, s.suite, s.pos1, s.t1 = "marche", CurTime(), 0, pos, CurTime()
		elseif CurTime() - T.tPose > 4 then
			finSegment(true)
		end
	elseif T.phase == "marche" then
		local reste, t, pos = echantillon(p, o)
		if reste < 24 then return finSegment(false) end
		if t > s.seg.d / (s.mode == "course" and 250 or 130) + 4 then return finSegment(true) end
		if CurTime() - s.t1 > 1 then
			if pos:Distance(s.pos1) < 8 then return finSegment(true) end
			s.pos1, s.t1 = pos, CurTime()
		end
	end
end

local function mouvement(cmd)
	if not T or T.phase ~= "marche" or not T.cur then return end
	local p, o = LocalPlayer(), origine()
	if not o then return end
	local s = T.cur
	local pos = p:GetPos()
	local yaw = math.deg(math.atan2(o.y + s.seg.b[2] - pos.y, o.x + s.seg.b[1] - pos.x))
	cmd:ClearMovement()
	cmd:ClearButtons()
	cmd:SetViewAngles(Angle(0, yaw, 0))
	cmd:SetForwardMove(10000)
	if s.mode == "course" then cmd:SetButtons(IN_SPEED) end
end

local function lancer(zones, modes, n)
	local p = LocalPlayer()
	if not IsValid(p) or not p:Alive() then return end
	if not (p:IsAdmin() or p:IsListenServerHost()) then return print("[sceau4b] test de lévitation réservé au MJ.") end
	if not (SCEAU4B.etat and SCEAU4B.etat.pose) then return print("[sceau4b] décor non posé.") end
	if p:GetMoveType() == MOVETYPE_NOCLIP then return print("[sceau4b] sors du noclip avant le test.") end
	print("[sceau4b] lévitation : lecture du sol visible (quelques secondes)...")
	SCEAU4B.solConstruire()
	local file = construireFile(zones, modes, n)
	if #file == 0 then return print("[sceau4b] lévitation : aucun segment praticable trouvé.") end
	T = { file = file, res = {}, ordre = {}, phase = "attente" }
	print(string.format("[sceau4b] lévitation : %d segments (%s ; %s). Ne touche à rien : le MJ marche seul. sceau4b_levitation stop pour arrêter.",
		#file, table.concat(zones, ", "), table.concat(modes, " + ")))
	hook.Add("CreateMove", "sceau4b_lev", mouvement)
	hook.Add("Think", "sceau4b_lev", penser)
	suivantSegment()
end

concommand.Add("sceau4b_levitation", function(_, _, args)
	if args[1] == "stop" then return arreter(T and "arrêté." or "aucun test en cours.") end
	if T then return print("[sceau4b] un test est déjà en cours (sceau4b_levitation stop).") end
	local zones, modes, n = {}, {}, SEGMENTS_DEFAUT
	for _, a in ipairs(args) do
		if a == "marche" or a == "course" then modes[#modes + 1] = a
		elseif a == "tout" then zones = table.Copy(SCEAU4B.ZONES_ORDRE)
		elseif SCEAU4B.ZONES[a] then zones[#zones + 1] = a
		elseif tonumber(a) then n = math.Clamp(math.floor(tonumber(a)), 1, 12)
		else return print("[sceau4b] usage : sceau4b_levitation [" .. table.concat(SCEAU4B.ZONES_ORDRE, "|") .. "|tout] [marche|course] [segments]") end
	end
	if #zones == 0 then zones = table.Copy(SCEAU4B.ZONES_ORDRE) end
	if #modes == 0 then modes = { "marche", "course" } end
	lancer(zones, modes, n)
end)
