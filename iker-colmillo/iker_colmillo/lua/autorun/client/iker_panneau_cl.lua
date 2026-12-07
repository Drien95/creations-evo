-- Panneau du maître de jeu pour la scène d'Iker. Console : iker_panneau (ouvre ou ferme)
-- Les boutons ne font que lancer les commandes de la console : c'est le serveur qui vérifie les droits.
-- Le bouton à presser ensuite est en vert, avec une phrase en haut (étape publiée par server/iker_etape.lua).

-- { titre, lignes } ; une ligne = liste de boutons { libellé, commande, arguments..., cible = true, sur = "question" }
local SECTIONS = {
	{ "1. Préparer (coller le dupe d'abord)", {
		{ { "Rendre le décor solide (25 s)", "iker_solide" } },
		{ { "Marquer le joueur choisi comme Iker", "iker_cible", cible = true } },
		{ { "Scène 1 : introduction", "iker_scene", "1" }, { "Scène 2 : finale", "iker_scene", "2" } },
		{ { "LANCER : genjutsu sur Iker, direction la grotte", "iker_lancer" } },
	} },
	{ "2. Pendant la scène", {
		{ { "SUITE : continuer après une question", "iker_em_suite" } },
	} },
	{ "3. Effets (tout le monde)", {
		{ { "Trou noir", "iker_trou" }, { "Refermer", "iker_trou", "0" } },
		{ { "Le loup fixe le joueur choisi", "iker_regard", cible = true }, { "Personne", "iker_regard", "0" } },
	} },
	{ "4. Reprendre (la scène suit celui qui clique)", {
		{ { "Genjutsu", "iker_genjutsu" }, { "Parcours", "iker_em_debut" }, { "La fin", "iker_em_nuit" } },
		{ { "Souvenir 0", "iker_em_chapitre", "0" }, { "1", "iker_em_chapitre", "1" }, { "2", "iker_em_chapitre", "2" },
			{ "3", "iker_em_chapitre", "3" }, { "4", "iker_em_chapitre", "4" }, { "5", "iker_em_chapitre", "5" },
			{ "6", "iker_em_chapitre", "6" } },
	} },
	{ "5. Arrêter", {
		{ { "Arrêter le récit (le décor reste solide)", "iker_em_stop" } },
		{ { "Tout éteindre", "iker_stop", sur = "Éteindre tout et retirer les collisions ? Les joueurs tombent sous le décor." } },
		{ { "Retirer le build", "iker_effacer", deux = true, sur = "Retirer le build d'Iker de la map ?" } },
	} },
}

-- étape de la scène → la phrase à lire, et la commande du bouton à presser (aucune : on attend)
local ETAPES = {
	solide = { "Rends le décor solide.", "iker_solide" },
	marquer = { "Choisis Iker dans la liste, puis marque-le.", "iker_cible" },
	scene = { "Choisis la scène 1 ou 2.", "iker_scene" },
	lancer = { "Tout est prêt : LANCER quand tu veux.", "iker_lancer" },
	genjutsu = { "Genjutsu en cours : attends, il part dans la grotte." },
	grotte = { "Iker est dans la grotte : rien à presser, laisse-le avancer." },
	parcours = { "Il suit ses souvenirs : rien à presser." },
	question = { "Le loup a posé sa question : laisse Iker répondre en RP, puis SUITE.", "iker_em_suite" },
	nuit = { "La nuit, puis la cage : rien à presser, Colmillo arrive ensuite." },
	choix = { "Colmillo a posé sa question : après la réponse d'Iker, SUITE. Ensuite il choisit.", "iker_em_suite" },
	frere = { "Son frère est là : rien à presser, c'est la fin." },
	fin = { "Scène terminée : arrête le récit quand tu veux.", "iker_em_stop" },
}
local VERT, GRIS = Color(35, 150, 75), Color(55, 70, 100)

local function etape() return ETAPES[GetGlobalString("iker_etape", "")] end

local LARGEUR, HAUTEUR = 460, 700
local panneau, choisi

local function lancer(b)
	if b.cible then
		if not choisi then
			notification.AddLegacy("Choisis d'abord un joueur en haut du panneau", NOTIFY_ERROR, 4)
			return
		end
		RunConsoleCommand(b[2], choisi)
		return
	end
	RunConsoleCommand(b[2], unpack(b, 3))
	-- iker_effacer demande à être tapée deux fois : la question du panneau a déjà confirmé
	if b.deux then timer.Simple(0.5, function() RunConsoleCommand(b[2]) end) end
end

local function cliquer(b)
	if not b.sur then return lancer(b) end
	Derma_Query(b.sur, "Iker", "Oui", function() lancer(b) end, "Non")
end

local function rangee(liste, boutons)
	local ligne = liste:Add("DPanel")
	ligne:Dock(TOP)
	ligne:DockMargin(0, 0, 0, 2)
	ligne:SetTall(24)
	ligne:SetPaintBackground(false)
	local faits = {}
	for i, b in ipairs(boutons) do
		local bouton = ligne:Add("DButton")
		bouton:SetText(b[1])
		bouton.DoClick = function() cliquer(b) end
		local peindre = bouton.Paint
		bouton.Paint = function(self, w, h)
			if not self.suivant then return peindre(self, w, h) end
			draw.RoundedBox(4, 0, 0, w, h, VERT)
		end
		bouton.Think = function(self)
			local e = etape()
			local suivant = e ~= nil and e[2] == b[2] or false
			if suivant == self.suivant then return end
			self.suivant = suivant
			self:SetTextColor(suivant and color_white or nil)
		end
		faits[i] = bouton
	end
	ligne.PerformLayout = function(_, w, h)
		local large = (w - 4 * (#faits - 1)) / #faits
		for i, bouton in ipairs(faits) do
			bouton:SetPos((i - 1) * (large + 4), 0)
			bouton:SetSize(large, h)
		end
	end
end

local function titre(liste, texte)
	local t = liste:Add("DLabel")
	t:Dock(TOP)
	t:DockMargin(0, 4, 0, 2)
	t:SetText(texte)
	t:SetFont("DermaDefaultBold")
end

local function joueurs(liste)
	local menu = liste:Add("DComboBox")
	menu:Dock(TOP)
	menu:SetTall(26)
	menu:SetValue("Choisir un joueur")
	choisi = nil
	for _, p in ipairs(player.GetAll()) do
		if not p:IsBot() then menu:AddChoice(p:Nick(), p:SteamID64()) end
	end
	menu.OnSelect = function(_, _, _, id) choisi = id end
end

-- la bande du haut : verte quand il y a un bouton à presser, bleu gris quand on attend
local function consigne(cadre)
	local bande = cadre:Add("DPanel")
	bande:Dock(TOP)
	bande:DockMargin(0, 0, 0, 4)
	bande:SetTall(48)
	local texte = bande:Add("DLabel")
	texte:Dock(FILL)
	texte:DockMargin(8, 2, 8, 2)
	texte:SetFont("DermaDefaultBold")
	texte:SetTextColor(color_white)
	texte:SetWrap(true)
	bande.Paint = function(_, w, h)
		local e = etape()
		draw.RoundedBox(4, 0, 0, w, h, e and e[2] and VERT or GRIS)
	end
	bande.Think = function()
		local e = etape()
		texte:SetText(e and e[1] or "Étape inconnue : redémarre la carte si le build vient d'être installé.")
	end
end

local function ouvrir()
	panneau = vgui.Create("DFrame")
	panneau:SetSize(LARGEUR, math.min(HAUTEUR, ScrH() - 40))
	panneau:SetPos(20, 20)
	panneau:SetTitle("Iker : maître de jeu (réponses dans la console)")
	panneau:MakePopup()
	panneau:SetKeyboardInputEnabled(false) -- on garde les déplacements, la souris va au panneau
	consigne(panneau)
	local liste = panneau:Add("DScrollPanel")
	liste:Dock(FILL)
	titre(liste, "Joueur")
	joueurs(liste)
	for _, section in ipairs(SECTIONS) do
		titre(liste, section[1])
		for _, boutons in ipairs(section[2]) do rangee(liste, boutons) end
	end
end

concommand.Add("iker_panneau", function()
	if IsValid(panneau) then panneau:Remove() return end
	ouvrir()
end)
