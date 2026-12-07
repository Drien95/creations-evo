-- décor solide de la scène d'Iker : sol, rochers, croc et arbres (serveur et client)
if SERVER then
	AddCSLuaFile("iker_scene/sh_donnees.lua")
	AddCSLuaFile("iker_scene/sh_faces.lua")
	AddCSLuaFile("iker_scene/sh_solide.lua")
	AddCSLuaFile("iker_scene/sh_gravure.lua")
	AddCSLuaFile("iker_scene/sh_repere.lua")
	include("iker_scene/sv_cine.lua")
	include("iker_scene/sv_machoire.lua")
end
include("iker_scene/sh_repere.lua")
include("iker_scene/sh_solide.lua")(include("iker_scene/sh_donnees.lua"), include("iker_scene/sh_faces.lua"))
