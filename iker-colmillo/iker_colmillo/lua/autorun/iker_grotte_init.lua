-- la grotte du Colmillo : chargement (serveur et client)
local dossier = "iker_grotte/"
if SERVER then
	for _, f in ipairs({ "sh_peintures.lua", "sh_galerie.lua", "cl_grotte.lua" }) do AddCSLuaFile(dossier .. f) end
end
local peintures = include(dossier .. "sh_peintures.lua")
local galerie = include(dossier .. "sh_galerie.lua")(peintures)
if SERVER then include(dossier .. "sv_grotte.lua")(galerie) end
if CLIENT then include(dossier .. "cl_grotte.lua")(galerie) end
