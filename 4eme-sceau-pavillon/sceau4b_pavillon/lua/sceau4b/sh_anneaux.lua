-- Partagé : quels triangles appartiennent aux anneaux (mobiles, sans collision), et leur phase de rotation.
SCEAU4B.ANNEAUX_C = Vector(0, 0, 980)
SCEAU4B.DUREE_ACC = 14

-- tout ce qui est à moins de 520 u du centre des anneaux (leur moitié basse descend à z 480) ; le pylône de Kuga est à 950 u
function SCEAU4B.estAnneau(x, y, z)
	local dz = z - SCEAU4B.ANNEAUX_C.z
	return x * x + y * y + dz * dz < 520 * 520
end

-- phase en « secondes de rotation lente » : l'emballement ajoute 44 x 14 / 5 x (t / 14)^5 (vitesse x1 à x45)
function SCEAU4B.phase(t)
	local acc = GetGlobalFloat("sceau4b_acc", 0)
	if acc <= 0 then return t end
	return t + 44 * SCEAU4B.DUREE_ACC / 5 * math.Clamp((t - acc) / SCEAU4B.DUREE_ACC, 0, 1) ^ 5
end
