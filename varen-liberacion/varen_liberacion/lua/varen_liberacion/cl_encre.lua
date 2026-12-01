-- Liberación de Varen : le rendu « encre » (l'auteur, 01/12) : noirs profonds, blancs francs, contours blancs, halo léger.
-- Client seulement, pour qui est dans la boîte (appelé par varen_scene_cl.lua avant les effets d'écran).
-- Contour : l'image moins elle-même décalée d'un pixel et demi ne garde que les bords clairs, rajoutés en lumière.
-- Console (chacun chez soi) : varen_encre <0|1|2>   0 : noir et blanc doux ; 1 : encre ; 2 : encre sans halo (moins coûteux)

local VERSION = "v1"
VarenEncre = VarenEncre or {}
local mode = 1

local DOUX = { ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0.004,
	["$pp_colour_brightness"] = -0.004, ["$pp_colour_contrast"] = 1.07, ["$pp_colour_colour"] = 0.18,
	["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0 }
local ENCRE = { ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0.003,
	["$pp_colour_brightness"] = -0.05, ["$pp_colour_contrast"] = 1.24, ["$pp_colour_colour"] = 0.04,
	["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0 }
local SEUIL = 26                                  -- écart sous lequel un bord est ignoré : le grain ne scintille pas
local FORCE = 2                                   -- nombre de fois où les bords sont rajoutés

local rt, rtTaille, matSource, matBord = nil, nil, nil, nil
local function preparer()
	local l, h = ScrW(), ScrH()
	if rtTaille == l * 10000 + h then return end
	rtTaille = l * 10000 + h
	rt = GetRenderTargetEx("varen_encre_" .. VERSION .. "_" .. l .. "x" .. h, l, h, RT_SIZE_OFFSCREEN,
		MATERIAL_RT_DEPTH_NONE, 0, 0, IMAGE_FORMAT_RGB888)
	matSource = CreateMaterial("varen_encre_source_" .. VERSION, "UnlitGeneric",
		{ ["$basetexture"] = "color/white", ["$ignorez"] = 1 })
	matBord = CreateMaterial("varen_encre_bord_" .. VERSION .. "_" .. l .. "x" .. h, "UnlitGeneric",
		{ ["$basetexture"] = "color/white", ["$ignorez"] = 1 })
	matBord:SetTexture("$basetexture", rt)
end

local function bords(dx, dy)
	local l, h = ScrW(), ScrH()
	render.PushRenderTarget(rt)
	render.SetMaterial(matSource)
	render.DrawScreenQuad()
	render.OverrideBlend(true, BLEND_ONE, BLEND_ONE, BLENDFUNC_REVERSE_SUBTRACT)
	render.DrawScreenQuadEx(dx, dy, l, h)
	cam.Start2D()
	surface.SetDrawColor(SEUIL, SEUIL, SEUIL, 255)
	surface.DrawRect(0, 0, l, h)
	cam.End2D()
	render.OverrideBlend(false)
	render.PopRenderTarget()
	render.SetMaterial(matBord)
	render.OverrideBlend(true, BLEND_ONE, BLEND_ONE, BLENDFUNC_ADD)
	for _ = 1, FORCE do render.DrawScreenQuad() end
	render.OverrideBlend(false)
end

local function etalonner(table_, nuit)
	local clarte, contraste = table_["$pp_colour_brightness"], table_["$pp_colour_contrast"]
	table_["$pp_colour_brightness"], table_["$pp_colour_contrast"] = clarte - 0.065 * nuit, contraste + 0.07 * nuit
	DrawColorModify(table_)
	table_["$pp_colour_brightness"], table_["$pp_colour_contrast"] = clarte, contraste
end

function VarenEncre.dessiner(nuit)
	if mode == 0 then
		etalonner(DOUX, nuit or 0)
		return
	end
	etalonner(ENCRE, nuit or 0)
	preparer()
	render.UpdateScreenEffectTexture()
	matSource:SetTexture("$basetexture", render.GetScreenEffectTexture())
	local e = math.max(1, math.floor(ScrH() / 700 + 0.5))     -- un trait de même finesse à toutes les définitions
	bords(e, e)
	bords(-e, -e)
	if mode == 1 then DrawBloom(0.84, 0.55, 6, 6, 1, 0.9, 0.93, 0.95, 1) end
end

concommand.Add("varen_encre", function(_, _, args)
	local v = tonumber(args[1] or "")
	if v ~= 0 and v ~= 1 and v ~= 2 then print("varen_encre <0|1|2> : 0 noir et blanc doux, 1 encre, 2 encre sans halo ; ici " .. mode) return end
	mode = v
	print("[varen_encre] rendu " .. v)
end)
print("[varen_encre] chargé " .. VERSION)
