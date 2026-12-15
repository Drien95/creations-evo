-- Panneau du MJ : sceau4b_panel. Un bouton par commande, rangés dans l'ordre du déroulé de la soirée.
-- Le serveur revalide chaque ordre (SCEAU4B.autorise) ; le test d'admin ici ne sert qu'à ne pas ouvrir le panneau aux autres.
-- Aucune sortie dans le tchat : le retour d'une commande s'affiche en bas de l'écran (toast) et dans la console.
-- Construction protégée : si un bouton plante, la fenêtre est retirée entière et l'erreur n'est journalisée qu'une fois.
--
-- Description d'un bouton : { texte, commande, arg1, arg2..., actif = function() -> bool }
-- Description d'une bascule (case client) : { bascule = "convar", texte = "...", defaut = 0|1 }
local function etatGlobal(nom, v) return function() return GetGlobalString(nom, "") == v end end
local function vague(n) return function() return GetGlobalInt("sceau4b_vague", 0) == n end end
local function qualiteMoi(n) return function() return GetConVar("sceau4b_qualite") ~= nil and GetConVar("sceau4b_qualite"):GetInt() == n end end
local function qualiteMJ(n) return function() return GetGlobalInt("sceau4b_qualite_mj", 0) == n end end
local function arcs(bit_) return function() return bit.band(GetGlobalInt("sceau4b_arcs", 0), bit_) ~= 0 end end
local function heure(cible)
	return function()
		if cible == "auto" then return GetGlobalBool("sceau4b_h_auto", false) end
		local c = { matin = 0, midi = 0.25, soir = 0.5, nuit = 0.75 }
		if GetGlobalBool("sceau4b_h_auto", false) or not SCEAU4B.phaseJour then return false end
		local d = math.abs(SCEAU4B.phaseJour() - c[cible])
		return math.min(d, 1 - d) < 0.04
	end
end
local function bassin(mode) return function() return GetGlobalString("sceau4b_bassin", "veille") == mode end end

local SECTIONS = {
	{ titre = "1. Arrivée (TP)", couleur = Color(210, 170, 110), cible = true, boutons = {
		{ "Rukongai", "sceau4b_tp", "rukongai" }, { "Hueco", "sceau4b_tp", "hueco" }, { "Plateforme", "sceau4b_tp", "plateforme" } } },
	{ titre = "2. Heure et soirée", couleur = Color(214, 150, 70), boutons = {
		{ "Matin", "sceau4b_heure", "matin", actif = heure("matin") }, { "Midi", "sceau4b_heure", "midi", actif = heure("midi") },
		{ "Soir", "sceau4b_heure", "soir", actif = heure("soir") }, { "Nuit", "sceau4b_heure", "nuit", actif = heure("nuit") },
		{ "Automatique", "sceau4b_heure", "auto", actif = heure("auto") }, { "Soirée (crépuscule)", "sceau4b_soiree" } } },
	{ titre = "3. Vagues", couleur = Color(190, 90, 110), boutons = {
		{ "Aucune", "sceau4b_vague", "0", actif = vague(0) }, { "Vague 1", "sceau4b_vague", "1", actif = vague(1) },
		{ "Vague 2", "sceau4b_vague", "2", actif = vague(2) }, { "Vague 3", "sceau4b_vague", "3", actif = vague(3) } } },
	{ titre = "4. Bassin", couleur = Color(80, 170, 170), boutons = {
		{ "Identifier Kuga", "sceau4b_bassin", "identifier", "kuga", actif = arcs(1) },
		{ "Identifier Reiga", "sceau4b_bassin", "identifier", "reiga", actif = arcs(2) },
		{ "Identifier la charge", "sceau4b_bassin", "identifier", "charge", actif = arcs(4) },
		{ "Tout identifier", "sceau4b_bassin", "identifier", "tous", actif = arcs(7) },
		{ "Stabiliser", "sceau4b_bassin", "stabiliser", actif = bassin("stable") }, { "Relayer", "sceau4b_bassin", "relayer", actif = bassin("relaye") },
		{ "Couper", "sceau4b_bassin", "couper", actif = bassin("coupe") }, { "Remettre (veille)", "sceau4b_bassin", "reset", actif = bassin("veille") } } },
	{ titre = "5. Anneaux", couleur = Color(120, 130, 220), boutons = {
		{ "Lents", "sceau4b_anneaux", "lent" }, { "S'emballent", "sceau4b_anneaux", "emballer" },
		{ "Explosent", "sceau4b_anneaux", "exploser" }, { "Remettre", "sceau4b_anneaux", "reset" } } },
	{ titre = "6. Fins", couleur = Color(200, 200, 120), boutons = {
		{ "Aube claire (stabiliser)", "sceau4b_fin", "stabiliser", actif = etatGlobal("sceau4b_fin", "stabiliser") },
		{ "Aube grise (relais)", "sceau4b_fin", "relais", actif = etatGlobal("sceau4b_fin", "relais") },
		{ "Noir total (couper)", "sceau4b_fin", "couper", actif = etatGlobal("sceau4b_fin", "couper") },
		{ "Annuler la fin", "sceau4b_fin", "reset" } } },
	{ titre = "7. Narration", couleur = Color(235, 235, 235), voix = "n" },
	{ titre = "8. Reiga", couleur = Color(150, 200, 255), voix = "r" },
	{ titre = "9. Sous-titre", couleur = Color(200, 120, 120), boutons = { { "Effacer le sous-titre", "sceau4b_voix", "effacer" } } },
	{ titre = "10. Ambiance (pour moi)", couleur = Color(150, 180, 150), bascules = {
		{ "sceau4b_vent", "Vent" }, { "sceau4b_lanternes_vie", "Lanternes vivantes" }, { "sceau4b_ondes", "Ondes de l'eau" },
		{ "sceau4b_12ips", "12 images/s (nuages, eau)" }, { "sceau4b_contour", "Contour noir" }, { "sceau4b_ambiance", "Ambiance" },
		{ "sceau4b_eau", "Eau" }, { "sceau4b_ciel", "Ciel" }, { "sceau4b_sons", "Sons" }, { "sceau4b_filaments", "Filaments" } } },
	{ titre = "11. Qualité (mon écran)", couleur = Color(120, 190, 120), boutons = {
		{ "1 minimal", "sceau4b_qualite", "1", actif = qualiteMoi(1) }, { "2 équilibré", "sceau4b_qualite", "2", actif = qualiteMoi(2) },
		{ "3 complet", "sceau4b_qualite", "3", actif = qualiteMoi(3) } } },
	{ titre = "12. Qualité imposée à tous", couleur = Color(190, 160, 90), boutons = {
		{ "Imposer 1", "sceau4b_qualite_mj", "1", actif = qualiteMJ(1) }, { "Imposer 2", "sceau4b_qualite_mj", "2", actif = qualiteMJ(2) },
		{ "Imposer 3", "sceau4b_qualite_mj", "3", actif = qualiteMJ(3) }, { "Chacun la sienne", "sceau4b_qualite_mj", "0", actif = qualiteMJ(0) } } },
	{ titre = "13. Outils", couleur = Color(150, 150, 150), boutons = {
		{ "Zone : voir", "sceau4b_zone" }, { "Zone : activer", "sceau4b_zone", "1" }, { "Zone : couper", "sceau4b_zone", "0" },
		{ "Coques actives", "sceau4b_coques_actives" }, { "Mesurer perf (6 s)", "sceau4b_perf" }, { "Banc d'images", "sceau4b_bench" },
		{ "Pics (60 s, parcours)", "sceau4b_pics", "60", "parcours" }, { "Diag sol", "sceau4b_diag_sol" },
		{ "Suivi du sol : oui", "sceau4b_diag_sol_suivi", "1" }, { "Suivi du sol : non", "sceau4b_diag_sol_suivi", "0" },
		{ "Test lévitation", "sceau4b_levitation", "tout" }, { "Test props qui traversent", "sceau4b_props_test" },
		{ "Bots : 10", "sceau4b_bots", "10" }, { "Bots : retirer", "sceau4b_bots", "0" } } },
	{ titre = "14. Décor", couleur = Color(130, 130, 130), boutons = { { "Reposer", "sceau4b_reposer" }, { "Effacer", "sceau4b_effacer" } } },
}

local fenetre
-- cible des boutons TP, mémorisée entre deux sessions : rayon (autour du MJ), boite, tous, joueur
local cvCible = CreateClientConVar("sceau4b_tp_cible", "rayon", true, false)
local cvRayon = CreateClientConVar("sceau4b_tp_rayon", "1500", true, false, "", 100, 8000)
local cvMoi = CreateClientConVar("sceau4b_tp_moi", "1", true, false, "", 0, 1)
local cibleJoueur = ""             -- SteamID du joueur choisi (cible « joueur »)
local RAYON_MIN, RAYON_MAX, PAS = 100, 8000, 100
local apercuJusqua = 0             -- l'anneau du rayon se dessine jusqu'à cet instant
local derniere = { texte = "", t = -10 }
local dejaLog = false
local LARGEUR, COLS = 480, 2

-- retour en bas de l'écran (jamais dans le tchat)
hook.Add("HUDPaint", "sceau4b_panneau_toast", function()
	local reste = derniere.t + 3 - CurTime()
	if reste <= 0 then return end
	local a = math.Clamp(reste, 0, 1) * 255
	draw.SimpleTextOutlined(derniere.texte, "DermaLarge", ScrW() / 2, ScrH() - 90, Color(255, 255, 255, a), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM, 2, Color(0, 0, 0, a))
end)

local function rayonU() return math.Clamp(math.Round(cvRayon:GetInt() / PAS) * PAS, RAYON_MIN, RAYON_MAX) end
local function enMetres(u) return u * 0.01905 end          -- 1 u = 1,905 cm

-- joueurs vivants à moins de r u de moi (même règle que le serveur : distance 3D, moi inclus ou non)
local function compter(r, moi)
	local lp, n = LocalPlayer(), 0
	if not IsValid(lp) then return 0 end
	local c, r2 = lp:GetPos(), r * r
	for _, p in ipairs(player.GetAll()) do
		if IsValid(p) and p:Alive() and (moi or p ~= lp) and p:GetPos():DistToSqr(c) <= r2 then n = n + 1 end
	end
	return n
end

-- arguments de commande de la cible choisie, et son libellé ; nil si la cible n'est pas utilisable
local function argsCible()
	local c = cvCible:GetString()
	if c == "rayon" then
		local r = rayonU()
		return { "rayon", tostring(r), cvMoi:GetBool() and "moi" or "sans" }, "rayon " .. r .. " u"
	elseif c == "boite" then return { "boite" }, "boîte"
	elseif c == "tous" then return { "tous" }, "tous"
	elseif c == "joueur" and cibleJoueur ~= "" then return { cibleJoueur }, "joueur" end
	return nil
end

local function envoyer(d, cible)
	local args = {}
	for i = 3, #d do args[#args + 1] = d[i] end
	local lib
	if cible then
		local a
		a, lib = argsCible()
		if not a then derniere.texte, derniere.t = "Choisis un joueur dans la liste", CurTime() return end
		for _, v in ipairs(a) do args[#args + 1] = v end
	end
	if not string.find(d[2], "^sceau4b_tp") then      -- TP silencieux à l'écran (journal en console MJ seulement)
		derniere.texte, derniere.t = d[1] .. (lib and (" -> " .. lib) or ""), CurTime()
	end
	RunConsoleCommand(d[2], unpack(args))
end

local function teinte(c, k) return Color(math.floor(c.r * k), math.floor(c.g * k), math.floor(c.b * k)) end

local function bouton(parent, d, couleur, action)
	local b = vgui.Create("DButton", parent)
	b:SetText("")
	b:SetSize((LARGEUR - 52) / COLS, 38)
	b.Paint = function(s, w, h)
		local ok, actif = pcall(d.actif or function() return false end)
		actif = ok and actif
		local fond = actif and couleur or teinte(couleur, s:IsHovered() and 0.85 or 0.45)
		draw.RoundedBox(6, 0, 0, w, h, fond)
		if actif then
			surface.SetDrawColor(255, 255, 255, 230)
			surface.DrawOutlinedRect(0, 0, w, h, 2)
		end
		draw.SimpleText(d[1], "DermaDefaultBold", w / 2, h / 2, actif and Color(0, 0, 0) or color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	b.DoClick = action
	return b
end

local function bascule(parent, cvNom, texte, couleur)
	local cv = GetConVar(cvNom)
	local b = vgui.Create("DButton", parent)
	b:SetText("")
	b:SetSize((LARGEUR - 52) / COLS, 34)
	b.Paint = function(s, w, h)
		local on = cv and cv:GetBool() or false
		draw.RoundedBox(6, 0, 0, w, h, on and couleur or teinte(couleur, s:IsHovered() and 0.5 or 0.3))
		if on then
			surface.SetDrawColor(255, 255, 255, 230)
			surface.DrawOutlinedRect(0, 0, w, h, 2)
		end
		draw.SimpleText(texte .. (cv and (on and "  : oui" or "  : non") or "  (absent)"), "DermaDefaultBold", w / 2, h / 2,
			on and Color(0, 0, 0) or color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	b.DoClick = function()
		if not cv then return end
		derniere.texte, derniere.t = texte .. (cv:GetBool() and " : coupé" or " : actif"), CurTime()
		RunConsoleCommand(cvNom, cv:GetBool() and "0" or "1")
	end
	return b
end

local function titreSection(pile, texte, couleur)
	local t = vgui.Create("DLabel", pile)
	t:SetText(texte)
	t:SetFont("DermaLarge")
	t:SetTextColor(couleur)
	t:SetTall(34)
	t:DockMargin(0, 6, 0, 0)
	pile:Add(t)
end

-- cases Rayon / Boîte / Tous / Joueur, curseur du rayon (100 à 8000 u par pas de 100), moi inclus, aperçu, compteur en direct
local function selecteurCible(pile, couleur)
	local ligne = vgui.Create("DIconLayout", pile)
	ligne:SetSpaceX(6)
	ligne:SetWide(LARGEUR - 40)
	ligne:SetTall(40)
	local larg = (LARGEUR - 52 - 18) / 4
	local liste
	local function repeupler()
		liste:Clear()
		for _, p in ipairs(player.GetAll()) do
			if IsValid(p) then liste:AddChoice(p:Nick() .. (p:IsBot() and " (bot)" or ""), p:SteamID(), p:SteamID() == cibleJoueur) end
		end
	end
	for _, c in ipairs({ { "Rayon", "rayon" }, { "Boîte", "boite" }, { "Tous", "tous" }, { "Joueur", "joueur" } }) do
		local b = bouton(ligne, { c[1], actif = function() return cvCible:GetString() == c[2] end }, couleur, function()
			RunConsoleCommand("sceau4b_tp_cible", c[2])
			if c[2] == "joueur" then repeupler() end
		end)
		b:SetSize(larg, 34)
		ligne:Add(b)
	end
	pile:Add(ligne)

	local curs = vgui.Create("DNumSlider", pile)
	curs:SetTall(30)
	curs:SetText("Rayon (u)")
	curs:SetMin(RAYON_MIN)
	curs:SetMax(RAYON_MAX)
	curs:SetDecimals(0)
	curs:SetValue(rayonU())
	curs.Label:SetTextColor(color_white)
	local garde = false
	curs.OnValueChanged = function(_, v)
		if garde then return end
		local r = math.Clamp(math.Round(v / PAS) * PAS, RAYON_MIN, RAYON_MAX)
		if r ~= v then garde = true curs:SetValue(r) garde = false end
		RunConsoleCommand("sceau4b_tp_rayon", tostring(r))
		RunConsoleCommand("sceau4b_tp_cible", "rayon")
		apercuJusqua = CurTime() + 4
	end
	pile:Add(curs)

	local etat = vgui.Create("DPanel", pile)           -- valeur en m et compteur en direct
	etat:SetTall(26)
	etat.Paint = function(_, w, h)
		local r = rayonU()
		local n = compter(r, cvMoi:GetBool())
		draw.SimpleText(string.format("%d u  (environ %.0f m)", r, enMetres(r)), "DermaDefaultBold", 4, h / 2, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(string.format("%d joueur%s dans le rayon", n, n > 1 and "s" or ""), "DermaDefaultBold", w - 4, h / 2,
			n > 0 and Color(120, 230, 150) or Color(200, 200, 200), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end
	pile:Add(etat)

	local bas = vgui.Create("DIconLayout", pile)
	bas:SetSpaceX(6)
	bas:SetWide(LARGEUR - 40)
	bas:SetTall(40)
	local moi = bouton(bas, { "Moi inclus", actif = function() return cvMoi:GetBool() end }, couleur, function()
		RunConsoleCommand("sceau4b_tp_moi", cvMoi:GetBool() and "0" or "1")
	end)
	bas:Add(moi)
	local ap = bouton(bas, { "Aperçu du rayon" }, couleur, function() apercuJusqua = CurTime() + 4 end)
	bas:Add(ap)
	pile:Add(bas)

	liste = vgui.Create("DComboBox", pile)
	liste:SetTall(28)
	liste:SetSortItems(false)
	liste:SetValue("Joueur : choisir dans la liste")
	liste.OnSelect = function(_, _, _, donnee)
		cibleJoueur = donnee or ""
		if cibleJoueur ~= "" then RunConsoleCommand("sceau4b_tp_cible", "joueur") end
	end
	liste.OnMenuOpened = repeupler
	repeupler()
	pile:Add(liste)
end

local function section(pile, s)
	if s.voix then
		local b = {}
		for _, id in ipairs(SCEAU4B.VOIX_ORDRE[s.voix]) do b[#b + 1] = { id, "sceau4b_voix", id } end
		s = { titre = s.titre, couleur = s.couleur, boutons = b }
	end
	titreSection(pile, s.titre, s.couleur)
	if s.cible then
		selecteurCible(pile, s.couleur)
	end
	local grille = vgui.Create("DIconLayout", pile)
	grille:SetSpaceX(6)
	grille:SetSpaceY(6)
	grille:SetWide(LARGEUR - 40)
	local n = 0
	for _, d in ipairs(s.boutons or {}) do
		local b = bouton(grille, d, s.couleur, function() envoyer(d, s.cible) end)
		grille:Add(b)
		n = n + 1
	end
	for _, d in ipairs(s.bascules or {}) do
		grille:Add(bascule(grille, d[1], d[2], s.couleur))
		n = n + 1
	end
	grille:SetTall(math.ceil(n / COLS) * 44)
	pile:Add(grille)
end

local function construire()
	local f = vgui.Create("DFrame")
	f:SetTitle("Pavillon de la Veille : MJ (glisser pour déplacer)")
	f:SetSize(LARGEUR, math.min(ScrH() - 60, 860))
	f:SetPos(ScrW() - LARGEUR - 20, 30)
	f:SetDraggable(true)
	f:SetSizable(true)
	f:SetScreenLock(true)
	f:MakePopup()
	f:SetKeyboardInputEnabled(false)      -- le jeu reste jouable au clavier
	local liste = vgui.Create("DScrollPanel", f)
	liste:Dock(FILL)
	local pile = vgui.Create("DListLayout", liste)
	pile:Dock(TOP)
	for _, s in ipairs(SECTIONS) do section(pile, s) end
	return f
end

local function ouvrir()
	local p = LocalPlayer()
	if not IsValid(p) or not (p:IsAdmin() or p:IsListenServerHost() or p:GetNWBool("sceau4b_mj")) then
		return print("[sceau4b] panneau réservé au MJ.")
	end
	if IsValid(fenetre) then return fenetre:Remove() end
	local ok, res = pcall(construire)
	if ok then fenetre = res return end
	if IsValid(fenetre) then fenetre:Remove() end
	for _, w in ipairs(vgui.GetWorldPanel():GetChildren()) do
		if IsValid(w) and w.GetTitle and w:GetTitle():find("Pavillon de la Veille : MJ", 1, true) then w:Remove() end
	end
	if not dejaLog then
		dejaLog = true
		print("[sceau4b] panneau MJ : construction impossible (" .. tostring(res) .. "). Le panneau n'est pas ouvert.")
	end
	derniere.texte, derniere.t = "Panneau MJ : erreur (voir console)", CurTime()
end

concommand.Add("sceau4b_panel", ouvrir)

-- contrôle du panneau : tous les convars de bascule existent-ils ? (sceau4b_panel_test)
concommand.Add("sceau4b_panel_test", function()
	local manque = 0
	for _, s in ipairs(SECTIONS) do
		for _, d in ipairs(s.bascules or {}) do
			if not GetConVar(d[1]) then manque = manque + 1 print("[sceau4b] panneau : convar absent : " .. d[1]) end
		end
	end
	print("[sceau4b] panneau : " .. #SECTIONS .. " sections, " .. manque .. " convar(s) absent(s).")
end)

-- anneau du rayon au sol autour de moi, 4 s après « Aperçu » ou un geste sur le curseur (chez le MJ seul)
hook.Add("PostDrawTranslucentRenderables", "sceau4b_panneau_rayon", function(profondeur, fondCiel, ciel3d)
	if profondeur or fondCiel or ciel3d or CurTime() > apercuJusqua then return end
	local lp = LocalPlayer()
	if not IsValid(lp) then return end
	local r = rayonU()
	local c = lp:GetPos() + Vector(0, 0, 6)
	local fade = math.Clamp(apercuJusqua - CurTime(), 0, 1)
	local col, larg = Color(120, 220, 255, 230 * fade), math.max(10, r * 0.012)
	render.SetColorMaterial()
	local n = 96
	for i = 0, n - 1 do
		local a, b = i / n * math.pi * 2, (i + 1) / n * math.pi * 2
		local p1 = c + Vector(math.cos(a), math.sin(a), 0) * r
		render.DrawBeam(p1, c + Vector(math.cos(b), math.sin(b), 0) * r, larg, 0, 1, col)
		if i % 8 == 0 then render.DrawBeam(p1, p1 + Vector(0, 0, 160), larg * 0.6, 0, 1, col) end
	end
end)
