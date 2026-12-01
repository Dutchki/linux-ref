# ref : aide-mémoire des commandes Linux

Des fiches courtes, en français, pour les commandes Linux du quotidien (Debian 13) :
une explication, les options utiles et des exemples, directement dans le terminal.

**121 fiches** en 20 thèmes : fichiers, texte, recherche, archives, paquets, utilisateurs,
droits, sudo, processus, services et journaux, système, disques, réseau, SSH, pare-feu,
cron, scripts bash, Apache, MySQL, GRUB, Samba et Active Directory.

![Aperçu dans le terminal](docs/apercu.png)

## Installation

Sur la machine Linux, avec ton compte normal (pas en root, pas avec sudo) :

```bash
wget https://raw.githubusercontent.com/Dutchki/linux-ref/main/install-ref.sh
bash install-ref.sh
source ~/.bashrc
```

- `wget` télécharge l'installateur (si `wget` manque : `sudo apt install wget`).
- `bash install-ref.sh` installe la commande dans `~/.local/bin` et les fiches dans `~/.local/share/ref-data`.
- `source ~/.bashrc` relit ta configuration pour que la commande marche tout de suite.

Pour l'installer sous un autre nom (si `ref` est déjà pris) : `bash install-ref.sh aide`.

## Mise à jour

```bash
ref --update
```

Télécharge la dernière version et réinstalle (en gardant le nom de ta commande).
Si tout est déjà à jour, rien ne change.

## Utilisation

| Commande | Ce que ça affiche |
|---|---|
| `ref` | toutes les fiches, classées par thème |
| `ref chmod` | explication, options essentielles et exemples |
| `ref -ex tar` | plus d'exemples, avec d'autres options |
| `ref -op find` | toutes les options utiles |
| `ref -a fstab` | tout d'un coup |
| `ref -s port` | les fiches qui parlent d'un mot |
| `ref --update` | met à jour les fiches et la commande |
| `ref -h` | l'aide |

- La touche **Tab** complète les noms de fiches.
- Les noms proches mènent à la bonne fiche : `ref pgrep` ouvre `pkill`, `ref umount` ouvre `mount`
  (liste dans [alias.txt](alias.txt)).
- Si c'est long, ça s'affiche page par page : **q** pour quitter.

## Changer le nom de la commande

```bash
ref --rename helps
source ~/.bashrc
```

Le nom est refusé s'il existe déjà : vraie commande, alias ou fonction dans `~/.bashrc`.

Tout désinstaller : `ref --uninstall`.

## Ajouter ou corriger une fiche

Chaque fiche est un fichier texte dans [fiches/](fiches/), au nom de la commande.
Après une modification sur GitHub, `install-ref.sh` est regénéré automatiquement
(onglet **Actions**). En local : `./build.sh` puis `bash tests/test.sh`.

Format d'une fiche :

```text
@@cat
08 Droits
@@desc
Une ou deux phrases : ce que fait la commande.
@@syntaxe
commande [options] fichier
@@base
-r :: option essentielle (affichée par « ref commande »)
@@exemple
commande -r dossier :: exemple de base
@@ex
commande -x fichier :: exemple supplémentaire (affiché par « ref -ex »)
@@op
-z :: autre option (affichée par « ref -op »)
@@voir
autre_commande, encore_une
```

- `option :: explication` et `commande :: explication` : le ` :: ` sépare les deux colonnes.
- `| texte` : ligne de code affichée telle quelle (contenu d'un fichier de config, par exemple).
- `! texte` : avertissement (en jaune).
- `# texte` : note (en gris).
- `@@cat` : le numéro sert à l'ordre des thèmes (01 à 20).

Nouveau nom alternatif : une ligne `alias fiche` dans [alias.txt](alias.txt).

## Contenu du dépôt

| Fichier | Rôle |
|---|---|
| `ref.sh` | la commande elle-même (bash) |
| `fiches/` | une fiche par commande |
| `alias.txt` | les noms alternatifs |
| `build.sh` | rassemble tout dans `install-ref.sh` |
| `install-ref.sh` | l'installateur, généré : ne pas le modifier à la main |
| `tests/test.sh` | vérifie les fiches et l'installation |
