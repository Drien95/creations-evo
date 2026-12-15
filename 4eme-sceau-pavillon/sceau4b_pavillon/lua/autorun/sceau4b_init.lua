-- Pavillon de la Veille (4ème sceau, scène 2). Données : lua/sceau4b/sh_index.lua + data_static/sceau4b/*.dat
SCEAU4B = SCEAU4B or {}
SCEAU4B.ALT = 360            -- le dallage (origine du décor) est à 360 u au-dessus du sol de la zone

local fichiers = { "sh_index", "sh_commun", "sh_sol", "sh_activation", "sh_diag", "sh_qualite", "cl_perf", "sh_heure", "sh_anneaux", "sh_bassin", "sh_filaments", "sh_voix", "sh_viser", "sv_voix", "cl_voix", "cl_viser", "cl_zone", "cl_decor", "cl_eau", "cl_ciel",
	"cl_anneaux", "cl_souffle", "cl_bassin", "cl_filaments", "cl_ambiance", "cl_lanternes", "cl_contour", "cl_vent", "cl_panneau", "cl_sons", "cl_isoler", "cl_bench", "cl_levitation" }
if SERVER then
	for _, f in ipairs(fichiers) do AddCSLuaFile("sceau4b/" .. f .. ".lua") end
end
include("sceau4b/sh_index.lua")
include("sceau4b/sh_commun.lua")
include("sceau4b/sh_sol.lua")
include("sceau4b/sh_activation.lua")
include("sceau4b/sh_diag.lua")
include("sceau4b/sh_qualite.lua")
include("sceau4b/sh_heure.lua")
include("sceau4b/sh_anneaux.lua")
include("sceau4b/sh_bassin.lua")
include("sceau4b/sh_filaments.lua")
include("sceau4b/sh_voix.lua")
include("sceau4b/sh_viser.lua")
if SERVER then
	include("sceau4b/sv_scene.lua")
	include("sceau4b/sv_tp.lua")
	include("sceau4b/sv_eau.lua")
	include("sceau4b/sv_anneaux.lua")
	include("sceau4b/sv_bassin.lua")
	include("sceau4b/sv_ambiance.lua")
	include("sceau4b/sv_fin.lua")
	include("sceau4b/sv_voix.lua")
	include("sceau4b/sv_bots.lua")
	include("sceau4b/sv_tests.lua")
else
	include("sceau4b/cl_perf.lua")
	include("sceau4b/cl_zone.lua")
	include("sceau4b/cl_decor.lua")
	include("sceau4b/cl_eau.lua")
	include("sceau4b/cl_ciel.lua")
	include("sceau4b/cl_anneaux.lua")
	include("sceau4b/cl_souffle.lua")
	include("sceau4b/cl_bassin.lua")
	include("sceau4b/cl_filaments.lua")
	include("sceau4b/cl_ambiance.lua")
	include("sceau4b/cl_lanternes.lua")
	include("sceau4b/cl_contour.lua")
	include("sceau4b/cl_vent.lua")
	include("sceau4b/cl_panneau.lua")
	include("sceau4b/cl_sons.lua")
	include("sceau4b/cl_isoler.lua")
	include("sceau4b/cl_bench.lua")
	include("sceau4b/cl_levitation.lua")
	include("sceau4b/cl_voix.lua")
	include("sceau4b/cl_viser.lua")
end
