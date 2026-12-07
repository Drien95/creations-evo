-- Dans le blanc du trou noir (celui d'iker_colmillo) : le frère parle, puis le noir, et le monde revient.
local EM = IKER_EM

local AVALE = 32        -- s après l'ouverture : la sphère a englouti tout le monde
local SILENCE = 4       -- le blanc seul, avant le premier mot
local APRES = 7         -- le dernier mot reste, avant le noir

-- le texte seul ; les lignes se partagent la durée selon leur longueur
local LETTRES_PAR_S = 12   -- rythme de lecture
local LIGNES = {
	"Te voilà. Tu en as mis, du temps.",
	"Non, ne baisse pas les yeux, je ne suis pas en colère.",
	"Je l’ai été, au début. Cette nuit-là, je t’ai attendu au pied du croc.",
	"Je t’avais gardé le côté tendre, comme toujours.",
	"Je me disais que tu avais trouvé mieux qu’une proie, que tu allais rentrer en riant, et me raconter.",
	"Alors j’ai attendu.",
	"Le vent s’est levé, les autres sont partis chercher un abri, et moi je suis resté, parce que si je bougeais, tu ne m’aurais pas trouvé.",
	"Le sable montait, et je me répétais : il va revenir. Il va revenir.",
	"Tu veux savoir si j’ai eu peur ? Oui. Pas de mourir.",
	"J’ai eu peur que tu rentres, qu’il n’y ait plus personne, et que tu restes seul.",
	"Et c’est ce qui est arrivé, pas vrai ?",
	"Tu as couru si longtemps que tu as fini par croire que c’était nous qui t’avions laissé.",
	"C’était plus facile comme ça. Je comprends.",
	"Moi aussi, petit frère, j’aurais préféré ça. Mais écoute-moi.",
	"Tu es parti une nuit. Une seule. Tu n’as pas à la payer toute ta vie.",
	"Arrête de courir. Tu m’as retrouvé. Je n’attends plus.",
	"Là-haut, quelqu’un t’attend. Lui, ne le fais pas attendre.",
	"Remonte.",
}

local TOTAL = 0
for _, l in ipairs(LIGNES) do TOTAL = TOTAL + #l end

local etat

function EM.frere_oter()
	hook.Remove("Think", "iker_em_frere")
	hook.Remove("HUDPaint", "iker_em_frere")
	if etat and IsValid(etat.murmure) then etat.murmure:Stop() end
	etat = nil
end

local function reveiller()
	EM.voile(4, 2, 4, function()
		net.Start("iker_em_reveil")
		net.SendToServer()
		EM.frere_oter()
		if EM.arrivee_oter then EM.arrivee_oter() end
	end)
end

-- pas de voix : le texte à l'écran, et un murmure d'esprit heureux tant qu'il est là
local MURMURE = "sound/iker_em/murmure.mp3"
local function dire(e)
	e.dite, e.duree = CurTime(), TOTAL / LETTRES_PAR_S
	sound.PlayFile(MURMURE, "noplay noblock", function(canal)
		if not IsValid(canal) then return end
		if etat ~= e then return canal:Stop() end
		canal:EnableLooping(true)
		canal:Play()
		e.murmure = canal
	end)
end

local function penser()
	local e, debut = etat, GetGlobalFloat("iker_trou", 0)
	if not e then return end
	if debut == 0 then -- refermé par une commande : on ne dit plus rien
		if e.dite then EM.frere_oter() end
		return
	end
	if e.fini or CurTime() - debut < AVALE + SILENCE then return end
	if not e.dite then return dire(e) end
	if CurTime() - e.dite >= e.duree + APRES then
		e.fini = true
		reveiller()
	end
end

-- la ligne en cours à l'instant t, et son fondu
local function ligne(e, t)
	local debut = 0
	for _, l in ipairs(LIGNES) do
		local d = e.duree * #l / TOTAL
		if t < debut + d then return l, math.min((t - debut) / 0.5, (debut + d - t) / 0.5) end
		debut = debut + d
	end
end

local function peindre()
	local e = etat
	if not e or not e.dite then return end
	local texte, a = ligne(e, CurTime() - e.dite)
	if texte and a > 0 then EM.replique(texte, 255 * math.min(1, a), true) end -- encre : on est sur du blanc
end

function EM.frere_lancer()
	etat = {}
	hook.Add("Think", "iker_em_frere", penser)
	hook.Add("HUDPaint", "iker_em_frere", peindre)
end

net.Receive("iker_em_frere", EM.frere_lancer) -- essai : commande iker_em_frere
