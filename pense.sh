#!/usr/bin/env bash
# ------------------------------------------------------------------
#  Aide-mémoire des commandes Linux (Debian 13)
#  pense : fiches, dépannage et quiz.  https://github.com/Dutchki/pense
#  Installé avec l'installeur : fiches dans ~/.local/share/pense-data,
#    et la commande se renomme avec « --rename nouveau_nom ».
#  Installé avec apt (paquet pense) : fiches dans /usr/share/pense.
#  Notes perso : ~/.local/share/pense-notes (gardées aux mises à jour)
# ------------------------------------------------------------------
MODE="__PENSE_MODE__"          # user (installeur) ou apt (paquet) : fixé à la fabrication
VERSION="__PENSE_VERSION__"
if [ "$MODE" = apt ]; then
  DATA="${PENSE_DATA:-/usr/share/pense/fiches}"
  PANNES="${PENSE_PANNES:-/usr/share/pense/pannes}"
else
  DATA="${PENSE_DATA:-$HOME/.local/share/pense-data}"
  PANNES="${PENSE_PANNES:-$HOME/.local/share/pense-pannes}"
fi
NOTES="${PENSE_NOTES:-$HOME/.local/share/pense-notes}"
WEB="https://dutchki.github.io/pense/"
URL="${PENSE_URL:-https://raw.githubusercontent.com/Dutchki/pense/main/install-pense.sh}"
OPTS="-e -o -a -s -l -t -q -d -n -h -v --update --version --rename --uninstall"
SELF="$(readlink -f "$0")"
ME="$(basename "$0")"
if [ "$MODE" = apt ]; then UPD="sudo apt update && sudo apt upgrade"; else UPD="$ME --update"; fi

# Les notes de l'ancienne version (qui s'appelait « ref ») : copiées une fois
if [ ! -e "$NOTES" ] && [ -d "$HOME/.local/share/ref-notes" ] && [ -z "${PENSE_NOTES:-}" ]; then
  cp -r "$HOME/.local/share/ref-notes" "$NOTES" 2>/dev/null || true
fi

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
function fold(s){ s=tolower(s)
  gsub(/à|â|ä|À|Â|Ä/,"a",s); gsub(/é|è|ê|ë|É|È|Ê|Ë/,"e",s); gsub(/î|ï|Î|Ï/,"i",s)
  gsub(/ô|ö|Ô|Ö/,"o",s); gsub(/ù|û|ü|Ù|Û|Ü/,"u",s); gsub(/ç|Ç/,"c",s); gsub(/œ|Œ/,"oe",s); return s }
function wstart(l,q,  i,p,c){ if(q !~ /^[a-z0-9]/) return index(l,q)>0
  p=0; while((i=index(substr(l,p+1),q))>0){ p+=i; if(p==1) return 1; c=substr(l,p-1,1); if(c !~ /[a-z0-9]/) return 1 }
  return 0 }
'

# Une page de manuel existe-t-elle ? (les fiches « concept » comme comptes n'en ont pas)
has_man() { local p; p=$(man -w "$1" 2>/dev/null | head -n 1); [ "${p#/}" != "$p" ]; }

# Contenu d'une section (@@nom) d'une fiche
sec() { awk -v s="@@$2" '/^@@/{p=($0==s); next} p' "$1"; }

title() { printf '\n%s%s%s\n' "$H" "$1" "$N"; }

# Texte replié sur la largeur du terminal, avec un retrait (et un préfixe facultatif)
wraptext() {
  awk -v ind="$1" -v pre="${2:-}" -v WID="$COLS" "$AWKLIB"'
    { p=sprintf("%" ind "s",""); print p pre wrap($0, WID-ind-vlen(pre)-1, p pad("",vlen(pre))) }'
}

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

# Notes perso : texte libre, # = ligne cachée, mêmes formats que les fiches
fmt_note() {
  awk -v C="$C" -v N="$N" -v W="$W" -v D="$D" -v WID="$COLS" "$AWKLIB"'
    /^#/ {next}
    /^[[:space:]]*$/ { if(started) print ""; next }
    { started=1 }
    /^! / {print "  " W "! " wrap(substr($0,3),WID-6,"    ") N; next}
    /^\| / {print "    " C substr($0,3) N; next}
    { i=index($0," :: ")
      if(i){ print "  " C "$ " substr($0,1,i-1) N; print "      " D "-> " wrap(substr($0,i+4),WID-10,"         ") N; next }
      print "  " wrap($0,WID-4,"  ") }'
}

# Solutions des pannes : texte libre, « commande :: explication », ! attention, # note, | code
fmt_sol() {
  awk -v C="$C" -v N="$N" -v W="$W" -v D="$D" -v WID="$COLS" "$AWKLIB"'
    /^[[:space:]]*$/ {next}
    /^! / {print "    " W "! " wrap(substr($0,3),WID-8,"      ") N; next}
    /^# / {print "    " D wrap(substr($0,3),WID-6,"    ") N; next}
    /^\| / {print "      " C substr($0,3) N; next}
    { i=index($0," :: ")
      if(i){ print "    " C "$ " substr($0,1,i-1) N; print "        " D "-> " wrap(substr($0,i+4),WID-12,"           ") N; next }
      print "    " wrap($0,WID-6,"    ") }'
}

# Une note contient-elle autre chose que des commentaires et des lignes vides ?
has_note() { [ -f "$NOTES/$1" ] && grep -Eqv '^[[:space:]]*(#.*)?$' "$NOTES/$1"; }
show_notes() { has_note "$1" || return 0; title "Mes notes"; fmt_note < "$NOTES/$1"; }

# Chemin de la fiche (les noms alternatifs sont des liens), sans message
resolve() {
  local n="$1" f
  case "$n" in ""|*/*) return 1 ;; esac
  f="$DATA/$n"; [ -f "$f" ] || f="$DATA/${n,,}"
  [ -f "$f" ] || return 1
  readlink -f "$f"
}

not_found() {
  local n="$1" s w
  echo "${W}Pas de fiche pour « $n ».${N}" >&2
  if command -v whatis >/dev/null; then
    w=$(whatis "$n" 2>/dev/null | head -n 1)
    [ -n "$w" ] && echo "D'après le manuel : $w" >&2
  fi
  s=$(ls "$DATA" 2>/dev/null | grep -iF -- "$n" | head -n 8 | tr '\n' ' ')
  [ -z "$s" ] && [ ${#n} -ge 3 ] && s=$(ls "$DATA" 2>/dev/null | grep -iF -- "${n:0:3}" | head -n 8 | tr '\n' ' ')
  [ -n "$s" ] && echo "Fiches proches : ${O}$s${N}" >&2
  echo "Essaie : ${B}$ME -s $n${N} (chercher dans les fiches) · ${B}man $n${N} · ou écris ta propre fiche : ${B}$ME -n $n${N}" >&2
  exit 1
}

note_only() {
  printf '\n%s%s%s  %s(ta fiche perso)%s\n' "$T" "$1" "$N" "$D" "$N"
  show_notes "$1"
  printf '\n  %sModifier : %s -n %s%s\n\n' "$D" "$ME" "$1" "$N"
}

# ---------- Pannes connues (pense -d) ----------
panne_files() { find "$PANNES" -maxdepth 1 -type f 2>/dev/null | sort; }

# Les pannes dont la section @@fiches cite cette fiche
pannes_of() {
  local -a pf; mapfile -t pf < <(panne_files)
  [ ${#pf[@]} -eq 0 ] && return 0
  awk -v c="$1" '
    FNR==1 { s="" }
    /^@@/ { s=$0; next }
    s=="@@fiches" { n=split($0, a, /[ ,]+/)
      for (i=1; i<=n; i++) if (a[i]==c && !(FILENAME in vu)) { vu[FILENAME]=1; print FILENAME } }' "${pf[@]}"
}

show_panne() {
  local f="$1" id m autres fi
  id=$(basename "$f")
  m=$(sec "$f" motif | head -n 1)
  printf '\n%s● %s%s  %s[%s]%s\n' "$T" "$m" "$N" "$D" "$id" "$N"
  autres=$(sec "$f" motif | tail -n +2 | awk 'NF { l = l (l ? " · " : "") "« " $0 " »" } END { print l }')
  [ -n "$autres" ] && printf '%s\n' "aussi : $autres" | wraptext 2 | sed "s/^/$D/; s/\$/$N/"
  sec "$f" cause | wraptext 2 "Cause : "
  printf '  %sÀ faire :%s\n' "$B" "$N"
  sec "$f" solution | fmt_sol
  fi=$(sec "$f" fiches | tr ',' ' ' | awk -v me="$ME" '{ for (i=1; i<=NF; i++) l = l (l ? " · " : "") me " " $i } END { print l }')
  [ -n "$fi" ] && printf '  %sFiches :%s %s\n' "$D" "$N" "$fi"
}

list_pannes() {
  local -a pf cf; mapfile -t pf < <(panne_files); mapfile -t cf < <(cards)
  printf '\n%sPannes connues%s  %s(%s -d "message d'"'"'erreur" : la cause et quoi faire · %s -d <commande> : ses pannes)%s\n' "$T" "$N" "$D" "$ME" "$ME" "$N"
  { index_cards "${cf[@]}" | sed 's/^/I\t/'
    awk 'FNR==1 { s=""; m=""; f="" }
         /^@@/ { s=$0; next }
         s=="@@motif" && m=="" { m=$0 }
         s=="@@fiches" && f=="" { split($0, a, /[ ,]+/); f=a[1]; id=FILENAME; sub(/.*\//,"",id); print "P\t" f "\t" m "\t" id }' "${pf[@]}"
  } | awk -F'\t' '$1=="I" { cat[$3]=$2; next } { print (($2 in cat) ? cat[$2] : "99 Autres") "\t" $3 "\t" $2 }' | sort |
    awk -F'\t' -v O="$O" -v N="$N" -v H="$H" -v D="$D" -v WID="$COLS" "$AWKLIB"'
      $1!=prev { prev=$1; t=$1; sub(/^[0-9]+ /,"",t); print "\n" H t N }
      { print "  " pad(vcut($2, WID-22), WID-20) D $3 N }'
  echo
}

# Trouve les pannes qui correspondent à un message collé (ou à une fiche)
diagnose() {
  local q="$1" card f
  local -a pf hits=()
  mapfile -t pf < <(panne_files)
  [ ${#pf[@]} -eq 0 ] && die "Aucune panne installée : $PANNES (mets à jour : $UPD)"
  [ -z "$q" ] && { list_pannes; return; }
  # Un nom de fiche tout seul : les pannes de cette commande
  if card=$(resolve "$q"); then mapfile -t hits < <(pannes_of "$(basename "$card")"); fi
  if [ ${#hits[@]} -eq 0 ]; then
    mapfile -t hits < <(awk -v q="$q" "$AWKLIB"'
      function flush() { if (f!="" && best>0) { BS[f]=best; BM[f]=bm } }
      BEGIN { fq=fold(q); gsub(/[[:space:]]+/, " ", fq); nq=split(fq, QW, /[^a-z0-9]+/) }
      FNR==1 { flush(); f=FILENAME; s=""; best=0; bm="" }
      /^@@/ { s=$0; next }
      s=="@@motif" && NF { m=fold($0); gsub(/[[:space:]]+/, " ", m); sc=0
        if (index(fq, m)) sc=1000+length(m)                          # le message contient ce motif
        else if (length(fq)>=4 && index(m, fq)) sc=500+length(fq)    # un morceau du motif
        else { nw=split(m, MW, /[^a-z0-9]+/); k=0; t=0               # des mots en commun
          for (i=1; i<=nw; i++) if (length(MW[i])>=4) { t++; for (j=1; j<=nq; j++) if (QW[j]==MW[i]) { k++; break } }
          if (t>0 && k>=2 && k*10>=t*6) sc=100*k/t }
        if (sc>best) { best=sc; bm=m } }
      END { flush(); n=0
        for (x in BS) F[++n]=x
        for (i=2; i<=n; i++) { x=F[i]; j=i-1; while (j>0 && BS[F[j]]<BS[x]) { F[j+1]=F[j]; j-- } F[j+1]=x }
        out=0
        for (i=1; i<=n && out<3; i++) { x=F[i]
          if (BS[F[1]]>=500 && BS[x]<500) break
          skip=0; for (k=1; k<=out; k++) if (index(KM[k], BM[x])) skip=1
          if (!skip) { KM[++out]=BM[x]; print x } } }' "${pf[@]}")
  fi
  local approx=""
  if [ ${#hits[@]} -eq 0 ]; then
    # Pas de message reconnu : on cherche les mots de la question dans les noms et les causes des pannes
    mapfile -t hits < <(awk -v q="$q" "$AWKLIB"'
      function flush() { if (f!="" && sc>0) printf "%03d\t%s\n", sc, f }
      BEGIN { nq=split(fold(q), QW, /[^a-z0-9]+/) }
      FNR==1 { flush(); f=FILENAME; id=FILENAME; sub(/.*\//,"",id); gsub(/-/," ",id); txt=""; s=""; sc=0 }
      /^@@/ { s=$0; next }
      s=="@@motif" || s=="@@cause" { txt=txt " " $0 }
      s=="@@solution" && !done[f]++ { t=fold(txt)
        for (j=1; j<=nq; j++) if (length(QW[j])>=4) { if (wstart(id, QW[j])) sc+=2; else if (wstart(t, QW[j])) sc++ } }
      END { flush() }' "${pf[@]}" | sort -r | head -n 3 | cut -f2)
    [ ${#hits[@]} -gt 0 ] && approx=1
  fi
  printf '\n%sDépannage%s  %s« %s »%s\n' "$T" "$N" "$D" "$(printf '%s' "$q" | cut -c1-70)" "$N"
  [ -n "$approx" ] && printf '  %sPas de message exact reconnu : voici les pannes les plus proches.%s\n' "$D" "$N"
  if [ ${#hits[@]} -eq 0 ]; then
    echo
    echo "  Je ne connais pas encore ce message. Quelques pistes :"
    echo "  · Colle la ligne exacte de l'erreur, plutôt la première que la dernière."
    echo "  · En anglais, le message se reconnaît mieux : relance la commande avec ${B}LANG=C${N} devant."
    echo "  · Cherche un mot important dans les fiches : ${B}$ME -s mot${N}"
    echo "  · La liste des pannes connues : ${B}$ME -d${N}"
    echo "  · Tu as trouvé la solution ? Garde-la : ${B}$ME -n commande${N}"
    echo; return
  fi
  for f in "${hits[@]}"; do show_panne "$f"; done
  echo
}

# Ouvre la fiche demandée (CARD = son chemin) ; sinon la note perso seule ; sinon des suggestions
open_card() {
  [ -z "$1" ] && die "Quelle commande ? Exemple : $ME ls"
  CARD=$(resolve "$1") && return 0
  if has_note "$1"; then note_only "$1"; exit 0; fi
  not_found "$1"
}

head_card() {
  local f="$1" name; name=$(basename "$f")
  printf '\n%s%s%s\n' "$T" "$name" "$N"
  sec "$f" desc | fold -s -w $((COLS-4)) | sed 's/ *$//; s/^/  /'
  local syn; syn=$(sec "$f" syntaxe)
  [ -n "$syn" ] && printf '  %sSyntaxe :%s %s%s%s\n' "$D" "$N" "$B" "$syn" "$N"
}

foot() {
  local f="$1" v
  v=$(sec "$f" voir)
  [ -n "$v" ] && printf '\n  %sVoir aussi :%s %s\n' "$D" "$N" "$v"
  [ -n "$2" ] && printf '  %s%s%s\n' "$D" "$2" "$N"
  echo
}

show_base() {
  open_card "$1"; local f="$CARD" n; n=$(basename "$CARD")
  head_card "$f"
  if [ -n "$(sec "$f" base)" ]; then title "Options essentielles"; sec "$f" base | fmt_opt; fi
  if [ -n "$(sec "$f" exemple)" ]; then title "Exemples"; sec "$f" exemple | fmt_ex; fi
  show_notes "$n"
  local np; np=$(pannes_of "$n" | wc -l)
  [ "$np" -gt 0 ] && printf '\n  %sErreurs fréquentes :%s %d connue%s → %s -d %s\n' "$W" "$N" "$np" "$([ "$np" -gt 1 ] && echo s)" "$ME" "$n"
  local m=""; has_man "$n" && m="  ·  man $n"
  foot "$f" "Plus : $ME -e $n (exemples)  ·  $ME -o $n (options)$m"
}

show_ex() {
  open_card "$1"; local f="$CARD" n; n=$(basename "$CARD")
  head_card "$f"
  title "Exemples"
  { sec "$f" exemple; echo; sec "$f" ex; } | fmt_ex
  show_notes "$n"
  foot "$f" "Fiche courte : $ME $n"
}

show_op() {
  open_card "$1"; local f="$CARD" n; n=$(basename "$CARD")
  head_card "$f"
  if [ -n "$(sec "$f" base)" ]; then title "Options essentielles"; sec "$f" base | fmt_opt; fi
  if [ -n "$(sec "$f" op)" ]; then title "Autres options"; sec "$f" op | fmt_opt; fi
  if has_man "$n"; then foot "$f" "Liste exhaustive : man $n"; else foot "$f" ""; fi
}

show_all() {
  open_card "$1"; local f="$CARD" n; n=$(basename "$CARD")
  head_card "$f"
  if [ -n "$(sec "$f" base)" ]; then title "Options essentielles"; sec "$f" base | fmt_opt; fi
  if [ -n "$(sec "$f" op)" ]; then title "Autres options"; sec "$f" op | fmt_opt; fi
  title "Exemples"; { sec "$f" exemple; echo; sec "$f" ex; } | fmt_ex
  show_notes "$n"
  local -a pl; mapfile -t pl < <(pannes_of "$n")
  if [ ${#pl[@]} -gt 0 ]; then
    title "Erreurs fréquentes"
    for p in "${pl[@]}"; do printf '  %s!%s %s\n' "$W" "$N" "$(sec "$p" motif | head -n 1)"; done
    printf '  %sCause et solution : %s -d %s%s\n' "$D" "$ME" "$n" "$N"
  fi
  if has_man "$n"; then foot "$f" "man $n"; else foot "$f" ""; fi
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
cards() { find "$DATA" -maxdepth 1 -type f "$@" 2>/dev/null | sort; }

# Garde les lignes d'index dont le thème correspond : numéro (14) ou mot (reseau, réseau…)
filter_theme() {
  awk -F'\t' -v q="$1" "$AWKLIB"'
    BEGIN { num = (q ~ /^[0-9]+$/); fq = fold(q) }
    { if (num) { if (substr($1,1,2)+0 == q+0) print }
      else if (index(fold($1), fq)) print }'
}

themes() {
  local -a files; mapfile -t files < <(cards)
  [ ${#files[@]} -eq 0 ] && die "Aucune fiche installée : $DATA"
  printf '\n%sThèmes%s  %s(%s -l <numéro ou mot> : les fiches d'"'"'un thème · %s -q <thème> : un quiz)%s\n\n' "$T" "$N" "$D" "$ME" "$ME" "$N"
  index_cards "${files[@]}" | awk -F'\t' '{ c[$1]++ } END { for (k in c) print k "\t" c[k] }' | sort |
    awk -F'\t' -v O="$O" -v N="$N" -v D="$D" "$AWKLIB"'
      { t=$1; num=substr(t,1,2); sub(/^[0-9]+ /,"",t)
        print "  " O num N "  " pad(t,34) D $2 " fiche" ($2>1 ? "s" : "") N }'
  echo
}

list_notes() {
  local f n first
  local -a l=()
  [ -d "$NOTES" ] || return 1
  for f in "$NOTES"/*; do [ -f "$f" ] && has_note "$(basename "$f")" && l+=("$f"); done
  [ ${#l[@]} -eq 0 ] && return 1
  printf '\n%sMes notes%s\n' "$H" "$N"
  for f in "${l[@]}"; do
    n=$(basename "$f"); first=$(grep -Ev '^[[:space:]]*(#.*)?$' "$f" | head -n 1)
    printf '%s\t%s\t%s\n' "" "$n" "$first"
  done | rows 0
}

list_all() {
  [ -d "$DATA" ] || die "Dossier des fiches introuvable : $DATA"
  local filt="$1" idx
  local -a files; mapfile -t files < <(cards)
  idx=$(index_cards "${files[@]}" | sort -t $'\t' -k1,1 -k2,2)
  if [ -n "$filt" ]; then
    idx=$(printf '%s\n' "$idx" | filter_theme "$filt")
    if [ -z "$idx" ]; then echo "${W}Aucun thème ne correspond à « $filt ».${N}"; themes; return; fi
  fi
  printf '\n%sFiches disponibles%s  %s(%s <commande> · %s -t : les thèmes · %s -h : l'"'"'aide)%s\n' "$T" "$N" "$D" "$ME" "$ME" "$ME" "$N"
  printf '%s\n' "$idx" | rows 1
  [ -z "$filt" ] && list_notes
  echo
}

# Recherche sans tenir compte des majuscules ni des accents, dans les fiches et les notes :
# mot qui COMMENCE par le texte cherché (port -> ports, pas rapport) ; affiche les lignes trouvées
search() {
  local q="$1" out n
  [ -z "$q" ] && die "Que cherches-tu ? Exemple : $ME -s port"
  local -a files; mapfile -t files < <(cards; [ -d "$NOTES" ] && find "$NOTES" -maxdepth 1 -type f | sort)
  [ ${#files[@]} -eq 0 ] && die "Aucune fiche installée : $DATA"
  out=$(awk -v q="$q" -v NOTES="$NOTES/" "$AWKLIB"'
    function clean(t,  i){ sub(/^[!#|] /,"",t); i=index(t," :: "); if(i) t=substr(t,1,i-1) "  →  " substr(t,i+4); return t }
    function flush(  k,line){ if(name=="" || score==0) return
      if (wstart(fold(name),q)) score+=100
      line=sprintf("%05d\t%s\t%s", score, name, d)
      for(k=1;k<=nh;k++) line=line "\t" L[k]
      print line }
    BEGIN { q=fold(q) }
    FNR==1 { flush(); name=FILENAME; note=(index(FILENAME,NOTES)==1); sub(/.*\//,"",name)
             s=""; d=(note ? "(ta note)" : ""); nh=0; score=0 }
    /^@@/ { s=$0; next }
    s=="@@cat" { next }
    s=="@@desc" && d=="" { d=$0 }
    note && /^#/ { next }
    wstart(fold($0),q) { score++
      if (s=="@@desc") { score+=10
        # le mot est dans une phrase cachée de la description : on montre cette phrase
        ns=split($0, SS, /\. /); for (k=2; k<=ns; k++) if (wstart(fold(SS[k]),q)) { if (nh<2) L[++nh]=SS[k]; break } }
      else if (nh<2) L[++nh]=clean($0) }
    END { flush() }' "${files[@]}" | sort -t $'\t' -k1,1r -k2,2)
  n=$(printf '%s' "$out" | grep -c .)
  printf '\n%sFiches qui parlent de « %s »%s  %s(%s)%s\n\n' "$T" "$q" "$N" "$D" "$n" "$N"
  if [ -n "$out" ]; then
    printf '%s\n' "$out" | awk -F'\t' -v O="$O" -v N="$N" -v D="$D" -v WID="$COLS" "$AWKLIB"'
      { d=$3; if(vlen(d)>62){ j=index(d,". "); if(j>=20 && j<=62) d=substr(d,1,j); else d=vcut(d,62) }
        print "  " O pad($2,16) N " " d
        for(k=4;k<=NF;k++) print "      " D "· " vcut($k,WID-10) N }'
  else
    echo "  Rien trouvé. Essaie un autre mot, ou : apropos $q"
  fi
  echo
}

# Quiz : « que fait cette option ? » et « quelle commande correspond à cette description ? »
quiz() {
  local filt="$1" pool in="${PENSE_QUIZ_IN:-/dev/tty}"
  local -a files; mapfile -t files < <(cards)
  [ ${#files[@]} -eq 0 ] && die "Aucune fiche installée : $DATA"
  if [ -n "$filt" ]; then
    mapfile -t files < <(index_cards "${files[@]}" | filter_theme "$filt" | cut -f2 | sed "s|^|$DATA/|")
    if [ ${#files[@]} -eq 0 ]; then echo "${W}Aucun thème ne correspond à « $filt ».${N}"; themes; return; fi
  fi
  local -a pq=(); local allowed
  allowed=$(printf '%s\n' "${files[@]##*/}" | paste -sd, -)
  mapfile -t pq < <(panne_files)
  pool=$({ [ ${#pq[@]} -gt 0 ] && awk -v ok=",$allowed," -v filt="$filt" '
    function out() { if (m!="" && c!="" && (filt=="" || hit)) print "C\t-d " id "\t" m "\t" c }
    FNR==1 { out(); id=FILENAME; sub(/.*\//,"",id); s=""; m=""; c=""; hit=0 }
    /^@@/ { s=$0; next }
    s=="@@motif" && m=="" { m=$0 }
    s=="@@cause" && c=="" { c=$0 }
    s=="@@fiches" { n=split($0, a, /[ ,]+/); for (i=1; i<=n; i++) if (index(ok, "," a[i] ",")) hit=1 }
    END { out() }' "${pq[@]}"
    awk "$AWKLIB"'
    function mask(s,n,  ls,ln,i,b,e,out){ ls=tolower(s); ln=tolower(n); out=""
      while((i=index(ls,ln))>0){ b=(i==1) ? "" : substr(ls,i-1,1); e=substr(ls,i+length(ln),1)
        if (b !~ /[a-z0-9]/ && e !~ /[a-z0-9]/) out=out substr(s,1,i-1) "…"; else out=out substr(s,1,i-1+length(ln))
        s=substr(s,i+length(ln)); ls=substr(ls,i+length(ln)) }
      return out s }
    FNR==1 { name=FILENAME; sub(/.*\//,"",name); s=""; syn="" }
    /^@@/ { s=$0; next }
    s=="@@syntaxe" && syn=="" { syn=$0 }
    s=="@@desc" && !(name in seen) { seen[name]=1; d=$0; j=index(d,". "); if (j>=20) d=substr(d,1,j)
      if (vlen(d)>=20) print "B\t" name "\t" mask(d,name) "\t" name }
    s=="@@base" && index($0," :: ") { i=index($0," :: "); o=substr($0,1,i-1); a=substr($0,i+4)
      print "A\t" name "\t" ((o ~ /^[-+]/ && index(syn,name)) ? name " " o : name " — " o) "\t" a }' "${files[@]}"; })
  [ -z "$pool" ] && die "Pas de questions pour ce thème."
  { exec 4<"$in"; } 2>/dev/null || die "Le quiz a besoin d'un terminal."
  local total=0 ok=0 kind name q a r
  local -a miss=()
  printf '\n%sQuiz%s  %s(Entrée : voir la réponse · q puis Entrée : arrêter)%s\n' "$T" "$N" "$D" "$N"
  while IFS=$'\t' read -r kind name q a <&3; do
    total=$((total+1))
    if [ "$kind" = B ]; then
      printf '\n%s%d.%s Quelle commande (ou quelle fiche) ?\n' "$B" "$total" "$N"
      printf '%s\n' "$q" | wraptext 3
    elif [ "$kind" = C ]; then
      printf '\n%s%d.%s Que veut dire cette erreur ?\n   %s%s%s\n' "$B" "$total" "$N" "$W" "$q" "$N"
    else
      printf '\n%s%d.%s Que fait :  %s%s%s ?\n' "$B" "$total" "$N" "$O" "$q" "$N"
    fi
    printf '   %s…%s ' "$D" "$N"
    if ! read -r r <&4 || [ "$r" = q ]; then total=$((total-1)); break; fi
    if [ "$kind" = B ]; then printf '   → %s%s%s\n' "$C" "$a" "$N"
    else printf '%s\n' "$a" | wraptext 3 "→ "; fi
    printf '   %sTu savais ? o = oui · n = non · q = arrêter :%s ' "$D" "$N"
    read -r r <&4 || { total=$((total-1)); break; }
    case "$r" in
      o|O|oui|Oui|y|Y) ok=$((ok+1)) ;;
      q|Q) total=$((total-1)); break ;;
      *) miss+=("$name") ;;
    esac
  done 3< <(printf '%s\n' "$pool" | shuf)
  exec 4<&-
  echo
  [ "$total" -le 0 ] && return 0
  printf '%sScore : %d / %d%s\n' "$T" "$ok" "$total" "$N"
  if [ ${#miss[@]} -gt 0 ]; then
    printf 'À revoir : %s\n' "$(printf '%s\n' "${miss[@]}" | awk -v me="$ME" '!s[$0]++ { l = l (l ? " · " : "") me " " $0 } END { print l }')"
  fi
  echo
}

# Écrire ses propres notes (gardées aux mises à jour) ; sans nom : la liste des notes
edit_note() {
  local n="$1" f nf ed
  if [ -z "$n" ]; then
    list_notes || echo "Aucune note pour l'instant. Pour en écrire une : ${B}$ME -n chmod${N}"
    echo; return 0
  fi
  f=$(resolve "$n") && n=$(basename "$f")
  [[ "$n" =~ ^[A-Za-z0-9._+-]+$ ]] || die "Nom invalide : lettres, chiffres, . _ + - seulement."
  mkdir -p "$NOTES" || die "Impossible de créer $NOTES"
  nf="$NOTES/$n"
  if [ ! -f "$nf" ]; then
    cat > "$nf" <<EOF
# Mes notes sur « $n » : elles s'affichent sous la fiche ($ME $n) et restent après une mise à jour.
# Les lignes qui commencent par # ne s'affichent pas. Écris librement, ou utilise ces formats :
#   commande :: explication     -> affichée comme un exemple
#   ! texte                     -> avertissement, en jaune
#   | texte                     -> ligne de code, affichée telle quelle

EOF
  fi
  ed="${VISUAL:-${EDITOR:-}}"
  if [ -z "$ed" ]; then if command -v nano >/dev/null; then ed=nano; else ed=vi; fi; fi
  $ed "$nf"
  if has_note "$n"; then echo "Note enregistrée. Elle s'affiche avec : ${B}$ME $n${N}"
  else rm -f "$nf"; echo "Note vide : rien n'a été enregistré."; fi
}

version() {
  local v="$VERSION" how="l'installeur, dans ton dossier ($SELF)"
  case "$v" in __PENSE_*) v="dev" ;; esac
  [ "$MODE" = apt ] && how="apt, paquet pense $(dpkg-query -W -f='${Version}' pense 2>/dev/null)"
  echo "$ME · aide-mémoire Linux · version $v · $(cards | wc -l) fiches"
  echo "Installé avec : $how"
  echo "Fiches : $DATA"
  echo "Pannes connues : $(panne_files | wc -l) ($PANNES)"
  echo "Notes perso : $NOTES"
  echo "Version web : $WEB"
}

# Complétion avec Tab : options, noms des fiches et des notes perso
completion() {
  cat <<EOF
_pense_complete() { COMPREPLY=(\$(compgen -W "$OPTS \$(ls "$DATA" 2>/dev/null; ls "\$HOME/.local/share/pense-notes" 2>/dev/null)" -- "\${COMP_WORDS[COMP_CWORD]}")); }
complete -F _pense_complete ${1:-$ME}
EOF
}

# Avec apt, ces actions passent par apt : on explique quoi faire
par_apt() { echo "$ME est installé avec apt (paquet pense)."; echo "$*"; exit 0; }

# Installeur seulement : PATH + complétion dans ~/.bashrc (l'ancien bloc « ref » est retiré)
setup() {
  [ "$MODE" = apt ] && return 0
  local name="${1:-$ME}" rc="$HOME/.bashrc"
  touch "$rc"
  sed -i -e '/^# >>> ref-block >>>$/,/^# <<< ref-block <<<$/d' -e '/^# >>> pense-block >>>$/,/^# <<< pense-block <<<$/d' "$rc"
  { echo "# >>> pense-block >>>"
    echo "# Aide-mémoire « $name » : bloc géré automatiquement, ne pas modifier à la main"
    echo 'case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac'
    completion "$name"
    echo "# <<< pense-block <<<"
  } >> "$rc"
}

rename_cmd() {
  [ "$MODE" = apt ] && par_apt "Avec apt, la commande garde son nom. Pour l'appeler autrement, ajoute un alias :
  echo \"alias ${1:-kesako}='pense'\" >> ~/.bashrc   puis   source ~/.bashrc"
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
  [ "$MODE" = apt ] && par_apt "Il se met à jour avec le reste du système :  sudo apt update && sudo apt upgrade"
  local cache="$HOME/.cache/pense-update.sh" tmp
  mkdir -p "$HOME/.cache"; tmp="$cache.new"
  echo "Téléchargement de la dernière version…"
  if command -v wget >/dev/null; then wget -q -O "$tmp" "$URL"
  elif command -v curl >/dev/null; then curl -fsSL -o "$tmp" "$URL"
  else die "Il faut wget ou curl : sudo apt install wget"; fi \
    || { rm -f "$tmp"; die "Téléchargement impossible. Vérifie la connexion : ping -c 2 raw.githubusercontent.com"; }
  grep -q "__FICHES_END__" "$tmp" && bash -n "$tmp" 2>/dev/null \
    || { rm -f "$tmp"; die "Le fichier téléchargé n'est pas valide, rien n'a été changé."; }
  if [ -f "$cache" ] && cmp -s "$tmp" "$cache" && [ -d "$DATA" ]; then
    rm -f "$tmp"; echo "Déjà à jour ($(cards | wc -l) fiches)."; return
  fi
  mv "$tmp" "$cache"
  # exec : l'installateur remplace ce script pendant qu'il tourne, sans risque
  exec bash "$cache" "$ME"
}

uninstall() {
  [ "$MODE" = apt ] && par_apt "Pour le désinstaller :  sudo apt remove pense
Tes notes restent dans $NOTES."
  rm -f "$SELF" "$HOME/.cache/pense-update.sh"; rm -rf "$DATA" "$PANNES"
  sed -i -e '/^# >>> pense-block >>>$/,/^# <<< pense-block <<<$/d' -e '/^# >>> ref-block >>>$/,/^# <<< ref-block <<<$/d' "$HOME/.bashrc"
  echo "Aide-mémoire désinstallé."
  [ -d "$NOTES" ] && echo "Tes notes personnelles sont gardées dans $NOTES (supprime ce dossier si tu n'en veux plus)."
  return 0
}

usage() {
cat <<EOF

${T}$ME${N} : aide-mémoire des commandes Linux

  ${O}$ME${N}                   toutes les fiches, par thème
  ${O}$ME <commande>${N}        explication, options essentielles et exemples
  ${O}$ME -e <commande>${N}     plus d'exemples
  ${O}$ME -o <commande>${N}     toutes les options utiles
  ${O}$ME -a <commande>${N}     tout d'un coup
  ${O}$ME -s <mots>${N}         chercher dans toutes les fiches, accents facultatifs (ex. : $ME -s mot de passe)
  ${O}$ME -t${N}                les thèmes, avec leur numéro
  ${O}$ME -l <thème>${N}        les fiches d'un thème (ex. : $ME -l 14  ou  $ME -l reseau)
  ${O}$ME -q [thème]${N}        quiz de révision, sur tout ou sur un thème (ex. : $ME -q droits)
  ${O}$ME -d "message"${N}      dépannage : colle un message d'erreur, obtiens la cause et quoi faire
  ${O}$ME -d${N}                les pannes connues ($ME -d <commande> : celles d'une commande)
  ${O}$ME -n <commande>${N}     écrire tes propres notes, affichées sous la fiche ($ME -n seul : la liste)
$(if [ "$MODE" = apt ]; then
  echo "  ${O}$ME --version${N}         version installée"
  echo "  Installé avec apt : mise à jour avec ${B}sudo apt update && sudo apt upgrade${N},"
  echo "  désinstallation avec ${B}sudo apt remove pense${N} (tes notes sont gardées)."
else
  echo "  ${O}$ME --update${N}          mettre à jour (nouvelles fiches, corrections)"
  echo "  ${O}$ME --version${N}         version installée"
  echo "  ${O}$ME --rename <nom>${N}    renommer la commande (ex. : $ME --rename kesako)"
  echo "  ${O}$ME --uninstall${N}       tout désinstaller (tes notes sont gardées)"
fi)

  Astuce : la touche Tab complète les noms de commandes.
  Sur ton téléphone : $WEB
  Fiches : $DATA
  Notes  : $NOTES

EOF
}

# Affichage : page par page si c'est long (q pour quitter), direct sinon
pager() { if [ -t 1 ] && command -v less >/dev/null; then less -RFX; else cat; fi; }

main() {
  case "$1" in
    "")             list_all ;;
    -l|--list)      list_all "${*:2}" ;;
    -t|--themes)    themes ;;
    -e|--exemples|-ex|--ex)  show_ex "$2" ;;    # -ex, -op : anciens noms, toujours acceptés
    -o|--options|-op|--op)   show_op "$2" ;;
    -a|--all)       show_all "$2" ;;
    -s|--search)    search "${*:2}" ;;
    -d|--debug)     diagnose "${*:2}" ;;
    -*)             die "Option inconnue : $1 (tape $ME -h)" ;;
    *)              show_base "$1" ;;
  esac
}

case "$1" in
  -h|--help)      usage ;;
  -v|--version)   version ;;
  -q|--quiz)      quiz "${*:2}" ;;
  -n|--note)      edit_note "$2" ;;
  --rename)       rename_cmd "$2" ;;
  --setup)        setup "$2" ;;
  --completion)   completion "$2" ;;
  --update)       update ;;
  --uninstall)    uninstall ;;
  *)              main "$@" | pager ;;
esac
