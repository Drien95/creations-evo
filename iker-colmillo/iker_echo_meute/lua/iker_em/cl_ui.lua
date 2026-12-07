-- Boîte de texte (cadre double sombre, aucun liseré latéral) et invite E. Le texte attend le joueur.
local EM = IKER_EM

surface.CreateFont("iker_em_titre", { font = "Georgia", size = ScreenScale(11), extended = true })
surface.CreateFont("iker_em_corps", { font = "Georgia", size = ScreenScale(7.5), extended = true })
surface.CreateFont("iker_em_souv", { font = "Georgia", size = ScreenScale(7.5), italic = true, extended = true })
surface.CreateFont("iker_em_petit", { font = "Georgia", size = ScreenScale(6), extended = true })

local etat = { cle = nil, page = 1, ferme = {} }
local boite

local function majuscules(s)
	return string.upper(s):gsub("é", "É"):gsub("è", "È"):gsub("ê", "Ê"):gsub("à", "À")
end

local function contenu(sc)
	local T = EM.TXT
	if sc.phase == "croc" then return T.croc end
	if sc.phase == "texte" then return T.objets[sc.etape] end
	if sc.phase == "indice_texte" then
		local q = T.indices[sc.etape][sc.trouve]
		return { titre = q.titre, corps = q.corps .. "\n\nIndice " .. EM.P.trouves(sc) .. " sur " .. #sc.indices .. "." }
	end
	if sc.phase == "eclat_texte" then return { titre = T.eclat.titre, corps = T.eclat.corps, souv = T.eclat.reste[#sc.eclats] } end
	if sc.phase == "fin" then return T.fin end
	if sc.phase == "brise" then return T.brise end
end

local function couper(texte, police, large)
	surface.SetFont(police)
	local lignes = {}
	for _, par in ipairs(string.Explode("\n", texte)) do
		local ligne = ""
		for mot in par:gmatch("%S+") do
			local essai = ligne == "" and mot or ligne .. " " .. mot
			if surface.GetTextSize(essai) > large and ligne ~= "" then
				lignes[#lignes + 1], ligne = ligne, mot
			else
				ligne = essai
			end
		end
		lignes[#lignes + 1] = ligne
	end
	return lignes
end

local function pages(c)
	local p = {}
	if c.corps ~= "" then p[#p + 1] = { c.corps, "iker_em_corps" } end
	if c.souv then p[#p + 1] = { c.souv, "iker_em_souv" } end
	if #p == 0 then p[1] = { "", "iker_em_corps" } end
	return p
end

local function oter()
	if IsValid(boite) then
		if boite.clic then gui.EnableScreenClicker(false) end -- le joueur marche toujours ; la souris sert aux boutons
		boite:Remove()
	end
	boite = nil
end

local function terminer()
	etat.ferme[etat.cle] = true
	oter()
	net.Start("iker_em_lu")
	net.WriteString(etat.phase)
	net.SendToServer()
end

local function suivant()
	if not IsValid(boite) then return end
	if etat.page < #boite.pages then
		etat.page = etat.page + 1
		boite:Disposer()
	else
		terminer()
	end
end

local function bouton(parent, action)
	local b = vgui.Create("DButton", parent)
	b:SetText("")
	b.DoClick = action
	b.Paint = function(self, w, h)
		surface.SetDrawColor(120, 128, 140, self:IsHovered() and 220 or 110)
		surface.DrawOutlinedRect(0, 0, w, h)
		draw.SimpleText(self.libelle or "", "iker_em_petit", w / 2, h / 2, Color(214, 218, 224), 1, 1)
	end
	return b
end

-- moi faux : un MJ dans la boîte lit par-dessus l'épaule, sans souris, les pages tournent seules
local function ouvrir(c, moi)
	oter()
	local large, marge = math.floor(ScrW() * 0.46), ScreenScale(12)
	boite = vgui.Create("DPanel")
	boite.pages, boite.clic = pages(c), moi
	if moi then gui.EnableScreenClicker(true) else boite:SetMouseInputEnabled(false) end
	local suiv, quit = bouton(boite, suivant), bouton(boite, terminer)
	function boite:Disposer()
		local pg = self.pages[etat.page]
		self.lignes, self.police = couper(pg[1], pg[2], large - 2 * marge), pg[2]
		self.sur = c.souv and (etat.page == #self.pages and "SOUVENIR" or "OBJET") or (c.titre ~= "" and c.corps ~= "" and "OBJET" or "")
		local _, hl = surface.GetTextSize("Ag")
		self.hl = hl * 1.35
		local haut = marge * 3 + (c.titre ~= "" and ScreenScale(28) or 0) + #self.lignes * self.hl + ScreenScale(20)
		self:SetSize(large, haut)
		self:SetPos((ScrW() - large) / 2, ScrH() * 0.86 - haut)
		local bw, bh = ScreenScale(46), ScreenScale(12)
		suiv:SetSize(bw, bh) suiv:SetPos(large - marge - bw, haut - marge - bh)
		quit:SetSize(bw, bh) quit:SetPos(large - marge * 1.5 - 2 * bw, haut - marge - bh)
		suiv.libelle = etat.page < #self.pages and "Suivant ▸" or "Fermer"
		quit.libelle = "Quitter"
		quit:SetVisible(moi and #self.pages > 1)
		suiv:SetVisible(moi)
	end
	boite.Paint = function(self, w, h)
		surface.SetDrawColor(8, 9, 12, 236)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(96, 102, 114, 255)
		surface.DrawOutlinedRect(0, 0, w, h)
		surface.SetDrawColor(60, 64, 74, 255)
		surface.DrawOutlinedRect(5, 5, w - 10, h - 10)
		local y = marge
		if c.titre ~= "" then
			draw.SimpleText(self.sur, "iker_em_petit", marge, y, Color(120, 128, 142))
			draw.SimpleText(majuscules(c.titre), "iker_em_titre", marge, y + ScreenScale(8), Color(232, 234, 238))
			y = y + ScreenScale(24)
			surface.SetDrawColor(80, 86, 98, 255)
			surface.DrawRect(marge, y, w - 2 * marge, 1)
			y = y + ScreenScale(6)
		end
		for _, ligne in ipairs(self.lignes) do
			draw.SimpleText(ligne, self.police, marge, y, Color(206, 210, 218))
			y = y + self.hl
		end
		if #self.pages > 1 then
			draw.SimpleText(etat.page .. " / " .. #self.pages, "iker_em_petit", marge, h - marge - ScreenScale(9), Color(110, 118, 130))
		end
	end
	boite:Disposer()
	if moi then return end
	local tourne = CurTime() + 9
	boite.Think = function(self)
		if CurTime() < tourne or etat.page >= #self.pages then return end
		tourne, etat.page = CurTime() + 9, etat.page + 1
		self:Disposer()
	end
end

-- appelé à chaque photo reçue
function EM.texte(sc, moi)
	local c = (moi or EM.visible()) and EM.P.LECTURES[sc.phase] and contenu(sc)
	local cle = c and (sc.phase .. ":" .. sc.etape .. ":" .. #sc.eclats .. ":" .. (sc.trouve or 0))
	if cle == etat.cle and (not c or IsValid(boite) or etat.ferme[cle]) then return end
	etat.cle, etat.phase, etat.page = cle, sc.phase, 1
	if c then ouvrir(c, moi) else oter() end
end

-- la question du loup reste à l'écran tant que le maître de jeu n'a pas continué ; la voix se joue une fois
local posee
hook.Add("HUDPaint", "iker_em_question", function()
	local sc = EM.scene
	if not sc or sc.phase ~= "question" or not EM.visible() then posee = nil return end
	local q = EM.TXT.questions[sc.etape]
	if posee ~= sc.etape then
		posee = sc.etape
		if EM.voix then EM.voix(q[2]) end
	end
	EM.replique(q[1], 255)
end)

function EM.texte_oublier()
	etat.cle, etat.ferme = nil, {}
	oter()
end

concommand.Add("iker_em_suivant", suivant)
concommand.Add("iker_em_quitter", function() if IsValid(boite) then terminer() end end)

hook.Add("HUDPaint", "iker_em_invite", function()
	local sc = EM.scene
	if not sc or sc.qui ~= LocalPlayer() then return end
	local texte, c = EM.P.INVITES[sc.phase], EM.P.cible(sc)
	if not texte or not c then return end
	local x, z = EM.apercu(sc.origine, LocalPlayer():GetPos())
	if EM.S.long(x - c[1], z - c[2]) > EM.P.PORTEE then return end
	local w, h, y = ScreenScale(110), ScreenScale(15), ScrH() * 0.72
	local gx = (ScrW() - w) / 2
	surface.SetDrawColor(8, 9, 12, 225)
	surface.DrawRect(gx, y, w, h)
	surface.SetDrawColor(96, 102, 114, 255)
	surface.DrawOutlinedRect(gx, y, w, h)
	draw.SimpleText("[E]   " .. texte, "iker_em_corps", ScrW() / 2, y + h / 2, Color(226, 230, 236), 1, 1)
end)
