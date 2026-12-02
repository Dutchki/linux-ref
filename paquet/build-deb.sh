#!/usr/bin/env bash
# ------------------------------------------------------------------
#  Fabrique le paquet Debian de pense : pense_<version>_all.deb
#    bash paquet/build-deb.sh [dossier_de_sortie]   (par défaut : ici)
#
#  Le paquet installe /usr/bin/pense, les fiches et les pannes dans
#  /usr/share/pense, la complétion avec Tab et la page « man pense ».
#  Version du paquet = date du dernier commit (UTC) : elle augmente à
#  chaque modification, c'est ce qui fait voir les mises à jour à apt.
# ------------------------------------------------------------------
set -e
OUT=$(mkdir -p "${1:-.}" && cd "${1:-.}" && pwd)
cd "$(dirname "$0")/.."
VER=$(bash build.sh --version)
DEBVER="${PENSE_DEBVER:-$(TZ=UTC git log -1 --format=%cd --date=format-local:%Y.%m.%d.%H%M 2>/dev/null || true)}"
[ -n "$DEBVER" ] || DEBVER=$(date -u +%Y.%m.%d.%H%M)

R=$(mktemp -d); trap 'rm -rf "$R"' EXIT
P="$R/usr/share/pense"
install -d "$R/DEBIAN" "$R/usr/bin" "$P/fiches" "$P/pannes" "$R/usr/share/doc/pense" \
           "$R/usr/share/bash-completion/completions" "$R/usr/share/man/man1"

# Le script, en mode « apt » (fiches lues dans /usr/share/pense)
sed -e "s/__PENSE_VERSION__/$VER/" -e "s/__PENSE_MODE__/apt/" pense.sh > "$R/usr/bin/pense"

# Les fiches, les pannes et les noms alternatifs (liens : pgrep -> pkill)
cp fiches/* "$P/fiches/"
cp pannes/* "$P/pannes/"
grep -v '^[[:space:]]*\(#\|$\)' alias.txt | while read -r a t; do
  if [ -f "$P/fiches/$t" ] && [ ! -e "$P/fiches/$a" ]; then ln -s "$t" "$P/fiches/$a"; fi
done

# Complétion avec Tab (chargée par le paquet bash-completion) et page de manuel
HOME="$R/.home" bash "$R/usr/bin/pense" --completion pense > "$R/usr/share/bash-completion/completions/pense"
rm -rf "$R/.home"
sed -e "s/__VERSION__/$DEBVER/" -e "s/__DATE__/$(echo "$DEBVER" | cut -d. -f1-3 | tr . -)/" paquet/pense.1 |
  gzip -9n > "$R/usr/share/man/man1/pense.1.gz"
cat > "$R/usr/share/doc/pense/copyright" <<EOF
pense : aide-mémoire des commandes Linux, en français
Source : https://github.com/Dutchki/pense
Copyright 2026 Dutchki
EOF

find "$R" -type d -exec chmod 755 {} +
find "$R" -type f -exec chmod 644 {} +
chmod 755 "$R/usr/bin/pense"

cat > "$R/DEBIAN/control" <<EOF
Package: pense
Version: $DEBVER
Architecture: all
Maintainer: Dutchki <Dutchki@users.noreply.github.com>
Installed-Size: $(du -sk --exclude=DEBIAN "$R" | cut -f1)
Depends: bash (>= 5), mawk | gawk | awk
Recommends: bash-completion, less
Suggests: man-db
Section: utils
Priority: optional
Homepage: https://github.com/Dutchki/pense
Description: aide-mémoire des commandes Linux, en français
 Des fiches courtes sur les commandes du quotidien sous Debian : à quoi sert
 la commande, ses options essentielles et des exemples prêts à copier
 (pense chmod, pense -e tar, pense -s mot de passe).
 .
 pense explique aussi les messages d'erreur courants (pense -d "message"),
 pose des questions de révision (pense -q) et garde tes propres notes
 (pense -n), qui restent après les mises à jour.
EOF

dpkg-deb --root-owner-group -Zxz --build "$R" "$OUT/pense_${DEBVER}_all.deb" >/dev/null
echo "OK -> $OUT/pense_${DEBVER}_all.deb (contenu : version $VER)"
