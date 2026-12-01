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
