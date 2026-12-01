#!/usr/bin/env bash
# Vérifie les fiches et l'installation dans un dossier temporaire
# (ne touche pas à ton vrai ~/.bashrc).  Usage :  bash tests/test.sh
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

# 1 bis. Format des pannes (ref -d)
for f in pannes/*; do
  n=$(basename "$f")
  for s in motif cause solution fiches; do grep -q "^@@$s\$" "$f" || ko "panne $n : pas de @@$s"; done
  awk -v n="$n" '/^@@/ { s=$0; if (s !~ /^@@(motif|cause|solution|fiches)$/) print "panne " n " : section inconnue " s }' "$f" |
    while read -r l; do echo "ÉCHEC : $l"; done | grep . && fail=1
  for c in $(awk '/^@@/ { s=$0; next } s=="@@fiches"' "$f" | tr ',' ' '); do
    [ -f "fiches/$c" ] || grep -q "^$c " alias.txt || ko "panne $n : fiche « $c » introuvable"
  done
done

# 2. Installation dans un faux HOME
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
bash build.sh "$T/install-ref.sh" >/dev/null || ko "build.sh"
bash -n "$T/install-ref.sh" || ko "syntaxe de install-ref.sh"
touch "$T/.bashrc"
HOME="$T" bash "$T/install-ref.sh" </dev/null >/dev/null || ko "installation"
R="$T/.local/bin/ref"
[ -x "$R" ] || { ko "commande non installée"; exit 1; }

# 3. Chaque fiche, dans chaque mode, sans erreur
for n in $(ls "$T/.local/share/ref-data"); do
  for m in "" -ex -op -a; do
    err=$(HOME="$T" "$R" $m "$n" 2>&1 >/dev/null)
    [ -n "$err" ] && ko "ref $m $n : $err"
  done
done
[ "$(HOME="$T" "$R" | grep -c '^  ')" -eq "$(ls fiches | wc -l)" ] || ko "liste incomplète"
HOME="$T" "$R" -s port | grep -q ss || ko "recherche"
HOME="$T" "$R" -s redemarrer | grep -q shutdown || ko "recherche sans accents"
HOME="$T" "$R" -s mot de passe | grep -q passwd || ko "recherche de plusieurs mots"

# 4. Thèmes, version
[ "$(HOME="$T" "$R" -t | grep -Ec 'fiches?$')" -eq "$(grep -h -A1 '^@@cat$' fiches/* | grep -v '^@@cat$\|^--$' | sort -u | wc -l)" ] || ko "liste des thèmes"
HOME="$T" "$R" -l reseau | grep -q '^  ping ' || ko "filtre par thème (mot sans accent)"
HOME="$T" "$R" -l 16 | grep -q '^  ufw ' || ko "filtre par thème (numéro)"
HOME="$T" "$R" --version | grep -Eq 'version [0-9a-f]{7}' || ko "numéro de version"

# 5. Quiz (réponses lues dans un fichier au lieu du clavier)
printf '\no\n\nn\nq\n' > "$T/reponses"
q=$(HOME="$T" REF_QUIZ_IN="$T/reponses" "$R" -q droits 2>&1)
echo "$q" | grep -q 'Score : 1 / 2' || ko "quiz : $q"

# 6. Notes perso (éditeur remplacé par un script)
printf '#!/bin/bash\necho "Ma note de test :: explication" >> "$1"\n' > "$T/editeur"; chmod +x "$T/editeur"
HOME="$T" EDITOR="$T/editeur" "$R" -n pgrep >/dev/null || ko "création de note"
[ -f "$T/.local/share/ref-notes/pkill" ] || ko "note rangée sous le vrai nom de la fiche"
HOME="$T" "$R" pkill | grep -q 'Ma note de test' || ko "note affichée sous la fiche"
HOME="$T" EDITOR="$T/editeur" "$R" -n perso >/dev/null && HOME="$T" "$R" perso | grep -q 'ta fiche perso' || ko "fiche perso"
HOME="$T" EDITOR=true "$R" -n vide >/dev/null; [ -e "$T/.local/share/ref-notes/vide" ] && ko "note vide gardée"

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
rm "$T/.local/share/ref-data/ls"; echo "modif" >> "$T/.local/share/ref-data/cd"
u=$(HOME="$T" bash "$T/install-ref.sh" </dev/null 2>&1)
echo "$u" | grep -q 'Nouvelles fiches (1) : ls' || ko "résumé : fiche ajoutée"
echo "$u" | grep -q 'Fiches enrichies (1) : cd' || ko "résumé : fiche modifiée"
[ -f "$T/.local/share/ref-notes/pkill" ] || ko "notes perdues à la mise à jour"

# 8. Renommage et désinstallation
HOME="$T" "$R" --rename ls >/dev/null 2>&1 && ko "renommage en « ls » accepté"
HOME="$T" "$R" --rename aidetest >/dev/null || ko "renommage"
[ -x "$T/.local/bin/aidetest" ] || ko "commande renommée absente"
grep -q 'aidetest$' "$T/.bashrc" || ko "complétion non mise à jour"
HOME="$T" "$T/.local/bin/aidetest" --uninstall >/dev/null || ko "désinstallation"
grep -q 'ref-block' "$T/.bashrc" && ko "bloc ~/.bashrc non retiré"

[ $fail = 0 ] && echo "Tous les tests sont OK ($(ls fiches | wc -l) fiches)."
exit $fail
