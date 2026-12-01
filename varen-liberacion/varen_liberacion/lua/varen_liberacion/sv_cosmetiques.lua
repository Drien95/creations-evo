-- Liberación de Varen : commandes du MJ pour les objets tenus en main (cosmétiques). Serveur.
--   varen_cosmetiques [joueur]            liste CHEZ TOI tout ce qui est accroché au joueur, os compris, et les hooks de dessin
--   varen_cosmetiques_masquer [joueur]    masque chez tous ce qu'il tient dans la main (essai)
--   varen_cosmetiques_rendre [joueur]     le rend (sans joueur : tous les essais)
--   varen_cosmetiques_cacher <mot>        masque aussi tout modèle contenant ce mot (ex. katana)
--   varen_cosmetiques_garder <mot>        ne masque jamais un modèle contenant ce mot
--   varen_cosmetiques_oublier             efface les mots ajoutés
-- Sans joueur : celui que tu regardes, sinon toi.

local VS = VarenServeur
util.AddNetworkString("varen_cos")
util.AddNetworkString("varen_cos_demande")
local mots, essais, demandes = {}, {}, {}     -- ce qu'un arrivant doit recevoir

local function envoyer(a, action, p, mot)
	net.Start("varen_cos")
	net.WriteString(action)
	net.WriteEntity(p or NULL)
	net.WriteString(mot or "")
	if a then net.Send(a) else net.Broadcast() end
end
local function viser(mj, brut)
	if string.Trim(brut or "") ~= "" then return VS.trouverJoueur(mj, brut) end
	local vu = IsValid(mj) and mj:GetEyeTrace().Entity
	if IsValid(vu) and vu:IsPlayer() then return vu end
	return IsValid(mj) and mj or nil
end
local function commande(nom, fn) concommand.Add(nom, VS.reservee(fn)) end

commande("varen_cosmetiques", function(mj, _, brut)
	if not IsValid(mj) then VS.dire(mj, "à taper en jeu") return end
	local p = viser(mj, brut)
	if p then envoyer(mj, "lister", p) end
end)
commande("varen_cosmetiques_masquer", function(mj, _, brut)
	local p = viser(mj, brut)
	if not p then VS.dire(mj, "varen_cosmetiques_masquer <joueur>") return end
	essais[p] = true
	envoyer(nil, "masquer", p)
	VS.dire(mj, "ce que tient " .. p:Nick() .. " est masqué chez tous. Pour le rendre : varen_cosmetiques_rendre")
end)
commande("varen_cosmetiques_rendre", function(mj, _, brut)
	if string.Trim(brut or "") == "" then
		essais = {}
		envoyer(nil, "rendre")
		VS.dire(mj, "tous les essais sont rendus")
		return
	end
	local p = VS.trouverJoueur(mj, brut)
	if not p then return end
	essais[p] = nil
	envoyer(nil, "rendre", p)
	VS.dire(mj, "rendu à " .. p:Nick())
end)
local function motDe(mj, brut)
	local mot = string.lower(string.Trim((string.gsub(brut or "", '"', ""))))
	if #mot < 3 or #mot > 64 then VS.dire(mj, "donne un mot du modèle (3 lettres au moins), par exemple katana") return nil end
	return mot
end
for _, action in ipairs({ "cacher", "garder" }) do
	commande("varen_cosmetiques_" .. action, function(mj, _, brut)
		local mot = motDe(mj, brut)
		if not mot then return end
		if table.Count(mots) >= 16 and not mots[mot] then VS.dire(mj, "16 mots au plus : varen_cosmetiques_oublier") return end
		mots[mot] = action
		envoyer(nil, action, nil, mot)
		VS.dire(mj, "modèles contenant « " .. mot .. " » : " .. (action == "cacher" and "masqués avec la main" or "jamais masqués"))
	end)
end
commande("varen_cosmetiques_oublier", function(mj)
	mots = {}
	envoyer(nil, "oublier")
	VS.dire(mj, "mots effacés")
end)

net.Receive("varen_cos_demande", function(_, p)
	if (demandes[p] or 0) > CurTime() then return end
	demandes[p] = CurTime() + 5
	for mot, action in pairs(mots) do envoyer(p, action, nil, mot) end
	for q in pairs(essais) do
		if IsValid(q) then envoyer(p, "masquer", q) end
	end
end)
hook.Add("PlayerDisconnected", "varen_cos_depart", function(p) essais[p], demandes[p] = nil, nil end)
hook.Add("VarenEffaceServeur", "varen_cos", function() essais = {} envoyer(nil, "rendre") end)
print("[varen_cos_serveur] chargé v1")
