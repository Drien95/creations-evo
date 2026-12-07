-- l'écho de la meute : ce que le serveur et les clients doivent calculer pareil
AddCSLuaFile()
IKER_ECHO = { NOMBRE = 14, CROC = Vector(380, 1995, 0), PIED = Vector(380, 1380, 0), ARRIVE = 750 }

-- place du loup k au pied du croc, relative à l'origine de la scène : côte à côte
function IKER_ECHO.place(k)
	return IKER_ECHO.PIED + Vector((k - (IKER_ECHO.NOMBRE + 1) / 2) * 105, (k % 2) * 40, 0)
end
