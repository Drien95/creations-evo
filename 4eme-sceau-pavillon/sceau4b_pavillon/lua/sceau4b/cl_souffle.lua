-- Client : lueur de l'emballement, puis explosion (flash, ondes, poussière soufflée, secousse, son).
local CENTRE = SCEAU4B.ANNEAUX_C
local V = Vector
local LUEUR = Material("sprites/light_glow02_add")
local TRAIT = Material("trails/laser")
local vu, flash = 0, 0

local function ici()
	local e = SCEAU4B.etat
	if not e.pose or not e.origine or SCEAU4B.zoneF < 0.5 then return end
	if LocalPlayer():GetPos():DistToSqr(e.origine) > 6000 * 6000 then return end
	return e.origine
end

local function poussiere(o)
	local em = ParticleEmitter(o)
	if not em then return end
	for i = 1, 170 do
		local a = math.rad(i * 137.5)
		local dir = V(math.cos(a), math.sin(a), 0)
		local p = em:Add("particle/particle_smokegrenade", o + dir * math.Rand(30, 180) + V(0, 0, math.Rand(10, 50)))
		if p then
			p:SetVelocity(dir * math.Rand(500, 900) + V(0, 0, math.Rand(10, 90)))
			p:SetAirResistance(160)
			p:SetDieTime(math.Rand(1.4, 2.8))
			p:SetStartAlpha(150)
			p:SetEndAlpha(0)
			p:SetStartSize(30)
			p:SetEndSize(math.Rand(120, 200))
			local g = math.random(120, 165)
			p:SetColor(g, g, g + 8)
		end
	end
	em:Finish()
end

local function exploser(o)
	flash = CurTime()
	util.ScreenShake(o, 14, 40, 2.2, 5000)
	local perso = SCEAU4B.sonPerso and SCEAU4B.sonPerso("sceau4b/souffle.wav")
	if perso then surface.PlaySound(perso)
	else
		surface.PlaySound("ambient/explosions/explode_4.wav")
		surface.PlaySound("ambient/explosions/explode_8.wav")
	end
	poussiere(o)
	local l = DynamicLight(46021)
	if l then
		l.pos, l.r, l.g, l.b = o + CENTRE, 255, 225, 180
		l.brightness, l.size, l.decay, l.dietime = 6, 2200, 2200, CurTime() + 1.2
	end
end

SCEAU4B.hookZone("Think", "sceau4b_souffle", function()
	local boum = GetGlobalFloat("sceau4b_boum", 0)
	if boum <= 0 or boum == vu or CurTime() < boum then return end
	vu = boum
	local o = ici()
	if o and CurTime() - boum < 1 then exploser(o) end
end)

SCEAU4B.hookZone("HUDPaint", "sceau4b_flash", function()
	local s = CurTime() - flash
	if s < 0 or s > 0.7 then return end
	surface.SetDrawColor(255, 244, 225, 235 * (1 - s / 0.7) ^ 2)
	surface.DrawRect(0, 0, ScrW(), ScrH())
end)

local function cercle(centre, rayon, epais, couleur)
	render.StartBeam(49)
	for i = 0, 48 do
		local a = i / 48 * math.pi * 2
		render.AddBeam(centre + V(math.cos(a) * rayon, math.sin(a) * rayon, 0), epais, 0.5, couleur)
	end
	render.EndBeam()
end

local function ondes(o, s)
	render.SetMaterial(TRAIT)
	for k, depart in ipairs({ 0, 0.16, 0.38 }) do
		local u = (s - depart) / 1.3
		if u > 0 and u < 1 then
			local c = Color(255, 225, 185, 255 * (1 - u) ^ 1.5)
			cercle(o + (k == 3 and V(0, 0, 14) or CENTRE), 60 + (k == 3 and 620 or 1300 - k * 200) * math.sqrt(u), 46 * (1 - u) + 6, c)
		end
	end
end

local function lueur(o, t, acc)
	local u = math.Clamp((t - acc) / SCEAU4B.DUREE_ACC, 0, 1)
	local taille = (90 + 520 * u ^ 3) * (1 + 0.12 * math.sin(t * (8 + 30 * u)))
	render.SetMaterial(LUEUR)
	render.DrawSprite(o + CENTRE, taille, taille, Color(255, 205, 140, 80 + 175 * u))
	local l = DynamicLight(46022)
	if l then
		l.pos, l.r, l.g, l.b = o + CENTRE, 255, 200, 130
		l.brightness, l.size, l.decay, l.dietime = 1 + 4 * u, 400 + 1200 * u, 1000, t + 0.2
	end
end

SCEAU4B.hookZone("PostDrawTranslucentRenderables", "sceau4b_souffle", function(fond, ciel, ciel3d)
	if fond or ciel or ciel3d then return end
	local o = ici()
	if not o then return end
	local t, acc, boum = CurTime(), GetGlobalFloat("sceau4b_acc", 0), GetGlobalFloat("sceau4b_boum", 0)
	if boum > 0 and t >= boum then
		local s = t - boum
		if s > 2 then return end
		ondes(o, s)
		render.SetMaterial(LUEUR)
		local taille = 500 + 2600 * s
		render.DrawSprite(o + CENTRE, taille, taille, Color(255, 215, 160, 255 * math.max(0, 1 - s / 1.1)))
	elseif acc > 0 then
		lueur(o, t, acc)
	end
end)
