# Iker : le Colmillo et l'écho de la meute

## Contenu

| Élément | Rôle |
|---|---|
| `dupe.txt` | Le repère du build. À copier dans `garrysmod/data/advdupe2/` puis coller avec Advanced Duplicator 2, figé |
| `iker_colmillo/` | Le décor, la grotte, les collisions |
| `iker_echo_meute/` | Le parcours des souvenirs, la fin et les voix |
| `COMMANDES.md` | Le déroulé du maître de jeu |

## Installer (staff)

1. Copier `iker_colmillo` et `iker_echo_meute` dans `garrysmod/addons/` du serveur.
2. Redémarrer le serveur ou changer de map.
3. Donner aux joueurs les textures, modèles et sons (voir ci-dessous).

## Contenu côté joueurs (FastDL, sans collection Workshop)

1. Sur le serveur web du FastDL, copier les dossiers `materials/`, `models/`, `sound/` et `data_static/` des **deux**
   addons, à la racine, en gardant l'arborescence (les deux `materials/` et `sound/` se fusionnent).
2. Facultatif : compresser chaque fichier en `.bz2` sur le FastDL, pour un téléchargement plus court.
3. Les scripts Lua n'ont rien à faire sur le FastDL : le serveur les envoie lui-même.

Les addons déclarent déjà chaque fichier (`resource.AddSingleFile`). Les données de `data_static/` sont toutes en
`.dat`, seule extension que le téléchargement direct envoie sur les versions actuelles.
**Non vérifié** : le téléchargement réel depuis votre serveur. Premier contrôle : un joueur qui n'a jamais eu le
paquet se connecte et doit voir le croc, les arbres, le loup, et entendre les voix.

## Mesures (PC de l'auteur, solo, gm_flatgrass)

| Moment | Temps par image |
|---|---|
| Décor, meute, ombre, Colmillo, choix | 11 à 12 ms |
| Trou noir | 16 ms |
| Grotte | 5 ms |

Environ 619 000 triangles dessinés par script. Rien d'essayé à plusieurs joueurs ni sur la map du serveur.
