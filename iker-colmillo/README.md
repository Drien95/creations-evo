# Iker : le Colmillo et l'écho de la meute

> **En bref : quoi installer, et où**
>
> | Quoi | Où le mettre |
> |---|---|
> | le dossier `iker_colmillo/` | serveur de jeu, dans `garrysmod/addons/` |
> | le **contenu** de `fastdl/` | à la racine du serveur web FastDL |
> | `dupe.txt` | dans `garrysmod/data/advdupe2/` de celui qui colle le build |
>
> `fastdl/` n'est que la copie compressée des fichiers de l'addon, pour les joueurs. Rien à y choisir.

## Contenu

| Élément | Rôle |
|---|---|
| `iker_colmillo/` | L'unique addon : lieu, genjutsu, grotte, scène finale, voix, panneau du MJ |
| `fastdl/` | Les mêmes textures, modèles et sons en `.bz2`, pour le téléchargement des joueurs |
| `dupe.txt` | Le repère du build, à coller figé avec Advanced Duplicator 2 |
| `COMMANDES.md` | Le déroulé du maître de jeu |

## Installer (staff)

1. Copier `iker_colmillo` dans `garrysmod/addons/` du serveur. Si une ancienne version à deux dossiers est
   installée, retirer `iker_echo_meute`.
2. Redémarrer le serveur ou changer de map.
3. Donner aux joueurs les textures, modèles et sons (voir ci-dessous).

## Contenu côté joueurs (FastDL, sans collection Workshop)

1. Copier **le contenu du dossier `fastdl/`** à la racine du serveur web FastDL. Tout y est déjà en `.bz2`,
   la seule compression que le FastDL du jeu sait lire.
2. L'addon reste installé sur le serveur de jeu (étape « Installer ») avec ses fichiers non compressés.
3. Les scripts Lua n'ont rien à faire sur le FastDL : le serveur les envoie lui-même.

L'addon déclare déjà chaque fichier (`resource.AddSingleFile`). Les données de `data_static/` sont en `.dat`,
seule extension que le téléchargement direct envoie sur les versions actuelles.
**Non vérifié** : le téléchargement réel depuis votre serveur. Premier contrôle : un joueur qui n'a jamais eu le
paquet se connecte et doit voir le croc, les arbres, le loup, et entendre les voix.

## Mesures (PC de l'auteur, solo, gm_flatgrass)

| Moment | Temps par image |
|---|---|
| Décor, meute, ombre, Colmillo, choix | 11 à 12 ms |
| Trou noir | 16 ms |
| Grotte | 5 ms |

Environ 619 000 triangles dessinés par script. Rien d'essayé à plusieurs joueurs ni sur la map du serveur.
