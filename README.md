# ref : aide-mémoire des commandes Linux

Des fiches courtes, en français, pour les commandes Linux du quotidien (Debian 13) :
une explication, les options utiles et des exemples, directement dans le terminal.

**150 fiches** en 21 thèmes : fichiers, texte, recherche, archives, paquets, utilisateurs,
droits, sudo, processus, services et journaux, système, disques, réseau, SSH, pare-feu,
planification, scripts bash, serveurs (Apache, Nginx, MySQL, BIND), Samba et Active Directory,
Docker, Proxmox et Git.

Et aussi : un **dépannage** (tu colles un message d'erreur, tu obtiens la cause et quoi faire),
un **quiz** de révision, une **recherche** sans se soucier des accents, tes **notes personnelles**…
et une **version web pour le téléphone**.

![Aperçu dans le terminal](docs/apercu.png)

## Sur ton téléphone

**[dutchki.github.io/linux-ref](https://dutchki.github.io/linux-ref/)** : les mêmes fiches, le dépannage
et le quiz, dans le navigateur. Une commande se copie d'un toucher.

Pour l'avoir comme une application, et même sans réseau (dans le tram, en salle sans Wi-Fi) :
- **iPhone** : ouvre le lien dans Safari → bouton Partager → « Sur l'écran d'accueil ».
- **Android** : ouvre le lien dans Chrome → menu ⋮ → « Ajouter à l'écran d'accueil » (ou « Installer l'application »).

Le site se met à jour tout seul à chaque modification des fiches sur GitHub.

![La version web sur téléphone](docs/apercu-web.png)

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

Télécharge la dernière version et réinstalle (en gardant le nom de ta commande et tes notes),
puis affiche les nouvelles fiches et celles qui ont été enrichies. Si tout est déjà à jour,
rien ne change.

## Utilisation

| Commande | Ce que ça affiche |
|---|---|
| `ref` | toutes les fiches, classées par thème |
| `ref chmod` | explication, options essentielles et exemples |
| `ref -ex tar` | plus d'exemples, avec d'autres options |
| `ref -op find` | toutes les options utiles |
| `ref -a fstab` | tout d'un coup |
| `ref -s mot de passe` | les fiches qui parlent de ces mots, avec les lignes trouvées (accents facultatifs) |
| `ref -d "message d'erreur"` | le dépannage : la cause probable et quoi faire |
| `ref -d` | toutes les pannes connues (`ref -d sshd` : celles d'une commande) |
| `ref -t` | les thèmes, avec leur numéro |
| `ref -l reseau` ou `ref -l 14` | les fiches d'un thème |
| `ref -q` ou `ref -q droits` | un quiz de révision, sur tout ou sur un thème |
| `ref -n chmod` | écrire tes propres notes sur une commande |
| `ref --update` | met à jour les fiches et la commande |
| `ref --version` | la version installée |
| `ref -h` | l'aide |

- La touche **Tab** complète les noms de fiches.
- Les noms proches mènent à la bonne fiche : `ref pgrep` ouvre `pkill`, `ref umount` ouvre `mount`
  (liste dans [alias.txt](alias.txt)).
- Si c'est long, ça s'affiche page par page : **q** pour quitter.

## Le dépannage

Colle un message d'erreur, en entier ou en partie, en français ou en anglais :

```bash
ref -d "admin@192.168.50.23: Permission denied (publickey)."
```

`ref` reconnaît la panne et affiche la cause probable, les commandes pour vérifier, et les fiches
à ouvrir. Une cinquantaine de pannes sont connues : SSH, droits, disques, paquets, DNS, services,
Samba et Active Directory, MySQL, Docker, Git… Les fiches concernées le signalent (« Erreurs
fréquentes »), et le quiz pose aussi des questions sur ces messages.

Une panne est un fichier de [pannes/](pannes/) :

```text
@@motif
target is busy
cible occupée
@@cause
Un programme ou un terminal utilise encore ce dossier : Linux refuse de le démonter.
@@solution
sudo lsof +D /mnt/data :: qui utilise le dossier
! Une ligne d'attention, en jaune.
Une ligne de texte libre.
@@fiches
lsof, mount
```

- `@@motif` : un morceau du message d'erreur par ligne (variantes, autres langues).
- `@@solution` : `commande :: explication`, `! attention`, `# note`, `| code` ou du texte libre.
- `@@fiches` : les fiches liées, séparées par des virgules.

## Le quiz

![Recherche sans accents et quiz](docs/apercu-revision.png)

`ref -q` pose des questions tirées des fiches : « Que fait `chmod -R` ? » ou « Quelle commande
change les droits d'un fichier ? ». Entrée affiche la réponse, puis tu dis si tu savais (o / n).
À la fin : ton score, et la liste des fiches à revoir. `ref -q 08` ou `ref -q droits` limite
le quiz à un thème (`ref -t` donne les numéros).

## Tes notes personnelles

`ref -n chmod` ouvre ton éditeur sur une note à toi : un piège rencontré en TP, une commande
de ton cours… Elle s'affiche sous la fiche, `ref -s` la trouve, et elle **reste après une mise
à jour** (dossier `~/.local/share/ref-notes`). Pour une commande sans fiche, `ref -n monscript`
crée ta propre fiche. `ref -n` tout seul liste tes notes.

Dans une note, mêmes formats que dans les fiches : `commande :: explication`, `! attention`,
`| code`. Les lignes qui commencent par `#` ne s'affichent pas.

## Changer le nom de la commande

```bash
ref --rename helps
source ~/.bashrc
```

Le nom est refusé s'il existe déjà : vraie commande, alias ou fonction dans `~/.bashrc`.

Tout désinstaller : `ref --uninstall` (tes notes sont gardées, au cas où).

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
- `@@cat` : le numéro sert à l'ordre des thèmes (01 à 21).

Nouveau nom alternatif : une ligne `alias fiche` dans [alias.txt](alias.txt).

## Contenu du dépôt

| Fichier | Rôle |
|---|---|
| `ref.sh` | la commande elle-même (bash) |
| `fiches/` | une fiche par commande |
| `alias.txt` | les noms alternatifs |
| `build.sh` | rassemble tout dans `install-ref.sh` |
| `install-ref.sh` | l'installateur, généré : ne pas le modifier à la main |
| `pannes/` | une panne connue par fichier (`ref -d`) |
| `web/` | la version web : `python3 web/build.py` fabrique le site dans `site/` |
| `tests/test.sh` | vérifie les fiches, les pannes et l'installation |
