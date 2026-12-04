# pense : aide-mémoire des commandes Linux

Des fiches courtes, en français, pour les commandes Linux du quotidien (Debian 13) :
une explication, les options utiles et des exemples, directement dans le terminal.
Un pense-bête qu'on tape : `pense chmod`.

**152 fiches** en 21 thèmes : fichiers, texte, recherche, archives, paquets, utilisateurs,
droits, sudo, processus, services et journaux, système, disques, réseau, SSH, pare-feu,
planification, scripts bash, serveurs (Apache, Nginx, MySQL, BIND), Samba et Active Directory,
Docker, Proxmox et Git.

Et aussi : un **dépannage** (tu colles un message d'erreur, tu obtiens la cause et quoi faire),
un **quiz** de révision, une **recherche** sans se soucier des accents, tes **notes personnelles**…
et un **guide de révision** pour le téléphone, avec des cartes et une carte de maîtrise : [pense.aslak.fr](https://pense.aslak.fr/).

![Aperçu dans le terminal : une fiche et un dépannage](docs/apercu.png)

## Installation

Une seule ligne :

```bash
wget -qO- https://pense.aslak.fr/install | bash
```

`wget -qO-` télécharge le [script d'installation](web/static/install) et le donne à `bash`, qui l'exécute.
Il choisit la bonne méthode tout seul :
- **avec apt** (Debian 12+, Ubuntu 22.04+…) si tu as sudo : pense est installé pour tous les comptes
  et se met à jour avec le système ;
- **sinon, dans ton dossier**, sans root ;
- s'il trouve l'ancien `ref`, il le remplace, en gardant tes notes.

Pour forcer l'installation dans ton dossier : `wget -qO- https://pense.aslak.fr/install | bash -s -- --sans-root`.

Le détail des deux méthodes, si tu préfères le faire à la main :

### Avec apt, pas à pas (tes machines, tous les comptes)

```bash
sudo wget -O /etc/apt/sources.list.d/pense.sources https://pense.aslak.fr/pense.sources
sudo apt update
sudo apt install pense
```

- La 1re ligne ajoute le dépôt de pense aux sources d'apt. Le fichier contient l'adresse du dépôt
  et la clé publique qui vérifie la signature des paquets.
- `sudo apt update` relit les listes de paquets, dont celle de pense.
- `sudo apt install pense` installe la commande, les fiches, la complétion avec Tab et `man pense`.

Ensuite, pense se met à jour avec le reste du système : `sudo apt update && sudo apt upgrade`.
Pour l'enlever : `sudo apt remove pense` (et `sudo rm /etc/apt/sources.list.d/pense.sources`
pour retirer le dépôt).

### Sans être root (juste ton compte)

```bash
wget -qO- https://raw.githubusercontent.com/Dutchki/pense/main/install-pense.sh | bash
source ~/.bashrc
```

- `wget -qO-` télécharge l'installeur sans bruit et l'envoie à `bash`, qui l'exécute.
- Tout s'installe dans ton dossier : la commande dans `~/.local/bin`, les fiches dans
  `~/.local/share/pense-data`.
- `source ~/.bashrc` relit ta configuration pour que la commande marche tout de suite.

Mise à jour : `pense --update`. Elle affiche les nouvelles fiches et celles qui ont été enrichies.
Pour l'installer sous un autre nom, ajoute-le à la fin : `… | bash -s kesako`
(ou plus tard : `pense --rename kesako`).

### Tu avais `ref` ?

L'outil s'appelait `ref`. Un simple `ref --update` le transforme en `pense` : tes notes sont
gardées, l'ancienne commande est retirée. Les options `-ex` et `-op` s'appellent maintenant
`-e` et `-o` (les anciennes marchent encore).

## Sur ton téléphone : le guide de révision

**[pense.aslak.fr](https://pense.aslak.fr/)** : toutes les fiches, rangées en 21 chapitres, dans le navigateur.
- **Les cartes de révision** : une question, tu réponds (en tapant la commande si tu veux), puis tu dis si tu savais.
  Ce que tu rates revient en priorité. Séries au choix : tout mélangé, tes « à revoir », les fiches vues en cours,
  les questions de TP, les messages d'erreur, les « Je veux… », ou un chapitre.
- **La carte de maîtrise** : une case par fiche, qui s'allume quand tu la sais (blanc) ou à revoir (jaune).
  Ta progression reste dans ton navigateur.
- **Par chapitre** : l'essentiel à retenir et des schémas, puis les fiches. Plus les pièges des TP,
  les « Je veux… » (la tâche, puis la commande) et les messages d'erreur expliqués.
- **La recherche** trouve une commande, une option, ou la panne qui correspond à un message d'erreur collé en entier.
- Une commande se copie d'un toucher.

Pour l'avoir comme une application, et même sans réseau (dans le tram, en salle sans Wi-Fi) :
- **iPhone** : ouvre le lien dans Safari → bouton Partager → « Sur l'écran d'accueil ».
- **Android** : ouvre le lien dans Chrome → menu ⋮ → « Ajouter à l'écran d'accueil » (ou « Installer l'application »).

Le site se met à jour tout seul à chaque modification des fiches sur GitHub. Ce qui est propre au guide
(l'essentiel des chapitres, les pièges, les « Je veux… », les questions de TP) est dans [guide/](guide/) :
voir « Le guide de révision » plus bas.

![La version web sur téléphone](docs/apercu-web.png)

## Utilisation

| Commande | Ce que ça affiche |
|---|---|
| `pense` | toutes les fiches, classées par thème |
| `pense chmod` | explication, options essentielles et exemples |
| `pense -e tar` | plus d'exemples, avec d'autres options |
| `pense -o find` | toutes les options utiles |
| `pense -a fstab` | tout d'un coup |
| `pense -s mot de passe` | les fiches qui parlent de ces mots, avec les lignes trouvées (accents facultatifs) |
| `pense -d "message d'erreur"` | le dépannage : la cause probable et quoi faire |
| `pense -d` | toutes les pannes connues (`pense -d sshd` : celles d'une commande) |
| `pense -t` | les thèmes, avec leur numéro |
| `pense -l reseau` ou `pense -l 14` | les fiches d'un thème |
| `pense -q` ou `pense -q droits` | un quiz de révision, sur tout ou sur un thème |
| `pense -n chmod` | écrire tes propres notes sur une commande |
| `pense --version` | la version installée, et comment (apt ou installeur) |
| `pense -h` | l'aide (avec apt : aussi `man pense`) |

- La touche **Tab** complète les noms de fiches.
- Les noms proches mènent à la bonne fiche : `pense pgrep` ouvre `pkill`, `pense umount` ouvre `mount`
  (liste dans [alias.txt](alias.txt)).
- Si c'est long, ça s'affiche page par page : **q** pour quitter.

## Le dépannage

Colle un message d'erreur, en entier ou en partie, en français ou en anglais :

```bash
pense -d "admin@192.168.50.23: Permission denied (publickey)."
```

`pense` reconnaît la panne et affiche la cause probable, les commandes pour vérifier, et les fiches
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

`pense -q` pose des questions tirées des fiches : « Que fait `chmod -R` ? », « Quelle commande
change les droits d'un fichier ? » ou « Que veut dire cette erreur ? ». Entrée affiche la réponse,
puis tu dis si tu savais (o / n). À la fin : ton score, et la liste de ce qu'il faut revoir.
`pense -q 08` ou `pense -q droits` limite le quiz à un thème (`pense -t` donne les numéros).

## Tes notes personnelles

`pense -n chmod` ouvre ton éditeur sur une note à toi : un piège rencontré en TP, une commande
de ton cours… Elle s'affiche sous la fiche, `pense -s` la trouve, et elle **reste après une mise
à jour** (dossier `~/.local/share/pense-notes`, avec apt comme avec l'installeur). Pour une
commande sans fiche, `pense -n monscript` crée ta propre fiche. `pense -n` tout seul liste tes notes.

Dans une note, mêmes formats que dans les fiches : `commande :: explication`, `! attention`,
`| code`. Les lignes qui commencent par `#` ne s'affichent pas.

## Changer le nom de la commande

Avec l'installeur :

```bash
pense --rename kesako
source ~/.bashrc
```

Le nom est refusé s'il existe déjà : vraie commande, alias ou fonction dans `~/.bashrc`.
Avec apt, la commande garde son nom : ajoute plutôt un alias (`alias kesako='pense'` dans `~/.bashrc`).

Tout désinstaller (installeur) : `pense --uninstall`. Tes notes sont gardées, au cas où.

## Ajouter ou corriger une fiche

Chaque fiche est un fichier texte dans [fiches/](fiches/), au nom de la commande.
Après une modification sur GitHub, tout se refait tout seul (onglet **Actions**) : les tests,
`install-pense.sh`, le site et le paquet apt. En local : `./build.sh` puis `bash tests/test.sh`.

Format d'une fiche :

```text
@@cat
08 Droits
@@desc
Une ou deux phrases : ce que fait la commande.
@@syntaxe
commande [options] fichier
@@base
-r :: option essentielle (affichée par « pense commande »)
@@exemple
commande -r dossier :: exemple de base
@@ex
commande -x fichier :: exemple supplémentaire (affiché par « pense -e »)
@@op
-z :: autre option (affichée par « pense -o »)
@@voir
autre_commande, encore_une
```

- `option :: explication` et `commande :: explication` : le ` :: ` sépare les deux colonnes.
- `| texte` : ligne de code affichée telle quelle (contenu d'un fichier de config, par exemple).
- `! texte` : avertissement (en jaune).
- `# texte` : note (en gris).
- `@@cat` : le numéro sert à l'ordre des thèmes (01 à 21).

Nouveau nom alternatif : une ligne `alias fiche` dans [alias.txt](alias.txt).

## Le guide de révision

La version web est fabriquée par `web/build.py` à partir des fiches et des pannes, plus le dossier [guide/](guide/) :

| Fichier | Contenu |
|---|---|
| `guide/chapitres/NN-nom` | pour chaque thème : `@@court` (le nom dans la barre), `@@sous-titre`, `@@essentiel` (« À retenir » et schémas, en HTML) |
| `guide/pieges.html` | les pièges rencontrés en TP, un bloc `<div class="piege">` chacun |
| `guide/recettes` | les « Je veux… » : `== titre (fiche)`, puis une commande par ligne (`commande :: explication`, `> ce qu'elle affiche`, `# note`) |
| `guide/vu` | les fiches vues en cours, une par ligne |
| `guide/tp.json` | les questions de TP : `cmd` (écrire la commande), `mcq` (choix, la 1re réponse est la bonne), `match` (associer) |

`bash tests/test.sh` vérifie aussi ces fichiers (fiches qui existent, questions complètes).
En local : `python3 web/build.py` fabrique le site dans `site/`.

## Le dépôt apt

Le workflow **Site et paquet apt** (`.github/workflows/pages.yml`) fabrique à chaque modification :
le paquet `pense_<date>_all.deb` (`paquet/build-deb.sh`), le dépôt apt signé et `pense.sources`
(`paquet/build-apt.sh`), puis publie le tout avec la version web sur GitHub Pages. La version
du paquet est la date du dernier commit : elle augmente à chaque fois, c'est ce qui fait voir
les mises à jour à apt.

Le dépôt est signé avec une clé GPG gardée dans le secret `PENSE_GPG_KEY` du dépôt GitHub
(Settings → Secrets and variables → Actions). Pour en créer une :

```bash
gpg --batch --passphrase '' --quick-gen-key "pense APT (Dutchki)" ed25519 sign never
gpg --armor --export-secret-keys "pense APT (Dutchki)"
```

La 1re commande crée la clé (sans mot de passe, pour que GitHub puisse signer seul), la 2e
l'affiche : tout ce texte, lignes BEGIN et END comprises, va dans le secret. La clé publique
n'a pas besoin d'être copiée : le workflow la tire de la clé privée et la met dans `pense.sources`.

## Contenu du dépôt

| Fichier | Rôle |
|---|---|
| `pense.sh` | la commande elle-même (bash) |
| `fiches/` | une fiche par commande |
| `pannes/` | une panne connue par fichier (`pense -d`) |
| `alias.txt` | les noms alternatifs |
| `build.sh` | rassemble tout dans `install-pense.sh` |
| `install-pense.sh` | l'installeur, généré : ne pas le modifier à la main |
| `install-ref.sh` | copie de l'installeur sous l'ancien nom, pour `ref --update` |
| `paquet/` | le paquet Debian (`build-deb.sh`), le dépôt apt (`build-apt.sh`), la page `man pense` |
| `guide/` | le contenu propre au guide de révision (chapitres, pièges, « Je veux… », questions de TP) |
| `web/` | la version web (`python3 web/build.py` fabrique le site dans `site/`) et `web/static/install`, le script d'installation en une ligne |
| `tests/test.sh` | vérifie les fiches, les pannes, l'installeur, la migration depuis `ref` et le paquet |
