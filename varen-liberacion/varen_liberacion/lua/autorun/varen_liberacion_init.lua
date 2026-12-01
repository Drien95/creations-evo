-- Liberación de Varen : chargeur (sv, sh, un cl par pièce). Ne charge rien hors des maps de sh_config (VAREN.CARTES).
AddCSLuaFile("varen_liberacion/sh_config.lua")
include("varen_liberacion/sh_config.lua")
local carte, voulue = string.lower(game.GetMap()), false
for _, mot in ipairs(VAREN.CARTES) do voulue = voulue or string.find(carte, mot, 1, true) ~= nil end
if not voulue then return end

local PARTAGES = { "sh_collision.lua", "sh_dune_forme.lua", "sh_ruines_forme.lua", "sh_bord_forme.lua", "sh_solide.lua", "sh_dune_solide.lua", "sh_ruines_solide.lua", "sh_bord_solide.lua", "sh_objets_forme.lua", "sh_objets_solide.lua" }
for _, f in ipairs(PARTAGES) do                    -- formes et collisions : les mêmes des deux côtés
	AddCSLuaFile("varen_liberacion/" .. f)
	include("varen_liberacion/" .. f)
end

local CLIENT_FICHIERS = { "cl_decor.lua", "cl_lignes.lua", "cl_00_secours.lua", "cl_dune.lua", "cl_dune_effets.lua", "cl_ruines.lua", "cl_bord.lua", "cl_bord_effets.lua", "cl_encre.lua", "cl_scene.lua", "cl_acteurs.lua", "cl_objets.lua", "cl_duel_os.lua", "cl_duel_hud.lua", "cl_cosmetiques.lua", "cl_duel.lua" }
if SERVER then
	for _, f in ipairs(CLIENT_FICHIERS) do AddCSLuaFile("varen_liberacion/" .. f) end
	include("varen_liberacion/sv_scene.lua")
	include("varen_liberacion/sv_conduite.lua")
	include("varen_liberacion/sv_duel.lua")
	include("varen_liberacion/sv_cosmetiques.lua")
	include("varen_liberacion/sv_secours.lua")
else
	for _, f in ipairs(CLIENT_FICHIERS) do include("varen_liberacion/" .. f) end
end
