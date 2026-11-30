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

# 4. Renommage et désinstallation
HOME="$T" "$R" --rename ls >/dev/null 2>&1 && ko "renommage en « ls » accepté"
HOME="$T" "$R" --rename aidetest >/dev/null || ko "renommage"
[ -x "$T/.local/bin/aidetest" ] || ko "commande renommée absente"
grep -q 'aidetest$' "$T/.bashrc" || ko "complétion non mise à jour"
HOME="$T" "$T/.local/bin/aidetest" --uninstall >/dev/null || ko "désinstallation"
grep -q 'ref-block' "$T/.bashrc" && ko "bloc ~/.bashrc non retiré"

[ $fail = 0 ] && echo "Tous les tests sont OK ($(ls fiches | wc -l) fiches)."
exit $fail
