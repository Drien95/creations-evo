-- ESSAI : le grand Colmillo arrive de face, puis s'embrase.
local EM = IKER_EM
local S = EM.S
local ECH, MARCHE, DUREE, DEPUIS = 3.1, 90, 5, 450 -- échelle (x loup), vitesse u/s, durée de marche, distance
local loup, t0, fin, yaw, ph, aura
-- rechargement à chaud : les anciens grands loups d'essai (échelle > 4) ne doivent pas rester empilés
for _, e in ipairs(ents.GetAll()) do
	if e:EntIndex() == -1 and e:GetModel() == "models/evo/iker_em/loup.mdl" and e:GetModelScale() > 4 then e:Remove() end
end

-- aura peinte (16 images en boucle, echo-meute/outils/peindre_aura.py) : un rectangle face à la caméra
local MAT = Material("iker_em/aura_colmillo2.png", "smooth")
local HAUT, BLANC = Vector(0, 0, 1), Color(255, 255, 255)

local function sommet(p, u, v)
	mesh.Position(p)
	mesh.TexCoord(0, u, v)
	mesh.Color(BLANC.r, BLANC.g, BLANC.b, 255)
	mesh.AdvanceVertex()
end

-- pochoir : le loup garde son dessin intact, l'aura ne peint qu'autour de lui
local function masquer_loup()
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(1)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)
	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.OverrideColorWriteEnable(true, false)
	loup:DrawModel()
	render.OverrideColorWriteEnable(false, false)
	render.SetStencilCompareFunction(STENCIL_NOTEQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)
end

local function dessinerAura()
	if not aura or not IsValid(loup) then return end
	local age = CurTime() - aura
	local k = math.floor(CurTime() * 12) % 16
	local mini, maxi = loup:GetModelBounds()
	local H = (maxi.z - mini.z) * loup:GetModelScale()
	local vue = loup:GetPos() - EyePos()
	vue.z = 0
	vue:Normalize()
	local droite = vue:Cross(HAUT)
	local jet = math.min(1, age / 0.35)
	local pousse = jet * (1 + 0.3 * math.sin(jet * math.pi)) -- jaillit avec dépassement
	local cote = H * 2.1 * pousse
	local pied = loup:GetPos() - HAUT * (H * 0.06)
	local g, d, haut = pied - droite * (cote * 0.5), pied + droite * (cote * 0.5), HAUT * cote
	local u, v, marge = (k % 4) / 4, math.floor(k / 4) / 4, 1 / 2048
	local u0, v0, u1, v1 = u + marge, v + marge, u + 0.25 - marge, v + 0.25 - marge
	masquer_loup()
	render.SetMaterial(MAT)
	local coins = { { g + haut, u0, v0 }, { d + haut, u1, v0 }, { d, u1, v1 }, { g, u0, v1 } }
	mesh.Begin(MATERIAL_QUADS, 2) -- les deux sens : jamais éliminé par le tri des faces
	for _, i in ipairs({ 1, 2, 3, 4, 4, 3, 2, 1 }) do sommet(coins[i][1], coins[i][2], coins[i][3]) end
	mesh.End()
	render.SetStencilEnable(false)
end

local function oter()
	hook.Remove("Think", "iker_em_arrivee")
	hook.Remove("PostDrawTranslucentRenderables", "iker_em_aura")
	if EM.choix_oter then EM.choix_oter() end
	if IsValid(loup) then loup:Remove() end
	loup = nil
end

local function poser(p)
	local o = EM.origine_essai
	if o then
		local x, z = EM.apercu(o, p)
		return Vector(p.x, p.y, EM.sol_fin(o, x, z))
	end
	local tr = util.TraceLine({ start = p + Vector(0, 0, 200), endpos = p - Vector(0, 0, 600), filter = { LocalPlayer(), loup } })
	return tr.Hit and tr.HitPos or p
end

local function animer()
	if not IsValid(loup) then return oter() end
	local t = CurTime() - t0
	local reste = math.max(0, 1 - t / DUREE) * DEPUIS
	loup:SetPos(poser(fin - yaw:Forward() * reste))
	local seq, cycle = "repos", (t * 30 / 120) % 1
	if reste > 0 then
		ph = (ph + FrameTime() * MARCHE / (S.foulee(MARCHE / ECH) * ECH)) % 1
		seq, cycle = "allure", ph
	end
	local n = loup:LookupSequence(seq)
	if loup:GetSequence() ~= n then loup:ResetSequence(n) end
	loup:SetPoseParameter("allure", reste > 0 and 1 or 0)
	loup:SetCycle(cycle)
	if reste == 0 and not aura then
		aura = CurTime()
		hook.Add("PostDrawTranslucentRenderables", "iker_em_aura", function(profondeur, ciel)
			if not profondeur and not ciel then dessinerAura() end
		end)
		-- arrivé : le choix prend la main sur le loup
		hook.Remove("Think", "iker_em_arrivee")
		EM.choix_lancer(loup, fin, yaw, function() hook.Remove("PostDrawTranslucentRenderables", "iker_em_aura") end)
	end
end

EM.arrivee_oter = oter

function EM.arrivee_lancer(p, a, o)
	oter()
	EM.origine_essai = o and not o:IsZero() and o or nil
	loup = ClientsideModel("models/evo/iker_em/loup.mdl", RENDERGROUP_OPAQUE)
	if not IsValid(loup) then return end
	print(string.format("[iker_em] Colmillo arrive en %.0f %.0f %.0f", p.x, p.y, p.z))
	EM.loup_essai = loup
	loup:SetModelScale(ECH * S.ECH, 0)
	loup.RenderOverride = function(self) -- matériaux translucides : sans écriture de profondeur on voit à travers le loup
		render.OverrideDepthEnable(true, true)
		self:DrawModel()
		render.OverrideDepthEnable(false, false)
	end
	loup:SetBodygroup(1, 0)
	yaw, fin, t0, ph, aura = Angle(0, a, 0), p, CurTime(), 0, false
	loup:SetAngles(yaw)
	hook.Add("Think", "iker_em_arrivee", animer)
end

net.Receive("iker_em_arrivee", function()
	local lancer, p, a, o = net.ReadBool(), net.ReadVector(), net.ReadFloat(), net.ReadVector()
	if not lancer then return oter() end
	EM.arrivee_lancer(p, a, o)
end)
