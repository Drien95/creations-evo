-- Chambre des Reflets (4ème sceau, scène 1). Données : lua/sceau4/sh_index.lua + data_static/sceau4/*.dat
SCEAU4 = SCEAU4 or {}
SCEAU4.ORIGINE_Z = 1.75        -- le repère gravé est posé à 1,75 u au-dessus du sol de la zone

local fichiers = { "sh_index", "sh_commun", "cl_decor", "cl_effets", "cl_panel" }
if SERVER then
	for _, f in ipairs(fichiers) do AddCSLuaFile("sceau4/" .. f .. ".lua") end
end
include("sceau4/sh_index.lua")
include("sceau4/sh_commun.lua")
if SERVER then
	include("sceau4/sv_scene.lua")
	include("sceau4/sv_mj.lua")
else
	include("sceau4/cl_decor.lua")
	include("sceau4/cl_effets.lua")
	include("sceau4/cl_panel.lua")
end
