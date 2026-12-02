#!/usr/bin/env bash
# ------------------------------------------------------------------
#  Fabrique le dépôt apt de pense, publié avec le site :
#    bash paquet/build-apt.sh site
#  -> site/apt/        le paquet + les listes signées que lit apt
#     site/pense.sources  à copier dans /etc/apt/sources.list.d/
#                         (adresse du dépôt + clé publique qui vérifie la signature)
#     site/pense.deb      le paquet seul, pour l'installer à la main
#
#  La clé privée qui signe vient de PENSE_GPG_KEY (sur GitHub : le secret
#  du même nom). Sans elle, seul le .deb est publié.
#  PENSE_SITE_URL : adresse du site (par défaut https://dutchki.github.io/pense)
# ------------------------------------------------------------------
set -e
SITE=$(mkdir -p "${1:?Usage : bash paquet/build-apt.sh dossier_du_site}" && cd "$1" && pwd)
URL="${PENSE_SITE_URL:-https://dutchki.github.io/pense}"
HERE=$(cd "$(dirname "$0")" && pwd)
A="$SITE/apt"
rm -rf "$A" "$SITE/pense.sources" "$SITE/pense.asc"; mkdir -p "$A"

bash "$HERE/build-deb.sh" "$A"
cp "$A"/pense_*_all.deb "$SITE/pense.deb"

if [ -z "${PENSE_GPG_KEY:-}" ]; then
  echo "::warning::Pas de secret PENSE_GPG_KEY : le dépôt apt n'est pas publié (seul le .deb l'est). Voir le README, « Le dépôt apt »."
  exit 0
fi

# Dépôt « plat » : tout dans apt/, lu avec « Suites: ./ »
cd "$A"
apt-ftparchive packages . > Packages
gzip -9nk Packages
apt-ftparchive -o APT::FTPArchive::Release::Origin=pense -o APT::FTPArchive::Release::Label=pense -o APT::FTPArchive::Release::Suite=stable \
  -o "APT::FTPArchive::Release::Description=pense, aide-mémoire des commandes Linux" release . > "$SITE/Release.tmp"
mv "$SITE/Release.tmp" Release

# Signature, dans un trousseau GPG temporaire
export GNUPGHOME; GNUPGHOME=$(mktemp -d)
trap 'gpgconf --kill gpg-agent 2>/dev/null; rm -rf "$GNUPGHOME"' EXIT
printf '%s\n' "$PENSE_GPG_KEY" | gpg --batch --quiet --import
FPR=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1 == "fpr" { print $10; exit }')
[ -n "$FPR" ] || { echo "::error::PENSE_GPG_KEY ne contient pas de clé privée GPG."; exit 1; }
gpg --batch --yes --local-user "$FPR" --clearsign -o InRelease Release
gpg --batch --yes --local-user "$FPR" --armor --detach-sign -o Release.gpg Release
gpg --batch --armor --export --export-options export-minimal "$FPR" > "$SITE/pense.asc"

{ echo "# Dépôt apt de pense (https://github.com/Dutchki/pense) : sudo apt install pense"
  echo "Types: deb"
  echo "URIs: $URL/apt/"
  echo "Suites: ./"
  echo "Signed-By:"
  sed 's/^$/./; s/^/ /' "$SITE/pense.asc"
} > "$SITE/pense.sources"
echo "OK -> dépôt apt signé par la clé $FPR"
