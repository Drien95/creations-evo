# Commandes : Liberación de Varen

Tout se tape dans la console (touche `²`). L'addon n'impose aucune touche et n'affiche aucun message à l'écran.

## En cas de problème : à connaître avant la scène

| Nom | Arguments | Qui peut la taper | Ce qu'elle fait | Exemple |
|---|---|---|---|---|
| `varen_stop_tout` | aucun | MJ | **urgence** : libère les joueurs figés, arrête duel et scénario, éteint les effets, retire les solides de scénario, et rend chez tous le HUD, la caméra, les corps, les armes et les objets en main. Le build reste | `varen_stop_tout` |
| `varen_stop_local` | aucun | chacun chez soi | rend son propre écran (caméra, HUD, corps vus, objets) sans toucher aux autres ; la commande à donner à un joueur coincé | `varen_stop_local` |
| `varen_secours_diag` | aucun | chacun chez soi | ce que la scène tient encore chez soi : après un arrêt, tout doit être à 0 ou faux | `varen_secours_diag` |

Pendant la cinématique du duel, la caméra des autres addons (3e personne comprise) est mise en sommeil chez les deux duellistes, puis leur est rendue.

## Mener un scénario (admins et SteamID de `sh_config.lua`)

Ordre normal : `varen_etat 2`, puis `varen_cible <Varen>`, puis `varen_lancer`, puis `varen_suite` et les choix. À chaque séquence, la console du MJ écrit ce qu'on voit, une phrase à dire, les choix et la commande suivante.

| Nom | Arguments | Qui peut la taper | Ce qu'elle fait | Exemple |
|---|---|---|---|---|
| `varen_etat` | `1`, `2` ou `5` | MJ | prépare l'état : L'écho, La salle d'armes, La faim | `varen_etat 5` |
| `varen_lancer` | aucun | MJ | première séquence (Varen doit être désigné) | `varen_lancer` |
| `varen_suite`, `varen_precedente` | aucun | MJ | séquence suivante ou précédente | `varen_suite` |
| `varen_sequence` | rang de la séquence | MJ | saute à une séquence, les précédentes posées finies | `varen_sequence 5` |
| `varen_choix` | lettre | MJ | embranchement de la séquence en cours | `varen_choix a` |
| `varen_nom` | aucun | MJ | état 2 : le masque est levé, le nom est dit (depuis 2.7) | `varen_nom` |
| `varen_lame`, `varen_traza` | aucun | MJ | état 5 : la lame prise (depuis 5.6), puis « Traza, Compás » (depuis 5.7) | `varen_lame` |
| `varen_estoc` | aucun, en visant le point d'où part l'attaque | MJ | annonce l'estoc du Hollow par un trait au sol | `varen_estoc` |
| `varen_ombre` | pseudo, SteamID, rien en regardant le joueur, ou `off` | MJ | ce joueur est dessiné en ombre liserée d'argent (silhouette, escrimeur) | `varen_ombre PseudoDuJoueur` |
| `varen_hollow` | idem | MJ | désigne l'animateur du Hollow : les fils d'argent partent de lui et il s'efface | `varen_hollow PseudoDeLAnimateur` |
| `varen_carte` | aucun | MJ | l'arbre des séquences et des choix, avec la position actuelle | `varen_carte` |
| `varen_points` | aucun | MJ | les `setpos` de l'arrivée, du bout de piste et de la crête | `varen_points` |
| `varen_apercu` | rang de la séquence | MJ | le MJ essaie une séquence seul | `varen_apercu 3` |
| `varen_pov` | aucun | MJ | le MJ voit, ou ne voit plus, les effets d'écran de Varen | `varen_pov` |
| `varen_effacer` | aucun | MJ | éteint la scène, le build reste | `varen_effacer` |

Les effets d'écran (noir, trait de lame, blanc, pulsation) ne touchent que Varen. Un noir tenu se lève seul après 45 s. Les râteliers, les éclats de dalle et la rapière brisée deviennent solides ou disparaissent avec l'état.

## Le duel cinématique (MJ contre Varen)

Ordre : `varen_cible <Varen>`, `varen_duel_mj` (toi, sans rien), puis `varen_duel`. Chaque temps a sa commande. Le combat tourne tant qu'aucune autre n'arrive, tu peux parler.

| Nom | Arguments | Qui peut la taper | Ce qu'elle fait | Exemple |
|---|---|---|---|---|
| `varen_duel_mj` | joueur, ou rien (toi ou le joueur regardé) | MJ | désigne l'adversaire de Varen | `varen_duel_mj` |
| `varen_duel` | aucun | MJ | le trait, la lune, le face-à-face, les regards, puis le combat monté (boucle de 16 s) | `varen_duel` |
| `varen_duel_arme` | aucun | MJ | toute la fin d'un seul tenant (9 s) : le coup final fait voler l'arme de Varen, gros plan, tu rengaines, la rapière naît dans ta main, Varen tombe, une main au sol derrière lui | `varen_duel_arme` |
| `varen_duel_geste` | aucun | MJ | le moulinet, le salut, puis la lame rangée au fourreau à ta hanche | `varen_duel_geste` |
| `varen_duel_stop` | aucun | MJ | rend tout : corps, caméras, mouvements, écran ; renvoie la doublure | `varen_duel_stop` |
| `varen_duel_essai` | aucun | MJ | essai seul : un bot joue Varen avec ton arme (partie à 2 places au moins, pas le solo) | `varen_duel_essai` |
| `varen_duel_pov` | `mj`, `varen`, `dehors`, `auto` | chacun chez soi | voir le duel comme le MJ, comme Varen ou du dehors | `varen_duel_pov varen` |
| `varen_duel_vue` | `0` à `3` | chacun chez soi | 0 sa caméra, 1 comme Varen, 2 comme le MJ, 3 du dehors, les deux à l'image | `varen_duel_vue 3` |
| `varen_duel_aller` | 0 à 16 | chacun chez soi | saute à cet instant du combat, pour régler un plan | `varen_duel_aller 7.5` |
| `varen_duel_cam` | `0` ou `1` | chacun chez soi | coupe ou rallume la caméra du duel (rend aussi l'écran) | `varen_duel_cam 0` |
| `varen_duel_chat` | `0` ou `1` (par défaut) | chacun chez soi | le chat pendant la cinématique | `varen_duel_chat 0` |
| `varen_duel_diag` | aucun | chacun chez soi | état du duel et écarts des appuis au sol | `varen_duel_diag` |

Les deux duellistes sont figés et placés au centre de la dalle. Chez eux seulement, le HUD et les panneaux sont masqués, puis réaffichés dès que le duel cesse (arrêt, mort, départ, effacement). Un duel oublié se défait seul après 15 minutes.

## Ce qu'il tient dans la main (cosmétiques)

Pendant le duel, ce que Varen tient dans la main disparaît au coup final et ce que tu tiens quand tu rengaines ; tout revient à la fin. Le reste de la tenue ne change pas. L'épée qui vole est une copie de son objet, partie de sa position et de son angle réels.

| Nom | Arguments | Qui peut la taper | Ce qu'elle fait | Exemple |
|---|---|---|---|---|
| `varen_cosmetiques` | joueur, ou rien (le joueur regardé, sinon toi) | MJ | liste dans TA console ce qui est accroché au joueur : modèle, os à l'origine et au centre, « serait masqué », et les hooks de dessin des addons | `varen_cosmetiques PseudoDuJoueur` |
| `varen_cosmetiques_masquer` | joueur | MJ | essai : masque chez tous ce qu'il tient en main | `varen_cosmetiques_masquer PseudoDuJoueur` |
| `varen_cosmetiques_rendre` | joueur, ou rien (tous) | MJ | rend ce qui a été masqué à l'essai | `varen_cosmetiques_rendre` |
| `varen_cosmetiques_cacher` | un mot du modèle | MJ | force : tout modèle contenant ce mot part avec la main | `varen_cosmetiques_cacher katana` |
| `varen_cosmetiques_garder` | un mot du modèle | MJ | force : ce modèle n'est jamais masqué | `varen_cosmetiques_garder fourreau` |
| `varen_cosmetiques_oublier` | aucun | MJ | efface les mots ajoutés | `varen_cosmetiques_oublier` |
| `varen_cos_diag` | aucun | chacun chez soi | ce qui est masqué chez toi | `varen_cos_diag` |

## Commandes d'appoint du MJ

| Nom | Arguments | Qui peut la taper | Ce qu'elle fait | Exemple |
|---|---|---|---|---|
| `varen_effet` | nom, puis un nombre si besoin | MJ | joue un effet du sol chez tout le monde ; sans nom, liste les effets | `varen_effet brisees` |
| `varen_cible` | SteamID 32 ou 64, bout de pseudo, ou rien en regardant le joueur | MJ | choisit le joueur visé par les effets (fêlure, estoc, Traza) | `varen_cible STEAM_0:0:00000000` |
| `varen_pas` | SteamID 32 ou 64, bout de pseudo, rien en regardant le joueur, ou `off` | MJ | traces d'argent sous les pas de ce joueur, quel que soit son PM ; `off` les arrête | `varen_pas 76561198000000000` |
| `varen_etat_diag` | aucun | MJ | build trouvé, effets en cours et cible | `varen_etat_diag` |
| `varen_tout_effacer` | aucun, à taper 2 fois en 10 s | MJ | retire les props du build et éteint tout chez tout le monde | `varen_tout_effacer` |
| `varen_dune_solide` | `0` ou `1` | MJ | retire ou repose la collision de la dune, du sable et des rochers de la Dalle | `varen_dune_solide 1` |
| `varen_ruines_solide` | `0` à `3` (2 : la forme retenue) | MJ | collision des ruines | `varen_ruines_solide 2` |
| `varen_bord_solide`, `varen_roche_solide` | `0` à `3` (2 : par défaut) | MJ | collision des dunes et des rochers de bord | `varen_bord_solide 2` |

## Pour chaque joueur (chez soi seulement)

| Nom | Arguments | Qui peut la taper | Ce qu'elle fait | Exemple |
|---|---|---|---|---|
| `varen_decor` | `0` ou `1` | tout joueur | coupe ou rallume le décor | `varen_decor 0` |
| `varen_diag` | aucun | tout joueur | état du décor | `varen_diag` |
| `varen_dune`, `varen_ruines`, `varen_bord` | `0` pour couper, `1` (dune) ou `2` (ruines, bords) pour rallumer | tout joueur | surface dessinée de chaque pièce, chez soi | `varen_bord 0` |
| `varen_bord_effets` | `0` ou `1` | tout joueur | coupe ou rallume le sable soufflé et la brume des bords | `varen_bord_effets 0` |
| `varen_bord_effets_diag` | aucun | tout joueur | état et coût de ces effets | `varen_bord_effets_diag` |
| `varen_dune_diag`, `varen_ruines_diag`, `varen_bord_diag` | aucun | tout joueur | état et coût d'affichage | `varen_bord_diag` |
| `varen_lignes_diag` | aucun | tout joueur | état des effets du sol, coût et sons absents | `varen_lignes_diag` |
| `varen_lignes_resync` | aucun | tout joueur | redemande l'état de la scène au serveur | `varen_lignes_resync` |
| `varen_encre` | `0`, `1` (par défaut) ou `2` | tout joueur | rendu chez soi : noir et blanc doux, encre à contours blancs, encre sans halo (plus léger) | `varen_encre 2` |
| `varen_apercu_sol` | numéro de séquence : 1.2, 1.4c, 1.5, 2.1, 2.2, 2.5, 2.6b, 2.6c, 2.7, 2.8, 5.1, 5.2, 5.4, 5.5, 5.7, 5.8, 5.9 | tout joueur | montre chez soi le sol tel qu'il est à cette séquence | `varen_apercu_sol 5.4` |
| `varen_scene_diag`, `varen_acteurs_diag`, `varen_objets_diag` | aucun | tout joueur | état de la scène, de l'ombre, des râteliers | `varen_scene_diag` |
| `varen_lignes_banc` | premier et nombre, facultatifs | tout joueur | mesure le coût de chaque état du sol | `varen_lignes_banc` |

## Effets de `varen_effet`

| Nom | Ce qu'il fait |
|---|---|
| `brisees` | des lignes brisées s'allument |
| `palir` | les lignes brisées pâlissent |
| `silence` | tout s'éteint sauf une ligne |
| `raccord` | les lignes se raccordent et la piste apparaît |
| `piste` | allume directement la piste |
| `garde` | deux lignes de garde |
| `fele` | fêlure sous la cible |
| `allonger` | allonge un peu plus à chaque appel (3 paliers) |
| `coupe` | seul l'axe reste |
| `nom` | l'axe et la piste brillent avec trois notes |
| `fente` | la dalle se fend le long de l'axe |
| `fermer` | la fente se referme |
| `cercle` | le cercle à double anneau |
| `grad N` | allume les graduations du cercle jusqu'à N (0 à 8) |
| `instinct` | les graduations retombent à zéro |
| `lame` | les graduations s'arrêtent à 7 sur 8 |
| `traza` | cercles sous la cible et onde sur tout le désert |
| `estoc` | un trait part du point que vise le MJ et finit sur la cible |
| `pas 1` / `pas 0` | traces sous les pas de la cible (préférer `varen_pas`) |
| `pasdemo` | une marche d'essai le long de l'axe |
| `sable` | gerbe de sable au point que vise le MJ |
| `retombee` | retombée de la fin |
| `glisse` | des filets de sable glissent depuis la crête de la dune |
| `gerbecrete` | des panaches de sable jaillissent de la crête |
| `rien` | remet le sol à zéro, sans retirer le build |

## Touches (au choix, jamais imposées)

`bind KP_PLUS "varen_effet grad"` avance les graduations. `bind KP_MINUS "varen_effet rien"` remet le sol à zéro.
