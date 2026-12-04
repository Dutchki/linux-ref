#!/usr/bin/env bash
# Vérifie les fiches, l'installeur, la migration depuis « ref » et le paquet
# apt, dans des dossiers temporaires (ne touche pas à ton vrai ~/.bashrc).
# Usage :  bash tests/test.sh
set -u
cd "$(dirname "$0")/.."
fail=0
ko() { echo "ÉCHEC : $*"; fail=1; }

# 1. Format des fiches
for f in fiches/*; do
  n=$(basename "$f")
  grep -q '^@@cat$'  "$f" || ko "$n : pas de @@cat"
  grep -q '^@@desc$' "$f" || ko "$n : pas de @@desc"
  awk -v n="$n" '
    /^@@/ { s=$0; if (s !~ /^@@(cat|desc|syntaxe|base|exemple|ex|op|voir)$/) print n " : section inconnue " s; next }
    s ~ /^@@(base|op)$/ && $0 !~ / :: / && $0 !~ /^[!#] / && NF { print n " : ligne d option sans « :: » -> " $0 }
    s == "@@cat" && NF && $0 !~ /^[0-9][0-9] / { print n " : catégorie sans numéro -> " $0 }
  ' "$f" | while read -r l; do echo "ÉCHEC : $l"; done | grep . && fail=1
done
while read -r a t; do
  case "$a" in ''|'#'*) continue ;; esac
  [ -f "fiches/$t" ] || ko "alias.txt : $a -> fiche « $t » introuvable"
  [ -f "fiches/$a" ] && ko "alias.txt : « $a » est déjà une vraie fiche"
done < alias.txt

# 1 bis. Format des pannes (pense -d)
for f in pannes/*; do
  n=$(basename "$f")
  for s in motif cause solution fiches; do grep -q "^@@$s\$" "$f" || ko "panne $n : pas de @@$s"; done
  awk -v n="$n" '/^@@/ { s=$0; if (s !~ /^@@(motif|cause|solution|fiches)$/) print "panne " n " : section inconnue " s }' "$f" |
    while read -r l; do echo "ÉCHEC : $l"; done | grep . && fail=1
  for c in $(awk '/^@@/ { s=$0; next } s=="@@fiches"' "$f" | tr ',' ' '); do
    [ -f "fiches/$c" ] || grep -q "^$c " alias.txt || ko "panne $n : fiche « $c » introuvable"
  done
done

# 1 ter. Contenu du guide (version web) : chapitres, « vu en cours », « Je veux… », questions de TP
python3 - <<'PYEOF' | while read -r l; do echo "ÉCHEC : $l"; done | grep . && fail=1
import json, os, re
fiches = set(os.listdir('fiches'))
alias = {l.split()[0]: l.split()[1] for l in open('alias.txt', encoding='utf-8') if len(l.split()) == 2 and not l.startswith('#')}
ok = lambda n: n in fiches or alias.get(n) in fiches
themes = set()
for n in fiches:
    lines = open('fiches/' + n, encoding='utf-8').read().split('\n')
    themes.add(lines[lines.index('@@cat') + 1][:2])
chap = {f[:2]: f for f in os.listdir('guide/chapitres')}
for t in sorted(themes - set(chap)): print(f'guide/chapitres : pas de fichier pour le thème {t}')
for f in chap.values():
    s = open('guide/chapitres/' + f, encoding='utf-8').read()
    for sec in ('@@court', '@@sous-titre', '@@essentiel'):
        if sec + '\n' not in s: print(f'guide/chapitres/{f} : pas de {sec}')
for n in open('guide/vu', encoding='utf-8'):
    n = n.strip()
    if n and not n.startswith('#') and n not in fiches: print(f'guide/vu : fiche « {n} » introuvable')
for l in open('guide/recettes', encoding='utf-8'):
    if l.startswith('== '):
        m = re.match(r'== (.+?)\s*\(([^,()]+)(?:,\s*\d\d)?\)\s*$', l)
        if not m: print(f'guide/recettes : titre mal formé -> {l.strip()}')
        elif not ok(m.group(2)): print(f'guide/recettes : fiche « {m.group(2)} » introuvable ({m.group(1)})')
try:
    tp = json.load(open('guide/tp.json', encoding='utf-8'))
except ValueError as e:
    print(f'guide/tp.json : JSON invalide ({e})'); tp = []
ids = set()
for q in tp:
    i = q.get('id', '?')
    if i in ids: print(f'guide/tp.json : identifiant en double {i}')
    ids.add(i)
    need = {'cmd': 'a', 'mcq': 'o', 'match': 'pairs'}.get(q.get('t'))
    if not need: print(f'guide/tp.json : {i} : type « {q.get("t")} » inconnu (cmd, mcq ou match)')
    elif not q.get(need) or not q.get('q'): print(f'guide/tp.json : {i} : il manque la question ou « {need} »')
    if q.get('f') and not ok(q['f']): print(f'guide/tp.json : {i} : fiche « {q["f"]} » introuvable')
    if q.get('c') and q['c'] not in themes: print(f'guide/tp.json : {i} : chapitre « {q["c"]} » inconnu')
PYEOF

# 2. Installation dans un faux HOME
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
bash build.sh "$T/install-pense.sh" >/dev/null || ko "build.sh"
bash -n "$T/install-pense.sh" || ko "syntaxe de install-pense.sh"
touch "$T/.bashrc"
HOME="$T" bash "$T/install-pense.sh" </dev/null >/dev/null || ko "installation"
R="$T/.local/bin/pense"
[ -x "$R" ] || { ko "commande non installée"; exit 1; }

# 3. Chaque fiche, dans chaque mode, sans erreur (-ex et -op : anciens noms de -e et -o)
for n in $(ls "$T/.local/share/pense-data"); do
  for m in "" -e -o -a; do
    err=$(HOME="$T" "$R" $m "$n" 2>&1 >/dev/null)
    [ -n "$err" ] && ko "pense $m $n : $err"
  done
done
HOME="$T" "$R" -ex tar | grep -q 'Exemples' || ko "ancien nom -ex"
HOME="$T" "$R" -op find | grep -q 'Autres options' || ko "ancien nom -op"
[ "$(HOME="$T" "$R" | grep -c '^  ')" -eq "$(ls fiches | wc -l)" ] || ko "liste incomplète"
HOME="$T" "$R" -s port | grep -q ss || ko "recherche"
HOME="$T" "$R" -s redemarrer | grep -q shutdown || ko "recherche sans accents"
HOME="$T" "$R" -s mot de passe | grep -q passwd || ko "recherche de plusieurs mots"

# 4. Thèmes, version, complétion avec Tab
[ "$(HOME="$T" "$R" -t | grep -Ec 'fiches?$')" -eq "$(grep -h -A1 '^@@cat$' fiches/* | grep -v '^@@cat$\|^--$' | sort -u | wc -l)" ] || ko "liste des thèmes"
HOME="$T" "$R" -l reseau | grep -q '^  ping ' || ko "filtre par thème (mot sans accent)"
HOME="$T" "$R" -l 16 | grep -q '^  ufw ' || ko "filtre par thème (numéro)"
HOME="$T" "$R" --version | grep -Eq 'version [0-9a-f]{7}' || ko "numéro de version"
c=$(HOME="$T" bash -c 'source "$HOME/.bashrc"; COMP_WORDS=(pense chm); COMP_CWORD=1; _pense_complete; echo "${COMPREPLY[*]}"')
[ "$c" = chmod ] || ko "complétion avec Tab : « $c »"

# 5. Quiz (réponses lues dans un fichier au lieu du clavier)
printf '\no\n\nn\nq\n' > "$T/reponses"
q=$(HOME="$T" PENSE_QUIZ_IN="$T/reponses" "$R" -q droits 2>&1)
echo "$q" | grep -q 'Score : 1 / 2' || ko "quiz : $q"

# 6. Notes perso (éditeur remplacé par un script)
printf '#!/bin/bash\necho "Ma note de test :: explication" >> "$1"\n' > "$T/editeur"; chmod +x "$T/editeur"
HOME="$T" EDITOR="$T/editeur" "$R" -n pgrep >/dev/null || ko "création de note"
[ -f "$T/.local/share/pense-notes/pkill" ] || ko "note rangée sous le vrai nom de la fiche"
HOME="$T" "$R" pkill | grep -q 'Ma note de test' || ko "note affichée sous la fiche"
HOME="$T" EDITOR="$T/editeur" "$R" -n perso >/dev/null && HOME="$T" "$R" perso | grep -q 'ta fiche perso' || ko "fiche perso"
HOME="$T" EDITOR=true "$R" -n vide >/dev/null; [ -e "$T/.local/share/pense-notes/vide" ] && ko "note vide gardée"

# 6 bis. Dépannage
d=$(HOME="$T" "$R" -d "admin@192.168.50.23: Permission denied (publickey).")
echo "$d" | grep -q 'ssh-publickey' || ko "dépannage : message SSH non reconnu"
echo "$d" | grep -q 'permission-refusee' && ko "dépannage : panne générique affichée en trop"
HOME="$T" "$R" -d "umount: /mnt/data: cible occupée" | grep -q 'cible-occupee' || ko "dépannage : message en français"
HOME="$T" "$R" -d "publickey" | grep -q 'ssh-publickey' || ko "dépannage : morceau de message"
HOME="$T" "$R" -d "disque plein" | grep -q 'disque-plein' || ko "dépannage : recherche approchée"
HOME="$T" "$R" -d "zzzz qqqq" | grep -q 'Je ne connais pas' || ko "dépannage : message inconnu"
HOME="$T" "$R" -d sshd | grep -q 'connexion-refusee' || ko "dépannage : pannes d'une commande"
[ "$(HOME="$T" "$R" -d | grep -c '^  ')" -eq "$(ls pannes | wc -l)" ] || ko "liste des pannes incomplète"
HOME="$T" "$R" sshd | grep -q 'Erreurs fréquentes' || ko "lien vers les pannes dans la fiche"
for p in $(ls pannes); do
  HOME="$T" "$R" -d "$(sed -n '2p' "pannes/$p")" | grep -q "\[$p\]" || ko "dépannage : le motif de « $p » ne la retrouve pas"
done

# 7. Mise à jour : résumé des nouveautés
rm "$T/.local/share/pense-data/ls"; echo "modif" >> "$T/.local/share/pense-data/cd"
u=$(HOME="$T" bash "$T/install-pense.sh" </dev/null 2>&1)
echo "$u" | grep -q 'Nouvelles fiches (1) : ls' || ko "résumé : fiche ajoutée"
echo "$u" | grep -q 'Fiches enrichies (1) : cd' || ko "résumé : fiche modifiée"
[ -f "$T/.local/share/pense-notes/pkill" ] || ko "notes perdues à la mise à jour"

# 8. Renommage et désinstallation
HOME="$T" "$R" --rename ls >/dev/null 2>&1 && ko "renommage en « ls » accepté"
HOME="$T" "$R" --rename aidetest >/dev/null || ko "renommage"
[ -x "$T/.local/bin/aidetest" ] || ko "commande renommée absente"
grep -q 'aidetest$' "$T/.bashrc" || ko "complétion non mise à jour"
HOME="$T" "$T/.local/bin/aidetest" --uninstall >/dev/null || ko "désinstallation"
grep -q 'pense-block' "$T/.bashrc" && ko "bloc ~/.bashrc non retiré"

# 9. Migration : l'ancienne version s'appelait « ref ». « ref --update » télécharge
#    install-ref.sh (même contenu) et le lance avec le nom « ref ».
M="$T/migr"; mkdir -p "$M/.local/bin" "$M/.local/share/ref-data" "$M/.local/share/ref-pannes" "$M/.local/share/ref-notes"
if git cat-file -e c8369de:install-ref.sh 2>/dev/null; then
  : > "$M/.bashrc"; git show c8369de:install-ref.sh > "$M/ancien.sh"
  HOME="$M" bash "$M/ancien.sh" </dev/null >/dev/null 2>&1 || ko "migration : ancienne version non installée"
else   # sans l'historique git : une imitation de l'ancienne version
  printf '#!/usr/bin/env bash\n# ---\n#  Aide-mémoire des commandes Linux (Debian 13)\nDATA="$HOME/.local/share/ref-data"\n' > "$M/.local/bin/ref"
  chmod +x "$M/.local/bin/ref"; echo "x" > "$M/.local/share/ref-data/ls"
  printf '# >>> ref-block >>>\ncomplete -F _ref_tool_complete ref\n# <<< ref-block <<<\n' > "$M/.bashrc"
fi
echo "Ma vieille note :: gardée" > "$M/.local/share/ref-notes/chmod"
u=$(HOME="$M" bash build.sh "$M/install-ref.sh" >/dev/null && HOME="$M" bash "$M/install-ref.sh" ref </dev/null 2>&1)
echo "$u" | grep -q "s'appelle maintenant « pense »" || ko "migration : message du nouveau nom"
[ -x "$M/.local/bin/pense" ] || ko "migration : pense non installé"
[ -e "$M/.local/bin/ref" ] && ko "migration : l'ancienne commande ref est restée"
[ -d "$M/.local/share/ref-data" ] && ko "migration : ref-data est resté"
grep -q 'gardée' "$M/.local/share/pense-notes/chmod" 2>/dev/null || ko "migration : notes perdues"
HOME="$M" "$M/.local/bin/pense" chmod | grep -q 'Ma vieille note' || ko "migration : note pas affichée"
grep -q 'ref-block' "$M/.bashrc" && ko "migration : ancien bloc ~/.bashrc resté"
grep -q 'complete -F _pense_complete pense' "$M/.bashrc" || ko "migration : complétion de pense absente"
# Quelqu'un qui choisit le nom « ref » pour la nouvelle version le garde
HOME="$M" "$M/.local/bin/pense" --rename ref >/dev/null || ko "renommage en ref"
HOME="$M" bash "$M/install-ref.sh" ref </dev/null >/dev/null 2>&1
[ -x "$M/.local/bin/ref" ] && [ ! -e "$M/.local/bin/pense" ] || ko "le nom « ref » choisi exprès n'est pas gardé"

# 10. Paquet Debian (apt) : fabriqué puis lancé depuis un dossier extrait
if command -v dpkg-deb >/dev/null; then
  PENSE_DEBVER=2026.01.01.0000 bash paquet/build-deb.sh "$T/deb" >/dev/null || ko "paquet/build-deb.sh"
  D="$T/deb/pense_2026.01.01.0000_all.deb"
  [ "$(dpkg-deb -f "$D" Package)" = pense ] || ko "paquet : nom"
  dpkg-deb -x "$D" "$T/racine" || ko "paquet : extraction"
  X="$T/racine/usr/share/pense"
  [ "$(find "$X/fiches" -type f | wc -l)" -eq "$(ls fiches | wc -l)" ] || ko "paquet : fiches manquantes"
  [ "$(readlink "$X/fiches/pgrep")" = pkill ] || ko "paquet : noms alternatifs (liens)"
  P() { HOME="$T/h" PENSE_DATA="$X/fiches" PENSE_PANNES="$X/pannes" "$T/racine/usr/bin/pense" "$@"; }
  P chmod | grep -q 'Options essentielles' || ko "paquet : fiche"
  P -d publickey | grep -q 'ssh-publickey' || ko "paquet : dépannage"
  P --update | grep -q 'sudo apt upgrade' || ko "paquet : --update doit renvoyer vers apt"
  P -h | grep -q 'sudo apt remove pense' || ko "paquet : aide"
  grep -q '/usr/share/pense/fiches' "$T/racine/usr/share/bash-completion/completions/pense" || ko "paquet : complétion"
  [ -s "$T/racine/usr/share/man/man1/pense.1.gz" ] || ko "paquet : page de manuel"
else
  echo "(dpkg-deb absent : paquet non testé)"
fi

# 11. Script d'installation en une ligne (wget -qO- https://pense.aslak.fr/install | bash)
bash -n web/static/install || ko "syntaxe de web/static/install"
I="$T/inst"; mkdir -p "$I"; touch "$I/.bashrc"
HOME="$I" PENSE_INSTALLEUR="$T/install-pense.sh" bash web/static/install --sans-root </dev/null >/dev/null 2>&1 || ko "install --sans-root"
[ -x "$I/.local/bin/pense" ] || ko "install --sans-root : pense non installé"

[ $fail = 0 ] && echo "Tous les tests sont OK ($(ls fiches | wc -l) fiches)."
exit $fail
