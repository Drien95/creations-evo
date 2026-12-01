# Liberación de Varen : le décor et la scène

Le décor de la scène : la dalle du duel et ses lignes d'argent, la nuit fermée, la dune, les ruines, puis l'anneau de
dunes et de rochers. Map : Hueco Mundo, zone de build. La dune, les ruines et les bords sont dessinés et rendus solides
par l'addon : ils ne comptent aucun prop.

## Fichiers

- [Le dupe](dupe.txt) : 65 props sur 400, avec les 6 plaques de sable et la gravure d'usine. À copier dans `garrysmod/data/advdupe2/`, puis à coller avec Advanced Duplicator 2, figé, **sans le tourner**.
- [L'addon serveur](varen_liberacion/) : le décor les effets, les trois états de la scène et le duel cinématique, pour **tous les joueurs** du serveur. Ils se voient et s'entendent seulement dans la boîte de la scène.
- [Les commandes](COMMANDES.md)

## Où coller le dupe

| Quoi | Valeur |
|---|---|
| Centre de la grande dalle | x -11 240, y -11 437 (centre de la zone de build) |
| Hauteur | les grandes plaques de sable affleurent le sable de la zone (z 13 952), soit un centre de dalle vers z 13 953 à 13 955 |

Le bas des quatre murs descend d'environ 76 unités sous la dalle, dans le sol de la map : c'est voulu.
**Pas encore essayé sur Hueco** (la map ne se teste pas en local) : le staff vérifie la hauteur au premier collage.

**Comment le build est reconnu.** Le dupe porte une gravure d'usine : 3 petites plaques noyées dans la grande dalle. Le
serveur les cherche ; en secours, il reconnaît la dalle à son modèle et à sa teinte. Aucune coordonnée de la map n'est
écrite dans les scripts. `varen_etat_diag` dit comment le build a été trouvé.

## Installer l'addon (staff du serveur)

1. Copier le dossier `varen_liberacion` dans `garrysmod/addons/` du serveur.
2. Redémarrer le serveur (ou changer de map). L'addon ne charge rien sur une map dont le nom ne contient pas « hueco ».
3. Rien à installer chez les joueurs. Les sons sont ceux du jeu de base, et il n'y a pas de musique.

| Fichier | Où il tourne |
|---|---|
| `lua/autorun/varen_liberacion_init.lua` | chargeur : vérifie la map et charge chaque côté |
| `lua/varen_liberacion/sh_config.lua` | serveur et clients : maps et personnes qui mènent la scène |
| `lua/varen_liberacion/sh_gravure.lua` | serveur : lecture de la gravure d'usine |
| `lua/varen_liberacion/sv_scene.lua` | serveur : commandes du MJ, partage des effets, joueurs qui arrivent, effacement |
| `lua/varen_liberacion/sv_scenario.lua`, `sv_conduite.lua` | serveur : les séquences des trois états et leur conduite par le MJ |
| `lua/varen_liberacion/sv_duel.lua`, `sv_cosmetiques.lua`, `sv_secours.lua` | serveur : duel cinématique, objets tenus en main, arrêt d'urgence |
| `lua/varen_liberacion/sh_objets_forme.lua`, `sh_objets_solide.lua` | serveur et clients : râteliers d'épées, éclats de dalle, rapière |
| `lua/varen_liberacion/cl_scene.lua`, `cl_acteurs.lua`, `cl_objets.lua`, `cl_encre.lua` | clients : effets des séquences, ombres des acteurs, objets, rendu encre noir et blanc (activé par défaut) |
| `lua/varen_liberacion/cl_duel.lua`, `cl_duel_os.lua`, `cl_duel_hud.lua`, `cl_cosmetiques.lua`, `cl_00_secours.lua` | clients : caméras et poses du duel, HUD masqué, objets en main, secours |
| `lua/varen_liberacion/sv_plan.lua` | serveur : la place des 65 props, pour ne retirer que ceux du build |
| `lua/varen_liberacion/cl_decor.lua` | clients : nuit, ciel, lune, sable et pierre dessinés |
| `lua/varen_liberacion/cl_lignes.lua` | clients : lignes d'argent, fente, cercle, traces de pas, sons |
| `lua/varen_liberacion/sh_collision.lua` | serveur et clients : collision du sable et des rochers de la Dalle |
| `lua/varen_liberacion/sh_dune_forme.lua`, `sh_ruines_forme.lua`, `sh_bord_forme.lua` | serveur et clients : formes de la dune, des ruines, des bords |
| `lua/varen_liberacion/sh_solide.lua`, `sh_dune_solide.lua`, `sh_ruines_solide.lua`, `sh_bord_solide.lua` | serveur et clients : le décor rendu solide et les bruits de pas |
| `lua/varen_liberacion/cl_dune.lua`, `cl_dune_effets.lua`, `cl_ruines.lua`, `cl_bord.lua`, `cl_bord_effets.lua` | clients : dune et ses effets, ruines, bords, sable soufflé et brume |

## À remplir avant la scène : qui la mène

Les admins du serveur mènent la scène. Pour une personne qui n'est **pas admin**, le staff ajoute son SteamID dans
`AUTORISES`, dans `lua/varen_liberacion/sh_config.lua` (la liste est livrée vide, avec deux lignes d'exemple), puis
change de map. Sans cela, ses commandes sont refusées.

## Mener la scène

Chaque effet se lance à la main avec `varen_effet`. Il n'y a pas de commande « séquence suivante ». La liste est dans
[COMMANDES.md](COMMANDES.md), avec des exemples de `bind`.

| Pour | Commande |
|---|---|
| Remettre le sol à zéro | `varen_effet rien` |
| Couper le décor chez soi | `varen_decor 0` |
| Retirer le build et tout éteindre, chez tout le monde | `varen_tout_effacer`, deux fois en 10 s |

`varen_tout_effacer` ne retire que les props à leur place dans le plan : un build voisin aux mêmes modèles reste.
Un son court déjà parti ne s'arrête pas.

## Autres commandes

`varen_cible`, `varen_pas`, `varen_etat_diag`, `varen_diag`, `varen_lignes_diag`, `varen_lignes_resync`,
`varen_apercu`, `varen_lignes_banc` : voir [COMMANDES.md](COMMANDES.md).

## En cas de problème pendant la scène

`varen_stop_tout` (MJ) arrête tout et rend à chacun sa caméra, son HUD et ses mouvements. Le build reste. Un joueur
coincé peut taper `varen_stop_local` chez lui.

## Vérifié au banc (01/12)

L'addon livré, chargé **seul** (36 fichiers) sur gm_flatgrass à 2 places (MJ et bot) ; seule la carte flatgrass a été
ajoutée à la copie testée.

| Point | Résultat |
|---|---|
| Erreurs Lua : arrivée, états 2 et 5, salle d'armes, traque, essai de duel, fin, rengaine, arrêt, gerbes, coulées, effacement | aucune |
| Tour complet : les 25 séquences des états 1, 2 et 5, les 10 choix, les gestes du MJ | aucune erreur |
| 7 commandes MJ lancées au nom d'un joueur non autorisé (bot, liste `AUTORISES` vide) | aucun effet |
| `varen_stop_tout` après un duel | caméra, HUD, os et cosmétiques rendus ; décor toujours là (vu en image) |
| `varen_tout_effacer` | 65 props retirés sur 65, puis « rien d'actif » |
| Recollage après nettoyage de la map | décor revenu |
| Effets de la dune | 0,2 ms par image en moyenne, pire image 11 ms (une fois) |
| Décor solide (mesures des pièces) | ruines 156 sur 156, rochers de bord 1 070 faces sur 1 070, sable de bord sans trou |

Vérifié plus tôt le même jour sur le décor seul : build voisin aux mêmes modèles laissé intact à l'effacement.

## Impossible à vérifier avant EVO

- Le collage sur Hueco (hauteur à contrôler au premier collage) et un serveur dédié.
- Les addons d'EVO : caméra en 3e personne, HUD, cosmétiques, PAC3, sabres. Le banc n'en a imité que le comportement.
- Un objet porté qui serait dessiné sans entité resterait visible pendant le duel.
- Deux vrais joueurs, une arrivée en cours de scène, une trentaine de joueurs.
- DarkRP tel que réglé sur EVO.
- Les sons à l'oreille.

## Fixer la scène (staff)

- Coller le dupe **figé** avec Advanced Duplicator 2 : des props figés ne bougent pas, une soudure n'apporte rien.
- Pour garder la scène après un redémarrage : le staff la passe en **PermaProps** (les props du dupe seulement). La
  collision du décor (`varen_dune`) ne se perma pas : l'addon la repose tout seul quand les props sont là.
- Pas de no-collide sur les joueurs : le sol deviendrait traversable. Le bruit de prop sous les pas est remplacé par
  l'addon (pierre sur la grande dalle, sable ailleurs, dans la scène seulement).
