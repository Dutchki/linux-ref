#!/usr/bin/env bash
# ------------------------------------------------------------------
#  Fabrique install-pense.sh : UN seul fichier qui contient le script
#  (pense.sh), toutes les fiches (fiches/), les pannes (pannes/) et les
#  noms alternatifs (alias.txt). À relancer après chaque modification :
#  ./build.sh   (sur GitHub, c'est fait automatiquement à chaque push)
#
#  install-ref.sh est une copie : c'est le fichier que télécharge
#  « ref --update » chez ceux qui ont l'ancien nom (il les passe à pense).
#
#  ./build.sh --version : affiche seulement le numéro de version
# ------------------------------------------------------------------
set -e
cd "$(dirname "$0")"
# Version = empreinte du contenu : la même partout (en local, sur GitHub, dans le paquet apt)
VER=$(cat pense.sh alias.txt build.sh fiches/* pannes/* | sha256sum | cut -c1-7)
[ "${1:-}" = --version ] && { echo "$VER"; exit 0; }
OUT="${1:-install-pense.sh}"

{
cat <<'HEAD'
#!/usr/bin/env bash
# ==================================================================
#  Aide-mémoire des commandes Linux (Debian 13) : installation de pense
#  FICHIER GÉNÉRÉ par build.sh : modifie plutôt fiches/ ou pense.sh
#
#  bash install-pense.sh            -> installe la commande « pense »
#  bash install-pense.sh kesako     -> l'installe sous le nom « kesako »
#  Relancer ce script = mise à jour (les fiches sont remplacées).
#  Pas besoin de root : tout va dans ton dossier (~/.local).
# ==================================================================
if [ -z "$BASH_VERSION" ]; then echo "Lance-le avec bash : bash install-pense.sh"; exit 1; fi
set -e
NAME="${1:-pense}"
BIN="$HOME/.local/bin"
SHARE="$HOME/.local/share"
DATA="$SHARE/pense-data"
PANNES="$SHARE/pense-pannes"
NOTES="$SHARE/pense-notes"

[[ "$NAME" =~ ^[A-Za-z0-9_-]+$ ]] || { echo "Nom invalide : lettres, chiffres, - et _ seulement."; exit 1; }

# L'outil s'appelait « ref » : « ref --update » nous lance avec ce nom -> il devient pense
FROM_REF=""
if [ "$NAME" = ref ] && grep -q 'share/ref-data' "$BIN/ref" 2>/dev/null; then NAME=pense; FROM_REF=1; fi

if [ "$(id -u)" = 0 ]; then
  echo "Attention : tu es root, l'outil sera installé pour root seulement."
  echo "Pour ton compte : quitte root (exit) et relance sans sudo."
  echo "Pour tous les comptes de la machine, il y a le paquet : sudo apt install pense (voir le README)."
  echo "Entrée pour continuer quand même, Ctrl+C pour annuler."
  { read -r _ </dev/tty; } 2>/dev/null || true
fi

# Le nom est-il déjà pris ? (sauf par une version de cet outil)
mine() { [ -f "$1" ] && grep -q "Aide-mémoire des commandes Linux (Debian 13)" "$1"; }
existing="$(command -v "$NAME" 2>/dev/null || true)"
if [ -n "$existing" ] && ! mine "$existing"; then
  echo "« $NAME » existe déjà ($existing)."
  echo "Choisis un autre nom, par ex. : bash install-pense.sh kesako"; exit 1
fi
if grep -Eq "^[[:space:]]*(alias[[:space:]]+$NAME=|(function[[:space:]]+)?$NAME[[:space:]]*\(\))" "$HOME/.bashrc" 2>/dev/null; then
  echo "« $NAME » est déjà un alias ou une fonction dans ~/.bashrc."
  echo "Supprime ces lignes de ~/.bashrc, ou choisis un autre nom : bash install-pense.sh kesako"; exit 1
fi

mkdir -p "$BIN"
# Une ancienne version installée sous un autre nom (dont « ref ») ? on la retire
for f in "$BIN"/*; do
  [ "$f" != "$BIN/$NAME" ] && mine "$f" && ! grep -qx "__FICHES_END__" "$f" && rm -f "$f" && echo "Ancienne version retirée : $f"
done

# État d'avant, pour le résumé (fiches et pannes de pense, sinon celles de l'ancien « ref »)
OLD=""; OLDD="$DATA"; OLDPD="$PANNES"
[ -d "$OLDD" ] || OLDD="$SHARE/ref-data"
[ -d "$OLDPD" ] || OLDPD="$SHARE/ref-pannes"
[ -d "$OLDD" ] && OLD=$(cd "$OLDD" && find . -maxdepth 1 -type f -exec md5sum {} + 2>/dev/null)
OLDP=$(find "$OLDPD" -maxdepth 1 -type f 2>/dev/null | wc -l)

# 0. Ancien nom « ref » : les notes déménagent, le reste est retiré
if [ -d "$SHARE/ref-notes" ]; then
  mkdir -p "$NOTES"
  for f in "$SHARE/ref-notes"/*; do
    [ -f "$f" ] && [ ! -e "$NOTES/${f##*/}" ] && mv "$f" "$NOTES/"
  done
  rmdir "$SHARE/ref-notes" 2>/dev/null || true
  FROM_REF=1
fi
[ -d "$SHARE/ref-data" ] && FROM_REF=1
rm -rf "$SHARE/ref-data" "$SHARE/ref-pannes" "$HOME/.cache/ref-update.sh"

# 1. Le script
cat > "$BIN/$NAME" <<'__PENSE_SH_END__'
HEAD
sed -e "s/__PENSE_VERSION__/$VER/" -e "s/__PENSE_MODE__/user/" pense.sh
cat <<'MID'
__PENSE_SH_END__
chmod 755 "$BIN/$NAME"

# 2. Les fiches (un fichier par commande)
rm -rf "$DATA"; mkdir -p "$DATA"
awk -v d="$DATA" '/^===== /{if(f)close(f); f=d "/" $2; next} f{print > f}' <<'__FICHES_END__'
MID
for f in fiches/*; do
  echo "===== $(basename "$f")"
  cat "$f"
  echo
done
cat <<'TAIL1'
__FICHES_END__

# 2 bis. Les pannes connues (pense -d)
rm -rf "$PANNES"; mkdir -p "$PANNES"
awk -v d="$PANNES" '/^===== /{if(f)close(f); f=d "/" $2; next} f{print > f}' <<'__PANNES_END__'
TAIL1
for f in pannes/*; do
  echo "===== $(basename "$f")"
  cat "$f"
  echo
done
cat <<'TAIL1B'
__PANNES_END__

# 3. Les noms alternatifs (ex. : pense pgrep -> fiche pkill)
while read -r a t; do
  [ -n "$a" ] && [ -f "$DATA/$t" ] && [ ! -e "$DATA/$a" ] && ln -s "$t" "$DATA/$a"
done <<'__ALIAS_END__'
TAIL1B
grep -v '^[[:space:]]*\(#\|$\)' alias.txt
cat <<'TAIL2'
__ALIAS_END__

# 4. PATH + complétion avec Tab dans ~/.bashrc (remplace aussi l'ancien bloc de « ref »)
"$BIN/$NAME" --setup "$NAME"

# 5. Résumé
nb=$(find "$DATA" -type f | wc -l)
echo
if [ -n "$OLD" ]; then
  NEW=$(cd "$DATA" && find . -maxdepth 1 -type f -exec md5sum {} +)
  echo "Mise à jour terminée : $nb fiches."
  awk 'NR == FNR { o[$2] = $1; next }
       { n = $2; sub(/^\.\//, "", n) }
       !($2 in o) { a = a (a ? ", " : "") n; na++; next }
       o[$2] != $1 { c = c (c ? ", " : "") n; nc++ }
       END { if (na) print "Nouvelles fiches (" na ") : " a
             if (nc) print "Fiches enrichies (" nc ") : " c
             if (!na && !nc) print "Aucune fiche n\047a changé : seule la commande a été améliorée." }' \
    <(printf '%s\n' "$OLD") <(printf '%s\n' "$NEW" | sort -k2) | fold -s -w 78
  NEWP=$(find "$PANNES" -maxdepth 1 -type f | wc -l)
  [ "$NEWP" -gt "$OLDP" ] && echo "Pannes connues : $NEWP (+$((NEWP - OLDP))) → $NAME -d \"message d'erreur\""
  echo "Nouveautés de la commande : $NAME -h   (si Tab ne propose pas les nouvelles options : source ~/.bashrc)"
else
  echo "Installé : $nb fiches. Commande : $NAME"
  echo "Active-la maintenant avec :  source ~/.bashrc"
  echo "Puis essaie :  $NAME      $NAME ls      $NAME -e tar      $NAME -h"
fi
if [ -n "$FROM_REF" ]; then
  echo
  if [ "$NAME" = pense ]; then
    echo "Nouveau nom : « ref » s'appelle maintenant « pense »."
    echo "Pour l'utiliser tout de suite :  source ~/.bashrc   (tu préfères l'ancien nom ? pense --rename ref)"
  else
    echo "L'outil s'appelle maintenant « pense » ; ta commande garde son nom : $NAME."
  fi
  echo "Tes notes sont gardées."
  echo "Nouvelles options : $NAME -e (exemples) et $NAME -o (options) ; -ex et -op marchent encore."
fi
if [ "$NAME" = pense ] && [ -x /usr/bin/pense ]; then
  echo "Note : pense est aussi installé avec apt ; c'est celui de ton dossier (~/.local/bin) qui passe en premier."
fi
TAIL2
} > "$OUT"
chmod +x "$OUT"
# Sans argument : on garde aussi l'ancien nom du fichier, pour « ref --update »
[ $# -eq 0 ] && cp "$OUT" install-ref.sh
echo "OK -> $OUT ($(ls fiches | wc -l) fiches, $(wc -c < "$OUT") octets)"
