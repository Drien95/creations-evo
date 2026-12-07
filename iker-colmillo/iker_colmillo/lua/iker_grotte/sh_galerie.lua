-- forme de la galerie et entité solide, partagées : le serveur et le client calculent les mêmes parois
return function(peintures)
	local G = { CLASSE = "iker_grotte", PAS = 520, W = 190, H = 260, LONG = 7 * 520, peintures = peintures }
	local W, H, LONG = G.W, G.H, G.LONG
	local HAUT = Vector(0, 0, 1)

	-- repère d'une grotte : origine, avant, côté
	function G.repere(origine, cap)
		local F = Angle(0, cap, 0):Forward()
		return { O = origine, F = F, R = Vector(F.y, -F.x, 0) }
	end
	function G.centre(g, s) return g.O + g.F * s + g.R * (90 * math.sin(s / 620)) end
	local function bosse(s, a) return 0.06 * math.sin(s * 0.021 + a * 5) + 0.04 * math.sin(s * 0.057 - a * 11) end
	-- a = 0 au pied droit, pi au pied gauche ; retrait = distance en avant de la roche (négatif : dans la roche)
	function G.paroi(g, s, a, retrait)
		local n = bosse(s, a)
		local x = math.cos(a) * (W * (1 + n) - retrait)
		local z = math.max(0, math.sin(a)) ^ 0.6 * (H * (1 + n) - retrait)
		return G.centre(g, s) + g.R * x + HAUT * z
	end
	function G.cote(n) return n % 2 == 1 and -1 or 1 end
	function G.abscisse(g, pos) return (pos - g.O):Dot(g.F) end
	function G.dedans(g, pos)
		local s = G.abscisse(g, pos)
		if s < -230 or s > LONG + 230 then return false end
		local ecart = pos - G.centre(g, s)
		return math.abs(ecart:Dot(g.R)) < W + 25 and ecart.z > -60 and ecart.z < H + 40
	end

	-- sol de la galerie au-dessus du terrain : l'herbe ne perce plus, et la grotte tient aussi posée en l'air
	G.SOL = 8
	-- passage : la dernière paroi (s = FOND) donne sur la tanière. Sortie = ce point, relatif au repère de la scène
	G.FOND, G.PORTE_L, G.PORTE_H = LONG + 220, 80, 170
	G.SORTIE, G.SORTIE_CAP = Vector(380, -2900, 325), 90
	-- place de la grotte, fixe et dans la zone de build : au-dessus de la tanière, sous le plafond (1985)
	G.GROTTE, G.GROTTE_CAP = Vector(-1820, -1500, 1600), 0
	-- origine de la scène : même calcul que le script de la scène (sol du monde sous le premier prop)
	function G.origine_scene()
		local c = IKER_REPERE_POS()
		if not c then return nil end
		local z = util.TraceLine({ start = c + Vector(0, 0, 300), endpos = c - Vector(0, 0, 3000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
		return Vector(c.x, c.y, z)
	end
	-- passage rigide grotte vers tanière : un même mouvement pour la vue (client) et la traversée (serveur)
	function G.passage(g, cap, sortie)
		local seuil = G.centre(g, G.FOND - 24) + HAUT * G.SOL
		local delta = G.SORTIE_CAP - cap
		return { seuil = seuil, sortie = sortie, delta = delta, fenetre = G.centre(g, G.FOND - 1) + HAUT * G.SOL }
	end
	function G.tourner(v, degres)
		local r = Vector(v.x, v.y, v.z)
		r:Rotate(Angle(0, degres, 0))
		return r
	end
	function G.vers_taniere(p, pos) return p.sortie + G.tourner(pos - p.seuil, p.delta) end
	-- contour de la porte, a = 0 à droite, pi à gauche, dans le repère de la dernière paroi
	function G.porte(g, a)
		local z = math.max(0, math.sin(a)) ^ 0.6 * G.PORTE_H
		return G.centre(g, G.FOND - 1) + g.R * (math.cos(a) * G.PORTE_L) + HAUT * (G.SOL + z)
	end

	-- coques convexes, en coordonnées relatives à l'origine
	function G.coques(g, porche)
		local coques = {}
		local function boite(centre, avant, cote, mini, maxi)            -- mini, maxi : (avant, côté, haut)
			local c = {}
			for _, a in ipairs({ mini[1], maxi[1] }) do
				for _, b in ipairs({ mini[2], maxi[2] }) do
					for _, h in ipairs({ mini[3], maxi[3] }) do c[#c + 1] = centre + avant * a + cote * b + HAUT * h - g.O end
				end
			end
			coques[#coques + 1] = c
		end
		for i = 0, 33 do                                                 -- le sol
			local u, v = -220 + (LONG + 440) * i / 34, -220 + (LONG + 440) * (i + 1) / 34
			local c = {}
			for _, s in ipairs({ u, v }) do
				for _, x in ipairs({ -W - 10, W + 10 }) do
					for _, z in ipairs({ -24, G.SOL }) do c[#c + 1] = G.centre(g, s) + g.R * x + HAUT * z - g.O end
				end
			end
			coques[#coques + 1] = c
		end
		if porche then                                                   -- la roche du côté tanière : flancs et fond
			local F = Angle(0, G.SORTIE_CAP, 0):Forward()
			local R = Vector(F.y, -F.x, 0)
			boite(porche, F, R, { -170, G.PORTE_L + 4, -20 }, { -6, 200, 300 })
			boite(porche, F, R, { -170, -200, -20 }, { -6, -G.PORTE_L - 4, 300 })
			boite(porche, F, R, { -200, -200, -20 }, { -150, 200, 300 })
		end
		local s0, s1, nS, nA = -220, LONG + 220, 34, 8
		for i = 0, nS - 1 do
			local u, v = s0 + (s1 - s0) * i / nS, s0 + (s1 - s0) * (i + 1) / nS
			for j = 0, nA - 1 do
				local a, b = math.pi * j / nA, math.pi * (j + 1) / nA
				local c = {}
				for _, q in ipairs({ { u, a }, { v, a }, { v, b }, { u, b } }) do
					c[#c + 1] = G.paroi(g, q[1], q[2], 0) - g.O
					c[#c + 1] = G.paroi(g, q[1], q[2], -45) - g.O
				end
				coques[#coques + 1] = c
			end
		end
		for _, bout in ipairs({ { s0, -45 }, { s1, 45 } }) do
			local c = {}
			for _, s in ipairs({ bout[1], bout[1] + bout[2] }) do
				for _, x in ipairs({ -W - 60, W + 60 }) do
					for _, z in ipairs({ -10, H + 60 }) do c[#c + 1] = G.centre(g, s) + g.R * x + HAUT * z - g.O end
				end
			end
			coques[#coques + 1] = c
		end
		return coques
	end

	local ENT = { Type = "anim", Base = "base_anim", PrintName = "Grotte du Colmillo", Spawnable = false }

	function ENT:SetupDataTables()
		self:NetworkVar("Float", 0, "Cap")
		self:NetworkVar("Bool", 0, "Prete")
		self:NetworkVar("Vector", 0, "Sortie")           -- zéro : pas de scène posée, la grotte reste fermée
		for n = 1, 7 do self:NetworkVar("Float", n, "Feu" .. n) end
	end

	function ENT:Batir()
		if self.batie or not self:GetPrete() then return end
		self.batie = true
		local g = G.repere(self:GetPos(), self:GetCap())
		local sortie = self:GetSortie()
		local coques = G.coques(g, not sortie:IsZero() and sortie or nil)
		local mini, maxi = Vector(1e9, 1e9, 1e9), Vector(-1e9, -1e9, -1e9)
		for _, c in ipairs(coques) do
			for _, p in ipairs(c) do
				mini.x, mini.y, mini.z = math.min(mini.x, p.x), math.min(mini.y, p.y), math.min(mini.z, p.z)
				maxi.x, maxi.y, maxi.z = math.max(maxi.x, p.x), math.max(maxi.y, p.y), math.max(maxi.z, p.z)
			end
		end
		self:PhysicsInitMultiConvex(coques)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_NONE)
		self:EnableCustomCollisions(true)
		local phys = self:GetPhysicsObject()
		if IsValid(phys) then phys:EnableMotion(false) phys:SetMaterial("concrete") else print("[iker_grotte] SANS physique") end
		self:SetCollisionBounds(mini, maxi)
		if CLIENT then self:SetRenderBounds(mini, maxi) end
	end

	function ENT:Initialize()
		if SERVER then
			self:SetModel("models/hunter/plates/plate025x025.mdl")
			self:DrawShadow(false)
		end
	end
	function ENT:Draw() end
	function ENT:Think()
		if not self.batie then self:Batir() end
		-- le client peut perdre sa physique après une coupure réseau : on la refait
		if CLIENT and self.batie and not IsValid(self:GetPhysicsObject()) then self.batie = false end
		if CLIENT then
			local phys = self:GetPhysicsObject()
			if IsValid(phys) then phys:SetPos(self:GetPos()) phys:SetAngles(angle_zero) phys:EnableMotion(false) end
		end
	end
	function ENT:UpdateTransmitState() return TRANSMIT_ALWAYS end
	scripted_ents.Register(ENT, G.CLASSE)

	hook.Add("PhysgunPickup", G.CLASSE, function(_, e) if IsValid(e) and e:GetClass() == G.CLASSE then return false end end)
	hook.Add("CanTool", G.CLASSE, function(_, tr) if tr and IsValid(tr.Entity) and tr.Entity:GetClass() == G.CLASSE then return false end end)
	return G
end
