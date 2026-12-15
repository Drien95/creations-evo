-- sceau4b_isoler : trouver quel module dessine un motif gênant (l'anneau), en moins d'une minute.
--   sceau4b_isoler            liste les modules et l'état
--   sceau4b_isoler rien       tout éteint (si l'anneau reste : il ne vient pas de la scène)
--   sceau4b_isoler <module>   SEUL ce module reste allumé
--   sceau4b_isoler -<module>  tout est allumé SAUF ce module
--   Ciel : ciel_dome ciel_nuages ciel_brume ciel_iles ciel_soleil ciel_montagnes (ex. sceau4b_isoler -ciel_nuages)
--   sceau4b_isoler tout       tout rallumé (valeurs par défaut)
local MODULES = { "vent", "ambiance", "ciel", "ciel_dome", "ciel_nuages", "ciel_brume", "ciel_iles", "ciel_soleil", "ciel_montagnes", "eau", "ondes", "ondes_grandes", "bassin_arcs", "filaments", "12ips", "contour", "lanternes_vie" }
local DEFAUT = { ondes_grandes = 0, ["12ips"] = 0, contour = 0 }

local function regler(nom, v) RunConsoleCommand("sceau4b_" .. nom, tostring(v)) end
local function defaut(nom) return DEFAUT[nom] or 1 end

concommand.Add("sceau4b_isoler", function(_, _, args)
	local a = string.lower(args[1] or "")
	if a == "" then
		for _, m in ipairs(MODULES) do
			local cv = GetConVar("sceau4b_" .. m)
			print(string.format("  %-14s %s", m, cv and cv:GetInt() or "?"))
		end
		print("sceau4b_isoler rien | <module> | -<module> | tout")
		return
	end
	local sans = a:sub(1, 1) == "-"
	local cible = sans and a:sub(2) or a
	local connu = false
	for _, m in ipairs(MODULES) do if m == cible then connu = true end end
	if a ~= "rien" and a ~= "tout" and not connu then print("[sceau4b] module inconnu : " .. a) return end
	for _, m in ipairs(MODULES) do
		local v
		if a == "tout" then v = defaut(m)
		elseif a == "rien" then v = 0
		elseif sans then v = (m == cible) and 0 or defaut(m)
		else v = (m == cible) and 1 or 0 end
		if cible == "ciel" and not sans and m:sub(1, 5) == "ciel_" then v = 1 end     -- "ciel" seul : tout le ciel
		if not sans and cible:sub(1, 5) == "ciel_" and m == "ciel" then v = 1 end   -- un sous-element suppose le ciel allume
		regler(m, v)
	end
	print("[sceau4b] isoler " .. a .. " : fait (sceau4b_isoler tout pour remettre)")
end, function(cmd)
	local r = { cmd .. " rien", cmd .. " tout" }
	for _, m in ipairs(MODULES) do r[#r + 1] = cmd .. " " .. m r[#r + 1] = cmd .. " -" .. m end
	return r
end)
