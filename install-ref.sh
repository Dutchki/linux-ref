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
#!/usr/bin/env bash
# ------------------------------------------------------------------
#  Aide-mémoire des commandes Linux (Debian 13)
#  Fiches : ~/.local/share/ref-data (un fichier par commande)
#  Le nom de la commande vient du nom de ce fichier : renomme-la avec
#  « --rename nouveau_nom ».
# ------------------------------------------------------------------
DATA="${REF_DATA:-$HOME/.local/share/ref-data}"
URL="${REF_URL:-https://raw.githubusercontent.com/Dutchki/linux-ref/main/install-ref.sh}"
SELF="$(readlink -f "$0")"
ME="$(basename "$0")"

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  B=$'\e[1m'; N=$'\e[0m'; D=$'\e[2m'; T=$'\e[1;38;5;161m'
  O=$'\e[36m'; C=$'\e[32m'; W=$'\e[33m'; H=$'\e[1;4m'
else
  B=; N=; D=; T=; O=; C=; W=; H=
fi

COLS=$(tput cols 2>/dev/null || echo 80)
[[ "$COLS" =~ ^[0-9]+$ ]] || COLS=80; [ "$COLS" -gt 100 ] && COLS=100; [ "$COLS" -lt 40 ] && COLS=40

die() { echo "${W}$*${N}" >&2; exit 1; }

# awk octet par octet (mawk/gawk) + largeur correcte des accents (UTF-8)
awk() { LC_ALL=C command awk "$@"; }
AWKLIB='
function vlen(s,  t){t=s; return length(t)-gsub(/[\200-\277]/,"",t)}
function vcut(s,n,  i,c,b){ if(vlen(s)<=n) return s; c=0
  for(i=1;i<=length(s);i++){b=substr(s,i,1); if(b !~ /^[\200-\277]$/){c++; if(c>n-1) return substr(s,1,i-1) "…"}} return s}
function pad(s,n,  k){k=n-vlen(s); return (k>0)? s sprintf("%" k "s","") : s}
function wrap(t,w,ind,  n,i,x,line,out){ if(w<20) w=20; n=split(t,x," "); line=""; out=""
  for(i=1;i<=n;i++){ if(line=="") line=x[i]; else if(vlen(line)+1+vlen(x[i])<=w) line=line " " x[i]; else {out=out line "\n" ind; line=x[i]} }
  return out line }
'

# Une page de manuel existe-t-elle ? (les fiches « concept » comme fstab n'en ont pas)
has_man() { command -v man >/dev/null && man -w "$1" >/dev/null 2>&1; }

# Contenu d'une section (@@nom) d'une fiche
sec() { awk -v s="@@$2" '/^@@/{p=($0==s); next} p' "$1"; }

title() { printf '\n%s%s%s\n' "$H" "$1" "$N"; }

# Lignes « option :: explication »
fmt_opt() {
  awk -v O="$O" -v N="$N" -v W="$W" -v D="$D" -v WID="$COLS" "$AWKLIB"'
    /^[[:space:]]*$/ {next}
    /^! / {print "  " W "! " wrap(substr($0,3),WID-6,"    ") N; next}
    /^# / {print "  " D wrap(substr($0,3),WID-4,"  ") N; next}
    { i=index($0," :: ")
      if(!i){print "  " $0; next}
      a=substr($0,1,i-1); b=wrap(substr($0,i+4),WID-28,pad("",27))
      if(vlen(a)>24) print "  " O a N "\n  " pad("",24) " " b
      else print "  " O pad(a,24) N " " b }'
}

# Lignes « commande :: explication », « | code brut », « ! attention »
fmt_ex() {
  awk -v C="$C" -v N="$N" -v W="$W" -v D="$D" -v WID="$COLS" "$AWKLIB"'
    /^[[:space:]]*$/ {print ""; next}
    /^! / {print "  " W "! " wrap(substr($0,3),WID-6,"    ") N; next}
    /^# / {print "  " D wrap(substr($0,3),WID-4,"  ") N; next}
    /^\| / {print "    " C substr($0,3) N; next}
    { i=index($0," :: ")
      if(!i){print "  " C "$ " $0 N; next}
      print "  " C "$ " substr($0,1,i-1) N
      print "      " D "-> " wrap(substr($0,i+4),WID-10,"         ") N }'
}

find_card() {
  local n="$1" f
  [ -z "$n" ] && die "Quelle commande ? Exemple : $ME ls"
  f="$DATA/$n"
  [ -f "$f" ] || f="$DATA/${n,,}"
  if [ ! -f "$f" ]; then
    echo "${W}Pas de fiche pour « $n ».${N}" >&2
    local s; s=$(ls "$DATA" 2>/dev/null | grep -iF -- "$n" | head -n 8 | tr '\n' ' ')
    [ -z "$s" ] && [ ${#n} -ge 3 ] && s=$(ls "$DATA" 2>/dev/null | grep -iF -- "${n:0:3}" | head -n 8 | tr '\n' ' ')
    [ -n "$s" ] && echo "Fiches proches : ${O}$s${N}" >&2
    echo "Essaie : ${B}$ME -s $n${N} (chercher dans les fiches), ${B}man $n${N} ou ${B}$n --help${N}" >&2
    exit 1
  fi
  readlink -f "$f"
}

head_card() {
  local f="$1" name; name=$(basename "$f")
  printf '\n%s%s%s\n' "$T" "$name" "$N"
  sec "$f" desc | fold -s -w $((COLS-4)) | sed 's/ *$//; s/^/  /'
  local syn; syn=$(sec "$f" syntaxe)
  [ -n "$syn" ] && printf '  %sSyntaxe :%s %s%s%s\n' "$D" "$N" "$B" "$syn" "$N"
}

foot() {
  local f="$1" name v; name=$(basename "$f")
  v=$(sec "$f" voir)
  [ -n "$v" ] && printf '\n  %sVoir aussi :%s %s\n' "$D" "$N" "$v"
  printf '  %s%s%s\n\n' "$D" "$2" "$N"
}

show_base() {
  local f; f=$(find_card "$1") || exit 1
  head_card "$f"
  if [ -n "$(sec "$f" base)" ]; then title "Options essentielles"; sec "$f" base | fmt_opt; fi
  if [ -n "$(sec "$f" exemple)" ]; then title "Exemples"; sec "$f" exemple | fmt_ex; fi
  local n; n=$(basename "$f")
  local m=""; has_man "$n" && m="  ·  man $n"
  foot "$f" "Plus : $ME -ex $n (exemples)  ·  $ME -op $n (options)$m"
}

show_ex() {
  local f; f=$(find_card "$1") || exit 1
  head_card "$f"
  title "Exemples"
  { sec "$f" exemple; echo; sec "$f" ex; } | fmt_ex
  foot "$f" "Fiche courte : $ME $(basename "$f")"
}

show_op() {
  local f; f=$(find_card "$1") || exit 1
  head_card "$f"
  if [ -n "$(sec "$f" base)" ]; then title "Options essentielles"; sec "$f" base | fmt_opt; fi
  if [ -n "$(sec "$f" op)" ]; then title "Autres options"; sec "$f" op | fmt_opt; fi
  has_man "$(basename "$f")" && foot "$f" "Liste exhaustive : man $(basename "$f")" || foot "$f" ""
}

show_all() {
  local f; f=$(find_card "$1") || exit 1
  head_card "$f"
  if [ -n "$(sec "$f" base)" ]; then title "Options essentielles"; sec "$f" base | fmt_opt; fi
  if [ -n "$(sec "$f" op)" ]; then title "Autres options"; sec "$f" op | fmt_opt; fi
  title "Exemples"; { sec "$f" exemple; echo; sec "$f" ex; } | fmt_ex
  has_man "$(basename "$f")" && foot "$f" "man $(basename "$f")" || foot "$f" ""
}

# Pour chaque fiche donnée : « catégorie<TAB>nom<TAB>description » (un seul awk, rapide)
index_cards() {
  [ $# -eq 0 ] && return
  awk '
    function out(){ if(name!="") print c "\t" name "\t" d }
    FNR==1 { out(); name=FILENAME; sub(/.*\//,"",name); c=""; d=""; s="" }
    /^@@/ { s=$0; next }
    s=="@@cat"  && c=="" { c=$0 }
    s=="@@desc" && d=="" { d=$0 }
    END { out() }' "$@"
}

# Colonnes alignées, description raccourcie ; titre quand la catégorie change
rows() {
  awk -F'\t' -v O="$O" -v N="$N" -v H="$H" -v G="$1" "$AWKLIB"'
    G && $1!=prev { prev=$1; t=$1; sub(/^[0-9]+ /,"",t); print "\n" H t N }
    { d=$3
      if(vlen(d)>62){ j=index(d,". "); if(j>=20 && j<=62) d=substr(d,1,j); else d=vcut(d,62) }
      print "  " O pad($2,16) N " " d }'
}

# Fiches réelles (sans les noms alternatifs, qui sont des liens)
cards() { find "$DATA" -maxdepth 1 -type f "$@" | sort; }

list_all() {
  [ -d "$DATA" ] || die "Dossier des fiches introuvable : $DATA"
  printf '\n%sFiches disponibles%s  %s(%s <commande> pour l'"'"'ouvrir · %s -h pour l'"'"'aide)%s\n' "$T" "$N" "$D" "$ME" "$ME" "$N"
  local -a files; mapfile -t files < <(cards)
  index_cards "${files[@]}" | sort -t $'\t' -k1,1 -k2,2 | rows 1
  echo
}

search() {
  local q="$1" re out
  [ -z "$q" ] && die "Que cherches-tu ? Exemple : $ME -s port"
  # mot qui COMMENCE par q (port -> ports, pas rapport)
  re=$(printf '%s' "$q" | sed 's/[][\.*^$/]/\\&/g')
  [[ "$q" =~ ^[[:alnum:]] ]] && re="\\<$re"
  local -a files; mapfile -t files < <(cards -exec grep -il -- "$re" {} +)
  out=$(index_cards "${files[@]}" | sort -t $'\t' -k2,2 | rows 0)
  printf '\n%sFiches qui parlent de « %s »%s\n\n' "$T" "$q" "$N"
  if [ -n "$out" ]; then echo "$out"; else echo "  Rien trouvé. Essaie un autre mot, ou : apropos $q"; fi
  echo
}

setup() {
  local name="${1:-$ME}" rc="$HOME/.bashrc"
  touch "$rc"
  sed -i '/^# >>> ref-block >>>$/,/^# <<< ref-block <<<$/d' "$rc"
  cat >> "$rc" <<EOF
# >>> ref-block >>>
# Aide-mémoire « $name » : bloc géré automatiquement, ne pas modifier à la main
case ":\$PATH:" in *":\$HOME/.local/bin:"*) ;; *) export PATH="\$HOME/.local/bin:\$PATH" ;; esac
_ref_tool_complete() { COMPREPLY=(\$(compgen -W "-ex -op -a -s -h --update --rename --uninstall \$(ls "\$HOME/.local/share/ref-data" 2>/dev/null)" -- "\${COMP_WORDS[COMP_CWORD]}")); }
complete -F _ref_tool_complete $name
# <<< ref-block <<<
EOF
}

rename_cmd() {
  local new="$1" dir; dir=$(dirname "$SELF")
  [ -z "$new" ] && die "Usage : $ME --rename nouveau_nom"
  [[ "$new" =~ ^[A-Za-z0-9_-]+$ ]] || die "Nom invalide : lettres, chiffres, - et _ seulement."
  [ "$new" = "$ME" ] && die "La commande s'appelle déjà $ME."
  if [ -e "$dir/$new" ] || command -v "$new" >/dev/null 2>&1; then
    die "« $new » existe déjà sur ce système ($(command -v "$new" 2>/dev/null || echo "$dir/$new")). Choisis un autre nom."
  fi
  if grep -Eq "^[[:space:]]*(alias[[:space:]]+$new=|(function[[:space:]]+)?$new[[:space:]]*\(\))" "$HOME/.bashrc" 2>/dev/null; then
    die "« $new » est déjà un alias ou une fonction dans ~/.bashrc. Choisis un autre nom."
  fi
  mv "$SELF" "$dir/$new" || die "Impossible de renommer."
  "$dir/$new" --setup "$new"
  echo "C'est fait : la commande s'appelle maintenant ${B}$new${N}."
  echo "Pour l'utiliser tout de suite : ${B}source ~/.bashrc${N}"
}

update() {
  local cache="$HOME/.cache/ref-update.sh" tmp
  mkdir -p "$HOME/.cache"; tmp="$cache.new"
  echo "Téléchargement de la dernière version…"
  if command -v wget >/dev/null; then wget -q -O "$tmp" "$URL"
  elif command -v curl >/dev/null; then curl -fsSL -o "$tmp" "$URL"
  else die "Il faut wget ou curl : sudo apt install wget"; fi \
    || { rm -f "$tmp"; die "Téléchargement impossible. Vérifie la connexion : ping -c 2 raw.githubusercontent.com"; }
  grep -q "__FICHES_END__" "$tmp" && bash -n "$tmp" 2>/dev/null \
    || { rm -f "$tmp"; die "Le fichier téléchargé n'est pas valide, rien n'a été changé."; }
  if [ -f "$cache" ] && cmp -s "$tmp" "$cache" && [ -d "$DATA" ]; then
    rm -f "$tmp"; echo "Déjà à jour ($(find "$DATA" -maxdepth 1 -type f | wc -l) fiches)."; return
  fi
  mv "$tmp" "$cache"
  # exec : l'installateur remplace ce script pendant qu'il tourne, sans risque
  exec bash "$cache" "$ME"
}

uninstall() {
  rm -f "$SELF"; rm -rf "$DATA"
  sed -i '/^# >>> ref-block >>>$/,/^# <<< ref-block <<<$/d' "$HOME/.bashrc"
  echo "Aide-mémoire désinstallé."
}

usage() {
cat <<EOF

${T}$ME${N} : aide-mémoire des commandes Linux

  ${O}$ME${N}                   liste toutes les fiches, par thème
  ${O}$ME <commande>${N}        explication, options essentielles et exemples
  ${O}$ME -ex <commande>${N}    plus d'exemples
  ${O}$ME -op <commande>${N}    toutes les options utiles
  ${O}$ME -a <commande>${N}     tout d'un coup
  ${O}$ME -s <mot>${N}          chercher un mot dans toutes les fiches (ex. : $ME -s port)
  ${O}$ME --update${N}          mettre à jour (nouvelles fiches, corrections)
  ${O}$ME --rename <nom>${N}    renommer la commande (ex. : $ME --rename aide)
  ${O}$ME --uninstall${N}       tout désinstaller

  Astuce : la touche Tab complète les noms de commandes.
  Fiches : $DATA

EOF
}

# Affichage : page par page si c'est long (q pour quitter), direct sinon
pager() { if [ -t 1 ] && command -v less >/dev/null; then less -RFX; else cat; fi; }

main() {
  case "$1" in
    ""|-l|--list)   list_all ;;
    -ex|--ex)       show_ex "$2" ;;
    -op|--op)       show_op "$2" ;;
    -a|--all)       show_all "$2" ;;
    -s|--search)    search "$2" ;;
    -*)             die "Option inconnue : $1 (tape $ME -h)" ;;
    *)              show_base "$1" ;;
  esac
}

case "$1" in
  -h|--help)      usage ;;
  --rename)       rename_cmd "$2" ;;
  --setup)        setup "$2" ;;
  --update)       update ;;
  --uninstall)    uninstall ;;
  *)              main "$@" | pager ;;
esac
__REF_SH_END__
chmod 755 "$BIN/$NAME"

# 2. Les fiches (un fichier par commande)
rm -rf "$DATA"; mkdir -p "$DATA"
awk -v d="$DATA" '/^===== /{if(f)close(f); f=d "/" $2; next} f{print > f}' <<'__FICHES_END__'
===== addgroup
@@cat
07 Utilisateurs et groupes
@@desc
Crée un groupe (méthode Debian). Sur la même fiche : groupmod (modifier), delgroup (supprimer), gpasswd (membres) et les versions bas niveau groupadd / groupdel.
@@syntaxe
sudo addgroup [options] groupe
@@base
--system :: groupe système (GID < 1000)
--gid 2000 :: impose le GID
@@exemple
sudo addgroup compta :: crée le groupe compta
sudo groupmod -n rh RH :: renomme RH en rh (nouveau nom d'abord, groupe actuel en dernier)
sudo delgroup --only-if-empty compta :: supprime seulement s'il est vide
@@ex
sudo gpasswd -a alice compta :: ajoute alice au groupe
sudo gpasswd -d alice compta :: retire alice du groupe
getent group compta :: compta:x:1001:alice,bob
sudo groupadd -g 2000 projet :: version bas niveau
@@op
groupmod -n nom :: renommer
groupmod -g 2000 :: changer le GID (les fichiers ne suivent pas !)
delgroup --only-if-empty :: refuse si le groupe a des membres
gpasswd -A alice :: alice devient administratrice du groupe
# Fichiers : /etc/group (groupe:x:GID:membres) et /etc/gshadow
@@voir
adduser, usermod -aG, groups

===== adduser
@@cat
07 Utilisateurs et groupes
@@desc
Crée un utilisateur complet (méthode Debian) : dossier personnel, groupe du même nom, mot de passe demandé. Avec deux noms, ajoute un utilisateur existant à un groupe.
@@syntaxe
sudo adduser [options] utilisateur    ·    sudo adduser utilisateur groupe
@@base
--uid 1002 :: impose le numéro d'utilisateur
--ingroup groupe :: groupe principal (au lieu d'un groupe à son nom)
--shell /bin/bash :: shell de connexion
--system :: compte système, pour un service (UID < 1000)
@@exemple
sudo adduser alice :: crée alice (questions interactives, Entrée pour passer)
sudo adduser alice compta :: ajoute alice au groupe compta
@@ex
sudo adduser --comment "Alice Martin" alice :: avec le nom complet
sudo adduser --disabled-password svc-backup :: compte sans mot de passe (connexion par clé SSH)
sudo adduser --system --group --no-create-home monservice :: compte de service
sudo adduser --home /data/bob bob :: dossier personnel ailleurs
@@op
--home dossier :: dossier personnel
--no-create-home :: pas de dossier personnel
--disabled-password :: pas de mot de passe (clé SSH seulement)
--comment "texte" :: nom complet / commentaire
--group :: (avec --system) crée aussi un groupe du même nom
# Le modèle du dossier personnel est /etc/skel
@@voir
useradd, usermod, deluser, passwd

===== alias
@@cat
18 Shell et scripts
@@desc
Crée un raccourci de commande. Pour le garder, l'écrire dans ~/.bashrc puis source ~/.bashrc.
@@syntaxe
alias nom='commande'
@@exemple
alias ll='ls -lah' :: ll devient ls -lah (pour cette session)
echo "alias ll='ls -lah'" >> ~/.bashrc && source ~/.bashrc :: permanent
@@ex
alias :: liste tes alias
unalias ll :: supprime un alias
alias maj='sudo apt update && sudo apt upgrade -y' :: mise à jour en un mot
@@voir
history, bash

===== apache
@@cat
19 Serveurs (Apache, MySQL, GRUB)
@@desc
Le serveur web Apache (paquet apache2). Sites dans /etc/apache2/sites-available/, activés par un lien dans sites-enabled/. Les fichiers doivent finir par .conf.
@@syntaxe
sudo a2ensite site.conf  →  sudo apache2ctl configtest  →  sudo systemctl reload apache2
@@base
a2ensite · a2dissite :: activer · désactiver un site
a2enmod · a2dismod :: activer · désactiver un module (rewrite, ssl…)
a2enconf · a2disconf :: activer · désactiver une configuration
apache2ctl configtest :: vérifier la syntaxe (Syntax OK)
@@exemple
sudo a2ensite support.kamel.lan.conf && sudo a2dissite 000-default.conf :: activer son site
sudo a2enmod rewrite :: activer la réécriture d'URL
sudo apache2ctl configtest && sudo systemctl reload apache2 :: vérifier puis appliquer
@@ex
sudo apache2ctl -S :: les sites (virtual hosts) actifs
sudo tail -f /var/log/apache2/error.log :: erreurs en direct
sudo tail -f /var/log/apache2/access.log :: visites en direct
| <VirtualHost *:80>
|     ServerName support.kamel.lan
|     DocumentRoot /var/www/glpi/public
| </VirtualHost>
# Le serveur tourne sous l'utilisateur www-data : chown -R www-data:www-data pour ses fichiers
@@voir
systemctl, curl, ufw

===== apt
@@cat
06 Paquets
@@desc
Installe, met à jour et supprime les logiciels depuis les dépôts Debian, en gérant les dépendances.
@@syntaxe
sudo apt [action] [paquet...]
@@base
update :: met à jour la LISTE des paquets (n'installe rien)
upgrade :: installe les mises à jour
install paquet :: installe un paquet et ses dépendances
remove paquet :: supprime (garde la configuration)
purge paquet :: supprime avec la configuration
autoremove :: supprime les dépendances devenues inutiles
search mot · show paquet :: chercher · voir la fiche (sans sudo)
@@exemple
sudo apt update && sudo apt upgrade -y :: mettre tout le système à jour
sudo apt install -y tree htop curl :: installer plusieurs paquets
apt search glpi :: chercher un paquet
@@ex
sudo apt full-upgrade :: mise à jour qui peut aussi ajouter ou retirer des paquets
apt show apache2 :: version, taille, dépendances, description
apt list --installed | grep php :: les paquets PHP installés
apt list --upgradable :: ce qui a une mise à jour
sudo apt purge apache2 && sudo apt autoremove :: désinstaller proprement
sudo apt autoremove --dry-run :: voir ce qui serait supprimé, sans rien faire
sudo apt install --reinstall openssh-server :: réinstaller un paquet abîmé
apt policy nginx :: version installée et versions disponibles
@@op
-y :: répond oui automatiquement
--dry-run :: simule sans rien changer
--no-install-recommends :: n'installe pas les paquets « recommandés »
full-upgrade :: mise à jour complète (peut supprimer des paquets)
reinstall paquet :: réinstalle
list --installed · --upgradable :: paquets installés · avec mise à jour
policy paquet :: versions et dépôts
clean · autoclean :: vide le cache des paquets téléchargés
# Dépôts : /etc/apt/sources.list et /etc/apt/sources.list.d/
# Historique : /var/log/apt/history.log
@@voir
dpkg

===== awk
@@cat
03 Filtrer et transformer le texte
@@desc
Traite le texte colonne par colonne : extraire, filtrer, calculer. $1 = 1re colonne, $NF = dernière, $0 = la ligne entière.
@@syntaxe
awk [-F séparateur] 'condition { action }' fichier
@@base
'{print $1}' :: affiche la 1re colonne (séparées par des espaces)
-F: :: utilise « : » comme séparateur
$NF :: la dernière colonne
NR :: le numéro de ligne
@@exemple
awk -F: '{print $1}' /etc/passwd :: les noms d'utilisateurs
awk -F: '$3 >= 1000 {print $1}' /etc/passwd :: les vrais utilisateurs (UID ≥ 1000)
@@ex
awk '{print $1}' access.log | sort | uniq -c | sort -rn | head -n 5 :: les 5 IP qui visitent le plus
awk '$9 == 404 {print $7}' access.log :: les pages en erreur 404 (log Apache)
df -h | awk 'NR>1 {print $5, $6}' :: le % utilisé de chaque partition, sans l'en-tête
awk '{total += $5} END {print total}' fichier :: additionne la 5e colonne
awk -F: '{printf "%-12s %s\n", $1, $7}' /etc/passwd :: utilisateur et shell, alignés
@@op
BEGIN { } :: action avant de lire le fichier
END { } :: action à la fin (totaux)
$0 :: la ligne entière
NF :: le nombre de colonnes
~ /motif/ :: la colonne contient le motif (ex. : $7 ~ /admin/)
printf :: affichage formaté
@@voir
cut, sed, sort

===== bash
@@cat
18 Shell et scripts
@@desc
Les bases des scripts bash : un fichier de commandes qui commence par #!/bin/bash.
@@syntaxe
nano script.sh  →  chmod +x script.sh  →  ./script.sh
@@base
#!/bin/bash :: 1re ligne obligatoire (le « shebang »)
NOM="valeur" :: variable (pas d'espace autour du =)
"$NOM" :: lire la variable (toujours entre guillemets)
$1 · $2 · $# · $@ :: arguments · nombre · tous
$? :: code de retour de la dernière commande (0 = succès)
@@exemple
| #!/bin/bash
| DOSSIER="$1"
| if [ -d "$DOSSIER" ]; then
|     tar -czf "sauv-$(date +%F).tar.gz" "$DOSSIER"
|     echo "Sauvegarde de $DOSSIER terminée"
| else
|     echo "Dossier introuvable : $DOSSIER"
|     exit 1
| fi
@@ex
| for user in alice bob chloe; do
|     sudo usermod -aG compta "$user"
| done
| while read ligne; do echo "$ligne"; done < liste.txt
| read -p "Ton nom : " NOM
| set -euo pipefail          # arrête le script à la première erreur
bash -x script.sh :: lance en mode débogage (affiche chaque ligne)
export EDITOR=nano :: variable transmise aux programmes lancés
@@op
[ -f f ] · [ -d d ] :: fichier · dossier existe
[ -z "$v" ] · [ -n "$v" ] :: texte vide · non vide
-eq -ne -gt -lt -ge -le :: comparaisons de nombres
= · != :: comparaisons de textes
exit 1 :: quitter avec une erreur
@@voir
redirections, crontab, chmod +x

===== blkid
@@cat
13 Disques
@@desc
La carte d'identité d'une partition : UUID, type, étiquette. L'UUID ne change jamais : on l'utilise dans /etc/fstab.
@@syntaxe
sudo blkid [partition]
@@exemple
sudo blkid /dev/sdb1 :: LABEL="DATA" UUID="3e52…" TYPE="ext4"
sudo blkid :: toutes les partitions
@@voir
lsblk -f, fstab

===== cat
@@cat
02 Lire et éditer
@@desc
Affiche tout le contenu d'un fichier d'un coup (idéal pour les petits fichiers). Sert aussi à coller des fichiers ensemble.
@@syntaxe
cat [options] fichier...
@@base
-n :: numérote les lignes
-A :: montre les caractères invisibles (tabulations ^I, fins de ligne $)
@@exemple
cat /etc/hostname :: affiche le fichier
cat -n /etc/fstab :: avec les numéros de ligne
@@ex
cat partie1.txt partie2.txt > complet.txt :: colle deux fichiers dans un troisième
cat -n /etc/apache2/apache2.conf | tail -n 5 :: les 5 dernières lignes, avec leur vrai numéro
cat > note.txt :: écrire au clavier dans un fichier, puis Ctrl+D pour finir
@@op
-b :: numérote seulement les lignes non vides
-s :: regroupe les lignes vides qui se suivent
@@voir
less, head, tail, nano

===== cd
@@cat
01 Navigation et fichiers
@@desc
Change de dossier.
@@syntaxe
cd [dossier]
@@base
(rien) ou ~ :: ton dossier personnel (/home/kamel)
.. :: le dossier parent
- :: le dossier précédent (comme « retour »)
/ :: la racine
@@exemple
cd /etc :: chemin absolu : part de la racine /
cd Documents :: chemin relatif : part du dossier courant
cd - :: retourne au dossier précédent
@@ex
cd ../.. :: remonte de deux niveaux
cd ~/projet :: dossier projet de ton dossier perso
cd "Mes Documents" :: guillemets si le nom contient un espace
! Linux respecte la casse : Documents ≠ documents. Utilise Tab pour compléter.
@@voir
pwd, ls

===== chage
@@cat
07 Utilisateurs et groupes
@@desc
Gère l'expiration du mot de passe et du compte.
@@syntaxe
sudo chage [options] utilisateur
@@base
-l :: affiche les règles actuelles
-d 0 :: force le changement à la prochaine connexion
-M 90 :: mot de passe à changer tous les 90 jours
-E AAAA-MM-JJ :: le compte expire à cette date
@@exemple
sudo chage -l alice :: voir les règles d'alice
sudo chage -d 0 alice :: nouveau mot de passe obligatoire
@@op
-m 1 :: délai minimum entre deux changements
-W 7 :: prévient 7 jours avant l'expiration
-I 30 :: désactive le compte 30 jours après l'expiration du mot de passe
-E -1 :: supprime la date d'expiration du compte
@@voir
passwd, usermod

===== chgrp
@@cat
08 Droits
@@desc
Change seulement le groupe. Le propriétaire d'un fichier peut le faire sans sudo, vers un groupe dont il est membre.
@@syntaxe
chgrp [options] groupe fichier...
@@base
-R :: récursif
@@exemple
chgrp compta bilan.txt :: bilan.txt appartient maintenant au groupe compta
@@voir
chown

===== chmod
@@cat
08 Droits
@@desc
Change les droits d'un fichier ou d'un dossier. r = 4 (lire), w = 2 (écrire), x = 1 (exécuter / entrer), pour propriétaire · groupe · autres.
@@syntaxe
chmod [options] DROITS fichier...
@@base
750 :: en chiffres : rwx pour le propriétaire, r-x pour le groupe, rien pour les autres
u+x · g-w · o= :: en lettres (u, g, o, a = tous ; + ajoute, - retire, = fixe)
-R :: récursif (dossier et contenu)
@@exemple
chmod 640 rapport.txt :: rw- r-- ---
chmod +x script.sh :: rend un script exécutable
sudo chmod 770 /srv/compta :: dossier réservé au propriétaire et au groupe
@@ex
chmod 755 script.sh :: tout le monde exécute, seul le propriétaire modifie
chmod 600 ~/.ssh/id_ed25519 :: clé privée : lisible par toi seul
chmod u=rwx,g=rx,o= dossier :: équivalent de 750 en lettres
sudo chmod 2770 /srv/compta :: SGID : les nouveaux fichiers prennent le groupe du dossier
sudo chmod 3770 /srv/commun :: SGID + sticky : chacun ne supprime que ses fichiers
chmod -R u=rwX,go=rX site/ :: X = exécution seulement pour les dossiers
chmod --reference=modele.txt fichier.txt :: copie les droits d'un autre fichier
# Courants : 755 script/dossier · 644 fichier · 600 privé · 770 dossier de groupe · 750 · 640
@@op
X (majuscule) :: exécution seulement sur les dossiers (et fichiers déjà exécutables)
--reference=fichier :: copie les droits d'un autre fichier
4xxx · u+s :: SUID : s'exécute avec les droits du propriétaire (ex. /usr/bin/passwd)
2xxx · g+s :: SGID : sur un dossier, les fichiers héritent du groupe
1xxx · +t :: sticky bit : chacun ne supprime que ses fichiers (ex. /tmp)
-v · -c :: affiche les changements · seulement ceux effectifs
@@voir
chown, umask, droits, setfacl

===== chown
@@cat
08 Droits
@@desc
Change le propriétaire et/ou le groupe d'un fichier.
@@syntaxe
sudo chown [options] propriétaire[:groupe] fichier...
@@base
alice:compta :: propriétaire alice, groupe compta
:compta :: seulement le groupe
-R :: récursif
@@exemple
sudo chown alice rapport.txt :: alice devient propriétaire
sudo chown -R root:compta /srv/compta :: dossier de service : root + groupe
sudo chown -R www-data:www-data /var/www/glpi :: donner un site à Apache
@@op
--reference=fichier :: copie le propriétaire d'un autre fichier
-h :: modifie le lien symbolique lui-même, pas sa cible
-v :: affiche les changements
@@voir
chmod, chgrp

===== chronyc
@@cat
12 Système et matériel
@@desc
Contrôle chrony, le service qui synchronise l'heure (NTP). Kerberos refuse les connexions si l'heure diffère de plus de 5 minutes : indispensable en Active Directory. Paquet chrony.
@@syntaxe
chronyc <commande>
@@base
sources -v :: les serveurs de temps (^* = celui utilisé)
tracking :: l'écart avec l'heure de référence
makestep :: corriger l'heure tout de suite (sudo)
@@exemple
chronyc sources -v :: vérifier qu'une source est marquée ^*
timedatectl :: « System clock synchronized: yes »
@@ex
| server dc1.m2i.lan iburst
# Ligne à mettre dans /etc/chrony/chrony.conf pour qu'un poste suive l'heure du DC
sudo systemctl restart chrony :: appliquer
@@op
allow 192.168.1.0/24 :: (chrony.conf) servir l'heure à ce réseau
ntpsigndsocket /var/lib/samba/ntp_signd :: (chrony.conf, sur un DC Samba) signer l'heure pour les postes Windows
@@voir
timedatectl, kinit

===== cp
@@cat
01 Navigation et fichiers
@@desc
Copie des fichiers ou des dossiers. Toujours : source, puis destination.
@@syntaxe
cp [options] source... destination
@@base
-r :: copie un dossier et tout son contenu
-i :: demande avant d'écraser un fichier existant
-v :: affiche chaque copie
-p :: garde les droits, le propriétaire et les dates
-a :: mode archive : -r + -p + liens (idéal pour une sauvegarde)
@@exemple
cp rapport.txt rapport.bak :: copie sous un autre nom
cp -r projet/ /tmp/ :: copie un dossier entier
@@ex
sudo cp /etc/fstab /etc/fstab.bak :: sauvegarde avant de modifier un fichier système
cp -v *.txt ~/Documents/ :: tous les .txt dans Documents
cp -a /srv/site /srv/site.old :: copie fidèle (droits, dates, liens)
cp -u *.log /sauvegarde/ :: seulement si la source est plus récente
! cp écrase la destination sans prévenir : utilise -i en cas de doute.
@@op
-u :: copie seulement si la source est plus récente
-l :: crée un lien physique au lieu de copier
-s :: crée un lien symbolique au lieu de copier
--backup :: garde une copie de la destination écrasée (fichier~)
@@voir
mv, rsync, scp

===== crontab
@@cat
17 Planification
@@desc
Les tâches planifiées d'un utilisateur (paquet cron). Format : minute heure jour-du-mois mois jour-de-la-semaine commande.
@@syntaxe
crontab [-e | -l | -r] [-u utilisateur]
@@base
-e :: modifier tes tâches
-l :: lister
-r :: tout supprimer (attention)
-u alice :: celles d'un autre utilisateur (avec sudo)
@@exemple
crontab -e :: ajouter une ligne, enregistrer, c'est actif
| 0 2 * * * /home/kamel/sauvegarde.sh >> /home/kamel/sauvegarde.log 2>&1
@@ex
| */5 * * * *   toutes les 5 minutes
| 0 * * * *     toutes les heures
| 0 2 * * *     tous les jours à 2 h
| 30 8 * * 1-5  à 8 h 30 du lundi au vendredi
| 0 3 * * 0     le dimanche à 3 h
| 0 0 1 * *     le 1er du mois à minuit
| @reboot       au démarrage
sudo crontab -e :: les tâches de root
sudo journalctl -u cron :: vérifier que les tâches se lancent
! Toujours des chemins absolus, et >> fichier.log 2>&1 pour garder une trace.
@@op
@daily · @weekly · @monthly :: raccourcis
# Jour de la semaine : 0 ou 7 = dimanche, 1 = lundi
# Tâches système : /etc/crontab et /etc/cron.d/ (avec un champ utilisateur en plus)
@@voir
systemctl list-timers, bash

===== curl
@@cat
14 Réseau
@@desc
Parle à un serveur web (HTTP/HTTPS) : tester un site, une API, télécharger.
@@syntaxe
curl [options] URL
@@base
-I :: seulement les en-têtes (le code de réponse)
-L :: suit les redirections
-o fichier · -O :: enregistre sous ce nom · avec le nom d'origine
-v :: tout le détail de l'échange
@@exemple
curl http://localhost :: la page renvoyée par le serveur local
curl -I http://support.kamel.lan :: HTTP/1.1 200 OK
curl -LO https://exemple.com/fichier.tar.gz :: télécharger un fichier
@@ex
curl -s -o /dev/null -w "%{http_code}\n" http://localhost :: seulement le code HTTP (pour un script)
curl -k https://192.168.1.130 :: ignore un certificat auto-signé
curl ifconfig.me :: ton adresse IP publique
# Codes : 200 OK · 301/302 redirection · 403 interdit · 404 introuvable · 500 erreur serveur
@@op
-s :: silencieux
-k :: n'arrête pas sur un certificat invalide
-X POST -d "a=1" :: envoyer des données
-H "Header: valeur" :: ajouter un en-tête
-u user:mdp :: authentification
@@voir
wget, ss

===== cut
@@cat
03 Filtrer et transformer le texte
@@desc
Découpe des colonnes avec un séparateur fixe.
@@syntaxe
cut -d SÉPARATEUR -f COLONNES fichier
@@base
-d: :: le séparateur est « : »
-f1 :: garde la colonne 1
-f1,3 · -f2- :: colonnes 1 et 3 · de la 2 à la fin
@@exemple
cut -d: -f1 /etc/passwd :: les noms d'utilisateurs
cut -d: -f1,7 /etc/passwd :: le nom et le shell
@@ex
cut -d, -f2 fichier.csv :: la 2e colonne d'un CSV
cut -c1-10 fichier :: les 10 premiers caractères de chaque ligne
! cut ne gère pas plusieurs espaces de suite : dans ce cas, utilise awk.
@@op
-c1-10 :: par position de caractères
--complement :: tout sauf les colonnes indiquées
@@voir
awk, sort

===== date
@@cat
12 Système et matériel
@@desc
Affiche la date et l'heure, dans le format que tu veux. Très utile dans les scripts.
@@syntaxe
date [+FORMAT]
@@base
+%F :: 2026-11-30
+%d/%m/%Y :: 30/11/2026
+%H:%M :: 14:05
-d "texte" :: une autre date
@@exemple
date :: lun. 30 nov. 2026 14:05:12 CET
tar -czf sauv-$(date +%F).tar.gz dossier/ :: un nom de fichier daté
@@ex
date -d yesterday +%F :: la date d'hier
date -d "+7 days" :: dans 7 jours
date +%s :: secondes depuis 1970 (pour calculer des durées)
@@voir
timedatectl, cal

===== deluser
@@cat
07 Utilisateurs et groupes
@@desc
Supprime un utilisateur (méthode Debian). Avec deux noms, retire un utilisateur d'un groupe. userdel est la version bas niveau.
@@syntaxe
sudo deluser [options] utilisateur    ·    sudo deluser utilisateur groupe
@@base
--remove-home :: supprime aussi le dossier personnel
--backup :: archive ses fichiers avant de les supprimer
@@exemple
sudo deluser --remove-home david :: supprime david et son dossier
sudo deluser bob compta :: retire bob du groupe compta
@@ex
sudo deluser --backup --remove-home david :: archive dans le dossier courant, puis supprime
sudo userdel -r david :: équivalent bas niveau de --remove-home
sudo find / -nouser 2>/dev/null :: après coup : vérifier qu'il ne reste pas de fichiers orphelins
! Bonne pratique en entreprise : bloquer d'abord (usermod -L), supprimer plus tard.
@@op
--remove-all-files :: supprime tous ses fichiers, partout sur le système
--backup-to dossier :: où mettre l'archive
--group groupe :: supprime un groupe (comme delgroup)
@@voir
usermod -L, find -nouser

===== df
@@cat
12 Système et matériel
@@desc
L'espace disque libre et utilisé, par partition.
@@syntaxe
df [options] [dossier]
@@base
-h :: tailles lisibles
-T :: type de système de fichiers
@@exemple
df -h :: toutes les partitions
df -h / :: seulement la partition système
@@ex
df -i :: nombre d'inodes (« disque plein » alors qu'il reste de la place)
df -hT -x tmpfs :: sans les systèmes de fichiers en RAM
@@voir
du, lsblk

===== diff
@@cat
02 Lire et éditer
@@desc
Compare deux fichiers ligne par ligne. Rien ne s'affiche s'ils sont identiques.
@@syntaxe
diff [options] fichier1 fichier2
@@base
-u :: format unifié (lignes - supprimées, + ajoutées)
-y :: côte à côte
-q :: dit seulement s'ils sont différents
@@exemple
diff -u /etc/fstab.bak /etc/fstab :: ce qui a changé depuis la sauvegarde
@@ex
diff -y --suppress-common-lines a.txt b.txt :: côte à côte, seulement les différences
diff -rq dossier1 dossier2 :: compare deux dossiers
@@op
-r :: compare des dossiers récursivement
-i :: ignore la casse
-w :: ignore les espaces
--color :: en couleur
@@voir
cmp, sha256sum

===== dig
@@cat
14 Réseau
@@desc
Interroge un serveur DNS (paquet bind9-dnsutils). Même fiche : nslookup et host.
@@syntaxe
dig [@serveur] nom [type]
@@base
+short :: seulement la réponse
@serveur :: demander à un serveur DNS précis
MX · NS · TXT · AAAA :: type d'enregistrement
-x IP :: recherche inverse (IP → nom)
@@exemple
dig +short debian.org :: l'adresse IP
dig @192.168.1.10 m2i.lan :: demander à ton contrôleur de domaine
@@ex
dig +short MX gmail.com :: les serveurs mail
dig -x 8.8.8.8 +short :: le nom de cette IP
dig _ldap._tcp.m2i.lan SRV :: les contrôleurs de domaine AD
host -t SRV _kerberos._udp.m2i.lan :: les serveurs Kerberos du domaine
nslookup debian.org :: même chose, commande aussi présente sous Windows
host debian.org :: version courte
getent hosts debian.org :: comme le système (passe aussi par /etc/hosts)
@@voir
hosts, ping, nmcli

===== dmesg
@@cat
11 Services et journaux
@@desc
Les messages du noyau : détection du matériel, disques, clés USB, erreurs matérielles.
@@syntaxe
sudo dmesg [options]
@@base
-T :: dates lisibles
-w :: suit en direct
-l err :: seulement les erreurs
@@exemple
sudo dmesg -T | tail -n 20 :: les derniers messages
sudo dmesg -w :: brancher une clé USB et voir sa détection
@@voir
journalctl -k, lsblk

===== dpkg
@@cat
06 Paquets
@@desc
L'outil de bas niveau sous apt : installe un fichier .deb local et donne des infos sur les paquets installés. Ne gère pas les dépendances.
@@syntaxe
dpkg [option] [paquet ou fichier]
@@base
-l :: liste les paquets installés (ii = installé)
-L paquet :: les fichiers installés par un paquet
-S fichier :: à quel paquet appartient un fichier
-i fichier.deb :: installe un .deb téléchargé
@@exemple
dpkg -l | grep openssh :: les paquets OpenSSH installés
dpkg -S /usr/bin/tree :: tree: /usr/bin/tree
@@ex
dpkg -L apache2 | grep etc :: les fichiers de configuration d'Apache
sudo dpkg -i paquet.deb && sudo apt --fix-broken install :: installe puis répare les dépendances
sudo dpkg --configure -a :: termine une installation interrompue
@@op
-r · -P paquet :: supprime · supprime avec la configuration
-s paquet :: état et infos d'un paquet installé
@@voir
apt

===== droits
@@cat
08 Droits
@@desc
Comment lire et calculer les droits Linux (rwx).
@@base
-rwxr-x--- :: type · propriétaire (rwx) · groupe (r-x) · autres (---)
d · - · l :: dossier · fichier · lien symbolique
r = 4 · w = 2 · x = 1 :: on additionne : rwx = 7, r-x = 5, rw- = 6, r-- = 4
# Sur un fichier : r lire · w modifier · x exécuter
# Sur un dossier : r lister · w créer/supprimer dedans · x entrer (cd)
@@exemple
ls -l fichier :: voir les droits
stat -c '%a %A %U %G' fichier :: droits en chiffres et en lettres
@@ex
# Les règles à retenir :
# 1. Supprimer un fichier dépend du droit w sur le DOSSIER, pas sur le fichier.
# 2. Une seule catégorie s'applique : propriétaire, sinon groupe, sinon autres.
# 3. root ignore les droits r et w.
# 4. Un groupe ajouté ne compte qu'après reconnexion.
# Spéciaux : SUID 4 (s propriétaire) · SGID 2 (s groupe) · sticky 1 (t ou T)
@@voir
chmod, chown, umask, setfacl

===== du
@@cat
12 Système et matériel
@@desc
La taille des dossiers et fichiers.
@@syntaxe
du [options] [dossier...]
@@base
-s :: total seulement
-h :: tailles lisibles
--max-depth=1 :: un niveau de sous-dossiers
@@exemple
sudo du -sh /var/log :: taille du dossier des journaux
sudo du -sh /var/* | sort -h :: les dossiers de /var, du plus petit au plus gros
@@ex
du -ah . | sort -rh | head -n 10 :: les 10 plus gros fichiers ou dossiers ici
sudo du -h --max-depth=1 / 2>/dev/null | sort -h :: qui remplit le disque
@@op
-a :: fichiers aussi, pas seulement les dossiers
-c :: total général à la fin
--exclude="*.iso" :: exclure des fichiers
@@voir
df, find -size

===== fdisk
@@cat
13 Disques
@@desc
Partitionne un disque, en mode interactif. Rien n'est écrit sur le disque avant la touche w.
@@syntaxe
sudo fdisk [-l] disque
@@base
-l :: liste les disques et leurs partitions
m :: aide (dans fdisk)
n · d · p :: nouvelle partition · supprimer · afficher
g :: nouvelle table GPT (disques modernes, plus de 2 To)
w · q :: écrire et quitter · quitter SANS rien changer
@@exemple
sudo fdisk -l :: tous les disques
sudo fdisk /dev/sdb :: puis g, n, Entrée ×3, w
@@ex
lsblk :: vérifier que la nouvelle partition sdb1 apparaît
sudo cfdisk /dev/sdb :: même chose avec des menus
! Vérifie trois fois la lettre du disque (sda = souvent ton système !).
@@op
t :: changer le type d'une partition (ex. : Linux LVM)
o :: nouvelle table MBR (anciens systèmes)
@@voir
lsblk, mkfs, parted

===== file
@@cat
01 Navigation et fichiers
@@desc
Dit quel est le type réel d'un fichier (texte, image, programme…), quelle que soit son extension.
@@syntaxe
file fichier...
@@exemple
file /etc/passwd /usr/bin/ls photo.jpg :: texte, programme, image JPEG
@@ex
file -i rapport.txt :: le type MIME et l'encodage (utf-8…)
file * :: le type de tous les fichiers du dossier
@@voir
stat, ls

===== find
@@cat
04 Chercher
@@desc
Cherche des fichiers en direct, dans un dossier et tous ses sous-dossiers, selon des critères (nom, type, taille, date, propriétaire…).
@@syntaxe
find [où] [critères] [action]
@@base
-name "*.log" :: par nom (casse respectée, guillemets obligatoires avec *)
-iname "*.LOG" :: par nom, sans tenir compte de la casse
-type f · -type d :: fichiers · dossiers seulement
-size +100M :: plus de 100 Mo (k, M, G)
-mtime -7 :: modifiés il y a moins de 7 jours
-delete :: supprime ce qui est trouvé
@@exemple
find ~ -name "*.txt" :: tous les .txt de ton dossier perso
sudo find / -type f -size +500M 2>/dev/null :: les fichiers de plus de 500 Mo
find . -name "*.tmp" -delete :: supprime tous les .tmp du dossier courant
@@ex
find /var/log -name "*.log" -mtime +30 :: logs de plus de 30 jours
sudo find / -user alice 2>/dev/null :: tous les fichiers d'alice
sudo find / -nouser 2>/dev/null :: les fichiers orphelins (propriétaire supprimé)
find /srv -perm 777 :: les fichiers ouverts à tous (risque de sécurité)
find . -empty -type d :: les dossiers vides
find . -name "*.log" -exec gzip {} \; :: compresse chaque .log trouvé
find . -name "*.sh" -exec chmod +x {} + :: rend tous les scripts exécutables en une fois
find /etc -maxdepth 1 -name "*.conf" :: sans descendre dans les sous-dossiers
! Teste toujours sans -delete d'abord, pour voir la liste de ce qui serait supprimé.
@@op
-user nom · -group nom :: par propriétaire · par groupe
-uid 1002 :: par numéro d'utilisateur
-nouser · -nogroup :: propriétaire · groupe qui n'existe plus
-perm 644 :: avec ces droits exacts
-mmin -60 :: modifiés il y a moins de 60 minutes
-newer fichier :: plus récents que ce fichier
-empty :: fichiers ou dossiers vides
-maxdepth 1 :: profondeur maximale
-path "*/cache/*" :: par chemin
-not -name :: négation (ou !), ex. : -not -name "*.conf"
-o :: OU entre deux critères
-exec cmd {} \; :: lance cmd sur chaque résultat ({} = le fichier)
-exec cmd {} + :: lance cmd une seule fois avec tous les résultats
-print0 :: séparateur nul, à combiner avec xargs -0
2>/dev/null :: masque les « Permission non accordée »
@@voir
locate, grep -r, xargs

===== free
@@cat
12 Système et matériel
@@desc
La mémoire vive (RAM) et l'espace d'échange (swap) : total, utilisé, disponible.
@@syntaxe
free [options]
@@base
-h :: tailles lisibles
-s 2 :: rafraîchit toutes les 2 secondes
@@exemple
free -h :: regarder surtout la colonne « disponible »
@@ex
# « tamp/cache » = RAM utilisée par Linux pour accélérer, libérée dès que nécessaire
swapon --show :: détail du swap
@@voir
top, df

===== fstab
@@cat
13 Disques
@@desc
Le fichier /etc/fstab : les partitions montées automatiquement à chaque démarrage. Une ligne fausse peut bloquer le démarrage : sauvegarde-le et teste avant de redémarrer.
@@syntaxe
sudo nano /etc/fstab
@@base
1 · quoi :: UUID=… (sudo blkid pour le trouver)
2 · où :: le point de montage (le dossier doit exister)
3 · type :: ext4, xfs, swap, vfat, cifs…
4 · options :: defaults, nofail (ne bloque pas si le disque manque), ro…
5 · dump :: 0
6 · vérification :: 1 pour /, 2 pour les autres, 0 pour aucune
@@exemple
sudo cp /etc/fstab /etc/fstab.bak :: 1. sauvegarde
sudo blkid /dev/sdb1 :: 2. récupérer l'UUID
sudo mkdir -p /mnt/data :: 3. créer le point de montage
| UUID=3e52aa52-d549-485b-828f-918ab98a92f6  /mnt/data  ext4  defaults,nofail  0  2
sudo systemctl daemon-reload && sudo mount -a :: 4. tester (aucune sortie = OK)
@@ex
| /dev/sdb2  none  swap  sw  0  0
| //srv-fic/partage  /mnt/partage  cifs  credentials=/root/.smbcred,nofail  0  0
findmnt --verify :: vérifier la syntaxe
df -h /mnt/data :: vérifier que c'est monté
@@voir
mount, blkid, lsblk

===== getent
@@cat
07 Utilisateurs et groupes
@@desc
Affiche un compte, un groupe ou un nom de machine comme Linux le voit réellement : fichiers locaux ET sources externes (Active Directory via SSSD ou winbind, LDAP…). Plus fiable que cat /etc/passwd.
@@syntaxe
getent <base> [nom]
@@base
passwd alice :: le compte alice (UID, GID, dossier, shell)
group sudo :: le groupe sudo et ses membres
hosts nom :: résoudre un nom comme le système (hosts + DNS)
@@exemple
getent passwd alice :: alice:x:1001:1001:Alice:/home/alice:/bin/bash
getent group sudo :: sudo:x:27:kamel
@@ex
getent passwd alice@m2i.lan :: un compte du domaine (poste joint avec realm)
getent passwd 'M2I\alice' :: un compte du domaine (via winbind)
getent ahosts debian.org :: toutes les adresses d'un nom
@@voir
id, wbinfo, hosts

===== grep
@@cat
03 Filtrer et transformer le texte
@@desc
Affiche les lignes qui contiennent un mot ou un motif.
@@syntaxe
grep [options] "motif" fichier...    ou    commande | grep "motif"
@@base
-i :: ignore la casse (majuscules/minuscules)
-v :: inverse : les lignes qui NE contiennent PAS le motif
-n :: affiche les numéros de ligne
-c :: compte les lignes trouvées
-r :: cherche dans tous les fichiers d'un dossier
-E :: motifs étendus : | (ou), + , ? …
@@exemple
grep "kamel" /etc/passwd :: la ligne du compte kamel
grep -E "compta|rh" /etc/group :: les lignes avec compta OU rh
history | grep apt :: tes anciennes commandes apt
@@ex
grep -v "^#" /etc/ssh/sshd_config | grep -v "^$" :: le fichier sans commentaires ni lignes vides
grep -rn "Listen" /etc/apache2/ :: où est configuré le port d'Apache, avec numéros de ligne
grep -c "404" access.log :: combien de lignes contiennent 404
grep -i "error" /var/log/syslog :: error, ERROR, Error…
grep -w "rh" /etc/group :: le mot rh entier (pas « chrony », « rhel »…)
grep -A 3 "Failed" fichier.log :: la ligne trouvée + les 3 suivantes
grep -l "PermitRootLogin" /etc/ssh/* :: seulement les noms des fichiers qui contiennent le mot
grep -oE "[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+" access.log | sort -u :: toutes les adresses IP, sans doublon
@@op
-w :: mot entier seulement
-x :: ligne entière seulement
-l · -L :: noms des fichiers qui contiennent · ne contiennent pas
-o :: affiche seulement la partie trouvée
-A 3 · -B 3 · -C 3 :: 3 lignes après · avant · autour
-F :: motif pris littéralement (pas d'expression régulière)
-h :: n'affiche pas le nom du fichier (avec -r)
--color=auto :: surligne le motif (actif par défaut)
# Motifs : ^mot = début de ligne · mot$ = fin de ligne · . = un caractère · .* = n'importe quoi
@@voir
egrep, sed, awk, find

===== groups
@@cat
07 Utilisateurs et groupes
@@desc
Les groupes d'un utilisateur.
@@syntaxe
groups [utilisateur]
@@exemple
groups :: tes groupes
groups chloe :: chloe : chloe users rh
@@voir
id, addgroup

===== grub
@@cat
19 Serveurs (Apache, MySQL, GRUB)
@@desc
Le menu de démarrage. Réglages dans /etc/default/grub, puis update-grub pour les appliquer (régénère /boot/grub/grub.cfg).
@@syntaxe
sudo nano /etc/default/grub  →  sudo update-grub
@@base
GRUB_TIMEOUT=10 :: durée d'affichage du menu (secondes)
GRUB_DEFAULT=0 :: entrée choisie par défaut (0 = la première)
GRUB_CMDLINE_LINUX_DEFAULT="quiet" :: options du noyau (quiet = démarrage silencieux)
@@exemple
sudo cp /etc/default/grub /etc/default/grub.bak :: 1. sauvegarde
sudo nano /etc/default/grub :: 2. modifier GRUB_TIMEOUT
sudo update-grub :: 3. appliquer
@@ex
ls -l /boot :: les noyaux (vmlinuz), initrd et le dossier grub
# Au démarrage : e = modifier l'entrée pour ce démarrage seulement, c = invite GRUB
! Ne modifie jamais /boot/grub/grub.cfg à la main : il est réécrit par update-grub.
@@voir
systemd-analyze, uname

===== gzip
@@cat
05 Archives
@@desc
Compresse ou décompresse UN fichier (.gz). L'original est remplacé par la version compressée. gunzip décompresse, zcat lit sans décompresser.
@@syntaxe
gzip [options] fichier    ·    gunzip fichier.gz
@@base
-k :: garde l'original
-d :: décompresse (comme gunzip)
-l :: affiche le taux de compression
@@exemple
gzip -k access.log :: crée access.log.gz et garde access.log
gunzip access.log.gz :: décompresse
@@ex
zcat access.log.2.gz | grep 404 :: lire un log compressé sans le décompresser
zgrep "Failed" /var/log/*.gz :: grep directement dans des .gz
@@op
-9 :: compression maximale (plus lente)
-r :: compresse chaque fichier d'un dossier
@@voir
tar, zip

===== head
@@cat
02 Lire et éditer
@@desc
Affiche le début d'un fichier (10 lignes par défaut).
@@syntaxe
head [options] fichier
@@base
-n 5 :: les 5 premières lignes
@@exemple
head -n 3 /etc/passwd :: les 3 premiers comptes
@@ex
ls -lt | head -n 5 :: les 5 fichiers les plus récents
head -n -2 fichier :: tout sauf les 2 dernières lignes
@@op
-c 100 :: les 100 premiers octets
@@voir
tail, less

===== history
@@cat
18 Shell et scripts
@@desc
Tes anciennes commandes. Même fiche : les raccourcis du terminal.
@@syntaxe
history [N]
@@base
history | grep mot :: retrouver une commande
!! :: relance la dernière commande (sudo !!)
!42 :: relance la commande numéro 42
Ctrl+R :: recherche en direct dans l'historique
@@exemple
history 20 :: les 20 dernières commandes
sudo !! :: oubli de sudo ? relance avec
@@ex
# Raccourcis : Tab complète · Tab Tab liste · Ctrl+C annule · Ctrl+D quitte
# Ctrl+L efface l'écran · Ctrl+A / Ctrl+E début / fin de ligne · Ctrl+U efface la ligne
# Ctrl+W efface le mot précédent · Alt+. reprend le dernier argument
history -c :: vide l'historique de la session
! Un ! dans une commande rappelle l'historique (!96 = la commande n° 96), même entre guillemets "…". Mets les mots de passe entre apostrophes '…'.
@@voir
alias, clear

===== hostnamectl
@@cat
12 Système et matériel
@@desc
Nom de la machine, OS, noyau, architecture. Permet aussi de renommer la machine.
@@syntaxe
hostnamectl [set-hostname nom]
@@exemple
hostnamectl :: toutes les infos
sudo hostnamectl set-hostname srv-glpi :: renomme la machine
@@ex
cat /etc/os-release :: version de la distribution
cat /etc/debian_version :: version précise de Debian (13.x)
! Après un renommage, mets aussi le nouveau nom dans /etc/hosts (ligne 127.0.1.1).
! Sur un serveur (contrôleur de domaine…), le nom complet doit pointer vers sa vraie IP, pas 127.0.1.1.
@@voir
uname, hosts

===== hosts
@@cat
14 Réseau
@@desc
/etc/hosts : des noms locaux (IP puis nom), consultés avant le DNS. /etc/resolv.conf : le serveur DNS à interroger (souvent généré automatiquement).
@@syntaxe
sudo nano /etc/hosts    ·    cat /etc/resolv.conf
@@exemple
| 192.168.1.130   support.kamel.lan   srv-glpi
echo "192.168.1.130 srv-glpi" | sudo tee -a /etc/hosts :: ajouter une ligne
getent hosts srv-glpi :: vérifier que le nom est reconnu
@@ex
cat /etc/resolv.conf :: la ligne nameserver = le serveur DNS utilisé
# Sous Windows, le même fichier : C:\Windows\System32\drivers\etc\hosts
| 192.168.1.10    dc1.m2i.lan    dc1
# Sur un contrôleur de domaine : nom complet puis nom court, avec sa vraie IP (pas 127.0.1.1)
| nameserver 192.168.1.10
| search m2i.lan
# resolv.conf d'une machine du domaine : le DNS est le DC, search ajoute le domaine aux noms courts
! resolv.conf est souvent réécrit par NetworkManager : change le DNS avec nmcli.
@@voir
dig, nmcli

===== id
@@cat
07 Utilisateurs et groupes
@@desc
Affiche l'UID, le GID et tous les groupes d'un utilisateur. Sans nom : ceux de ta session en cours.
@@syntaxe
id [options] [utilisateur]
@@exemple
id :: ta session (les groupes ajoutés récemment n'y sont qu'après reconnexion)
id alice :: les groupes enregistrés pour alice
@@ex
id -u :: seulement ton UID (0 = root)
id -nG alice :: seulement les noms des groupes
@@op
-u · -g · -G :: UID · GID principal · tous les GID
-n :: noms au lieu des numéros
@@voir
groups, whoami

===== interfaces
@@cat
14 Réseau
@@desc
Le fichier /etc/network/interfaces : la configuration réseau d'un serveur Debian SANS bureau (ifupdown). Une carte déclarée ici est ignorée par NetworkManager.
@@syntaxe
sudo nano /etc/network/interfaces
@@exemple
| auto ens33
| iface ens33 inet static
|     address 192.168.1.130/24
|     gateway 192.168.1.254
sudo systemctl restart networking :: appliquer
@@ex
# En DHCP :
| auto ens33
| iface ens33 inet dhcp
sudo ifdown ens33 && sudo ifup ens33 :: relancer une seule carte
# Le DNS se règle dans /etc/resolv.conf (ligne nameserver)
! Une seule méthode par carte : interfaces OU nmcli, jamais les deux.
@@voir
nmcli, ip, hosts

===== ip
@@cat
14 Réseau
@@desc
Tout le réseau de la machine : adresses, cartes, routes, voisins. Remplace l'ancienne commande ifconfig.
@@syntaxe
ip [objet] [action]
@@base
a :: les adresses IP de chaque carte
-br a :: affichage bref (une ligne par carte)
link :: les cartes et leur état (UP/DOWN)
route :: les routes ; « default via » = la passerelle
@@exemple
ip -br a :: ens33  UP  192.168.1.130/24
ip route :: default via 192.168.1.254 dev ens33
@@ex
sudo ip addr add 192.168.1.200/24 dev ens33 :: ajoute une IP (perdue au redémarrage)
sudo ip addr del 192.168.1.200/24 dev ens33 :: la retire
sudo ip link set ens33 down :: désactive la carte (up pour réactiver)
ip neigh :: la table ARP (IP ↔ adresses MAC des voisins)
sudo ip route add default via 192.168.1.254 :: ajoute une passerelle (temporaire)
hostname -I :: juste les adresses IP
@@op
-4 · -6 :: seulement IPv4 · IPv6
-c :: en couleur
route get 8.8.8.8 :: par où passe le trafic vers cette adresse
! Les changements faits avec ip sont temporaires : pour les garder, nmcli ou /etc/network/interfaces.
@@voir
nmcli, interfaces, ss, ping

===== jobs
@@cat
10 Processus
@@desc
Gère les tâches du terminal : premier plan, arrière-plan, pause. Même fiche : &, bg, fg, Ctrl+Z, disown.
@@syntaxe
commande &    ·    jobs    ·    fg %1    ·    bg %1
@@base
commande & :: lance en arrière-plan, le terminal reste libre
Ctrl+Z :: met en pause la commande au premier plan
jobs :: liste les tâches du terminal
fg %1 · bg %1 :: reprend la tâche 1 au premier plan · en arrière-plan
@@exemple
sleep 300 & :: lance en arrière-plan
jobs :: [1]+ En cours d'exécution  sleep 300 &
@@ex
tar -czf grosse.tar.gz /srv & :: une longue compression sans bloquer le terminal
disown %1 :: détache la tâche : elle survit à la fermeture du terminal
! Une tâche en arrière-plan s'arrête quand tu fermes la session, sauf avec nohup ou disown.
@@voir
nohup, kill

===== journalctl
@@cat
11 Services et journaux
@@desc
Lit les journaux de systemd : services, noyau, connexions, sudo… Sous Debian 13, c'est le journal principal (pas de /var/log/syslog ni auth.log par défaut).
@@syntaxe
sudo journalctl [options]
@@base
-f :: suit en direct (Ctrl+C pour arrêter)
-u service :: un seul service
-b :: depuis le dernier démarrage (-b -1 = le précédent)
-p err :: seulement les erreurs et plus grave
-n 50 :: les 50 dernières lignes
--since "1 hour ago" :: depuis une date
@@exemple
sudo journalctl -u apache2 -f :: les messages d'Apache en direct
sudo journalctl -b -p err :: les erreurs depuis le démarrage
sudo journalctl -u ssh -n 20 --no-pager :: les 20 derniers messages de SSH
@@ex
sudo journalctl -u ssh | grep "Failed password" :: les connexions SSH ratées
sudo journalctl --since today :: aujourd'hui
sudo journalctl --since "2026-11-30 10:00" --until "2026-11-30 11:00" :: une plage horaire
sudo journalctl -k :: seulement les messages du noyau (comme dmesg)
journalctl --list-boots :: la liste des démarrages
sudo journalctl -xeu apache2 :: la fin du journal d'un service, avec explications
logger "TP terminé par Kamel" :: écrire soi-même un message dans le journal
sudo journalctl --disk-usage :: place prise par les journaux
sudo journalctl --vacuum-time=7d :: supprime les journaux de plus de 7 jours
@@op
--no-pager :: tout afficher d'un coup
-r :: plus récents en premier
-g motif :: filtrer comme grep
-x :: ajoute des explications
-e :: va directement à la fin
-o short-iso :: dates au format ISO
_UID=1000 :: messages d'un utilisateur
# Priorités : emerg alert crit err warning notice info debug
@@voir
systemctl, dmesg, tail -f

===== kill
@@cat
10 Processus
@@desc
Envoie un signal à un processus, par son PID. Par défaut : TERM, une demande polie de s'arrêter.
@@syntaxe
kill [-signal] PID...
@@base
(rien) ou -15 :: TERM : arrêt propre (le programme peut enregistrer)
-9 :: KILL : arrêt immédiat, sans nettoyage
-1 :: HUP : recharger la configuration (selon le programme)
-l :: liste des signaux
@@exemple
kill 2481 :: arrête proprement le processus 2481
kill -9 2481 :: s'il ne répond pas
@@ex
kill $(pgrep -f script.sh) :: arrête un script par son nom
kill -STOP 2481 :: met en pause
kill -CONT 2481 :: reprend
! Essaie toujours kill avant kill -9.
@@voir
pkill, killall, pgrep, ps

===== kinit
@@cat
20 Samba et Active Directory
@@desc
Kerberos, l'authentification d'Active Directory : kinit demande un « ticket » au contrôleur de domaine avec un compte et son mot de passe. klist affiche les tickets, kdestroy les supprime. Paquet krb5-user.
@@syntaxe
kinit [utilisateur[@ROYAUME]]    ·    klist    ·    kdestroy
@@base
kinit administrator :: obtenir un ticket (demande le mot de passe)
klist :: les tickets obtenus et leur expiration
kdestroy :: supprimer les tickets (« se déconnecter »)
@@exemple
kinit administrator :: Password for administrator@M2I.LAN:
klist :: Default principal: administrator@M2I.LAN
@@ex
kinit alice@M2I.LAN :: royaume précisé, toujours en MAJUSCULES
kpasswd alice :: changer le mot de passe d'alice par Kerberos
grep default_realm /etc/krb5.conf :: le royaume utilisé par défaut
! « Clock skew too great » : plus de 5 minutes d'écart entre ta machine et le DC (voir chronyc).
! « Cannot find KDC for realm » : le DNS ne trouve pas le DC (resolv.conf) ou le royaume est mal écrit.
@@op
-V :: affiche les étapes (pour dépanner)
-l 1h :: durée de vie du ticket
klist -e :: avec les types de chiffrement
@@voir
samba-ad, chronyc, smbclient

===== less
@@cat
02 Lire et éditer
@@desc
Affiche un fichier page par page. Idéal pour les gros fichiers et les journaux.
@@syntaxe
less [options] fichier
@@base
Espace · b :: page suivante · page précédente
/mot :: chercher (n = suivant, N = précédent)
g · G :: début · fin du fichier
q :: quitter
@@exemple
less /var/log/apache2/access.log :: parcourir un gros fichier
journalctl | less :: parcourir la sortie d'une commande
@@ex
less -N /etc/ssh/sshd_config :: avec les numéros de ligne
less +F /var/log/apache2/error.log :: suit le fichier en direct (Ctrl+C puis q)
less -S fichier.csv :: ne coupe pas les longues lignes (flèches gauche/droite)
@@op
-N :: numéros de ligne
-S :: ne replie pas les longues lignes
-i :: recherche sans tenir compte de la casse
+F :: suivre en direct, comme tail -f
@@voir
cat, more, tail

===== ln
@@cat
01 Navigation et fichiers
@@desc
Crée un lien. Symbolique (-s) : un raccourci vers un chemin. Physique (sans -s) : un 2e nom pour les mêmes données (même inode).
@@syntaxe
ln [options] cible nom_du_lien
@@base
-s :: lien symbolique (raccourci)
-f :: remplace le lien s'il existe déjà
-v :: affiche le lien créé
@@exemple
ln -s /var/log/apache2 ~/logs-apache :: raccourci vers les logs d'Apache
ln rapport.txt rapport-dur.txt :: lien physique (même inode)
@@ex
ls -l ~/logs-apache :: un lien symbolique commence par l et montre ->
ln -sf /etc/nginx/sites-available/site /etc/nginx/sites-enabled/site :: activer un site (principe d'a2ensite)
ls -li :: comparer les numéros d'inode (liens physiques = même numéro)
readlink -f ~/logs-apache :: vers quoi pointe vraiment le lien
! Si la cible d'un lien symbolique est supprimée, le lien est cassé (affiché en rouge).
@@op
-r :: crée un lien symbolique relatif
-n :: ne suit pas un lien existant vers un dossier
# Physique : impossible vers un dossier ou une autre partition. Symbolique : possible.
@@voir
ls -li, readlink, stat

===== locate
@@cat
04 Chercher
@@desc
Cherche un fichier par son nom dans une base indexée : très rapide, mais ne connaît que les fichiers présents lors du dernier updatedb (paquet plocate).
@@syntaxe
locate [options] motif
@@base
-i :: sans tenir compte de la casse
-c :: compte les résultats
sudo updatedb :: met la base à jour (automatique chaque jour)
@@exemple
locate sshd_config :: où se trouve ce fichier
sudo updatedb && locate rapport :: après avoir créé un fichier
@@op
-l 10 :: limite à 10 résultats
-b :: cherche seulement dans le nom, pas dans le chemin
@@voir
find, which

===== ls
@@cat
01 Navigation et fichiers
@@desc
Liste le contenu d'un dossier.
@@syntaxe
ls [options] [dossier ou fichier...]
@@base
-l :: format long : droits, propriétaire, groupe, taille, date
-a :: affiche aussi les fichiers cachés (qui commencent par .)
-h :: tailles lisibles (4,0K, 2,3M) avec -l
-t :: trie par date (plus récent en premier)
-R :: affiche aussi le contenu des sous-dossiers
@@exemple
ls -lah :: tout, en détail, tailles lisibles
ls -ld /srv/compta :: les infos du dossier lui-même, pas son contenu
@@ex
ls -lt | head -n 5 :: les 5 fichiers modifiés en dernier
ls -lS :: trié par taille (plus gros en premier)
ls -ltr :: trié par date, le plus récent en bas
ls *.txt :: seulement les fichiers .txt
ls -li :: avec le numéro d'inode (liens physiques)
ls -ln :: UID/GID en chiffres au lieu des noms
@@op
-A :: comme -a, sans . et ..
-d :: le dossier lui-même, pas son contenu
-i :: numéro d'inode
-n :: UID/GID en chiffres
-r :: inverse l'ordre de tri
-S :: trie par taille
-1 :: un nom par ligne (pratique dans un script)
--color=auto :: couleurs (actif par défaut)
# Lecture de -l : type+droits · liens · propriétaire · groupe · taille · date · nom
@@voir
tree, stat, find

===== lsblk
@@cat
13 Disques
@@desc
Les disques et leurs partitions, en arbre : taille, type, point de montage.
@@syntaxe
lsblk [options]
@@base
-f :: système de fichiers, étiquette, UUID, espace libre
@@exemple
lsblk :: sda (1er disque), sdb (2e), et leurs partitions
lsblk -f :: avec le type (ext4, swap…) et l'UUID
@@ex
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS :: colonnes choisies
lsblk -d :: les disques seulement, sans les partitions
# sda = 1er disque · sda1 = sa 1re partition · nvme0n1p1 = 1re partition d'un SSD NVMe
@@voir
blkid, fdisk, df

===== lscpu
@@cat
12 Système et matériel
@@desc
Le processeur. Même fiche : lsusb (USB), lspci (cartes PCI : réseau, graphique…), lsmem, nproc.
@@syntaxe
lscpu    ·    lsusb    ·    lspci [-k]
@@exemple
lscpu | grep -E "Model name|^CPU\(s\)" :: modèle et nombre de processeurs
lspci -k | grep -A 3 -i ethernet :: la carte réseau et son pilote
lsusb :: les périphériques USB
@@ex
nproc :: nombre de cœurs
cat /proc/cpuinfo · cat /proc/meminfo :: infos brutes du noyau
@@voir
free, lsblk, dmesg

===== lvm
@@cat
13 Disques
@@desc
LVM : des volumes logiques qu'on peut agrandir sans arrêter le serveur (paquet lvm2). Ordre : disque physique (PV) → groupe de volumes (VG) → volume logique (LV) → système de fichiers.
@@syntaxe
pvcreate · vgcreate · lvcreate · lvextend
@@base
pvs · vgs · lvs :: afficher les PV, VG et LV
pvcreate /dev/sdc :: préparer un disque pour LVM
vgcreate vg_data /dev/sdc :: créer un groupe avec ce disque
lvcreate -L 10G -n lv_data vg_data :: créer un volume de 10 Go
lvextend -r -L +5G :: agrandir le volume ET le système de fichiers
@@exemple
sudo pvcreate /dev/sdc :: 1. préparer le disque
sudo vgcreate vg_data /dev/sdc :: 2. créer le groupe
sudo lvcreate -L 10G -n lv_data vg_data :: 3. créer le volume
sudo mkfs.ext4 /dev/vg_data/lv_data :: 4. formater
sudo mount /dev/vg_data/lv_data /mnt/data :: 5. monter
@@ex
sudo lvextend -r -L +5G /dev/vg_data/lv_data :: ajouter 5 Go, à chaud
sudo lvextend -r -l +100%FREE /dev/vg_data/lv_data :: utiliser toute la place libre du groupe
sudo vgextend vg_data /dev/sdd :: ajouter un disque au groupe
@@op
vgdisplay · lvdisplay :: détails complets
lvremove /dev/vg_data/lv_data :: supprimer un volume (démonter avant)
@@voir
fdisk, mkfs, mount, df

===== man
@@cat
18 Shell et scripts
@@desc
Le manuel complet d'une commande (q pour quitter, /mot pour chercher). Même fiche : --help, apropos, whatis.
@@syntaxe
man [section] commande
@@base
man ls :: le manuel de ls
ls --help :: l'aide courte
apropos mot · man -k mot :: chercher une commande par mot-clé
whatis ls :: description en une ligne
@@exemple
man 5 sudoers :: section 5 = format des fichiers de config
apropos partition :: quelles commandes parlent de partitions
@@ex
# Sections : 1 commandes · 5 fichiers de config · 8 commandes d'administration
@@voir
history

===== mkdir
@@cat
01 Navigation et fichiers
@@desc
Crée un ou plusieurs dossiers.
@@syntaxe
mkdir [options] dossier...
@@base
-p :: crée les dossiers parents si besoin, pas d'erreur s'il existe déjà
-v :: affiche chaque dossier créé
@@exemple
mkdir projet :: crée le dossier projet
mkdir -p projet/2026/janvier :: crée toute l'arborescence d'un coup
@@ex
mkdir -p /srv/enterprise/{compta,rh,commun} :: 3 dossiers grâce aux accolades
mkdir -m 750 prive :: crée le dossier directement avec les droits 750
mkdir -p ~/bird && cd ~/bird :: crée puis entre dedans
@@op
-m 750 :: droits du dossier à la création
@@voir
rmdir, rm, chmod

===== mkfs
@@cat
13 Disques
@@desc
Formate une partition (crée un système de fichiers). Efface tout son contenu, sans confirmation. mkswap crée un espace d'échange.
@@syntaxe
sudo mkfs.TYPE [options] partition
@@base
mkfs.ext4 :: système de fichiers standard de Linux
-L NOM :: étiquette du volume
@@exemple
sudo mkfs.ext4 -L DATA /dev/sdb1 :: formate sdb1 en ext4, étiquette DATA
@@ex
sudo mkfs.vfat -F 32 -n USB /dev/sdc1 :: FAT32, lisible par Windows (clé USB)
sudo mkfs.xfs /dev/sdb1 :: XFS (Red Hat)
sudo mkswap /dev/sdb2 && sudo swapon /dev/sdb2 :: créer et activer un swap
! Vérifie la partition avec lsblk avant : une erreur de lettre efface le mauvais disque.
@@voir
fdisk, mount, blkid

===== mount
@@cat
13 Disques
@@desc
Monte une partition dans un dossier (jusqu'au prochain redémarrage). umount la démonte. Pour un montage permanent : /etc/fstab.
@@syntaxe
sudo mount [options] partition dossier    ·    sudo umount dossier
@@base
-a :: monte tout ce qui est listé dans /etc/fstab
-t type :: type de système de fichiers
-o options :: ro (lecture seule), rw, remount…
@@exemple
sudo mkdir -p /mnt/data && sudo mount /dev/sdb1 /mnt/data :: monter un disque
sudo umount /mnt/data :: le démonter
sudo mount -a :: tester /etc/fstab (aucune sortie = OK)
@@ex
findmnt /mnt/data :: vérifier un point de montage
sudo mount -o remount,ro / :: repasser la racine en lecture seule
sudo mount -t cifs //srv-fic/partage /mnt/partage -o username=kamel :: monter un partage Windows (paquet cifs-utils)
findmnt --verify :: vérifier la syntaxe de /etc/fstab
! « target is busy » : un terminal ou un programme est encore dans le dossier (cd ailleurs).
@@op
umount -l :: démontage différé (quand le dossier n'est plus utilisé)
findmnt :: tous les montages, en arbre
@@voir
fstab, lsblk, df

===== mv
@@cat
01 Navigation et fichiers
@@desc
Déplace OU renomme un fichier ou un dossier (il n'y a pas de commande « rename » séparée).
@@syntaxe
mv [options] source... destination
@@base
-i :: demande avant d'écraser
-v :: affiche chaque action
@@exemple
mv ancien.txt nouveau.txt :: renomme
mv rapport.txt ~/Documents/ :: déplace
@@ex
mv rapport.txt ~/Documents/rapport-2026.txt :: déplace et renomme en même temps
mv *.jpg ~/Images/ :: déplace tous les .jpg
mv -v projet projet-old :: renomme un dossier (pas besoin de -r)
! mv écrase la destination sans prévenir : utilise -i en cas de doute.
@@op
-u :: déplace seulement si la source est plus récente
--backup :: garde une copie de la destination écrasée
@@voir
cp, rename

===== mysql
@@cat
19 Serveurs (Apache, MySQL, GRUB)
@@desc
Le client MySQL / MariaDB. Une instruction SQL = une ligne qui finit par ; (\c pour annuler une instruction en cours, EXIT; pour quitter).
@@syntaxe
mysql -u utilisateur -p [base]
@@base
sudo mysql :: se connecter en root (Debian)
-u · -p :: utilisateur · demander le mot de passe
mysqldump :: sauvegarder une base dans un fichier .sql
@@exemple
| CREATE DATABASE glpi CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
| CREATE USER 'glpi_admin'@'localhost' IDENTIFIED BY 'MotDePasse';
| GRANT ALL PRIVILEGES ON glpi.* TO 'glpi_admin'@'localhost';
| FLUSH PRIVILEGES;
mysql -u glpi_admin -p glpi :: tester la connexion du nouvel utilisateur
@@ex
| SHOW DATABASES;   USE glpi;   SHOW TABLES;
| SELECT user, host FROM mysql.user;
| SHOW GRANTS FOR 'glpi_admin'@'localhost';
| ALTER USER 'glpi_admin'@'localhost' IDENTIFIED BY 'NouveauMdp';
| DROP USER 'glpi_admin'@'localhost';
sudo mysqldump glpi > glpi-$(date +%F).sql :: sauvegarder la base
sudo mysql glpi < glpi-2026-11-30.sql :: restaurer
sudo mysql_secure_installation :: sécuriser après l'installation
! MySQL 8 : créer l'utilisateur (CREATE USER) avant le GRANT. Pas de IDENTIFIED BY dans GRANT.
@@voir
systemctl, apache

===== nano
@@cat
02 Lire et éditer
@@desc
Éditeur de texte simple dans le terminal. Les raccourcis sont rappelés en bas de l'écran (^ = Ctrl, M- = Alt).
@@syntaxe
nano [options] fichier
@@base
Ctrl+O puis Entrée :: enregistrer
Ctrl+X :: quitter (propose d'enregistrer)
Ctrl+W :: chercher
Ctrl+K · Ctrl+U :: couper la ligne · coller
@@exemple
nano notes.txt :: ouvre (ou crée) notes.txt
sudo nano /etc/hosts :: fichier système : il faut sudo
nano -l /etc/apache2/apache2.conf :: avec les numéros de ligne
@@ex
nano +226 /etc/apache2/apache2.conf :: ouvre directement à la ligne 226
echo "set linenumbers" >> ~/.nanorc :: numéros de ligne à chaque ouverture
@@op
-l :: numéros de ligne
-m :: active la souris
Alt+N :: affiche / masque les numéros de ligne
Ctrl+_ :: aller à une ligne
Ctrl+\ :: chercher et remplacer
Alt+U · Alt+E :: annuler · rétablir
Alt+A :: commencer une sélection (puis Ctrl+K pour couper)
Ctrl+C :: position du curseur (ligne, colonne)
@@voir
cat, less, sed

===== net
@@cat
20 Samba et Active Directory
@@desc
Outil Samba pour un serveur MEMBRE du domaine (serveur de fichiers…) : joindre le domaine, tester la jonction, voir les infos du domaine. Sur le DC lui-même, on utilise samba-tool.
@@syntaxe
sudo net ads <action> [-U utilisateur]
@@base
ads join -U administrator :: joindre la machine au domaine
ads testjoin :: la jonction est-elle valide ?
ads info :: infos sur le domaine et le DC utilisé
ads leave -U administrator :: quitter le domaine
@@exemple
sudo net ads join -U administrator :: Joined 'SRV-FIC' to dns domain 'm2i.lan'
sudo net ads testjoin :: Join is OK
@@ex
sudo net ads dns register -U administrator :: inscrire l'IP du serveur dans le DNS du domaine
sudo net ads keytab create -U administrator :: créer le fichier keytab Kerberos de la machine
! Avant de joindre : smb.conf avec « security = ADS », DNS vers le DC, heure synchronisée.
@@voir
realm, wbinfo, samba-ad

===== nice
@@cat
10 Processus
@@desc
Lance une commande avec une priorité différente. renice change la priorité d'un processus déjà lancé. De -20 (prioritaire) à 19 (discret).
@@syntaxe
nice -n VALEUR commande    ·    sudo renice -n VALEUR -p PID
@@exemple
nice -n 19 tar -czf grosse.tar.gz /srv :: tâche lourde qui ne gêne pas les autres
sudo renice -n 10 -p 3051 :: rendre un processus moins prioritaire
@@voir
top, ps

===== nmcli
@@cat
14 Réseau
@@desc
NetworkManager en ligne de commande (Debian avec bureau). Une connexion = un profil de réglages appliqué à une carte. nmtui fait pareil avec des menus.
@@syntaxe
nmcli [objet] [action]
@@base
device status :: les cartes et leur état
con show :: les profils (pour connaître le nom exact)
con mod NOM … :: modifier un profil
con up NOM · con down NOM :: appliquer · couper
@@exemple
nmcli con show :: nom du profil, par ex. « Connexion filaire 1 »
sudo nmcli con mod "Connexion filaire 1" ipv4.method manual ipv4.addresses 192.168.1.130/24 ipv4.gateway 192.168.1.254 ipv4.dns 192.168.1.254 :: IP fixe
sudo nmcli con up "Connexion filaire 1" :: appliquer
@@ex
sudo nmcli con mod "Connexion filaire 1" ipv4.method auto ipv4.addresses "" ipv4.gateway "" ipv4.dns "" :: revenir en DHCP
nmcli con show "Connexion filaire 1" | grep ipv4 :: les réglages IPv4 du profil
sudo nmtui :: la même chose avec des menus (pratique en SSH)
nmcli dev wifi list :: les réseaux Wi-Fi visibles
sudo nmcli dev wifi connect "MonWifi" password "motdepasse" :: se connecter en Wi-Fi
! En SSH, changer l'IP coupe ta session : fais-le depuis la console de la VM.
@@op
general status :: état global de NetworkManager
con add type ethernet ifname ens33 con-name Bureau :: créer un nouveau profil
con delete NOM :: supprimer un profil
radio wifi off :: couper le Wi-Fi
# Profils enregistrés dans /etc/NetworkManager/system-connections/
@@voir
ip, interfaces, hosts

===== nohup
@@cat
10 Processus
@@desc
Lance une commande qui continue même après la déconnexion (SSH coupé, terminal fermé).
@@syntaxe
nohup commande &
@@exemple
nohup ./sauvegarde.sh & :: la sortie va dans nohup.out
nohup ./script.sh > script.log 2>&1 & :: la sortie dans un fichier choisi
@@voir
jobs, screen, tmux

===== passwd
@@cat
07 Utilisateurs et groupes
@@desc
Change un mot de passe. Rien ne s'affiche pendant la saisie : c'est normal.
@@syntaxe
passwd [options] [utilisateur]
@@base
(rien) :: change ton propre mot de passe
utilisateur :: change celui d'un autre (avec sudo)
-l · -u :: verrouille · déverrouille le mot de passe
-S :: état du compte
@@exemple
passwd :: changer ton mot de passe
sudo passwd alice :: réinitialiser celui d'alice
@@ex
sudo passwd root :: donner un mot de passe à root
sudo passwd -e alice :: alice devra le changer à la prochaine connexion
sudo passwd -S alice :: P = mot de passe actif, L = verrouillé
@@op
-e :: expire le mot de passe tout de suite
-d :: supprime le mot de passe (déconseillé)
@@voir
chage, usermod -L

===== ping
@@cat
14 Réseau
@@desc
Teste si une machine répond (paquets ICMP). Sous Linux, ne s'arrête pas tout seul : Ctrl+C ou -c.
@@syntaxe
ping [options] machine
@@base
-c 4 :: envoie 4 paquets puis s'arrête
-4 · -6 :: forcer IPv4 · IPv6
@@exemple
ping -c 3 192.168.1.254 :: tester la passerelle
ping -c 3 8.8.8.8 :: tester internet (sans DNS)
ping -c 3 debian.org :: tester internet ET le DNS
@@ex
ping -c 100 -i 0.2 192.168.1.254 :: 100 paquets rapides, pour voir les pertes
! Un ping qui échoue ne prouve pas que la machine est éteinte : beaucoup de serveurs ignorent les pings.
@@op
-i 0.5 :: intervalle entre les paquets
-W 2 :: attendre 2 s maximum par réponse
-I ens33 :: sortir par cette carte
-s 1400 :: taille des paquets
@@voir
traceroute, ip route, dig

===== pkill
@@cat
10 Processus
@@desc
Arrête des processus par nom ou par utilisateur. pgrep (même fiche) trouve leurs PID sans les arrêter. killall arrête par nom exact.
@@syntaxe
pkill [options] motif    ·    pgrep [options] motif    ·    killall nom
@@base
-u alice :: tous les processus d'alice
-f :: cherche dans la ligne de commande complète
-KILL :: de force (comme kill -9)
-t pts/1 :: ceux d'un terminal
@@exemple
pgrep -a sshd :: les PID de sshd, avec leur commande
sudo pkill -KILL -u david :: déconnecte david de force
@@ex
pkill -f sauvegarde.sh :: arrête un script précis
sudo pkill -KILL -t pts/1 :: coupe une seule session (vue avec w)
killall firefox-esr :: arrête tous les Firefox
pgrep -u alice -l :: les processus d'alice
sudo loginctl terminate-user alice :: déconnexion propre avec systemd
@@op
-x :: nom exact seulement
-l (pgrep) :: affiche le nom avec le PID
-a (pgrep) :: affiche la ligne de commande complète
@@voir
kill, ps, who

===== ps
@@cat
10 Processus
@@desc
Liste les processus (programmes en cours) avec leur PID, leur propriétaire et leur consommation.
@@syntaxe
ps [options]
@@base
aux :: tous les processus, avec utilisateur, %CPU, %RAM et commande
-ef :: tous les processus, avec le PID du parent (PPID)
-u alice :: ceux d'un utilisateur
@@exemple
ps aux | grep apache2 :: les processus d'Apache
ps -ef --forest :: en arbre : qui a lancé qui
@@ex
ps aux --sort=-%mem | head -n 6 :: les 5 processus qui consomment le plus de RAM
ps aux --sort=-%cpu | head -n 6 :: les 5 qui consomment le plus de CPU
ps -o pid,user,%cpu,%mem,cmd -p 1234 :: infos choisies sur le PID 1234
# Colonne STAT : R en cours · S en attente · D attente disque · Z zombie · T arrêté
@@op
--sort=-%mem :: trier (le - = ordre décroissant)
-o colonnes :: choisir les colonnes affichées
-p PID :: un processus précis
--forest :: affichage en arbre
@@voir
top, pgrep, kill, pstree

===== pstree
@@cat
10 Processus
@@desc
Les processus en arbre. systemd (PID 1) est la racine de tout.
@@syntaxe
pstree [options]
@@base
-p :: avec les PID
-u :: avec les changements d'utilisateur
@@exemple
pstree -p | head -n 20 :: le début de l'arbre
pstree -p alice :: les processus d'alice
@@voir
ps -ef --forest

===== pwd
@@cat
01 Navigation et fichiers
@@desc
Affiche le dossier courant (chemin absolu).
@@syntaxe
pwd
@@base
-P :: chemin réel, en suivant les liens symboliques
@@exemple
pwd :: affiche par exemple /home/kamel
@@voir
cd, ls

===== realm
@@cat
20 Samba et Active Directory
@@desc
Joint une machine Linux (poste ou serveur) à un domaine Active Directory, avec SSSD pour les connexions des comptes du domaine. La méthode la plus simple pour un poste client. Paquets : realmd, sssd, sssd-tools, adcli, libnss-sss, libpam-sss.
@@syntaxe
sudo realm <action> [domaine]
@@base
discover m2i.lan :: le domaine est-il trouvé ? (type, paquets requis)
join -U administrator m2i.lan :: joindre le domaine
list :: le domaine joint et ses réglages
leave m2i.lan :: quitter le domaine
@@exemple
realm discover m2i.lan :: m2i.lan  type: kerberos  realm-name: M2I.LAN …
sudo realm join -U administrator m2i.lan :: demande le mot de passe, ne dit rien si ça marche
id alice@m2i.lan :: Linux voit-il le compte du domaine ?
@@ex
sudo pam-auth-update --enable mkhomedir :: créer le dossier personnel à la 1re connexion d'un compte du domaine
sudo realm deny --all && sudo realm permit -g informatique :: seul le groupe informatique peut se connecter
sudo nano /etc/sssd/sssd.conf :: use_fully_qualified_names = False → se connecter avec « alice » au lieu de « alice@m2i.lan »
echo "ad_gpo_access_control = permissive" | sudo tee -a /etc/sssd/sssd.conf :: « su: Erreur système » malgré le bon mot de passe : SSSD bloque sur les GPO (fréquent avec un DC Samba)
sudo sss_cache -E :: vider le cache de SSSD après un changement
sudo systemctl restart sssd :: appliquer
! Le DNS du poste doit pointer vers le DC, et l'heure doit être synchronisée.
@@voir
net, kinit, chronyc, getent

===== realpath
@@cat
01 Navigation et fichiers
@@desc
Transforme un chemin relatif en chemin absolu (et résout les liens symboliques).
@@syntaxe
realpath chemin
@@exemple
realpath docs/rapport.txt :: /home/kamel/projet/docs/rapport.txt
@@voir
pwd, readlink

===== redirections
@@cat
18 Shell et scripts
@@desc
Les symboles qui relient les commandes et les fichiers.
@@base
> :: écrit dans un fichier en REMPLAÇANT son contenu
>> :: AJOUTE à la fin du fichier
2> · 2>/dev/null :: envoie les erreurs dans un fichier · les fait disparaître
&> · > f 2>&1 :: sortie ET erreurs dans le même fichier
| :: envoie la sortie à la commande suivante
&& · || :: lance la suivante si succès · si échec
; :: enchaîne quoi qu'il arrive
$( ) :: insère le résultat d'une commande
< :: donne un fichier en entrée
@@exemple
ls -l > liste.txt :: crée ou remplace liste.txt
echo "ligne" >> journal.txt :: ajoute une ligne
find / -name "*.conf" 2>/dev/null :: sans les messages d'erreur
history | grep apt | tail -n 3 :: enchaîner des filtres
mkdir -p ~/test && cd ~/test :: cd seulement si mkdir a réussi
@@ex
ping -c1 8.8.8.8 > /dev/null && echo OK || echo "Pas d'internet" :: test en une ligne
tar -czf sauv-$(date +%F).tar.gz dossier/ :: nom daté
mysql -u root -p base < sauvegarde.sql :: fichier en entrée
./script.sh > script.log 2>&1 :: tout garder dans un journal
# Jokers : * n'importe quoi · ? un caractère · {a,b} liste · {1..5} suite
! * ne prend pas les fichiers cachés (qui commencent par un point).
@@voir
tee, xargs, bash

===== rm
@@cat
01 Navigation et fichiers
@@desc
Supprime des fichiers (et des dossiers avec -r). Il n'y a pas de corbeille : c'est définitif.
@@syntaxe
rm [options] fichier...
@@base
-r :: supprime un dossier et tout son contenu
-i :: demande confirmation pour chaque fichier
-f :: force, sans rien demander
-v :: affiche ce qui est supprimé
@@exemple
rm -v vieux.txt :: supprime un fichier
rm -r ancien_projet/ :: supprime un dossier entier
@@ex
rm -i *.log :: demande avant chaque .log
rm -- -fichier-bizarre :: supprime un fichier dont le nom commence par -
rm -rf * .* :: vide le dossier courant, fichiers cachés compris (rm refuse . et ..)
! Avant un rm -r : pwd puis ls pour vérifier où tu es. Une faute de chemin efface tout.
! Une variable vide dans un script (rm -rf $DOSSIER/*) peut devenir rm -rf /* !
@@op
-I :: une seule confirmation pour plus de 3 fichiers (plus sûr que -i)
-d :: supprime un dossier vide
--preserve-root :: refuse rm -rf / (actif par défaut)
@@voir
rmdir, find -delete, shred

===== rmdir
@@cat
01 Navigation et fichiers
@@desc
Supprime un dossier VIDE uniquement. C'est une sécurité : il refuse si le dossier contient quelque chose.
@@syntaxe
rmdir [options] dossier...
@@base
-v :: affiche ce qui est supprimé
-p :: supprime aussi les dossiers parents s'ils deviennent vides
@@exemple
rmdir -v ancien :: supprime le dossier vide ancien
@@ex
rmdir -p a/b/c :: supprime c, puis b, puis a s'ils sont vides
! « Le dossier n'est pas vide » : il contient peut-être des fichiers cachés (ls -a). Utilise rm -r.
@@voir
rm, mkdir

===== rsync
@@cat
15 SSH et transferts
@@desc
Synchronise des dossiers : ne copie que ce qui a changé. Idéal pour les sauvegardes, en local ou par SSH.
@@syntaxe
rsync [options] source/ destination/
@@base
-a :: mode archive (droits, dates, liens, récursif)
-v · -h :: affiche les fichiers · tailles lisibles
-z :: compresse pendant le transfert (réseau)
--delete :: supprime ce qui n'existe plus à la source (miroir)
-n :: simulation, ne change rien
@@exemple
rsync -avh projet/ /sauvegarde/projet/ :: sauvegarde locale
rsync -avz projet/ kamel@192.168.1.140:/sauvegardes/projet/ :: vers un autre serveur
@@ex
rsync -avhn --delete src/ dst/ :: simuler un miroir avant de le faire
rsync -avz --progress gros.iso kamel@srv:/tmp/ :: avec barre de progression
rsync -avz -e "ssh -p 2222" src/ kamel@srv:/dst/ :: SSH sur un autre port
rsync -av --exclude="*.log" site/ /sauv/site/ :: sans les logs
! Le / final compte : src/ copie le CONTENU de src, src copie le DOSSIER src.
@@op
--progress :: barre de progression
--exclude="motif" :: exclure
-e "ssh -p 2222" :: options SSH
--bwlimit=5000 :: limiter le débit (Ko/s)
@@voir
scp, cp -a, crontab

===== samba-ad
@@cat
20 Samba et Active Directory
@@desc
Samba en contrôleur de domaine Active Directory (AD DC) : il remplace un Windows Server pour l'annuaire, l'authentification Kerberos et le DNS du domaine. Les postes Windows le rejoignent comme un vrai domaine, et les outils RSAT de Windows peuvent l'administrer.
@@syntaxe
Paquets : samba-ad-dc krb5-user bind9-dnsutils smbclient    ·    Service : samba-ad-dc
@@base
samba-ad-dc :: le SEUL service d'un DC (pas smbd, nmbd ni winbind)
/etc/samba/smb.conf :: la configuration, écrite par le provision
/var/lib/samba/private/krb5.conf :: la config Kerberos générée, à copier dans /etc/krb5.conf
/etc/resolv.conf :: le DC utilise son propre DNS (nameserver = sa propre IP)
/etc/hosts :: le nom complet du DC pointe vers sa vraie IP, pas 127.0.1.1
sysvol · netlogon :: les deux partages obligatoires d'un DC (GPO, scripts)
@@exemple
sudo systemctl disable --now smbd nmbd winbind :: arrêter les services d'un serveur de fichiers classique
sudo systemctl unmask samba-ad-dc && sudo systemctl enable samba-ad-dc :: activer le service du DC au démarrage
sudo mv /etc/samba/smb.conf /etc/samba/smb.conf.orig :: mettre de côté le smb.conf par défaut (le provision refuse s'il existe)
sudo cp /var/lib/samba/private/krb5.conf /etc/krb5.conf :: installer la config Kerberos du domaine
! Ne démarre samba-ad-dc qu'une fois le domaine créé (provision) : avant, il n'a pas de base.
@@ex
smbd -b | grep -E "LOCKDIR|STATEDIR|CACHEDIR|PRIVATE_DIR" :: les dossiers des bases Samba : à vider (*.tdb, *.ldb) avant de refaire un provision raté
# Vérifications, une fois le domaine créé et le service démarré :
hostname -f :: affiche le nom complet (dc1.m2i.lan)
smbclient -L localhost -N :: liste netlogon et sysvol
host -t SRV _ldap._tcp.m2i.lan. :: le DNS du domaine répond (enregistrement SRV)
host -t SRV _kerberos._udp.m2i.lan. :: même chose pour Kerberos
host -t A dc1.m2i.lan. :: renvoie la vraie IP du DC
kinit administrator && klist :: Kerberos fonctionne : un ticket est obtenu
sudo journalctl -u samba-ad-dc -f :: les messages du service en direct
@@op
53 :: DNS (TCP et UDP)
88 · 464 :: Kerberos · changement de mot de passe Kerberos
123 :: NTP (heure)
135 · 49152-65535 :: RPC : point d'entrée · ports dynamiques
389 · 636 :: LDAP · LDAPS
445 :: SMB (partages sysvol et netlogon)
3268 · 3269 :: catalogue global
# Avec ufw : autorise ces ports depuis le réseau local seulement
! Nom de domaine : évite .local (conflit avec mDNS). En labo, .lan ; en entreprise, un sous-domaine d'un domaine à toi (ad.exemple.fr).
@@voir
samba-tool, kinit, smbclient, wbinfo, testparm, chronyc

===== samba-tool
@@cat
20 Samba et Active Directory
@@desc
L'outil d'administration d'un contrôleur de domaine Samba (AD DC) : créer le domaine, les utilisateurs, les groupes, les OU, le DNS… L'équivalent en ligne de commande de « Utilisateurs et ordinateurs Active Directory ». Se lance avec sudo, sur le DC.
@@syntaxe
sudo samba-tool <objet> <action> [arguments] [options]
@@base
domain provision :: créer le domaine (une seule fois, au début)
user add alice :: créer un utilisateur (demande le mot de passe)
user list · group list :: lister les utilisateurs · les groupes
group addmembers G alice,bob :: ajouter des membres à un groupe
domain level show :: niveau fonctionnel : le domaine existe-t-il ?
@@exemple
sudo samba-tool domain provision --use-rfc2307 --interactive :: créer le domaine en répondant aux questions
sudo samba-tool user add alice :: créer alice
sudo samba-tool group addmembers "Domain Admins" kamel :: rendre kamel administrateur du domaine
@@ex
| sudo samba-tool domain provision --server-role=dc --use-rfc2307 \
|     --dns-backend=SAMBA_INTERNAL --realm=M2I.LAN --domain=M2I --adminpass='MotDePasse'
# Même chose sans questions : realm = domaine DNS en MAJUSCULES, domain = nom NetBIOS court (15 caractères max)
sudo samba-tool user add alice --given-name=Alice --surname=Martin --must-change-at-next-login :: utilisateur complet, mot de passe à changer à la 1re connexion
sudo samba-tool ou add "OU=Lyon" :: créer une OU (la partie DC=… du domaine est ajoutée toute seule)
sudo samba-tool user add bob --userou="OU=Lyon" :: créer bob directement dans l'OU Lyon
sudo samba-tool user setpassword alice :: changer le mot de passe d'alice
sudo samba-tool user disable alice :: désactiver le compte (enable pour le réactiver)
sudo samba-tool user setexpiry administrator --noexpiry :: le mot de passe n'expire plus (par défaut : 42 jours)
sudo samba-tool user show alice :: tous les attributs d'alice
sudo samba-tool group add Compta :: créer un groupe
sudo samba-tool group listmembers "Domain Admins" :: les membres d'un groupe
sudo samba-tool computer list :: les ordinateurs joints au domaine
sudo samba-tool domain passwordsettings show :: la politique de mots de passe
sudo samba-tool domain passwordsettings set --min-pwd-length=12 :: longueur minimale : 12
sudo samba-tool dns zonecreate 127.0.0.1 1.168.192.in-addr.arpa -U Administrator :: créer la zone inverse
sudo samba-tool dns add 127.0.0.1 m2i.lan pc1 A 192.168.1.50 -U Administrator :: ajouter un enregistrement A
sudo samba-tool fsmo show :: qui détient les rôles FSMO
! Mot de passe admin trop simple = provision en échec : 7 caractères minimum, avec 3 types parmi majuscules, minuscules, chiffres, symboles.
@@op
user enable · disable · delete :: réactiver · désactiver · supprimer un compte
group removemembers G bob :: retirer un membre d'un groupe
ou list :: lister les OU
ou listobjects "OU=Lyon" :: le contenu d'une OU
ou delete "OU=Lyon" :: supprimer une OU (--force-subtree-delete si elle n'est pas vide)
domain info 127.0.0.1 :: infos sur le domaine : forêt, DC, site
dns zonelist 127.0.0.1 -U Administrator :: les zones DNS
dns query 127.0.0.1 m2i.lan @ ALL -U Administrator :: tous les enregistrements de la zone
dns delete … :: même syntaxe que dns add
dns add … PTR pc1.m2i.lan :: enregistrement inverse, dans la zone in-addr.arpa
gpo listall :: les GPO du domaine
dbcheck :: vérifier la base AD (--fix pour réparer)
drs showrepl :: état de la réplication entre DC
domain backup online --targetdir=/sauv --server=dc1 -U Administrator :: sauvegarder le domaine
-U Administrator :: s'authentifier (commandes DNS ou à distance)
-H ldap://dc1 :: agir sur un autre contrôleur de domaine
# Aide intégrée à chaque niveau : samba-tool user --help, samba-tool dns add --help
@@voir
samba-ad, kinit, smbclient, wbinfo, testparm

===== scp
@@cat
15 SSH et transferts
@@desc
Copie des fichiers par SSH, d'une machine à l'autre.
@@syntaxe
scp [options] source destination    (machine distante = utilisateur@machine:chemin)
@@base
-r :: copier un dossier
-P 2222 :: port (P majuscule)
-p :: garder les dates et droits
@@exemple
scp rapport.txt kamel@192.168.1.130:/tmp/ :: envoyer un fichier
scp kamel@192.168.1.130:/var/log/syslog . :: récupérer un fichier ici
@@ex
scp -r projet/ kamel@srv:~/ :: envoyer un dossier
scp install.sh kamel@192.168.1.130:~ :: depuis Windows (PowerShell), même syntaxe
@@voir
rsync, ssh

===== sed
@@cat
03 Filtrer et transformer le texte
@@desc
Éditeur de flux : remplace, supprime ou affiche des lignes, sans ouvrir d'éditeur.
@@syntaxe
sed [options] 'commande' fichier
@@base
s/ancien/nouveau/ :: remplace la 1re occurrence de chaque ligne
s/ancien/nouveau/g :: remplace toutes les occurrences
-i :: modifie le fichier directement
-i.bak :: modifie le fichier et garde une sauvegarde .bak
-n 'Np' :: affiche seulement la ligne N
@@exemple
sed 's/http/https/g' liens.txt :: affiche le résultat, sans modifier le fichier
sudo sed -i.bak 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=10/' /etc/default/grub :: modifie la ligne et garde grub.bak
@@ex
sed -n '5,10p' fichier :: affiche les lignes 5 à 10
sed '/^#/d' fichier.conf :: supprime les commentaires
sed '/^$/d' fichier :: supprime les lignes vides
sed '226d' -i apache2.conf :: supprime la ligne 226
sed 's/ancien/nouveau/gi' fichier :: remplacement sans tenir compte de la casse
sed 's#/var/www#/srv/www#g' site.conf :: autre séparateur, pratique avec des chemins
! sed -i modifie le fichier sans confirmation : préfère -i.bak, ou teste d'abord sans -i.
@@op
-E :: expressions régulières étendues
Nd :: supprime la ligne N
/motif/d :: supprime les lignes qui contiennent le motif
Na texte :: ajoute une ligne après la ligne N
Ni texte :: insère une ligne avant la ligne N
@@voir
grep, awk, tr

===== setfacl
@@cat
08 Droits
@@desc
Les ACL : des droits pour plusieurs utilisateurs ou groupes sur le même fichier, comme les droits NTFS (paquet acl). getfacl les affiche. Un + apparaît à la fin des droits dans ls -l.
@@syntaxe
sudo setfacl [options] RÈGLE fichier    ·    getfacl fichier
@@base
-m g:rh:rx :: ajoute ou modifie une règle (g = groupe, u = utilisateur)
-x g:rh :: retire une règle
-d -m g:rh:rx :: règle par défaut, héritée par les nouveaux fichiers
-R :: récursif
-b :: supprime toutes les ACL
@@exemple
sudo setfacl -m g:rh:rx /srv/compta :: rh peut lire le dossier de compta
getfacl /srv/compta :: voir toutes les règles
@@ex
sudo setfacl -R -m u:alice:rwx /srv/projet :: alice a tous les droits sur le projet
sudo setfacl -d -m g:compta:rwx /srv/projet :: idem pour les futurs fichiers
sudo setfacl -x u:alice /srv/projet :: retire la règle d'alice
@@op
-k :: supprime seulement les règles par défaut
--set :: remplace toutes les règles
# La ligne « mask:: » de getfacl limite les droits maximum de toutes les règles
@@voir
chmod, getfacl

===== shutdown
@@cat
12 Système et matériel
@@desc
Éteint ou redémarre la machine, tout de suite ou à une heure donnée (les utilisateurs connectés sont prévenus). Même fiche : reboot, poweroff.
@@syntaxe
sudo shutdown [options] [heure]
@@base
-r now :: redémarrer maintenant
-h now :: éteindre maintenant
+10 :: dans 10 minutes
22:00 :: à 22 h
-c :: annuler l'arrêt prévu
@@exemple
sudo reboot :: redémarrer
sudo poweroff :: éteindre
sudo shutdown -r +10 "Maintenance" :: redémarrage dans 10 min, avec un message
@@ex
! Sur un serveur distant, poweroff coupe ta connexion : personne ne pourra le rallumer (sauf iDRAC/iLO).
@@voir
systemctl reboot, who

===== smbclient
@@cat
20 Samba et Active Directory
@@desc
Client SMB en ligne de commande, comme l'explorateur de partages de Windows : lister les partages d'un serveur, s'y connecter, envoyer ou récupérer des fichiers. Paquet smbclient.
@@syntaxe
smbclient -L serveur [options]    ·    smbclient //serveur/partage [options]
@@base
-L serveur :: lister les partages
-N :: sans mot de passe (anonyme)
-U utilisateur :: se connecter avec ce compte
-c "commande" :: lancer une commande puis quitter
@@exemple
smbclient -L localhost -N :: les partages du serveur (sur un DC : netlogon et sysvol)
smbclient //localhost/netlogon -U Administrator -c 'ls' :: tester une connexion authentifiée
smbclient //srv-fic/compta -U alice :: ouvrir un partage (invite smb: \>)
@@ex
# Dans l'invite smb: \>   ls · cd dossier · get fichier · put fichier · mget *.pdf · exit
smbclient //srv-fic/compta -U 'M2I\alice' :: avec un compte du domaine (NOMNETBIOS\utilisateur)
smbclient //dc1/sysvol --use-kerberos=required -c 'ls' :: avec le ticket Kerberos (après kinit)
@@op
-m SMB3 :: version maximale du protocole
-W DOMAINE :: domaine ou groupe de travail
--use-kerberos=required :: s'authentifier avec le ticket Kerberos
@@voir
samba-ad, kinit, mount

===== sort
@@cat
03 Filtrer et transformer le texte
@@desc
Trie les lignes.
@@syntaxe
sort [options] fichier
@@base
-n :: tri numérique (2 avant 10)
-r :: ordre inverse
-h :: tailles humaines (2K < 5M < 1G)
-u :: supprime les doublons
-k2 :: trie sur la 2e colonne
@@exemple
sort noms.txt :: ordre alphabétique
sudo du -sh /var/* | sort -h :: les dossiers du plus petit au plus gros
@@ex
sort -t: -k3 -n /etc/passwd :: trie les comptes par UID
sort -rn fichier :: les plus grands nombres en premier
sort ips.txt | uniq -c | sort -rn :: compter les doublons, les plus fréquents en premier
@@op
-t: :: séparateur de colonnes
-f :: ignore la casse
-o fichier :: écrit le résultat dans un fichier
@@voir
uniq, cut, awk

===== ss
@@cat
14 Réseau
@@desc
Les ports ouverts et les connexions en cours. Remplace netstat.
@@syntaxe
ss [options]
@@base
-t · -u :: TCP · UDP
-l :: seulement les ports en écoute
-p :: avec le programme (sudo)
-n :: numéros de port au lieu des noms
@@exemple
sudo ss -tulpn :: tous les ports en écoute et quel programme les ouvre
sudo ss -tulpn | grep :80 :: qui écoute sur le port 80
@@ex
ss -tn state established :: les connexions TCP établies
ss -s :: résumé statistique
ss -tn dst 192.168.1.1 :: les connexions vers une adresse
# 0.0.0.0:22 = écoute sur toutes les cartes · 127.0.0.1:3306 = seulement en local
@@op
-a :: toutes les sockets (écoute + connexions)
-4 · -6 :: IPv4 · IPv6
@@voir
ufw, lsof, curl

===== ssh
@@cat
15 SSH et transferts
@@desc
Connexion sécurisée à distance. Le serveur (paquet openssh-server) s'appelle ssh sous Debian.
@@syntaxe
ssh [options] utilisateur@machine [commande]
@@base
-p 2222 :: port non standard
-i clé :: utiliser une clé précise
-v :: détails de la connexion (pour dépanner)
@@exemple
ssh kamel@192.168.1.130 :: se connecter
ssh -p 2220 bandit0@bandit.labs.overthewire.org :: port spécial
@@ex
ssh kamel@srv "df -h" :: lancer une seule commande à distance
ssh -L 8080:localhost:80 kamel@srv :: tunnel : http://localhost:8080 ouvre le site du serveur
ssh -J kamel@rebond kamel@srv-interne :: passer par une machine de rebond
# Raccourci dans ~/.ssh/config :
| Host glpi
|     HostName 192.168.1.130
|     User kamel
|     Port 22
ssh glpi :: utilise le raccourci
! « REMOTE HOST IDENTIFICATION HAS CHANGED » : la clé du serveur a changé. Si c'est normal (serveur réinstallé) : ssh-keygen -R IP
@@op
-L · -R :: tunnel local · distant
-J :: machine de rebond
-o StrictHostKeyChecking=no :: ne pas demander de confirmer l'empreinte (labo seulement)
~. :: (taper Entrée puis ~.) couper une session bloquée
@@voir
ssh-keygen, scp, rsync, sshd

===== ssh-keygen
@@cat
15 SSH et transferts
@@desc
Crée une paire de clés SSH pour se connecter sans mot de passe. La clé privée reste sur ton PC, la clé publique va sur le serveur. ssh-copy-id l'envoie.
@@syntaxe
ssh-keygen -t ed25519    ·    ssh-copy-id utilisateur@machine
@@base
-t ed25519 :: type de clé recommandé
-C "commentaire" :: pour reconnaître la clé
-f fichier :: nom du fichier de clé
-R machine :: supprime une ancienne empreinte de known_hosts
@@exemple
ssh-keygen -t ed25519 -C "kamel@pc" :: créer la paire (Entrée pour les valeurs par défaut)
ssh-copy-id kamel@192.168.1.130 :: envoyer la clé publique au serveur
ssh kamel@192.168.1.130 :: plus de mot de passe demandé
@@ex
ssh-copy-id -p 2222 -i ~/.ssh/id_ed25519.pub kamel@srv :: port et clé précis
ssh-keygen -R 192.168.1.130 :: oublier l'empreinte d'un serveur réinstallé
# Sous Windows (pas de ssh-copy-id) :
| type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh kamel@srv "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys"
# Fichiers : ~/.ssh/id_ed25519 (privée, droits 600) · id_ed25519.pub (publique) · authorized_keys (côté serveur)
@@voir
ssh, sshd

===== sshd
@@cat
15 SSH et transferts
@@desc
Le serveur SSH : configuration dans /etc/ssh/sshd_config (ou un fichier dans /etc/ssh/sshd_config.d/). Le service s'appelle ssh.
@@syntaxe
sudo nano /etc/ssh/sshd_config
@@base
PermitRootLogin no :: interdire la connexion directe en root
PasswordAuthentication no :: clés seulement (tester la clé AVANT !)
Port 2222 :: changer de port
AllowUsers kamel alice :: seulement ces utilisateurs
@@exemple
sudo apt install openssh-server :: installer le serveur
sudo sshd -t :: vérifier la syntaxe (rien = OK)
sudo systemctl restart ssh :: appliquer
@@ex
sudo nano /etc/ssh/sshd_config.d/99-securite.conf :: méthode propre : un fichier à part
systemctl status ssh :: vérifier que le service tourne
sudo journalctl -u ssh -f :: voir les connexions en direct
! Garde ta session SSH ouverte pendant que tu testes une nouvelle connexion dans un autre terminal.
@@voir
ssh, ufw, ssh-keygen

===== stat
@@cat
01 Navigation et fichiers
@@desc
Tous les détails d'un fichier : taille, inode, droits (en chiffres et en lettres), propriétaire, dates.
@@syntaxe
stat [options] fichier
@@base
-c FORMAT :: affiche seulement ce que tu demandes
@@exemple
stat bilan.txt :: toutes les infos
stat -c '%a %U %G %n' bilan.txt :: droits en chiffres, propriétaire, groupe, nom
@@op
%a · %A :: droits en chiffres · en lettres
%U · %G :: propriétaire · groupe
%s :: taille en octets
%y :: date de dernière modification
%i :: numéro d'inode
@@voir
ls -l, chmod

===== su
@@cat
09 root et sudo
@@desc
Change d'utilisateur. su - ouvre une vraie session (environnement et PATH complets). Avec sudo devant, pas besoin du mot de passe de l'autre utilisateur.
@@syntaxe
su [-] [utilisateur]
@@base
su - :: devenir root (mot de passe de root)
su - alice :: devenir alice
-c "commande" :: lancer une seule commande
exit :: revenir à ton utilisateur (ou Ctrl+D)
@@exemple
sudo su - alice :: devenir alice sans son mot de passe
su - alice -c "touch /srv/commun/test.txt" :: une commande en tant qu'alice
@@ex
! su SANS tiret garde ton PATH : les commandes d'admin (usermod…) deviennent « introuvables ».
! su - t'emmène dans le dossier personnel de l'utilisateur : utilise des chemins absolus.
@@op
-s /bin/bash :: utiliser ce shell
@@voir
sudo, exit

===== sudo
@@cat
09 root et sudo
@@desc
Lance une commande avec les droits root, avec TON mot de passe. Les autorisations sont dans /etc/sudoers (et /etc/sudoers.d/). Chaque utilisation est journalisée.
@@syntaxe
sudo [options] commande
@@base
-i :: ouvre un shell root complet (comme su -)
-s :: ouvre un shell root en gardant ton dossier courant
-u alice :: lance la commande en tant qu'alice
-l :: ce que tu as le droit de faire
@@exemple
sudo apt update :: commande d'administration
sudo !! :: relance la dernière commande avec sudo
@@ex
sudo -u www-data php /var/www/glpi/bin/console :: en tant qu'utilisateur du serveur web
sudo -k :: oublie le mot de passe mémorisé (le redemande la prochaine fois)
sudo journalctl | grep sudo :: qui a utilisé sudo, et pour quoi
echo "texte" | sudo tee -a /etc/fichier :: écrire dans un fichier protégé
! « sudo cd » ne marche pas : cd est une commande interne du shell. Utilise sudo -i.
@@op
-e fichier :: modifie un fichier en root avec ton éditeur (sudoedit)
-k :: oublie le mot de passe mémorisé
-E :: garde tes variables d'environnement
@@voir
su, visudo, usermod -aG sudo

===== systemctl
@@cat
11 Services et journaux
@@desc
Pilote systemd : démarrer, arrêter, activer les services, et gérer le mode de démarrage. Sous Debian, le service SSH s'appelle ssh.
@@syntaxe
sudo systemctl [action] [service]
@@base
status · start · stop :: état · démarrer · arrêter
restart · reload :: redémarrer (coupe les connexions) · recharger la config (sans couper)
enable · disable :: démarrage automatique au boot : oui · non
enable --now :: activer ET démarrer tout de suite
is-active · is-enabled :: réponse en un mot (pour les scripts)
@@exemple
systemctl status apache2 :: état, PID, derniers journaux (q pour quitter)
sudo systemctl restart ssh :: redémarrer SSH
sudo systemctl enable --now apache2 :: démarrer et activer au boot
@@ex
systemctl --failed :: les services en échec
systemctl list-units --type=service --state=running :: les services qui tournent
systemctl list-unit-files --type=service :: tous les services et s'ils sont activés
systemctl get-default :: mode de démarrage actuel
sudo systemctl set-default multi-user.target :: démarrer en mode texte (serveur)
sudo systemctl set-default graphical.target :: démarrer en mode graphique
sudo systemctl daemon-reload :: relire la config de systemd (après modif d'un .service ou de fstab)
systemctl cat ssh :: le fichier de définition du service
sudo systemctl edit apache2 :: ajouter un réglage sans toucher au fichier d'origine
sudo systemctl mask apache2 :: empêcher totalement le démarrage (unmask pour annuler)
systemctl list-timers :: les tâches planifiées de systemd
@@op
reload-or-restart :: recharge si possible, sinon redémarre
is-failed :: le service est-il en échec ?
mask · unmask :: interdire · réautoriser complètement un service
list-dependencies :: ce dont dépend un service
show -p ActiveState ssh :: une propriété précise
reboot · poweroff :: redémarrer · éteindre
isolate rescue.target :: passer en mode secours
# Fichiers des services : /usr/lib/systemd/system/ (paquets) et /etc/systemd/system/ (tes réglages)
@@voir
journalctl, systemd-analyze

===== systemd-analyze
@@cat
11 Services et journaux
@@desc
Analyse le temps de démarrage de la machine.
@@syntaxe
systemd-analyze [action]
@@base
(rien) :: durée totale : noyau + services
blame :: les services triés du plus lent au plus rapide
critical-chain :: la chaîne de services qui a vraiment retardé le démarrage
@@exemple
systemd-analyze :: Startup finished in 2.4s (kernel) + 2.1s (userspace)
systemd-analyze blame | head -n 10 :: les 10 services les plus lents
@@voir
systemctl, uptime

===== tail
@@cat
02 Lire et éditer
@@desc
Affiche la fin d'un fichier (10 lignes par défaut), ou la suit en direct.
@@syntaxe
tail [options] fichier
@@base
-n 20 :: les 20 dernières lignes
-f :: suit le fichier en direct (Ctrl+C pour arrêter)
@@exemple
tail -n 20 /var/log/apt/history.log :: les dernières installations
sudo tail -f /var/log/apache2/error.log :: surveiller les erreurs en direct
@@ex
tail -n +5 fichier :: à partir de la ligne 5
cat -n fichier | tail -n 5 :: les 5 dernières lignes avec leur vrai numéro
tail -f access.log | grep 404 :: en direct, seulement les erreurs 404
@@op
-F :: comme -f, mais continue si le fichier est remplacé (rotation des logs)
-n +5 :: à partir de la ligne 5
@@voir
head, less, journalctl -f

===== tar
@@cat
05 Archives
@@desc
Regroupe des fichiers et dossiers dans une archive, souvent compressée (.tar.gz). Moyen de retenir : c = créer, x = extraire, t = lister, z = gzip, v = verbeux, f = fichier (toujours en dernier).
@@syntaxe
tar [options] archive.tar.gz [fichiers...]
@@base
-czvf :: créer une archive compressée
-xzvf :: extraire une archive compressée
-tzvf :: lister le contenu sans extraire
-C dossier :: extraire ailleurs que dans le dossier courant
@@exemple
tar -czvf projet.tar.gz projet/ :: compresse le dossier projet
tar -xzvf projet.tar.gz :: extrait ici
tar -xzvf projet.tar.gz -C /tmp :: extrait dans /tmp
@@ex
tar -tzvf projet.tar.gz :: voir le contenu avant d'extraire
sudo tar -czpf etc-$(date +%F).tar.gz /etc :: sauvegarde datée de /etc, droits conservés
tar -czvf site.tar.gz --exclude="*.log" /var/www/site :: sans les fichiers .log
tar -xzvf projet.tar.gz projet/docs/rapport.txt :: extraire un seul fichier
tar -cjvf archive.tar.bz2 dossier/ :: compression bzip2 (plus forte, plus lente)
@@op
-j :: compression bzip2 (.tar.bz2)
-J :: compression xz (.tar.xz)
-p :: garde les droits des fichiers
--exclude="motif" :: exclut des fichiers
-r :: ajoute des fichiers à une archive non compressée
@@voir
gzip, zip, rsync

===== tee
@@cat
03 Filtrer et transformer le texte
@@desc
Écrit ce qu'il reçoit dans un fichier ET l'affiche à l'écran (comme un raccord en T). Sert surtout à écrire dans un fichier protégé avec sudo.
@@syntaxe
commande | tee [options] fichier
@@base
-a :: ajoute à la fin au lieu d'écraser
@@exemple
echo "192.168.1.130 srv-glpi" | sudo tee -a /etc/hosts :: écrire dans un fichier de root
@@ex
sudo apt update | tee maj.log :: voir le résultat et le garder dans un fichier
echo 'Acquire::ForceIPv4 "true";' | sudo tee /etc/apt/apt.conf.d/99ipv4 :: créer un fichier de config
! « sudo echo … > /etc/fichier » ne marche pas : la redirection est faite par ton shell, pas par sudo.
@@voir
redirections

===== testparm
@@cat
20 Samba et Active Directory
@@desc
Vérifie la syntaxe de /etc/samba/smb.conf et affiche la configuration réellement utilisée. À lancer après chaque modification, avant de redémarrer Samba.
@@syntaxe
testparm [options] [fichier]
@@base
-s :: affiche directement, sans attendre Entrée
-v :: avec toutes les valeurs par défaut
@@exemple
testparm -s :: « Loaded services file OK. » = syntaxe correcte
testparm -s 2>/dev/null | grep -i realm :: une valeur précise
@@ex
# Extrait typique du smb.conf d'un DC après le provision :
| [global]
|     netbios name = DC1
|     realm = M2I.LAN
|     server role = active directory domain controller
|     workgroup = M2I
|     dns forwarder = 192.168.1.254
sudo systemctl restart samba-ad-dc :: appliquer sur un DC
! Sur un DC, on redémarre samba-ad-dc ; smbd, c'est pour un simple serveur de fichiers.
@@voir
samba-ad, samba-tool

===== timedatectl
@@cat
12 Système et matériel
@@desc
Date, heure, fuseau horaire et synchronisation NTP. Une mauvaise heure casse Kerberos (Active Directory) et les certificats.
@@syntaxe
timedatectl [action]
@@base
(rien) :: état actuel
set-timezone Europe/Paris :: changer le fuseau
set-ntp true :: activer la synchronisation automatique
list-timezones :: liste des fuseaux
@@exemple
timedatectl :: vérifier l'heure et le NTP
sudo timedatectl set-timezone Europe/Paris :: fuseau français
@@voir
date

===== top
@@cat
10 Processus
@@desc
Les processus en direct, triés par CPU, avec la charge, la RAM et le swap. htop (paquet htop) fait pareil en plus lisible.
@@syntaxe
top [options]    ·    htop
@@base
q :: quitter
M · P :: trier par RAM · par CPU
k :: tuer un processus (demande le PID)
1 :: détail par cœur de processeur
@@exemple
top :: surveiller la machine
htop :: version plus lisible, avec la souris
@@ex
top -u www-data :: seulement les processus d'Apache
top -d 5 :: rafraîchir toutes les 5 secondes
# htop : F3 chercher · F4 filtrer · F5 arbre · F6 trier · F9 tuer · F10 quitter
@@op
u :: filtrer par utilisateur
h :: aide
-b -n 1 :: une seule capture, pour un script ou un fichier
@@voir
ps, free, uptime, kill

===== touch
@@cat
01 Navigation et fichiers
@@desc
Crée un fichier vide, ou met à jour la date d'un fichier existant (sans toucher à son contenu).
@@syntaxe
touch [options] fichier...
@@base
-c :: ne crée pas le fichier s'il n'existe pas
@@exemple
touch notes.txt :: crée notes.txt s'il n'existe pas
touch fichier{1..5}.txt :: crée fichier1.txt à fichier5.txt
@@ex
touch -d "2026-01-01 08:00" vieux.txt :: change la date du fichier
touch -r modele.txt copie.txt :: donne à copie.txt la date de modele.txt
@@op
-d "date" :: utiliser cette date au lieu de maintenant
-r fichier :: copier la date d'un autre fichier
-a · -m :: changer seulement la date d'accès · de modification
@@voir
nano, ls, stat

===== tr
@@cat
03 Filtrer et transformer le texte
@@desc
Remplace ou supprime des caractères, un par un.
@@syntaxe
commande | tr [options] ENSEMBLE1 [ENSEMBLE2]
@@base
'a-z' 'A-Z' :: minuscules en majuscules
-d :: supprime les caractères
-s :: réduit les répétitions (plusieurs espaces → un seul)
@@exemple
echo kamel | tr 'a-z' 'A-Z' :: KAMEL
echo "$PATH" | tr ':' '\n' :: un dossier du PATH par ligne
@@ex
cat fichier | tr -d '\r' > propre.txt :: enlève les retours chariot Windows
echo "a    b" | tr -s ' ' :: « a b »
@@voir
sed

===== traceroute
@@cat
14 Réseau
@@desc
Le chemin des paquets, routeur par routeur : montre où ça bloque (paquet traceroute).
@@syntaxe
traceroute [options] machine
@@base
-n :: sans résoudre les noms (plus rapide)
-I :: utilise ICMP (comme ping)
@@exemple
traceroute -n 8.8.8.8 :: chaque ligne = un routeur traversé
@@ex
sudo traceroute -T -p 443 debian.org :: en TCP sur le port 443 (passe mieux les pare-feux)
tracepath debian.org :: alternative sans paquet supplémentaire
# Des * * * = un routeur qui ne répond pas (pas forcément une panne)
@@voir
ping, mtr

===== tree
@@cat
01 Navigation et fichiers
@@desc
Dessine l'arborescence d'un dossier (paquet tree).
@@syntaxe
tree [options] [dossier]
@@base
-a :: avec les fichiers cachés
-d :: dossiers seulement
-L 2 :: descend de 2 niveaux maximum
@@exemple
tree -L 2 /srv :: les 2 premiers niveaux de /srv
@@ex
tree -a ~/projet :: tout, fichiers cachés compris
tree -pug /srv/enterprise :: avec droits, propriétaire et groupe
tree -h :: avec la taille des fichiers
@@op
-p :: affiche les droits
-u · -g :: affiche le propriétaire · le groupe
-h :: tailles lisibles
-f :: chemin complet de chaque fichier
-P "*.conf" :: seulement les fichiers qui correspondent au motif
@@voir
ls, find

===== ufw
@@cat
16 Pare-feu
@@desc
Pare-feu simple (paquet ufw). Par défaut une fois activé : tout ce qui entre est bloqué, tout ce qui sort est autorisé.
@@syntaxe
sudo ufw [action] [règle]
@@base
status numbered :: état et règles numérotées
allow OpenSSH :: autoriser SSH (À FAIRE AVANT enable)
allow 80/tcp :: autoriser un port
deny 23 :: bloquer un port
enable · disable :: activer · désactiver
delete N :: supprimer la règle numéro N
@@exemple
sudo ufw allow OpenSSH && sudo ufw enable :: activer sans se couper
sudo ufw allow 'Apache Full' :: ports 80 et 443
sudo ufw status numbered :: vérifier
@@ex
sudo ufw allow from 192.168.1.0/24 to any port 22 :: SSH seulement depuis le réseau local
sudo ufw allow from 192.168.1.20 to any port 3306 :: MySQL pour une seule machine
sudo ufw limit OpenSSH :: limite les tentatives répétées (anti force brute)
sudo ufw app list :: les applications connues
sudo ufw default deny incoming :: politique par défaut
sudo ufw reload :: recharger les règles
! Autorise OpenSSH avant ufw enable, sinon tu coupes ta propre connexion SSH.
@@op
status verbose :: avec les politiques par défaut
reset :: tout remettre à zéro
logging on :: journaliser les paquets bloqués
@@voir
ss, sshd

===== umask
@@cat
08 Droits
@@desc
Le masque qui retire des droits aux fichiers et dossiers au moment de leur création. On part de 666 (fichiers) et 777 (dossiers).
@@syntaxe
umask [valeur]
@@base
-S :: affiche le masque en lettres
@@exemple
umask :: 0002 sous Debian 13 : fichiers en 664, dossiers en 775
umask 027 :: pour cette session : fichiers 640, dossiers 750
@@ex
echo "umask 027" >> ~/.bashrc :: rendre le réglage permanent pour toi
@@voir
chmod

===== uname
@@cat
12 Système et matériel
@@desc
Infos sur le noyau et la machine.
@@syntaxe
uname [options]
@@base
-r :: version du noyau
-a :: tout
-m :: architecture (x86_64…)
@@exemple
uname -r :: version du noyau, par ex. 6.12.x+deb13-amd64
@@op
-n :: nom de la machine
-v :: date de compilation du noyau
-o :: système d'exploitation
@@voir
hostnamectl, cat /etc/os-release

===== uniq
@@cat
03 Filtrer et transformer le texte
@@desc
Supprime les lignes identiques qui se suivent. Toujours l'utiliser après sort.
@@syntaxe
sort fichier | uniq [options]
@@base
-c :: compte les occurrences
-d :: seulement les lignes en double
-u :: seulement les lignes uniques
@@exemple
sort ips.txt | uniq -c | sort -rn | head :: les valeurs les plus fréquentes
@@op
-i :: ignore la casse
@@voir
sort, wc

===== uptime
@@cat
12 Système et matériel
@@desc
Depuis combien de temps la machine tourne, combien d'utilisateurs, et la charge moyenne sur 1, 5 et 15 minutes.
@@syntaxe
uptime [options]
@@base
-p :: durée lisible (up 2 hours, 5 minutes)
-s :: date et heure du dernier démarrage
@@exemple
uptime :: 14:05:12 up 2:11, 1 user, load average: 0,20, 0,09, 0,01
uptime -s :: 2026-11-30 10:20:02
@@ex
# La charge est bonne tant qu'elle reste sous le nombre de processeurs (nproc).
who -b :: autre façon d'avoir l'heure du démarrage
@@voir
who, top, systemd-analyze

===== useradd
@@cat
07 Utilisateurs et groupes
@@desc
Version bas niveau de la création d'utilisateur, présente sur toutes les distributions. Fait le strict minimum : il faut préciser les options.
@@syntaxe
sudo useradd [options] utilisateur
@@base
-m :: crée le dossier personnel
-s /bin/bash :: shell de connexion
-G g1,g2 :: groupes secondaires
@@exemple
sudo useradd -m -s /bin/bash luce && sudo passwd luce :: équivalent manuel d'adduser
@@ex
sudo useradd -m -s /bin/bash -G sudo,compta paul :: avec des groupes
sudo useradd -m -e 2026-12-31 stagiaire :: compte qui expire à une date
@@op
-u 1500 :: UID
-g groupe :: groupe principal
-c "texte" :: commentaire
-d dossier :: dossier personnel
-e AAAA-MM-JJ :: date d'expiration du compte
! Sans -m, pas de dossier personnel. Sans passwd, pas de connexion possible.
@@voir
adduser, usermod

===== usermod
@@cat
07 Utilisateurs et groupes
@@desc
Modifie un utilisateur existant. Le nom de l'utilisateur est toujours le dernier mot.
@@syntaxe
sudo usermod [options] utilisateur
@@base
-aG g1,g2 :: ajoute à des groupes, en gardant les autres
-L · -U :: verrouille · déverrouille le compte
-s /bin/bash :: change le shell
-d dossier -m :: change le dossier personnel et y déplace les fichiers
@@exemple
sudo usermod -aG sudo alice :: donne les droits sudo (alice doit se reconnecter)
sudo usermod -L david :: bloque le compte de david
@@ex
sudo usermod -aG compta,rh david :: ajoute à deux groupes d'un coup
sudo usermod -l alice2 alice :: renomme le compte (le dossier ne change pas)
sudo usermod -s /usr/sbin/nologin svc :: interdit la connexion
sudo usermod -e 2026-12-31 stagiaire :: date d'expiration
! Sans -a, -G REMPLACE tous les groupes secondaires : l'utilisateur perd les autres.
! Les nouveaux groupes ne comptent qu'à la prochaine connexion.
@@op
-G g1,g2 :: remplace la liste des groupes secondaires
-g groupe :: change le groupe principal
-l nouveau :: renomme le compte
-u 1500 :: change l'UID (les fichiers ne suivent pas !)
-c "texte" :: change le commentaire
-e AAAA-MM-JJ :: date d'expiration
@@voir
adduser, deluser, id, groups

===== visudo
@@cat
09 root et sudo
@@desc
Modifie /etc/sudoers en vérifiant la syntaxe avant d'enregistrer. Une erreur dans ce fichier peut bloquer sudo pour tout le monde : ne jamais l'éditer avec nano directement.
@@syntaxe
sudo visudo [-f fichier]
@@base
-c :: vérifie la syntaxe sans rien modifier
-f fichier :: modifie un fichier de /etc/sudoers.d/ (méthode propre)
@@exemple
sudo visudo :: modifie /etc/sudoers
sudo visudo -f /etc/sudoers.d/techs :: règles à part, plus faciles à gérer
@@ex
# Syntaxe d'une règle : qui  machine=(en_tant_que)  commandes
| alice   ALL=(ALL:ALL) ALL
| %sudo   ALL=(ALL:ALL) ALL
| %techs  ALL=(root) /usr/bin/systemctl restart apache2
| bob     ALL=(ALL) NOPASSWD: /usr/bin/apt update
# % = groupe · NOPASSWD = sans mot de passe · chemins complets obligatoires
@@voir
sudo, sudo -l

===== wbinfo
@@cat
20 Samba et Active Directory
@@desc
Interroge winbind, le service qui relie les comptes du domaine à Linux. Sur un DC ou un serveur membre, il vérifie que Linux « voit » bien les utilisateurs et les groupes AD.
@@syntaxe
wbinfo [option]
@@base
-u :: les utilisateurs du domaine
-g :: les groupes du domaine
-p :: winbind répond-il ?
--ping-dc :: le contrôleur de domaine répond-il ?
@@exemple
wbinfo -u :: la liste des comptes du domaine
wbinfo --ping-dc :: … dc connection to "dc1.m2i.lan" succeeded
@@ex
wbinfo -t :: le compte machine d'un serveur membre est-il valide ?
wbinfo -i 'M2I\alice' :: infos Linux d'alice : UID, GID, dossier, shell
getent passwd 'M2I\alice' :: même chose, vu par le système
id 'M2I\alice' :: UID, GID et groupes d'un compte du domaine
@@voir
getent, samba-ad, net

===== wc
@@cat
02 Lire et éditer
@@desc
Compte les lignes, les mots et les caractères.
@@syntaxe
wc [options] fichier...
@@base
-l :: nombre de lignes
-w :: nombre de mots
-c :: nombre d'octets
@@exemple
wc -l /etc/passwd :: nombre de comptes
ls /etc | wc -l :: nombre de fichiers dans /etc
@@ex
grep -c "404" access.log :: (alternative) compter les lignes qui contiennent 404
find . -name "*.log" | wc -l :: nombre de fichiers .log
@@op
-m :: nombre de caractères (accents comptés une fois)
-L :: longueur de la plus longue ligne
@@voir
grep -c, sort, uniq

===== wget
@@cat
14 Réseau
@@desc
Télécharge des fichiers depuis le web.
@@syntaxe
wget [options] URL
@@base
-O nom :: enregistre sous ce nom
-c :: reprend un téléchargement interrompu
-q :: silencieux
@@exemple
wget https://github.com/glpi-project/glpi/releases/download/VERSION/glpi-VERSION.tgz :: télécharger GLPI (remplace VERSION par la dernière version)
@@ex
wget -c https://exemple.com/debian.iso :: reprendre là où ça s'est arrêté
wget --spider https://exemple.com :: vérifier qu'une URL existe sans télécharger
@@voir
curl

===== which
@@cat
04 Chercher
@@desc
Où se trouve le programme d'une commande. type dit en plus s'il s'agit d'un alias ou d'une commande interne du shell.
@@syntaxe
which commande    ·    type commande    ·    whereis commande
@@exemple
which nano :: /usr/bin/nano
type cd ll :: cd est une primitive du shell, ll est un alias
whereis ssh :: le programme et ses pages de manuel
@@ex
which -a python3 :: toutes les versions trouvées dans le PATH
command -v docker || echo "pas installé" :: test pratique dans un script
@@voir
locate, find, echo $PATH

===== who
@@cat
12 Système et matériel
@@desc
Qui est connecté. Même fiche : w (et ce qu'ils font), last (historique des connexions), whoami.
@@syntaxe
who    ·    w    ·    last [-n N]
@@base
who :: utilisateurs connectés, terminal, origine (IP)
w :: pareil + ce que fait chacun + charge
last -n 10 :: les 10 dernières connexions
whoami :: ton nom d'utilisateur
@@exemple
w :: qui est connecté et ce qu'il fait
last -n 5 :: historique récent
@@ex
who -b :: date du dernier démarrage
last reboot | head -n 5 :: les derniers redémarrages
last alice :: les connexions d'alice
@@voir
pkill -u, journalctl -u ssh

===== xargs
@@cat
03 Filtrer et transformer le texte
@@desc
Transforme une liste (reçue par |) en arguments pour une autre commande. Sert quand la commande ne lit pas le |, comme rm.
@@syntaxe
commande | xargs [options] autre_commande
@@base
-0 :: noms séparés par un caractère nul (avec find -print0) : gère les espaces
-I {} :: place chaque élément à l'endroit de {}
-p :: demande confirmation avant d'exécuter
@@exemple
find . -name "*.tmp" | xargs rm -v :: supprime les fichiers trouvés
find . -name "*.tmp" -print0 | xargs -0 rm -v :: idem, même avec des espaces dans les noms
@@ex
cat serveurs.txt | xargs -I {} ping -c 1 {} :: ping chaque serveur de la liste
ls *.log | xargs -n 1 gzip :: compresse les logs un par un
@@op
-n 1 :: un élément par commande
-r :: ne lance rien si la liste est vide
@@voir
find -exec, find -delete

===== zip
@@cat
05 Archives
@@desc
Le format .zip, compatible avec Windows (paquets zip et unzip).
@@syntaxe
zip [options] archive.zip fichiers...    ·    unzip archive.zip
@@base
-r :: zipper un dossier entier
unzip -l :: lister le contenu
unzip -d dossier :: extraire dans un dossier
@@exemple
zip -r projet.zip projet/ :: crée projet.zip
unzip projet.zip -d /tmp/projet :: extrait dans /tmp/projet
@@op
-e :: protège l'archive par un mot de passe
-q :: silencieux
unzip -o :: écrase sans demander
@@voir
tar, gzip

__FICHES_END__

# 3. Les noms alternatifs (ex. : ref pgrep -> fiche pkill)
while read -r a t; do
  [ -n "$a" ] && [ -f "$DATA/$t" ] && [ ! -e "$DATA/$a" ] && ln -s "$t" "$DATA/$a"
done <<'__ALIAS_END__'
a2dissite apache
a2enmod apache
a2ensite apache
active-directory samba-ad
addc samba-ad
apache2 apache
apache2ctl apache
apropos man
apt-get apt
bg jobs
cfdisk fdisk
chrony chronyc
cron crontab
delgroup addgroup
disown jobs
egrep grep
fg jobs
findmnt mount
getfacl setfacl
gpasswd addgroup
groupadd addgroup
groupdel addgroup
groupmod addgroup
gunzip gzip
host dig
hostname hostnamectl
htop top
ifconfig ip
kdestroy kinit
kerberos kinit
killall pkill
klist kinit
kpasswd kinit
krb5.conf kinit
last who
logger journalctl
lspci lscpu
lsusb lscpu
lvcreate lvm
lvextend lvm
mariadb mysql
mkswap mkfs
more less
mysqldump mysql
netstat ss
nmtui nmcli
nohup.out nohup
nproc lscpu
nslookup dig
ntp chronyc
permissions droits
pgrep pkill
pipe redirections
poweroff shutdown
pvcreate lvm
raccourcis history
reboot shutdown
renice nice
resolv.conf hosts
samba samba-ad
samba-ad-dc samba-ad
script bash
sgid droits
smb.conf testparm
ssh-copy-id ssh-keygen
sshd_config sshd
sssd realm
sticky droits
sudoers visudo
suid droits
tracepath traceroute
type which
umount mount
unalias alias
unzip zip
update-grub grub
updatedb locate
userdel deluser
vgcreate lvm
w who
whatis man
whereis which
whoami who
winbind wbinfo
zcat gzip
__ALIAS_END__

# 4. PATH + complétion avec Tab dans ~/.bashrc
"$BIN/$NAME" --setup "$NAME"

nb=$(find "$DATA" -type f | wc -l)
echo
echo "Installé : $nb fiches. Commande : $NAME"
echo "Active-la maintenant avec :  source ~/.bashrc"
echo "Puis essaie :  $NAME      $NAME ls      $NAME -ex tar      $NAME -h"
