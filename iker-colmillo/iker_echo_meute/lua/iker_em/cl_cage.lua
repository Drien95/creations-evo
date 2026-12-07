-- La cinématique de la cage : pendant que les falaises se referment sur Iker, la caméra le filme
-- en trois plans. Jouée par la nuit (cl_nuit), chez tous ceux qui la voient ; les voix restent celles de la nuit.
local EM = IKER_EM

local PLAN2, PLAN3, FIN = 8, 17, 25 -- secondes depuis le début de la cage
local DUREE_NOIR = 0.6              -- fondu bref entre deux plans
local PAS = 20

local C -- { o, t0, vers (d'Iker vers la meute), cote }

local function adoucir(k)
	k = math.Clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- jusqu'où la caméra peut s'écarter d'Iker dans cette direction sans entrer dans la pierre
local function recul(depuis, dir, voulu)
	local d = PAS
	while d + PAS <= voulu do
		local x, z = EM.apercu(C.o, depuis + dir * (d + PAS))
		if not EM.C.degage(x, -z, PAS) then break end
		d = d + PAS
	end
	return d
end

local function derriere(pied, angle, voulu, haut)
	local dir = -(C.vers * math.cos(angle) + C.cote * math.sin(angle))
	return pied + dir * recul(pied, dir, voulu) + Vector(0, 0, haut)
end

-- u : secondes depuis le début de la cage ; renvoie l'oeil, le point visé et le champ
local function plan(u, pied)
	if u < PLAN2 then -- dans son dos : les falaises surgissent devant et sur les côtés
		local k = adoucir(u / PLAN2)
		return derriere(pied, 0.2, 300, Lerp(k, 115, 160)),
			pied + C.vers * 700 + Vector(0, 0, Lerp(k, 40, 160)), 84
	elseif u < PLAN3 then -- la caméra tourne autour de lui : dehors, la meute s'éteint
		local k = adoucir((u - PLAN2) / (PLAN3 - PLAN2))
		return derriere(pied, Lerp(k, -1.2, 1.2), 250, 160), pied + C.vers * 260 + Vector(0, 0, 60), 78
	end
	local k = adoucir((u - PLAN3) / (FIN - PLAN3)) -- à ses pieds : le ciel se referme au-dessus de lui
	return derriere(pied, -2.4, 220, 24),
		LerpVector(adoucir(k * 1.3), pied + Vector(0, 0, 70), pied + C.vers * 90 + Vector(0, 0, 900)), Lerp(k, 76, 92)
end

local function vue()
	if not C then return end
	local u = CurTime() - C.t0
	if u < 0 then return end
	local oeil, vise, champ = plan(u, EM.sujet():GetPos())
	local tr = util.TraceLine({ start = EM.sujet():GetPos() + Vector(0, 0, 60), endpos = oeil, filter = player.GetAll() })
	if tr.Hit and not tr.StartSolid then oeil = tr.HitPos + tr.HitNormal * 12 end
	return { origin = oeil, angles = (vise - oeil):Angle(), fov = champ, drawviewer = u < PLAN3 }
end

local function peindre()
	if not C then return end
	local u = CurTime() - C.t0
	if u < -DUREE_NOIR then return end
	local noir = 0
	for _, coupe in ipairs({ 0, PLAN2, PLAN3 }) do noir = math.max(noir, 1 - math.abs(u - coupe) / DUREE_NOIR) end
	surface.SetDrawColor(0, 0, 0, 255 * noir)
	surface.DrawRect(0, 0, ScrW(), ScrH())
	if u >= 0 then
		local bande = ScrH() * 0.1
		surface.SetDrawColor(0, 0, 0, 255)
		surface.DrawRect(0, 0, ScrW(), bande)
		surface.DrawRect(0, ScrH() - bande, ScrW(), bande)
	end
end

local M = {}

-- dernier plan, le regard au ciel : la cage doit se voir entière, le grand croc du build ne passe pas devant
function M.au_ciel() return C ~= nil and CurTime() - C.t0 >= PLAN3 end

function M.oter()
	C = nil
	hook.Remove("CalcView", "iker_em_cage")
	hook.Remove("HUDPaint", "iker_em_cage")
	hook.Remove("HUDShouldDraw", "iker_em_cage")
end

-- o : repère gravé ; t0 : l'heure où les falaises sortent ; pied, meute : où est Iker, où il dormait parmi les siens (monde)
function M.lancer(o, t0, pied, meute)
	M.oter()
	local vers = meute - pied
	vers.z = 0
	vers:Normalize()
	C = { o = o, t0 = t0, vers = vers, cote = Vector(-vers.y, vers.x, 0) }
	hook.Add("CalcView", "iker_em_cage", vue)
	hook.Add("HUDPaint", "iker_em_cage", peindre)
	hook.Add("HUDShouldDraw", "iker_em_cage", function(nom)
		if CurTime() >= C.t0 and nom ~= "CHudGMod" then return false end
	end)
end

return M
