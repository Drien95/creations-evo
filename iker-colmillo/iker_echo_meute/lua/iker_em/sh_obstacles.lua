-- CUIT par echo-meute/outils/cuire_obstacles.py à partir de la géométrie affichée du build. Ne pas éditer.
local lignes = {}
for k = 1, 4 do
	for _, l in ipairs(include("iker_em/sh_obstacles_" .. k .. ".lua")) do lignes[#lignes + 1] = l end
end
return { n = 513, base = 40, creux = 60, unite = 1.5, lignes = lignes }
