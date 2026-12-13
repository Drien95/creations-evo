# Commandes du maître de jeu

Tout passe par la console, rien par le chat. Le panneau regroupe les boutons : `sceau4_panel` (ouvre ou ferme).
Pour une touche : `bind <touche> sceau4_panel`.

**Arrêt d'urgence :** bouton rouge du panneau ou `sceau4_stop` (tous les effets coupés, joueurs de la salle du reflet ramenés, décor gardé).

**Qui peut commander :** console du serveur, hôte, admin, ou un SteamID listé (un par ligne) dans `garrysmod/data/sceau4_mj.txt`.

## Mise en place

| Commande | Effet |
|---|---|
| coller `dupe.txt` | pose le décor sur le repère (compter quelques dizaines de secondes) |
| `sceau4_poser` | pose sur le repère déjà collé |
| `sceau4_poser ici` | pose sans dupe, centre sous tes pieds |
| `sceau4_ouvrir` / `sceau4_fermer` | vent et cendres, marche et arrêt |
| `sceau4_ciel <on\|off>` | ciel en mouvement ou figé |

## Arrivée et briefing

| Commande | Effet |
|---|---|
| `sceau4_briefing <rukongai\|hueco> [rayon]` | amène les joueurs autour de toi dans la salle de briefing. Le panneau a un curseur (300 à 5000, 3000 par défaut), un anneau au sol et le nombre de joueurs dedans, visibles par le MJ seul |
| `sceau4_briefing passer` | envoie tout le monde au départ des couloirs |
| `sceau4_tp <rukongai\|hueco>` | fait passer une délégation de la salle à son couloir |

## Scène des stations et puits

| Commande | Effet |
|---|---|
| `sceau4_station <nom\|volonte\|puissance> <off\|on\|stable\|erreur>` | règle une station (la console signale un réglage hors ordre) |
| `sceau4_indice` | après une erreur, fait luire faiblement une station |
| `sceau4_sequence <onde\|coupure>` | mauvaise séquence : onde de choc, ou tout s'éteint 10 s |
| `sceau4_reseau [off]` | liens visibles entre les stations |
| `sceau4_puits <auto\|repos\|nom\|volonte\|puissance\|erreur\|manif\|kuga\|signature2\|stabiliser\|evacuer\|decharge>` | force l'état du puits (`auto` suit la soirée) |

## Visions et présence

| Commande | Effet |
|---|---|
| `sceau4_vision <1\|2\|3\|off> [tous]` | vision de Kuga sur son panneau, ou sur les trois |
| `sceau4_repete` | la phrase de la vision se répète |
| `sceau4_silhouette <1\|2\|3>` | reflet bref dans un panneau |
| `sceau4_pas` | bruits de pas derrière les joueurs |
| `sceau4_reflet <nom\|SteamID\|operateurs>` | emmène des joueurs dans la salle du reflet |
| `sceau4_reflet fin` | les ramène |

## Manifestation

| Commande | Effet |
|---|---|
| `sceau4_manif cible <nom\|SteamID>` | choisit le joueur (aussi par la liste du panneau) |
| `sceau4_manif on` | silhouette au bord du puits |
| `sceau4_manif recule` | elle recule |
| `sceau4_manif cendre <on\|off>` | peau de cendre qui s'effrite (la cible la voit en 3e personne) |
| `sceau4_manif trace <on\|off>` | trace au sol du puits à la cible |
| `sceau4_manif lignes <on\|off>` | filaments du puits vers les opérateurs et la cible |
| `sceau4_manif traction <on\|off>` | la cible est tirée vers le puits, sans y tomber |
| `sceau4_manif off` | coupe tout |

## Fragments, documents, fins

| Commande | Effet |
|---|---|
| `sceau4_vent [tout]` | souffle un tas de cendre du puits, ou tous |
| `sceau4_lame` | fait sortir la lame de bronze |
| `sceau4_fragments_reset` | recache les fragments |
| `sceau4_doc <k1\|k3> [rukongai\|hueco]` | feuille à l'écran (K3 après une fin) |
| `sceau4_doc off` | ferme les feuilles |
| `sceau4_deroule <narration1\|narration2\|reset>` | marque une narration faite, ou remet le panneau à zéro |
| `sceau4_kuga` | pulsation de fixation |
| `sceau4_fin <stabiliser\|evacuer\|decharge>` | joue la fin choisie |
| `sceau4_signature2 [off]` | seconde pulsation dans le puits |
| `sceau4_cloture [noir]` | extinction, relevé final, sortie (portails, ou fondu au noir) |
| `sceau4_retour` | ramène tout le monde |

## Retirer

| Commande | Effet |
|---|---|
| `sceau4_tout_effacer` | à taper deux fois en 10 s : retire tout le décor |

## Côté joueurs

| Action | Effet |
|---|---|
| Touche Utiliser sur un fragment, un socle, la silhouette ou les archives | lit le texte, le MJ est prévenu en console |
| Touche Utiliser avec une feuille à l'écran (ou `sceau4_ranger`) | ferme la feuille |
| `sceau4_diag` | état du décor dans la console |
