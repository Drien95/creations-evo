-- iker_ou (console, tout joueur) : debout là où l'on veut coller, dit si la boîte du décor tient dans la zone de
-- build, l'écart au centre et la distance aux quatre murs, et pose un repère au sol au centre.
-- La position de la zone n'est pas dans le script (elle dépend de la map) : on la donne une fois,
--   iker_ou <x du centre> <y du centre> [z du plafond]     puis iker_ou tout seul (elle est retenue par map).
-- iker_ou 0 : retire le repère. Une fois le build collé, iker_ou mesure aussi le prop repère posé.

-- demi-côtés de la zone de build EVO (8 094 x 8 293) et de la boîte du décor, hauteur du décor au-dessus du sol
local ZONE_X, ZONE_Y = 4047, 4146.5
local DEMI_X, DEMI_Y, HAUT = 4047, 4146, 1985
local DUREE = 180
local ROUGE, BLANC = Color(255, 60, 60), Color(255, 255, 255)

local function sol(p)
	local tr = util.TraceLine({ start = p + Vector(0, 0, 300), endpos = p - Vector(0, 0, 3000), mask = MASK_SOLID_BRUSHONLY })
	return tr.Hit and tr.HitPos.z or p.z
end

local function dire(texte)
	print("[iker_ou] " .. texte)
	chat.AddText(ROUGE, "[iker_ou] ", BLANC, texte)
end

local function cle() return "iker_zone_" .. game.GetMap() end

local function lire_zone()
	local t = string.Explode(" ", cookie.GetString(cle(), ""))
	local x, y, plafond = tonumber(t[1]), tonumber(t[2]), tonumber(t[3])
	if x and y then return { x = x, y = y, plafond = plafond } end
end

-- de combien la boîte centrée en p dépasse, mur par mur
local function depassements(zone, p)
	local cotes = {
		{ "ouest", (zone.x - ZONE_X) - (p.x - DEMI_X) }, { "est", (p.x + DEMI_X) - (zone.x + ZONE_X) },
		{ "sud", (zone.y - ZONE_Y) - (p.y - DEMI_Y) }, { "nord", (p.y + DEMI_Y) - (zone.y + ZONE_Y) },
		{ "plafond", zone.plafond and sol(p) + HAUT - zone.plafond or 0 },
	}
	local textes, pire = {}, 0
	for _, c in ipairs(cotes) do
		if c[2] > 1 then
			textes[#textes + 1] = string.format("%s %.0f u", c[1], c[2])
			pire = math.max(pire, c[2])
		end
	end
	return pire, table.concat(textes, ", ")
end

local function mesurer(zone, p, qui)
	dire(string.format("%s : x %.0f, y %.0f, z %.0f ; écart au centre : x %.0f, y %.0f",
		qui, p.x, p.y, p.z, p.x - zone.x, p.y - zone.y))
	dire(string.format("murs : ouest %.0f u, est %.0f u, sud %.0f u, nord %.0f u (nord = y qui monte)",
		p.x - (zone.x - ZONE_X), zone.x + ZONE_X - p.x, p.y - (zone.y - ZONE_Y), zone.y + ZONE_Y - p.y))
	local pire, detail = depassements(zone, p)
	if pire == 0 then
		dire("OUI : la boîte tient dans la zone.")
	else
		dire((pire <= 100 and "PRESQUE" or "NON") .. " : la boîte dépasse (" .. detail .. ").")
	end
end

local function chemin_vers_centre(zone, ply)
	local d = Vector(zone.x, zone.y, 0) - ply:GetPos()
	d.z = 0
	if d:Length() < 2 then return dire("tu es au centre : vise tes pieds pour coller.") end
	local yeux = Angle(0, ply:EyeAngles().y, 0)
	local devant, droite = d:Dot(yeux:Forward()), d:Dot(yeux:Right())
	dire(string.format("pour le centre : %.0f u %s, %.0f u %s ; vise la croix rouge pour coller.",
		math.abs(devant), devant >= 0 and "devant" or "derrière", math.abs(droite), droite >= 0 and "à droite" or "à gauche"))
end

local function cacher()
	hook.Remove("PostDrawTranslucentRenderables", "iker_ou")
	timer.Remove("iker_ou")
end

-- croix et anneau au centre de la zone, mât visible de loin
local function montrer(zone, hauteur)
	local c = Vector(zone.x, zone.y, 0)
	c.z = sol(Vector(zone.x, zone.y, hauteur)) + 4
	hook.Add("PostDrawTranslucentRenderables", "iker_ou", function(prof, ciel)
		if prof or ciel then return end
		render.SetColorMaterial()
		render.DrawBeam(c - Vector(160, 0, 0), c + Vector(160, 0, 0), 8, 0, 1, ROUGE)
		render.DrawBeam(c - Vector(0, 160, 0), c + Vector(0, 160, 0), 8, 0, 1, ROUGE)
		local avant = c + Vector(100, 0, 0)
		for i = 1, 24 do
			local a = i / 24 * math.pi * 2
			local p = c + Vector(math.cos(a) * 100, math.sin(a) * 100, 0)
			render.DrawBeam(avant, p, 6, 0, 1, BLANC)
			avant = p
		end
		render.DrawBeam(c, c + Vector(0, 0, 700), 5, 0, 1, ROUGE)
	end)
	timer.Create("iker_ou", DUREE, 1, cacher)
end

concommand.Add("iker_ou", function(ply, _, args)
	if args[1] == "0" and not args[2] then return cacher() end
	if not IsValid(ply) then return end
	local x, y = tonumber(args[1]), tonumber(args[2])
	if x and y then cookie.Set(cle(), x .. " " .. y .. " " .. (tonumber(args[3]) or "")) end
	local zone = lire_zone()
	if not zone then
		return dire("zone inconnue sur " .. game.GetMap() .. " : tape une fois iker_ou <x du centre> <y du centre> [z du plafond].")
	end
	mesurer(zone, ply:GetPos(), "toi")
	chemin_vers_centre(zone, ply)
	local repere = IKER_REPERE_POS and IKER_REPERE_POS()
	if repere then mesurer(zone, repere, "build collé") end
	montrer(zone, ply:GetPos().z)
end)
