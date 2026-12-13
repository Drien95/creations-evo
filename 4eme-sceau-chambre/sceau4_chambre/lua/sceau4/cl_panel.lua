-- Panneau du MJ (sceau4_panel) : des boutons qui tapent les commandes console. Le serveur vérifie les droits.
local function etat() return SCEAU4.etat end
local function fait(c) return etat().fait and etat().fait[c] == true end

local function station(n, nom)
	local c = "sceau4_station " .. n .. " "
	return { "Scène 2 · " .. nom, { { "on", c .. "on" }, { "stable", c .. "stable" }, { "erreur", c .. "erreur" }, { "off", c .. "off" } },
		fini = function() return fait("st_" .. n) end,
		actif = function() local v = etat().station and etat().station[n] return v == "on" end,
		rouge = function()
			local v = etat().station and etat().station[n]
			return v == "erreur" or (v == "off" and fait("on_" .. n) and not etat().fin and not etat().cloture)
		end,
		detail = function() return etat().station and etat().station[n] or "off" end }
end

local function vision(n)
	return { "Scène 3 · Vision " .. n, { { "Vision " .. n, "sceau4_vision " .. n }, { "sur les 3", "sceau4_vision " .. n .. " tous" },
		{ "Elle se répète", "sceau4_repete" }, { "Éteindre", "sceau4_vision off" } },
		fini = function() return fait("v" .. n) end,
		actif = function() return etat().vision ~= nil and etat().vision.n == n end }
end

local function narration(n, titre)
	return { "Scène 4 · " .. titre, { { "Narration faite", "sceau4_deroule narration" .. n } },
		fini = function() return fait("narration" .. n) end }
end

-- le déroulé de la soirée, dans l'ordre ; fini / actif / rouge lisent l'état reçu du serveur
local ETAPES = {
	{ "Arrivée et briefing", { { "Briefing Rukongai", "sceau4_briefing rukongai" }, { "Briefing Hueco", "sceau4_briefing hueco" },
		{ "Faire passer", "sceau4_briefing passer" }, { "Ouvrir (vent, cendres)", "sceau4_ouvrir" }, { "Poser (repère collé)", "sceau4_poser" } },
		fini = function() return fait("arrivee") end },
	station("nom", "NOM"), station("volonte", "VOLONTÉ"), station("puissance", "PUISSANCE"),
	vision(1), vision(2), vision(3),
	{ "Scène 4 · Manifestation", { { "Silhouette au puits", "sceau4_manif on" }, { "Elle recule", "sceau4_manif recule" },
		{ "Cendre on", "sceau4_manif cendre on" }, { "Cendre off", "sceau4_manif cendre off" }, { "Trace on", "sceau4_manif trace on" },
		{ "Trace off", "sceau4_manif trace off" }, { "Lignes on", "sceau4_manif lignes on" }, { "Lignes off", "sceau4_manif lignes off" },
		{ "Traction on", "sceau4_manif traction on" }, { "Traction off", "sceau4_manif traction off" }, { "Tout couper", "sceau4_manif off" } },
		fini = function() return fait("manif") end,
		actif = function() return etat().manif ~= nil and next(etat().manif) ~= nil end },
	narration(1, "Narration, premier temps"), narration(2, "Narration, second temps"),
	{ "Scène 4 · Fixation de Kuga", { { "Fixation de Kuga", "sceau4_kuga" } }, fini = function() return fait("kuga") end },
	{ "Scène 5 · Fin choisie", { { "Stabiliser", "sceau4_fin stabiliser" }, { "Évacuer", "sceau4_fin evacuer" }, { "Décharge", "sceau4_fin decharge" } },
		fini = function() return fait("fin") end, detail = function() return etat().fin and etat().fin.quoi or "" end },
	{ "Scène 6 · Signature 2", { { "Signature 2", "sceau4_signature2" }, { "Éteindre", "sceau4_signature2 off" } },
		fini = function() return fait("sig2") end },
	{ "Scène 6 · Document K3", { { "Doc K3", "sceau4_doc k3" }, { "Ranger les docs", "sceau4_doc off" } }, fini = function() return fait("k3") end },
	{ "Scène 6 · Clôture et sortie", { { "Sortie (portails)", "sceau4_cloture" }, { "Sortie au noir", "sceau4_cloture noir" }, { "Ramener tous", "sceau4_retour" } },
		fini = function() return fait("cloture") end },
}

local OUTILS = {
	{ "Énigme", { { "Indice", "sceau4_indice" }, { "Onde", "sceau4_sequence onde" }, { "Coupure 10 s", "sceau4_sequence coupure" } } },
	{ "Fragments", { { "Vent (1 tas)", "sceau4_vent" }, { "Vent (tout)", "sceau4_vent tout" }, { "Sortir la lame", "sceau4_lame" }, { "Recacher", "sceau4_fragments_reset" } } },
	{ "Présence", { { "Pas derrière", "sceau4_pas" }, { "Reflet 1", "sceau4_silhouette 1" }, { "Reflet 2", "sceau4_silhouette 2" },
		{ "Reflet 3", "sceau4_silhouette 3" }, { "Salle du reflet", "sceau4_reflet operateurs" }, { "Retour du reflet", "sceau4_reflet fin" } } },
	{ "Puits, réseau, papiers", { { "Puits auto", "sceau4_puits auto" }, { "Puits repos", "sceau4_puits repos" }, { "Réseau", "sceau4_reseau" },
		{ "Réseau off", "sceau4_reseau off" }, { "Doc K1", "sceau4_doc k1" } } },
	{ "Décor", { { "Fermer", "sceau4_fermer" }, { "Ciel figé", "sceau4_ciel off" }, { "Ciel en mouvement", "sceau4_ciel on" },
		{ "Déroulé à zéro", "sceau4_deroule reset" }, { "Effacer (2 clics)", "sceau4_tout_effacer" } } },
}

local VERT, JAUNE, BLEU, GRIS, ROUGE = Color(64, 140, 82), Color(214, 170, 40), Color(52, 116, 196), Color(92, 92, 96), Color(180, 52, 46)
local NOMS = { [VERT] = "faite", [JAUNE] = "EN COURS", [BLEU] = "SUIVANTE", [GRIS] = "à venir", [ROUGE] = "ALERTE" }

local function couleurs()
	local t, suivante, dernier = {}, false, 0
	for i, e in ipairs(ETAPES) do
		if e.fini() or (e.actif and e.actif()) then dernier = i end
	end
	for i, e in ipairs(ETAPES) do
		if e.rouge and e.rouge() then t[i] = ROUGE
		elseif e.actif and e.actif() then t[i] = JAUNE
		elseif e.fini() then t[i] = VERT
		elseif not suivante and i > dernier then t[i], suivante = BLEU, i
		else t[i] = GRIS end
	end
	return t, suivante
end

local rayonBrief = CreateClientConVar("sceau4_rayon_briefing", "3000", true, false, "", 300, 5000)

local function curseur(parent)
	local s = parent:Add("DNumSlider")
	s:Dock(TOP)
	s:DockMargin(6, 0, 0, 4)
	s:SetText("Rayon du briefing")
	s:SetMin(300)
	s:SetMax(5000)
	s:SetDecimals(0)
	s:SetConVar("sceau4_rayon_briefing")
	s.Label:SetTextColor(color_white)
end

local function boutons(parent, liste)
	local grille = parent:Add("DIconLayout")
	grille:Dock(TOP)
	grille:DockMargin(0, 2, 0, 6)
	grille:SetSpaceX(4)
	grille:SetSpaceY(4)
	for _, b in ipairs(liste) do
		local bouton = grille:Add("DButton")
		bouton:SetSize(132, 24)
		bouton:SetText(b[1])
		bouton.DoClick = function()
			local c = b[2]
			if c == "sceau4_briefing rukongai" or c == "sceau4_briefing hueco" then c = c .. " " .. rayonBrief:GetInt() end
			LocalPlayer():ConCommand(c)
		end
	end
end

local function bandeau(parent, texte, col)
	local t = parent:Add("DLabel")
	t:Dock(TOP)
	t:SetTall(col == JAUNE and 26 or 20)
	t:SetText("  " .. texte)
	t:SetFont("DermaDefaultBold")
	t:SetTextColor(color_white)
	t.Paint = function(_, w, h) draw.RoundedBox(3, 0, 0, w, h, col) end
	return t
end

local function remplir(defile)
	defile:Clear()
	local t, suivante = couleurs()
	local cible
	for i, e in ipairs(ETAPES) do
		local detail = e.detail and e.detail() or ""
		local titre = bandeau(defile, i .. ". " .. e[1] .. "   [" .. NOMS[t[i]] .. "]" .. (detail ~= "" and "   " .. detail or ""), t[i])
		if i == 1 then curseur(defile) end
		boutons(defile, e[2])
		if i == suivante or t[i] == JAUNE then cible = cible or titre end
	end
	for _, o in ipairs(OUTILS) do
		bandeau(defile, "Outils · " .. o[1], Color(45, 45, 48))
		boutons(defile, o[2])
	end
	return cible
end

local function signature()
	local t = couleurs()
	local s = {}
	for i, e in ipairs(ETAPES) do s[i] = NOMS[t[i]] .. (e.detail and e.detail() or "") end
	return table.concat(s, "|")
end
local cadre
local function ouvrir()
	if IsValid(cadre) then cadre:Remove() return end
	cadre = vgui.Create("DFrame")
	cadre:SetTitle("Chambre des Reflets · MJ")
	cadre:SetSize(440, math.min(ScrH() - 80, 760))
	cadre:SetPos(20, 40)
	cadre:MakePopup()
	cadre:SetKeyboardInputEnabled(false)

	local stop = cadre:Add("DButton")
	stop:Dock(TOP)
	stop:SetTall(38)
	stop:SetText("ARRÊT D'URGENCE")
	stop:SetTextColor(Color(190, 30, 30))
	stop.DoClick = function() RunConsoleCommand("sceau4_stop") end

	local cible = cadre:Add("DComboBox")
	cible:Dock(TOP)
	cible:DockMargin(0, 4, 0, 4)
	cible:SetValue("Cible de la manifestation…")
	for _, p in ipairs(player.GetAll()) do cible:AddChoice(p:Nick(), p:SteamID64()) end
	cible.OnSelect = function(_, _, _, id) RunConsoleCommand("sceau4_manif", "cible", id or "") end

	local defile = cadre:Add("DScrollPanel")
	defile:Dock(FILL)
	local vue, prochain, suivre = nil, 0, true
	cadre.Think = function(self)
		if RealTime() < prochain then return end
		prochain = RealTime() + 0.5
		local s = signature()
		if s == vue then return end
		vue = s
		local cible = remplir(defile)
		if cible and suivre then
			timer.Simple(0.1, function() if IsValid(defile) and IsValid(cible) then defile:ScrollToChild(cible) end end)
		end
	end
end
concommand.Add("sceau4_panel", ouvrir)

-- anneau du rayon de briefing : dessiné chez le MJ seul, tant que son panneau est ouvert
hook.Add("PostDrawTranslucentRenderables", "sceau4_rayon", function(profondeur, fondCiel, ciel3d)
	if profondeur or fondCiel or ciel3d or not IsValid(cadre) then return end
	local c, r = LocalPlayer():GetPos() + Vector(0, 0, 6), rayonBrief:GetInt()
	render.SetColorMaterial()
	for i = 0, 71 do
		local a, b = i / 72 * 6.2832, (i + 1) / 72 * 6.2832
		render.DrawBeam(c + Vector(math.cos(a), math.sin(a), 0) * r, c + Vector(math.cos(b), math.sin(b), 0) * r,
			10, 0, 1, Color(120, 220, 255, 230))
	end
end)
hook.Add("HUDPaint", "sceau4_rayon", function()
	if not IsValid(cadre) then return end
	local moi, r, n = LocalPlayer(), rayonBrief:GetInt(), 0
	for _, p in ipairs(player.GetAll()) do
		if p ~= moi and p:Alive() and p:GetPos():DistToSqr(moi:GetPos()) <= r * r then n = n + 1 end
	end
	draw.SimpleTextOutlined(string.format("Briefing : rayon %d, %d joueur(s) dedans", r, n), "DermaLarge",
		ScrW() / 2, 60, Color(120, 220, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
end)
