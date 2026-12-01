#!/usr/bin/env bash
# ------------------------------------------------------------------
#  Fabrique install-ref.sh : UN seul fichier qui contient le script
#  (ref.sh), toutes les fiches (fiches/) et les noms alternatifs
#  (alias.txt). À relancer après chaque modification :  ./build.sh
#  (sur GitHub, c'est fait automatiquement à chaque push)
# ------------------------------------------------------------------
set -e
cd "$(dirname "$0")"
OUT="${1:-install-ref.sh}"
# Version = empreinte du contenu : la même partout (en local comme sur GitHub)
VER=$(cat ref.sh alias.txt build.sh fiches/* pannes/* | sha256sum | cut -c1-7)

{
cat <<'HEAD'
#!/usr/bin/env bash
# ==================================================================
#  Aide-mémoire des commandes Linux (Debian 13) : installation
#  FICHIER GÉNÉRÉ par build.sh : modifie plutôt fiches/ ou ref.sh
#
#  bash install-ref.sh            -> installe la commande « ref »
#  bash install-ref.sh aide       -> installe la commande « aide »
#  Relancer ce script = mise à jour (les fiches sont remplacées).
# ==================================================================
if [ -z "$BASH_VERSION" ]; then echo "Lance-le avec bash : bash install-ref.sh"; exit 1; fi
set -e
NAME="${1:-ref}"
BIN="$HOME/.local/bin"
DATA="$HOME/.local/share/ref-data"
PANNES="$HOME/.local/share/ref-pannes"

[[ "$NAME" =~ ^[A-Za-z0-9_-]+$ ]] || { echo "Nom invalide : lettres, chiffres, - et _ seulement."; exit 1; }

if [ "$(id -u)" = 0 ]; then
  echo "Attention : tu es root, l'outil sera installé pour root seulement."
  echo "Pour ton compte : quitte root (exit) et relance sans sudo."
  echo "Entrée pour continuer quand même, Ctrl+C pour annuler."
  { read -r _ </dev/tty; } 2>/dev/null || true
fi

# Le nom est-il déjà pris ? (sauf par une ancienne version de cet outil)
mine() { [ -f "$1" ] && grep -q "Aide-mémoire des commandes Linux (Debian 13)" "$1"; }
existing="$(command -v "$NAME" 2>/dev/null || true)"
if [ -n "$existing" ] && ! mine "$existing"; then
  echo "« $NAME » existe déjà ($existing)."
  echo "Choisis un autre nom, par ex. : bash install-ref.sh memo"; exit 1
fi
if grep -Eq "^[[:space:]]*(alias[[:space:]]+$NAME=|(function[[:space:]]+)?$NAME[[:space:]]*\(\))" "$HOME/.bashrc" 2>/dev/null; then
  echo "« $NAME » est déjà un alias ou une fonction dans ~/.bashrc."
  echo "Supprime ces lignes de ~/.bashrc, ou choisis un autre nom : bash install-ref.sh memo"; exit 1
fi

mkdir -p "$BIN"
# Une ancienne version installée sous un autre nom ? on la retire
for f in "$BIN"/*; do
  [ "$f" != "$BIN/$NAME" ] && mine "$f" && ! grep -q "__FICHES_END__" "$f" && rm -f "$f" && echo "Ancienne version retirée : $f"
done

# 1. Le script
cat > "$BIN/$NAME" <<'__REF_SH_END__'
HEAD
sed "s/__REF_VERSION__/$VER/" ref.sh
cat <<'MID'
__REF_SH_END__
chmod 755 "$BIN/$NAME"

# 2. Les fiches (un fichier par commande) ; on note l'état d'avant pour le résumé
OLD=""
[ -d "$DATA" ] && OLD=$(cd "$DATA" && find . -maxdepth 1 -type f -exec md5sum {} + 2>/dev/null)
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

# 2 bis. Les pannes connues (ref -d)
OLDP=$(find "$PANNES" -maxdepth 1 -type f 2>/dev/null | wc -l)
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

# 3. Les noms alternatifs (ex. : ref pgrep -> fiche pkill)
while read -r a t; do
  [ -n "$a" ] && [ -f "$DATA/$t" ] && [ ! -e "$DATA/$a" ] && ln -s "$t" "$DATA/$a"
done <<'__ALIAS_END__'
TAIL1B
grep -v '^[[:space:]]*\(#\|$\)' alias.txt
cat <<'TAIL2'
__ALIAS_END__

# 4. PATH + complétion avec Tab dans ~/.bashrc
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
  echo "Puis essaie :  $NAME      $NAME ls      $NAME -ex tar      $NAME -h"
fi
TAIL2
} > "$OUT"
chmod +x "$OUT"
echo "OK -> $OUT ($(ls fiches | wc -l) fiches, $(wc -c < "$OUT") octets)"
