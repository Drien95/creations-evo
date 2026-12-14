# Commandes du maître de jeu (scène finale)

Tout passe par la console, rien par le chat. Le panneau regroupe les boutons : `iker_panneau` (ouvre ou ferme).
Pour une touche : `bind <touche> iker_panneau`.
En haut du panneau, une phrase dit quoi faire ; le bouton à presser est en vert.

## Avant que les joueurs arrivent (console, admin)

| Ordre | Commande | Effet |
|---|---|---|
| 1 | coller `dupe.txt` | pose le repère ; le décor apparaît au bout de quelques secondes, sans rien à l'écran |
| 2 | attendre que le décor apparaisse (console : « décor prêt ») | il se prépare par petits morceaux, sans geler le jeu |
| 2 bis | `iker_solide` | rend le décor solide (compter 25 s, progression en console) |
| 3 | `iker_cible <SteamID d'Iker>` | seul Iker vit le genjutsu et la grotte |
| 4 | `iker_scene 2` | scène finale : la grotte reprend au chapitre 7 |
| 5 | `iker_lancer` | genjutsu sur Iker, où qu'il soit, puis la grotte (20 s) |

## Pendant la scène

| Moment | Ce qui se passe | À faire |
|---|---|---|
| `iker_lancer` | genjutsu, puis la grotte | rien |
| Iker passe la dernière paroi | le parcours des souvenirs démarre tout seul | rien |
| Le loup pose une question | Iker répond en RP | `iker_em_suite` pour continuer |
| Fin du parcours | la nuit, la cinématique de la cage (25 s), Colmillo | `iker_em_suite` après sa dernière question |
| Le choix | Iker clique « Avancer » ou « Reculer » | rien |
| Le frère a fini de parler | le monde revient : c'est la fin de la scène | rien |

Les MJ présents dans la boîte voient la grotte, la nuit, les panneaux de souvenirs et la fin ; seul Iker a les boutons du choix.

Le premier joueur qui passe la dernière paroi devient celui que la scène suit : marquer Iker avant (ordre 3).

## Reprendre ou dépanner

| Commande | Effet |
|---|---|
| `iker_em_debut` | lance le parcours pour celui qui le tape |
| `iker_em_chapitre 0` à `6` | reprend le parcours à un souvenir |
| `iker_em_nuit` | saute à la fin (nuit, ombre, Colmillo) |
| `iker_genjutsu` | rejoue le genjutsu (console d'Iker) |
| `iker_em_stop` | arrête le récit, le décor reste solide |
| `iker_stop` | éteint tout et **retire les collisions** : les joueurs tombent sous le décor. Refaire `iker_solide` ensuite |
| `iker_effacer` (2 fois) | éteint tout et retire le build |
