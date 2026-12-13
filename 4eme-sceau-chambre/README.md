# 4ème sceau, scène 1 : la Chambre des Reflets

> **En bref : quoi installer, et où**
>
> | Quoi | Où le mettre |
> |---|---|
> | le dossier `sceau4_chambre/` | serveur de jeu, dans `garrysmod/addons/` |
> | le **contenu** de `fastdl/` | à la racine du serveur web FastDL |
> | `dupe.txt` | dans `garrysmod/data/advdupe2/` de celui qui colle le build |
>
> `fastdl/` n'est que la copie compressée des fichiers de l'addon, pour les joueurs.

## Contenu

| Élément | Rôle | Taille |
|---|---|---|
| `sceau4_chambre/` | L'addon : lieu, stations, puits, visions, manifestation, documents, panneau du MJ (scripts `sh_`, `sv_`, `cl_`) | 51 Mo |
| `fastdl/` | Les mêmes textures, sons et données en `.bz2` | 26 Mo |
| `dupe.txt` | Le repère du build, à coller figé avec Advanced Duplicator 2 | |
| [`COMMANDES.md`](COMMANDES.md) | La page des commandes du maître de jeu | |

## Installer (staff)

1. Copier `sceau4_chambre` dans `garrysmod/addons/` du serveur.
2. Redémarrer le serveur ou changer de map.
3. Copier le **contenu** de `fastdl/` à la racine du serveur web FastDL.

Les scripts Lua n'ont rien à faire sur le FastDL, le serveur les envoie. L'addon déclare chaque fichier
(`resource.AddSingleFile`). Les données de `data_static/` sont en `.dat`.

## Poser

Coller `dupe.txt` dans la zone de build Hueco (boîte fermée d'environ 7 900 x 7 900 x 1 900 u, on y entre par
téléportation), ou `sceau4_poser ici`. Ensuite : [les commandes](COMMANDES.md).

## Non vérifié

Le téléchargement réel depuis votre serveur, la map du serveur et une partie à plusieurs joueurs.
