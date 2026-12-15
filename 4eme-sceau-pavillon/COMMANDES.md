# Commandes du maître de jeu (scène 2, le Pavillon)

Tout passe par la console, rien par le chat. Le panneau regroupe les boutons : `sceau4b_panel` (ouvre ou ferme).
Pour une touche : `bind <touche> sceau4b_panel`.

**Qui peut commander :** console du serveur, hôte, admin, ou un SteamID listé (un par ligne) dans `garrysmod/data/sceau4b_mj.txt`. Le serveur revalide chaque ordre.

## Mise en place

| Commande | Effet |
|---|---|
| coller `dupe.txt` (AdvDupe2, figé) | pose le décor automatiquement sur le repère collé ; retirer la plaque l'efface |
| `sceau4b_poser ici` | pose le décor, centre du bassin sous tes pieds (environ 26 s) |
| `sceau4b_reposer` | repose au même endroit après une mise à jour |
| `sceau4b_effacer` | retire tout le décor (retaper dans les 10 s pour confirmer) |

## Arrivée des joueurs (TP)

| Commande | Effet |
|---|---|
| `sceau4b_tp <rukongai\|hueco\|plateforme> [steamid\|nom\|tous\|boite\|equipe\|rayon [u] [moi\|sans]]` | place les joueurs sur le sol visible de la zone (grille, 48 u d'écart) ; rien n'est écrit à l'écran |
| `sceau4b_tp_groupe <dest> <cible>` | même chose pour un groupe |

Le panneau, section « Arrivée (TP) », a les trois boutons, le choix de cible et un curseur de rayon (100 à 8000 u)
avec aperçu au sol et nombre de joueurs dedans.

## Pendant la soirée (panneau)

Heure, vagues, bassin (le puits : E à la margelle donne un sous-titre, jamais le tchat), anneaux, fins, narration,
réglages d'ambiance et de qualité. Chaque bouton a sa commande `sceau4b_*` (`sceau4b_heure`, `sceau4b_vague`,
`sceau4b_bassin`, `sceau4b_anneaux`, `sceau4b_fin`, `sceau4b_voix`, `sceau4b_soiree`, `sceau4b_qualite_mj`).

## Outils et mesures (MJ)

| Commande | Effet |
|---|---|
| `sceau4b_perf` / `sceau4b_bench` / `sceau4b_pics` | mesures de performance côté client |
| `sceau4b_coques_actives` | état des collisions activées par rayon (`sceau4b_coques_rayon 0` = tout solide en permanence) |
| `sceau4b_levitation [zone\|tout] [marche\|course]` | marche automatique pour détecter une lévitation |
| `sceau4b_diag_sol_suivi 1` | suivi au sol chaque seconde, anomalies marquées |
| `sceau4b_props_test` (`stop` pour arrêter) | lâche des cubes au-dessus du décor et rapporte ceux qui traversent ; le sol sous les joueurs reste solide |
| `sceau4b_toit` | explique pourquoi le toit de la galerie est dessiné ou non |
| `sceau4b_bots <N>` | bots qui marchent, pour tester ; `0` les retire |
