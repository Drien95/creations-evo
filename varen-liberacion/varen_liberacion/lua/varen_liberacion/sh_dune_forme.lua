-- Liberación de Varen, P2 : forme de la dune (S3 « crête en épaule », élargie, choix du 01/12/2026).
-- Fichier commun au serveur et aux clients : le dessin et la collision sortent des mêmes fonctions.
-- Repère : celui de la dalle (x latéral, y vers la lune, z depuis le centre de la plaque repère).

VarenP2 = VarenP2 or {}
local F = {}
VarenP2.forme = F

F.AXE_Y = 2900                      -- crête, dans l'axe de la piste
F.H_BASE = -6.75                    -- pied sous le sable (-0,75) : le raccord est enterré
F.LARGEUR = 1.9                     -- élargissement latéral de S3 (hauteur et profondeur inchangées)
F.XMIN, F.XMAX = -980 * F.LARGEUR, 940 * F.LARGEUR
F.REPERE_MODELE = "models/hunter/plates/plate16x32.mdl"
F.REPERE_TEINTE = { 118, 115, 124 }

function F.estRepere(e)
	if not IsValid(e) or string.lower(e:GetModel() or "") ~= F.REPERE_MODELE then return false end
	local c, t = e:GetColor(), F.REPERE_TEINTE
	return math.abs(c.r - t[1]) <= 1 and math.abs(c.g - t[2]) <= 1 and math.abs(c.b - t[3]) <= 1
end

-- cloche douce : 1 au centre, 0 (pente nulle) à une demi-largeur
local function cloche(x, demi)
	local t = math.abs(x) / demi
	if t >= 1 then return 0 end
	return math.cos(t * math.pi / 2) ^ 2
end

function F.haut(x)                  -- hauteur de la crête à l'abscisse x : sommet, épaule gauche, queue droite
	local u = x / F.LARGEUR
	local a, b, c = 440 * cloche(u, 540), 285 * cloche(u + 480, 500), 150 * cloche(u - 520, 420)
	return (a ^ 6 + b ^ 6 + c ^ 6) ^ (1 / 6)
end
function F.trace(x) return 95 * math.sin(x / (250 * F.LARGEUR)) end      -- crête sinueuse vue de dessus
function F.longueurs(h)             -- versant avant (marchable, 41° au plus) et arrière
	local r = math.sqrt(math.max(h, 0) / 440)
	return math.max(190, 760 * r), math.max(150, 520 * r)
end
local function profil(t, pointe)    -- t : 0 au pied, 1 à la crête
	return Lerp(pointe, t * t * (3 - 2 * t), t ^ 1.7)
end
local function hauteur(h, s) return h * profil(1 - math.abs(s), s < 0 and 0.35 or 0.14) end

-- point de la dune : colonne x, s de -1 (pied avant) à 0 (crête) à 1 (pied arrière) ; z depuis H_BASE
function F.point(x, s)
	local h = F.haut(x)
	local av, ar = F.longueurs(h)
	return x, F.AXE_Y + F.trace(x) + s * (s < 0 and av or ar), hauteur(h, s), h
end

-- hauteur de la surface au-dessus de (x, y), dans le repère de la dalle ; nil hors de la dune
function F.surface(x, y)
	if x <= F.XMIN or x >= F.XMAX then return nil end
	local h = F.haut(x)
	local av, ar = F.longueurs(h)
	local v = y - F.AXE_Y - F.trace(x)
	local s = v / (v < 0 and av or ar)
	if s <= -1 or s >= 1 then return nil end
	return F.H_BASE + hauteur(h, s)
end
