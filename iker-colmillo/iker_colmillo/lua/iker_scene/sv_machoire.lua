-- la mâchoire d'Iker. Console (admin) : iker_machoire (elle respire)  iker_machoire ouvre  iker_machoire 0
concommand.Add("iker_machoire", function(ply, _, args)
	if IsValid(ply) and not ply:IsAdmin() then return end
	if args[1] == "0" then
		SetGlobalFloat("iker_machoire", 0)
		SetGlobalFloat("iker_machoire_ouvre", 0)
	elseif args[1] == "ouvre" then
		if GetGlobalFloat("iker_machoire", 0) == 0 then SetGlobalFloat("iker_machoire", CurTime()) end
		SetGlobalFloat("iker_machoire_ouvre", CurTime() + 0.5)
	else
		SetGlobalFloat("iker_machoire", CurTime())
		SetGlobalFloat("iker_machoire_ouvre", 0)
	end
	print("[iker_machoire] " .. (args[1] or "respire"))
end)

-- le soleil de la map est un rond lumineux dans notre nuit : on l'éteint (iker_soleil 1 pour le rallumer)
local function soleil(allume)
	local trouves = ents.FindByClass("env_sun")
	for _, e in ipairs(trouves) do e:Fire(allume and "TurnOn" or "TurnOff") end
	return #trouves
end
concommand.Add("iker_soleil", function(ply, _, args)
	if IsValid(ply) and not ply:IsAdmin() then return end
	print("[iker_soleil] " .. soleil(args[1] == "1") .. " soleil(s) " .. (args[1] == "1" and "allumés" or "éteints"))
end)

-- le regard du loup : iker_regard <SteamID | SteamID64 | bout du pseudo>   iker_regard 0 (chacun se sent fixé)
local function trouver(texte)
	local bas = string.lower(texte)
	for _, p in ipairs(player.GetAll()) do
		if p:SteamID() == string.upper(texte) or p:SteamID64() == texte then return p end
	end
	for _, p in ipairs(player.GetAll()) do
		if string.find(string.lower(p:Nick()), bas, 1, true) then return p end
	end
end
concommand.Add("iker_regard", function(ply, _, _, ligne)
	if IsValid(ply) and not ply:IsAdmin() then return end
	local texte = string.Trim(string.Replace(ligne or "", '"', ""))   -- la console coupe un SteamID à chaque « : »
	if texte == "" or texte == "0" then
		SetGlobalString("iker_regard", "")
		print("[iker_regard] personne en particulier")
		return
	end
	local p = trouver(texte)
	if not p then print("[iker_regard] introuvable : " .. texte) return end
	SetGlobalString("iker_regard", p:SteamID64())
	print("[iker_regard] fixe " .. p:Nick())
end)

-- le trou noir de la mémoire : iker_trou (il s'ouvre, tout le monde est avalé 30 s plus tard)   iker_trou 0
concommand.Add("iker_trou", function(ply, _, args)
	if IsValid(ply) and not ply:IsAdmin() then return end
	SetGlobalFloat("iker_trou", args[1] == "0" and 0 or CurTime() + 1)
	print("[iker_trou] " .. (args[1] == "0" and "refermé" or "il s'ouvre"))
end)

-- le hurlement qui fige tout et fait éclater le croc : iker_hurle   iker_hurle 0 (le croc se reforme)
concommand.Add("iker_hurle", function(ply, _, args)
	if IsValid(ply) and not ply:IsAdmin() then return end
	SetGlobalFloat("iker_hurle", args[1] == "0" and 0 or CurTime() + 1)
	print("[iker_hurle] " .. (args[1] == "0" and "le croc se reforme" or "le loup hurle"))
end)
