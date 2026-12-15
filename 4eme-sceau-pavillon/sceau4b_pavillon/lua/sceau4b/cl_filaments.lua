-- Client : filaments (neutres et identiques tant que le bassin n'a rien identifié), axe de lumière, goutte,
-- repères « E » des pupitres et panneau de lecture.
local V = Vector
local LUEUR = Material("sprites/light_glow02_add")
local TRAIT = Material("trails/laser")
local N = 36
local NEUTRE = Color(205, 220, 250)
local ALLURE = { kuga = { periode = 1.6, epais = 9 }, reiga = { periode = 5.2, epais = 5 }, charge = { periode = 3, epais = 6 } }
local NEUTRE_ALLURE = { periode = 3.4, epais = 5 }

-- Couleurs et vecteurs reutilises (aucune allocation par image) ; les dessins sont immediats, un seul objet suffit.
local CT, CL = Color(255, 255, 255, 255), Color(255, 255, 255, 255)
local function teinte(c, a) CT.r, CT.g, CT.b, CT.a = c.r, c.g, c.b, a return CT end
local function teinteL(c, a) CL.r, CL.g, CL.b, CL.a = c.r, c.g, c.b, a return CL end

local function ruban(mat, pts, epais, couleur, n)
	n = n or #pts
	if mat then render.SetMaterial(mat) else render.SetColorMaterial() end
	render.StartBeam(n)
	for i = 1, n do render.AddBeam(pts[i], epais, (i - 1) / (n - 1), couleur) end
	render.EndBeam()
end

local BZ = Vector()        -- point de courbe (repere du monde), reutilise
local function bezier(o, f, s)
	local r = 1 - s
	local c, a, b = SCEAU4B.ANNEAUX_C, f.a, f.b
	local k1, k2, k3 = r * r, 2 * r * s, s * s
	BZ:SetUnpacked(o.x + a.x * k1 + b.x * k2 + c.x * k3, o.y + a.y * k1 + b.y * k2 + c.y * k3, o.z + a.z * k1 + b.z * k2 + c.z * k3)
	return BZ
end

local function lumiere(p, taille, couleur)
	render.SetMaterial(LUEUR)
	render.DrawSprite(p, taille, taille, couleur)
end

local PTS = {}             -- points de chaque filament (vecteurs reutilises), par bit
local sin = math.sin
local ET = Vector()

-- renvoie la force de l'impulsion qui arrive au centre (0 à 1), pour aviver l'axe
local retrait = 0      -- fin : les filaments se rétractent vers leur poste (0 à 1)

local function filament(o, f, t, mode, vus, force)
	local connu = bit.band(vus, f.bit) ~= 0
	local rompu = mode == "coupe" and f.cle == "kuga"
	local depuis = t - GetGlobalFloat("sceau4b_bassin_t", 0)
	if rompu and depuis >= 1.5 then return 0 end
	local al = connu and ALLURE[f.cle] or NEUTRE_ALLURE
	local c = connu and f.couleur or NEUTRE
	local calme = mode == "stable" or mode == "relaye"
	local vib = connu and f.cle == "kuga" and not calme and 3 or 0
	local n = SCEAU4B.P.fil            -- segments : 36 au niveau complet (rendu valide), moins aux niveaux 1 et 2
	local pts = PTS[f.bit]
	if not pts then pts = {} PTS[f.bit] = pts end
	for i = 0, n do
		local s = i / n * (1 - retrait)
		local p = bezier(o, f, s)
		local k = math.sin(math.pi * s)
		local z = p.z + sin(t * 1.1 + s * 9 + f.bit) * 5 * k
		local x, y = p.x, p.y
		if vib > 0 then
			x, y = x + sin(t * 41 + i * 2.3) * vib * k, y + sin(t * 37 + i * 1.7) * vib * k
			z = z + sin(t * 43 + i * 3.1) * vib * k
		end
		if rompu then z = z - 500 * depuis * depuis * k end
		local v = pts[i + 1]
		if not v then v = Vector() pts[i + 1] = v end
		v:SetUnpacked(x, y, z)
	end
	local reste = force * (rompu and 1 - depuis / 1.5 or 1)
	ruban(TRAIT, pts, al.epais * 4, teinte(c, 130 * reste), n + 1)
	ruban(nil, pts, al.epais * 0.6, teinte(c, 210 * reste), n + 1)
	if rompu then return 0 end
	local s = (t / al.periode) % 1 * (1 - retrait)
	lumiere(bezier(o, f, s), al.epais * 9, teinteL(c, 255 * reste))
	-- le filament de Reiga, une fois identifié, renvoie l'impulsion vers le poste
	if connu and f.cle == "reiga" then
		local retour = ((t - 2.6) / al.periode) % 1
		CL.r, CL.g, CL.b, CL.a = 190, 225, 255, 220 * reste
		lumiere(bezier(o, f, (1 - retour) * (1 - retrait)), al.epais * 7, CL)
	end
	return math.max(0, 1 - (1 - s) * al.periode * 2) * reste
end

local AH, AB, AG, AZ = V(), V(), V(), V()
local PAIRE_A, PAIRE_B = { AB, AH }, { AG, AZ }
local CA = Color(255, 255, 255, 255)
local function coulA(r, g, b, a) CA.r, CA.g, CA.b, CA.a = r, g, b, a return CA end
local function axe(o, t, eclat, force, fond)
	local C = SCEAU4B.ANNEAUX_C
	AH:SetUnpacked(o.x + C.x, o.y + C.y, o.z + C.z)
	AB:SetUnpacked(o.x, o.y, o.z + 4)
	force = force * (1 - fond)
	if force > 0.01 then
		ruban(TRAIT, PAIRE_A, 16 + 20 * eclat, coulA(215, 230, 255, (60 + 130 * eclat) * force))
		ruban(nil, PAIRE_A, 1.6, coulA(235, 242, 255, (110 + 120 * eclat) * force))
		lumiere(AH, 90 + 90 * eclat, coulA(220, 232, 255, (140 + 100 * eclat) * force))
	end
	local depuis = t - GetGlobalFloat("sceau4b_goutte", 0)
	if depuis < 0 or depuis >= SCEAU4B.GOUTTE_CHUTE then return end
	local u = depuis / SCEAU4B.GOUTTE_CHUTE
	local z = C.z + (-326 - C.z) * u * u
	AG:SetUnpacked(o.x, o.y, o.z + z)
	AZ:SetUnpacked(o.x, o.y, o.z + math.min(z + 10 + 60 * u, C.z))
	ruban(nil, PAIRE_B, 4, coulA(225, 238, 255, 230))
	lumiere(AG, 22, coulA(240, 246, 255, 255))
end

local cv_fil = CreateClientConVar("sceau4b_filaments", "1", true, false, "Filaments et axe de lumière", 0, 1)
SCEAU4B.hookZone("PostDrawTranslucentRenderables", "sceau4b_filaments", function(fond, ciel, ciel3d)
	if not cv_fil:GetBool() then return end
	local e = SCEAU4B.etat
	if fond or ciel or ciel3d or not e.pose or e.revele < 1 then return end
	local o = e.origine
	if EyePos():DistToSqr(o) > 6000 * 6000 then return end
	local t = CurTime()
	-- les anneaux éclatés : le cadre n'existe plus, tout s'éteint en 2 s
	local boum = GetGlobalFloat("sceau4b_boum", 0)
	local force = boum > 0 and t >= boum and math.max(0, 1 - (t - boum) / 2) or 1
	if force <= 0 then return end
	local mode, vus = GetGlobalString("sceau4b_bassin", "veille"), GetGlobalInt("sceau4b_arcs", 0)
	local eclat = 0
	local fin = GetGlobalString("sceau4b_fin", "")
	retrait = SCEAU4B.finProgres(fin == "couper" and 3.5 or 8)
	if retrait < 1 then
		for _, f in ipairs(SCEAU4B.FILAMENTS) do eclat = math.max(eclat, filament(o, f, t, mode, vus, force * (1 - retrait * 0.6))) end
	end
	axe(o, t, eclat, force, retrait)
	local pupitres = SCEAU4B.PUPITRES
	local oeil = EyePos()
	for i = 1, #pupitres do
		local q = o + pupitres[i].pos
		lumiere(q, 20 + 4 * math.sin(t * 2), coulA(230, 235, 255, 190))
		if oeil:DistToSqr(q) < 260 * 260 then
			cam.Start3D2D(q + V(0, 0, 14), Angle(0, EyeAngles().y - 90, 90), 0.3)
			draw.SimpleTextOutlined("E", "DermaLarge", 0, 0, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, color_black)
			cam.End3D2D()
		end
	end
end)

local TEXTES = {   -- { titre du pupitre, titre du poste, texte, ligne plus petite (facultative) } : textes validés par Adrien (15/12)
	kuga = { "Pupitre de Kuga", "POSTE DE DISTINCTION",
		"Cette signature est celle du premier relevé.\nElle ne demande rien. Elle impose.\nElle s'enfle quand on la nourrit, et se mêle à la voix de Reiga si personne ne la tient à part.\nGardez la référence. Confirmez à haute voix ce que vous mesurez." },
	reiga = { "Pupitre de Reiga", "POSTE DE SOUTIEN",
		"Ce qui répond porte une conscience.\nCe qui commande porte l'emprise.\nCe qui revient sans écouter porte la charge.\nNe traitez pas les trois comme un seul lien.",
		"Demandez-lui d'envoyer un rythme. Écoutez ce qui revient." },
	charge = { "Pupitre de la chaussée", "POSTE DE RÉGULATION",
		"Un lien régulier, qui revient sans jamais écouter.\nIl ne répond à aucune question : il pèse.\nRéduire le débit ne le fera pas parler. Mesurez-le, répartissez-le, ne le questionnez pas.\nPrévoyez un remplaçant : l'opérateur de ce poste se fatigue en premier." },
}
local lu

surface.CreateFont("sceau4b_titre", { font = "Georgia", size = 30, extended = true })
surface.CreateFont("sceau4b_poste", { font = "Georgia", size = 17, extended = true })
surface.CreateFont("sceau4b_texte", { font = "Georgia", size = 23, extended = true })
surface.CreateFont("sceau4b_note", { font = "Georgia", size = 19, italic = true, extended = true })

local function parse(police, couleur, texte)
	texte = string.gsub(string.gsub(texte, "&", "&amp;"), "<", "&lt;")
	return markup.Parse("<font=" .. police .. "><colour=" .. couleur .. ">" .. texte .. "</colour></font>", 520)
end

function SCEAU4B.lire_pupitre(cle)
	local t = TEXTES[cle]
	if not t then return end
	lu = { titre = t[1], poste = t[2], corps = parse("sceau4b_texte", "45,35,28", t[3]),
		note = t[4] and parse("sceau4b_note", "90,50,40", t[4]), fin = CurTime() + 20, lieu = LocalPlayer():GetPos() }
end
net.Receive("sceau4b_pupitre", function() SCEAU4B.lire_pupitre(net.ReadString()) end)

SCEAU4B.hookZone("HUDPaint", "sceau4b_pupitre", function()
	if not lu then return end
	if CurTime() > lu.fin or LocalPlayer():GetPos():DistToSqr(lu.lieu) > 120 * 120 then
		lu = nil
		return
	end
	local hn = lu.note and lu.note:GetHeight() + 22 or 0
	local l, h = 580, lu.corps:GetHeight() + hn + 120
	local x, y = (ScrW() - l) / 2, ScrH() * 0.56 - h / 2
	draw.RoundedBox(6, x, y, l, h, Color(226, 216, 196, 245))
	surface.SetDrawColor(90, 70, 50)
	surface.DrawOutlinedRect(x + 8, y + 8, l - 16, h - 16, 2)
	draw.SimpleText(lu.titre, "sceau4b_titre", x + l / 2, y + 38, Color(60, 30, 24), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	draw.SimpleText(lu.poste, "sceau4b_poste", x + l / 2, y + 66, Color(110, 80, 60), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	lu.corps:Draw(x + 30, y + 88)
	if lu.note then lu.note:Draw(x + 30, y + 88 + lu.corps:GetHeight() + 22) end
end)
