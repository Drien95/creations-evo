-- L'écho de la meute : « Le croc et les échos ». Addon à part, ne touche pas à iker_colmillo.
IKER_EM = IKER_EM or {}
local EM = IKER_EM

if SERVER then
	for _, f in ipairs({ "sh_obstacles", "sh_obstacles_1", "sh_obstacles_2", "sh_obstacles_3", "sh_obstacles_4", "sh_carte", "sh_sim", "sh_parcours", "sh_textes", "sh_sols", "sh_monde", "cl_ui", "cl_meute", "cl_effets", "cl_formes", "cl_arrivee", "cl_choix", "cl_rochers", "cl_nuit", "cl_ombre", "cl_cage", "cl_voile", "cl_frere", "sh_cine", "cl_cine" }) do
		AddCSLuaFile("iker_em/" .. f .. ".lua")
	end
	resource.AddFile("models/evo/iker_em/loup.mdl")
	resource.AddFile("materials/models/evo/iker_em/loup.vmt")
	resource.AddFile("materials/models/evo/iker_em/lisere.vmt")
	resource.AddFile("materials/models/evo/iker_em/loup_gris.vmt")
	for _, n in ipairs({ "braise", "flamme", "sable", "cendre", "disque", "patte" }) do
		resource.AddFile("materials/iker_em/" .. n .. ".vmt")
	end
	resource.AddFile("materials/iker_em/aura_colmillo2.png")
	for _, n in ipairs({ "pas1.wav", "pas2.wav", "pas3.wav", "vent.wav", "murmure.mp3" }) do resource.AddFile("sound/iker_em/" .. n) end
end

-- le terrain est celui du build : lecture seule des données de iker_colmillo
if not file.Exists("iker_scene/sh_donnees.lua", "LUA") then
	print("[iker_em] build d'Iker absent (iker_colmillo) : écho non chargé")
	return
end
EM.C = include("iker_em/sh_carte.lua")(include("iker_scene/sh_donnees.lua"), include("iker_em/sh_obstacles.lua"))
EM.S = assert(CompileFile("iker_em/sh_sim.lua"))(EM.C)
EM.P = assert(CompileFile("iker_em/sh_parcours.lua"))(EM.S)
EM.TXT = include("iker_em/sh_textes.lua")
include("iker_em/sh_monde.lua")

if SERVER then
	include("iker_em/sv_main.lua")
else
	include("iker_em/cl_ui.lua")
	include("iker_em/cl_voile.lua")
	include("iker_em/cl_meute.lua")
	include("iker_em/cl_effets.lua")
	include("iker_em/cl_arrivee.lua")
	include("iker_em/cl_choix.lua")
	include("iker_em/cl_nuit.lua")
	include("iker_em/cl_frere.lua")
	include("iker_em/cl_cine.lua")
end
