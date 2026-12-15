-- Sous-titres des voix (jouées par le MJ, aucun son synthétisé). Un id par ligne : n = narration, r = Reiga.
SCEAU4B.VOIX = {
	n3 = { "n", "Une silhouette se dessine au-dessus du bassin. L'image tremble, puis retrouve ses contours. Reiga est toujours retenu dans l'obscurité." },
	n6 = { "n", "Les deux rythmes se superposent. Une partie de la voix de Reiga disparaît. Votre référence de Kuga reste pourtant perceptible : vous pouvez suivre ce qui tente de reprendre sa place." },
	n7 = { "n", "L'eau se creuse autour des supports sans se mettre à couler. Une ligne se tend vers votre opérateur. Vous avez le temps de prévenir, de le couvrir ou de prendre sa place." },
	n8 = { "n", "L'image s'éclaircit un instant. Reiga vous regarde, puis regarde les liens qui disparaissent hors de votre champ de vision." },
	n9 = { "n", "La silhouette de Reiga s'efface. Les trois courants retrouvent des trajectoires distinctes, ou s'éteignent l'un après l'autre si vous avez fermé l'accès. Dans le bassin, une goutte résonne encore. Puis vous n'entendez plus que les pas de vos compagnons." },
	r1 = { "r", "Vous êtes revenus." },
	r2 = { "r", "Vous êtes venus aussi. Dites-moi ce que cette présence fait de votre côté. Je vous écoute." },
	r3 = { "r", "Je vous sens plus près. Qu'avez-vous trouvé ?" },
	r4 = { "r", "Cette pression me rejoint ici. Lorsqu'elle augmente, ce qui me retient se resserre. Je n'avais pas compris qu'une partie venait de votre côté." },
	r5 = { "r", "Quand Kuga m'a enfermé, il a laissé sa volonté dans ce qui me retenait. Je la reconnais encore." },
	r6 = { "r", "Mais cette autre tension… elle s'appuie sur ma résistance. Chaque fois que je tiens, quelque chose la reprend pour se maintenir." },
	r7 = { "r", "Je veux que cette chose cesse de décider à ma place. Mais je ne vous demanderai pas d'exposer tout un district pour me soulager sans comprendre ce que vous faites." },
	r8 = { "r", "Je peux tenir encore. Mais gardez la trace de ce que vous avez découvert. Que cela ne redevienne pas seulement une ligne oubliée dans un dossier." },
	r9 = { "r", "Je suis là. Écoutez ma réponse. Ne suivez pas seulement ce qui est le plus fort." },
	r10 = { "r", "Il y a des choses que je ne parviens plus à compter ici. Les jours. Les silences. Les fois où j'ai cru entendre quelqu'un." },
	r11 = { "r", "Vos noms, je les retiens. Ils me rappellent qu'il existe encore un dehors." },
	r12 = { "r", "Parce que ce qu'il m'a fait n'a pas à décider de tout ce qu'il reste de moi." },
	r13 = { "r", "Préparez-vous avant de promettre. Je préfère vous savoir vivants et capables d'agir." },
	r14 = { "r", "Vous avez appris à reconnaître ce qui vient de lui. Gardez cette différence." },
	r15 = { "r", "Si nous nous retrouvons dehors, assurez-vous que c'est bien moi. Et regardez qui se tient derrière moi." },
}
-- ordre d'affichage dans le panneau
SCEAU4B.VOIX_ORDRE = {
	n = { "n3", "n6", "n7", "n8", "n9" },
	r = { "r1", "r2", "r3", "r4", "r5", "r6", "r7", "r8", "r9", "r10", "r11", "r12", "r13", "r14", "r15" },
}
-- durée de lecture (s) avant le fondu de sortie ; comme la scène 1 (5,8 s pour 65 signes, 8 s pour 110, 6,4 s pour 70) : ~0,073 s par signe
function SCEAU4B.voixDuree(texte)
	local n = (utf8 and utf8.len(texte)) or #texte
	return math.Clamp(n * 0.073, 3.5, 22)
end
