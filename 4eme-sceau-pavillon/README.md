# 4ème sceau, scène 2 : le Pavillon

> **En bref : quoi installer, et où**
>
> | Quoi | Où le mettre |
> |---|---|
> | le dossier `sceau4b_pavillon/` | serveur de jeu, dans `garrysmod/addons/` |
> | le **contenu** de `fastdl/` | à la racine du serveur web FastDL |
>
> `fastdl/` n'est que la copie compressée (`.bz2`) des textures, sons et données de l'addon, pour les joueurs.
> Pas de `dupe.txt` : le décor se pose par commande (`sceau4b_poser ici`).

## Contenu

| Élément | Rôle | Taille |
|---|---|---|
| `sceau4b_pavillon/` | L'addon : décor (galerie, plateforme, bassin, lac, ciel), collisions par coques activées par rayon, ambiance, voix, TP d'arrivée, panneau du MJ (scripts `sh_`, `sv_`, `cl_`) | 47 Mo |
| `fastdl/` | Les mêmes textures, sons (WAV 44,1 kHz) et données en `.bz2` | 23 Mo |
| [`COMMANDES.md`](COMMANDES.md) | La page des commandes du maître de jeu | |

## Installer (staff)

1. Copier `sceau4b_pavillon` dans `garrysmod/addons/` du serveur.
2. Redémarrer le serveur ou changer de map.
3. Copier le **contenu** de `fastdl/` à la racine du serveur web FastDL.

Les scripts Lua n'ont rien à faire sur le FastDL, le serveur les envoie. L'addon déclare chaque fichier
(`resource.AddSingleFile`). Les données de `data_static/` sont en `.dat`.

## Poser

Debout au centre voulu : `sceau4b_poser ici` (MJ / admin). Retrait : `sceau4b_effacer` (deux fois en 10 s).
Ensuite : [les commandes](COMMANDES.md).

## Vérifié / non vérifié

- Vérifié : `luajit -bl` passe sur tous les `.lua` ; sons en WAV 44,1 kHz mono 16 bits ; serveur dédié de test et client
  à la même version (2026.04.29).
- **Non vérifié** : le téléchargement réel depuis un serveur FastDL, la map du serveur EVO, la lévitation et les props
  à travers le sol en multijoueur (correctifs écrits, pas encore essayés en jeu), le toit de la galerie corrigé
  (cause estimée par lecture du code).
