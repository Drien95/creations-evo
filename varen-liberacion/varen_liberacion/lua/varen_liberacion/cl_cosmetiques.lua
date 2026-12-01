-- Liberación de Varen : masquer ce qu'un joueur tient dans la main (son épée portée en cosmétique), sans connaître
-- l'addon qui la dessine. Client seulement. Tout le reste de sa tenue reste.
-- Est « en main » : un objet qui suit le joueur (enfant, bonemerge ou modèle client collé à lui) et dont les os, ou le
-- point d'accroche, ou le centre, sont à la main ; plus les objets dont le modèle contient un mot ajouté par le MJ.
-- Masquer = SetNoDraw, RenderOverride vide ET DrawModel neutralisé sur ce seul objet (un addon qui le dessine à la
-- main ne le dessine plus). Tout est noté et remis à l'identique ; une surveillance rend ce qui n'est plus voulu.

VarenCosmetiques = VarenCosmetiques or {}
local C = VarenCosmetiques
C.masques = C.masques or {}            -- objet -> { joueur, nodraw, rendu }
C.motifs = C.motifs or {}              -- mots de modèle à masquer en plus (MJ)
C.gardes = C.gardes or {}              -- mots de modèle à ne jamais masquer (MJ)
C.voulus = C.voulus or {}              -- joueur -> { raison = true }

local CLASSES_CLIENT = { C_BaseFlex = true, C_BaseAnimating = true, ["class C_BaseFlex"] = true,
	["class C_BaseAnimating"] = true, C_DynamicProp = true, prop_dynamic = true }
local PORTEE_MAIN = 7.5                -- un os ou un point d'accroche à moins de ça de la main : il y est
local MAINS = { { "ValveBiped.Bip01_R_Hand", "droite" }, { "ValveBiped.Bip01_L_Hand", "gauche" } }

local function posOs(p, nom)
	local i = p:LookupBone(nom)
	return i and p:GetBonePosition(i) or nil
end
local function modeleDe(e) return string.lower(e:GetModel() or "") end
local function contient(mots, texte)
	for mot in pairs(mots) do
		if string.find(texte, mot, 1, true) then return mot end
	end
end
local function suit(e, p)                       -- parenté directe ou par une chaîne de parents
	local q = e:GetParent()
	for _ = 1, 4 do
		if not IsValid(q) then return false end
		if q == p then return true end
		q = q:GetParent()
	end
	return false
end
-- tout ce qui est accroché au joueur : ses enfants, et les modèles clientside posés sur lui
local function accroches(p)
	local liste = {}
	local centre = p:WorldSpaceCenter()
	for _, e in ipairs(ents.GetAll()) do
		if IsValid(e) and e ~= p and not e:IsWeapon() and not e:IsPlayer() and modeleDe(e) ~= "" then
			if suit(e, p) then liste[#liste + 1] = { e = e, lien = "enfant" }
			elseif e:EntIndex() < 0 and CLASSES_CLIENT[e:GetClass()] and e:GetPos():DistToSqr(centre) < 6400 and not e.varenInterne then
				liste[#liste + 1] = { e = e, lien = "modèle client proche" }
			end
		end
	end
	return liste
end
-- l'os du joueur le plus proche d'un point : son nom court et la distance
local function osProche(p, point)
	local nom, d = "?", 1e9
	for i = 0, p:GetBoneCount() - 1 do
		local pos = p:GetBonePosition(i)
		if pos and pos ~= p:GetPos() then
			local q = pos:Distance(point)
			if q < d then nom, d = p:GetBoneName(i) or "?", q end
		end
	end
	return (string.gsub(nom, "ValveBiped%.Bip01_", "")), d
end
local function osDuModele(e)
	local l = {}
	for i = 0, math.min(e:GetBoneCount() or 0, 24) - 1 do
		l[#l + 1] = (string.gsub(e:GetBoneName(i) or "?", "ValveBiped%.Bip01_", ""))
	end
	return l
end
-- « droite », « gauche » ou nil, et la raison
local function enMain(p, e)
	local os_ = osDuModele(e)
	local corps, main, cote = false, false, nil
	for _, n in ipairs(os_) do
		if n == "Pelvis" or string.find(n, "Spine", 1, true) or string.find(n, "Head", 1, true) then corps = true end
		if string.find(n, "R_Hand", 1, true) or string.find(n, "R_Finger", 1, true) then main, cote = true, cote or "droite" end
		if string.find(n, "L_Hand", 1, true) or string.find(n, "L_Finger", 1, true) then main, cote = true, cote or "gauche" end
	end
	if corps then return nil end                 -- un vêtement ou une coiffure : jamais
	if main and e:IsEffectActive(EF_BONEMERGE) then return cote, "bonemerge sur les os de la main" end
	local accroche = e:GetParentAttachment()
	if suit(e, p) and accroche and accroche > 0 then
		local a = p:GetAttachment(accroche)
		for _, m in ipairs(MAINS) do
			local h = posOs(p, m[1])
			-- le point d'accroche seul peut mentir (FollowBone, vu au banc) : l'objet lui-même doit être près de la main
			if a and h and a.Pos:Distance(h) < PORTEE_MAIN
				and math.min(e:GetPos():Distance(h), e:LocalToWorld(e:OBBCenter()):Distance(h)) < PORTEE_MAIN * 2 then
				return m[2], "point d'accroche à la main"
			end
		end
	end
	if e:IsEffectActive(EF_BONEMERGE) then return nil end   -- bonemergé ailleurs que sur la main : on n'y touche pas
	local origine, milieu = e:GetPos(), e:LocalToWorld(e:OBBCenter())
	for _, m in ipairs(MAINS) do
		local h = posOs(p, m[1])
		if h and origine:Distance(h) < PORTEE_MAIN then return m[2], "origine à la main" end
		if h and milieu:Distance(h) < PORTEE_MAIN * 1.4 then
			local nom = osProche(p, milieu)
			if string.find(nom, "Hand", 1, true) or string.find(nom, "Finger", 1, true) or string.find(nom, "Forearm", 1, true) then
				return m[2], "centre à la main"
			end
		end
	end
	return nil
end
local function aMasquer(p, e)
	local modele = modeleDe(e)
	if contient(C.gardes, modele) then return nil end
	local mot = contient(C.motifs, modele)
	if mot then return "mot « " .. mot .. " »" end
	local cote, raison = enMain(p, e)
	return cote and ("main " .. cote .. " : " .. raison) or nil
end

local function rien() end
local DESSINER = FindMetaTable("Entity").DrawModel
-- un addon peut réutiliser UN modèle pour plusieurs joueurs : on ne bloque que les dessins faits à la main du masqué
local function dessinFiltre(self, ...)
	local m = C.masques[self]
	if m and IsValid(m.joueur) then
		if m.parente then return end              -- accroché à lui : jamais dessiné
		local ou = self:GetPos()
		for _, main in ipairs(MAINS) do
			local h = posOs(m.joueur, main[1])
			if h and ou:Distance(h) < PORTEE_MAIN * 3 then return end
		end
	end
	return DESSINER(self, ...)
end
local function cacher(p, e)
	if C.masques[e] then return end
	C.masques[e] = { joueur = p, nodraw = e:GetNoDraw(), rendu = e.RenderOverride, dessin = rawget(e:GetTable() or {}, "DrawModel"),
		parente = suit(e, p) }
	e:SetNoDraw(true)
	e.RenderOverride = rien
	e.DrawModel = dessinFiltre
end
local function montrer(e)
	local avant = C.masques[e]
	C.masques[e] = nil
	if not avant or not IsValid(e) then return end
	e.DrawModel = avant.dessin
	e.RenderOverride = avant.rendu
	e:SetNoDraw(avant.nodraw)
end

local function voulu(p) return IsValid(p) and C.voulus[p] and next(C.voulus[p]) ~= nil end
-- « raison » (duel, essai du MJ) veut ou ne veut plus que ce joueur ait les mains nues
function C.regler(p, raison, oui)
	if not IsValid(p) then return end
	C.voulus[p] = C.voulus[p] or {}
	C.voulus[p][raison] = oui and true or nil
end
function C.lacher(raison)
	for _, raisons in pairs(C.voulus) do raisons[raison] = nil end
end
-- l'objet tenu (pour en faire voler une copie au désarmement), ou nil : la main droite d'abord
function C.enMain(p)
	local autre = nil
	for _, a in ipairs(accroches(p)) do
		local raison = aMasquer(p, a.e)
		if raison and string.find(raison, "droite", 1, true) then return a.e end
		if raison then autre = autre or a.e end
	end
	for e, m in pairs(C.masques) do
		if IsValid(e) and m.joueur == p then autre = e end
	end
	return autre
end

local prochain = 0
local function surveiller()
	for e, m in pairs(C.masques) do
		if not IsValid(e) then C.masques[e] = nil
		elseif not voulu(m.joueur) or contient(C.gardes, modeleDe(e)) then montrer(e)
		else                                        -- un addon qui le réaffiche est repris
			if not e:GetNoDraw() then e:SetNoDraw(true) end
			e.RenderOverride, e.DrawModel = rien, dessinFiltre
		end
	end
	if RealTime() < prochain then return end
	prochain = RealTime() + 0.25
	for p in pairs(C.voulus) do
		if not IsValid(p) then C.voulus[p] = nil
		elseif voulu(p) then
			for _, a in ipairs(accroches(p)) do
				if aMasquer(p, a.e) then cacher(p, a.e) end
			end
		end
	end
end
local panne = false
hook.Add("Think", "varen_cosmetiques", function()
	if panne then return end
	local ok, err = pcall(surveiller)
	if not ok then
		panne = true
		for e in pairs(C.masques) do montrer(e) end
		print("[varen_cos] arrêté après une erreur, tout est rendu : " .. tostring(err))
	end
end)
hook.Add("ShutDown", "varen_cosmetiques_fin", function()
	for e in pairs(C.masques) do montrer(e) end
end)

-- ---------- le diagnostic : ce qui est accroché à un joueur, et qui dessine par-dessus les joueurs ----------
function C.lister(p)
	if not IsValid(p) then print("[varen_cos] joueur introuvable") return end
	panne = false
	print(string.format("[varen_cos] ===== %s, modèle %s =====", p:Nick(), modeleDe(p)))
	local arme = p:GetActiveWeapon()
	print("[varen_cos] arme active : " .. (IsValid(arme) and (arme:GetClass() .. " " .. modeleDe(arme)) or "aucune"))
	local liste = accroches(p)
	for i, a in ipairs(liste) do
		local e = a.e
		local origine = osProche(p, e:GetPos())
		local milieu, d = osProche(p, e:LocalToWorld(e:OBBCenter()))
		local siens = osDuModele(e)
		local accroche = e:GetParentAttachment() or 0
		local nomAccroche = ""
		for _, at in ipairs(p:GetAttachments() or {}) do
			if at.id == accroche then nomAccroche = at.name end
		end
		print(string.format("[varen_cos] %2d. %s", i, modeleDe(e)))
		print(string.format("[varen_cos]     %s, classe %s, bonemerge %s, accroche %s, os à l'origine %s, os au centre %s (%.0f u)",
			a.lien, e:GetClass(), e:IsEffectActive(EF_BONEMERGE) and "oui" or "non",
			nomAccroche ~= "" and nomAccroche or "aucune", origine, milieu, d))
		print(string.format("[varen_cos]     ses os (%d) : %s", #siens, table.concat(siens, " ", 1, math.min(#siens, 8))))
		print("[varen_cos]     serait masqué : " .. (aMasquer(p, e) or "non"))
	end
	if #liste == 0 then print("[varen_cos] aucun objet accroché : s'il porte quand même quelque chose, c'est un hook de dessin") end
	for _, nom in ipairs({ "PrePlayerDraw", "PostPlayerDraw", "PostDrawOpaqueRenderables", "PostDrawTranslucentRenderables" }) do
		for id, f in pairs(hook.GetTable()[nom] or {}) do
			local info = isfunction(f) and debug.getinfo(f, "S")
			local source = info and info.short_src or "?"
			if not string.find(tostring(id), "varen", 1, true) then
				print(string.format("[varen_cos] hook %s « %s » dans %s", nom, tostring(id), source))
			end
		end
	end
	print("[varen_cos] addons repérés : " .. (pac and "PAC3 " or "") .. (PS and "PointShop " or "") .. (Pointshop2 and "Pointshop2 " or "")
		.. ((pac or PS or Pointshop2) and "" or "aucun connu"))
end

net.Receive("varen_cos", function()
	local action, p, mot = net.ReadString(), net.ReadEntity(), net.ReadString()
	panne = false
	if action == "lister" then C.lister(p)
	elseif action == "masquer" then C.regler(p, "mj", true) print("[varen_cos] main masquée : " .. (IsValid(p) and p:Nick() or "?"))
	elseif action == "rendre" then
		if IsValid(p) then C.regler(p, "mj", false) else C.lacher("mj") end
		print("[varen_cos] rendu")
	elseif action == "cacher" then C.motifs[mot], C.gardes[mot] = true, nil
	elseif action == "garder" then C.gardes[mot], C.motifs[mot] = true, nil
	elseif action == "oublier" then C.motifs, C.gardes = {}, {}
	end
end)
if VarenSecours then
	VarenSecours.inscrire("cosmetiques", function()
		C.voulus = {}
		for e in pairs(C.masques) do montrer(e) end
		panne = false
	end)
end
hook.Add("VarenTout", "varen_cosmetiques", function() C.voulus = {} end)
hook.Add("VarenEffet", "varen_cosmetiques", function(nom) if nom == "rien" then C.voulus = {} end end)
hook.Add("InitPostEntity", "varen_cosmetiques_arrivee", function()
	timer.Simple(6, function()
		if util.NetworkStringToID("varen_cos_demande") ~= 0 then
			net.Start("varen_cos_demande")
			net.SendToServer()
		end
	end)
end)

concommand.Add("varen_cos_diag", function()
	local motifs, gardes = table.GetKeys(C.motifs), table.GetKeys(C.gardes)
	print(string.format("[varen_cos] objets masqués chez moi : %d ; mots cachés : %s ; mots gardés : %s ; panne %s",
		table.Count(C.masques), #motifs > 0 and table.concat(motifs, " ") or "aucun",
		#gardes > 0 and table.concat(gardes, " ") or "aucun", tostring(panne)))
end)
print("[varen_cos] chargé v1")
