-- L'ombre : des falaises sortent du sol autour d'Iker et se referment au-dessus de lui, comme une cage.
local EM = IKER_EM
local R = include("iker_em/cl_rochers.lua")
local NB, RAYON, REPLI = 16, 1130, 40
local PIERRE = { Color(5, 6, 16), Color(14, 18, 36), Color(30, 38, 66), Color(56, 66, 100) }
local IVOIRE = { Color(52, 58, 92), Color(120, 128, 156), Color(190, 192, 202), Color(236, 234, 222) }
local pans

local function piece(pan, graine, dim, pointe, tons, off, ang, lueur, encre)
	pan.parts[#pan.parts + 1] = { r = R.rocher(graine, dim, pointe, tons, lueur, encre), off = off, ang = ang }
end

-- repère d'un pan : x vers le centre, z vers le haut ; massif, blocs accrochés, trois crocs
local function tailler(pan, i)
	local H = 620 + 260 * R.alea(i + 7)
	pan.h = H
	piece(pan, 900 + i, Vector(120, 190, H), 0.4, PIERRE, Vector(0, 0, H * 0.75), angle_zero, nil, 8)
	for k = 1, 6 do
		local a, b = R.alea(i * 17 + k), R.alea(i * 29 + k)
		piece(pan, 950 + i * 7 + k, Vector(60 + 50 * a, 70 + 70 * b, 110 + 130 * a), 0.55, PIERRE,
			Vector(70 + 40 * b, (a - 0.5) * 300, H * (0.15 + 0.2 * k)), Angle(10 + 25 * b, 0, (a - 0.5) * 40), nil, 5)
	end
	for k = 1, 4 do -- éclats de givre dans les failles, comme les flammes des loups : le seul bleu vif
		local a, l = R.alea(i * 41 + k), 40 + 55 * R.alea(i * 43 + k)
		piece(pan, 1200 + i * 5 + k, Vector(l * 0.2, l * 0.2, l), 0.85, R.GIVRE,
			Vector(125 + 30 * a, (a - 0.5) * 340, H * (0.25 + 0.3 * k)), Angle(40 + 30 * a, 0, (a - 0.5) * 70), nil, 3)
	end
	for k = -1, 1 do -- crocs d'ivoire à la crête, tournés vers le centre et vers le bas
		local l = (k == 0 and 270 or 180) + 60 * R.alea(i * 5 + k)
		piece(pan, 1100 + i * 3 + k, Vector(38, 38, l), 0.95, IVOIRE,
			Vector(150 + l * 0.6, k * 135, H * 1.62 - math.abs(k) * 70), Angle(112, 0, k * 8), nil, 6)
	end
end

local M = {}

function M.liberer()
	for _, pan in ipairs(pans or {}) do
		for _, p in ipairs(pan.parts) do R.liberer(p.r) end
	end
	pans = nil
end

-- centre : monde ; solde(p) : hauteur du sol en ce point
function M.creer(centre, solde)
	M.liberer()
	pans = {}
	for i = 1, NB do
		local a = (i + 0.3 * R.alea(i)) / NB * math.pi * 2
		local p = centre + Vector(math.cos(a), math.sin(a), 0) * (RAYON * (0.94 + 0.14 * R.alea(i + 3)))
		p.z = solde(p) - 60
		pans[i] = { p = p, yaw = math.deg(a) + 180, retard = R.alea(i + 11), parts = {} }
		tailler(pans[i], i)
	end
end

local function doux(a, b, v)
	local k = math.Clamp((v - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end

-- u : secondes depuis le début de l'ombre
function M.dessiner(u)
	if not pans or u <= 0 then return end
	render.SetMaterial(R.mat)
	for _, pan in ipairs(pans) do
		local monte = doux(pan.retard * 3, 9 + pan.retard * 3, u)
		local base = pan.p - Vector(0, 0, (1 - monte) * pan.h * 2.1)
		local ang = Angle(doux(5 + pan.retard * 4, 24, u) * (REPLI - pan.retard * 9), pan.yaw, 0)
		if monte > 0 then
			for _, part in ipairs(pan.parts) do
				local p, a = LocalToWorld(part.off, part.ang, base, ang)
				R.poser(part.r, p, a, 1)
			end
		end
	end
end

return M
