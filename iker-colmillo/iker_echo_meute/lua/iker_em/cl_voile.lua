-- Les liants de la fin de scène : le fondu au noir entre deux moments, et les voix enregistrées.
local EM = IKER_EM
local voix_en_cours

-- même rendu que les phrases de la grotte : Trajan, taille à l'échelle de l'écran, os pâle
surface.CreateFont("iker_em_voix", { font = "Trajan Pro", size = math.floor(ScrH() * 0.034), weight = 400, extended = true })

-- encre : phrase sombre, pour le blanc du trou noir
function EM.replique(texte, alpha, encre)
	local c = encre and Color(28, 28, 36, alpha) or Color(235, 222, 200, alpha)
	local bord = encre and Color(255, 255, 255, alpha) or Color(0, 0, 0, alpha * 0.8)
	draw.SimpleTextOutlined(texte, "iker_em_voix", ScrW() / 2, ScrH() * 0.84, c,
		TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, bord)
end

-- noir en « entree » s, « pendant() » appelée dans le noir, tenu « tenue » s, puis rendu en « sortie » s
function EM.voile(entree, tenue, sortie, pendant)
	local t0, fait = CurTime(), false
	hook.Add("DrawOverlay", "iker_em_voile", function()
		local t = CurTime() - t0
		local a = t < entree and t / entree or 1 - math.Clamp((t - entree - tenue) / sortie, 0, 1)
		surface.SetDrawColor(0, 0, 0, 255 * a)
		surface.DrawRect(0, 0, ScrW(), ScrH())
		if t >= entree and not fait then
			fait = true
			if pendant then pendant() end
		end
		if t >= entree + tenue + sortie then hook.Remove("DrawOverlay", "iker_em_voile") end
	end)
end

-- tourne le regard du joueur vers « p » ; à n'appeler que dans le noir, pour qu'il ne rate pas la scène
-- celui que la scène suit (EM.iker, donné par le serveur) ; les autres regardent sans qu'on touche à leur vue
function EM.sujet() return IsValid(EM.iker) and EM.iker or LocalPlayer() end
function EM.spectateur() return EM.sujet() ~= LocalPlayer() end

function EM.regarder(p, depuis)
	if EM.spectateur() then return end
	local ply = LocalPlayer()
	local a = (p - (depuis or ply:EyePos())):Angle()
	ply:SetEyeAngles(Angle(math.Clamp(math.NormalizeAngle(a.p), -30, 30), a.y, 0))
end

function EM.taire()
	if IsValid(voix_en_cours) then voix_en_cours:Stop() end
	voix_en_cours = nil
end

function EM.voile_oter()
	hook.Remove("DrawOverlay", "iker_em_voile")
	EM.taire()
end

-- enregistrement iker_voix/<nom> (.mp3, .wav, .ogg), dans sound/ (addon) ou data/ (essai) ; absent = silence
function EM.voix(nom, quand)
	for _, racine in ipairs({ "sound/", "data/" }) do
		for _, ext in ipairs({ ".mp3", ".wav", ".ogg" }) do
			local chemin = racine .. "iker_voix/" .. nom .. ext
			if file.Exists(chemin, "GAME") then
				sound.PlayFile(chemin, "", function(canal)
					if not IsValid(canal) then return end
					EM.taire()
					voix_en_cours = canal
					if quand then quand(canal:GetLength()) end
				end)
				return
			end
		end
	end
end
