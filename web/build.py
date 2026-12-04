#!/usr/bin/env python3
"""Fabrique la version web de pense (dossier site/) : le guide de révision.

Tout vient des mêmes fichiers que la commande du terminal (fiches/, pannes/,
alias.txt), plus ce qui est propre au guide, dans guide/ :
  guide/chapitres/NN-nom  libellé court, sous-titre, « À retenir » et schémas
  guide/pieges.html       les pièges rencontrés en TP
  guide/recettes          les « Je veux… »
  guide/vu                les fiches vues en cours
  guide/tp.json           les questions de TP des cartes de révision
Le dépôt apt (site/apt/, site/pense.sources) est ajouté par paquet/build-apt.sh.

Usage :  python3 web/build.py [dossier_de_sortie]      (par défaut : site/)
"""
import datetime
import hashlib
import html
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(ROOT, 'web')
GUIDE = os.path.join(ROOT, 'guide')
OUT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(ROOT, 'site')
SITE = 'https://pense.aslak.fr'
REPO = 'https://github.com/Dutchki/pense'


def esc(s):
    return html.escape(s, quote=True)


def plural(n, mot):
    return f'{n} {mot}{"s" if n > 1 else ""}'


def sections(path):
    """Découpe un fichier « @@section » en {section: [lignes]} (lignes vides du bord retirées)."""
    secs, cur = {}, None
    with open(path, encoding='utf-8') as f:
        for line in f.read().split('\n'):
            if line.startswith('@@'):
                cur = line[2:].strip()
                secs.setdefault(cur, [])
            elif cur is not None:
                secs[cur].append(line.rstrip())
    for v in secs.values():
        while v and not v[-1].strip():
            v.pop()
        while v and not v[0].strip():
            v.pop(0)
    return secs


def listdir(d):
    return sorted(n for n in os.listdir(d) if not n.startswith('.'))


# ---------------------------------------------------------------- données
cards, themes = {}, {}
for name in listdir(os.path.join(ROOT, 'fiches')):
    s = sections(os.path.join(ROOT, 'fiches', name))
    num, _, theme = (s.get('cat') or ['99 Autres'])[0].partition(' ')
    themes[num] = theme
    cards[name] = {
        'c': num, 'desc': ' '.join(s.get('desc', [])), 'syn': ' '.join(s.get('syntaxe', [])),
        'base': s.get('base', []), 'exemple': s.get('exemple', []), 'ex': s.get('ex', []),
        'op': s.get('op', []), 'voir': [v.strip() for v in ' '.join(s.get('voir', [])).split(',') if v.strip()],
    }

alias = {}
with open(os.path.join(ROOT, 'alias.txt'), encoding='utf-8') as f:
    for line in f:
        parts = line.split()
        if len(parts) == 2 and not line.startswith('#') and parts[1] in cards:
            alias[parts[0]] = parts[1]


def resolve(w):
    w = w.lower()
    if w in cards:
        return w
    if w in alias:
        return alias[w]
    b = w.split('.')[0]
    return b if b in cards else None


pannes = {}
for pid in listdir(os.path.join(ROOT, 'pannes')):
    s = sections(os.path.join(ROOT, 'pannes', pid))
    fl = [c for c in re.split(r'[ ,]+', ' '.join(s.get('fiches', []))) if c]
    first = next((resolve(c) for c in fl if resolve(c)), None)
    pannes[pid] = {
        'motifs': [m for m in s.get('motif', []) if m.strip()], 'cause': ' '.join(s.get('cause', [])),
        'sol': s.get('solution', []), 'fiches': fl, 'c': cards[first]['c'] if first else '99',
    }

chapters = {}
for fn in listdir(os.path.join(GUIDE, 'chapitres')):
    num, _, slug = fn.partition('-')
    s = sections(os.path.join(GUIDE, 'chapitres', fn))
    chapters[num] = {'slug': slug, 'court': ' '.join(s.get('court', [])),
                     'sous': ' '.join(s.get('sous-titre', [])), 'ess': '\n'.join(s.get('essentiel', []))}
missing = sorted(set(themes) - set(chapters))
if missing:
    sys.exit(f'Il manque guide/chapitres/ pour le(s) thème(s) {", ".join(missing)}')

with open(os.path.join(GUIDE, 'vu'), encoding='utf-8') as f:
    vu = {l.strip() for l in f if l.strip() and not l.startswith('#')}

recettes, cur = [], None
with open(os.path.join(GUIDE, 'recettes'), encoding='utf-8') as f:
    for line in f.read().split('\n'):
        line = line.rstrip()
        if line.startswith('== '):
            m = re.match(r'== (.*?)\s*\(([^,()]+)(?:,\s*(\d\d))?\)\s*$', line)
            if not m:
                sys.exit(f'guide/recettes : titre mal formé -> {line}')
            fi = resolve(m.group(2)) or m.group(2)
            cur = {'titre': m.group(1), 'f': fi, 'c': m.group(3) or cards.get(fi, {}).get('c', ''), 'lignes': [], 'notes': []}
            recettes.append(cur)
        elif cur is not None and line:
            if line.startswith('# '):
                cur['notes'].append(line[2:])
            else:
                cur['lignes'].append(line)

with open(os.path.join(GUIDE, 'tp.json'), encoding='utf-8') as f:
    tp = json.load(f)
with open(os.path.join(GUIDE, 'pieges.html'), encoding='utf-8') as f:
    pieges = re.sub(r'<!--.*?-->', '', f.read(), flags=re.S).strip()


# ---------------------------------------------------------------- rendu
def kind(l):
    if re.match(r'\|\s+::\s', l):          # l'option « | » (le tube), pas une ligne de code
        return 'item'
    return 'warn' if l.startswith('! ') else 'note' if l.startswith('# ') else 'raw' if l.startswith('| ') or l == '|' else 'item'


def split2(l):
    a, _, b = l.partition(' :: ')
    return a.strip(), b.strip()


def cl(cmd, expl=''):
    return (f'<div class="cl" role="button" tabindex="0"><code><b>$</b>{esc(cmd)}</code>'
            + (f'<span>{esc(expl)}</span>' if expl else '') + '</div>')


def lit(lines):
    return ('<div class="litw"><button type="button" class="cpb">Copier</button><pre class="lit">'
            + esc('\n'.join(lines)) + '</pre></div>')


def opts(lines, cls):
    """Options et repères : « opt :: explication », notes, avertissements, lignes de code."""
    out, raw = [], []
    for l in lines + ['']:
        k = kind(l) if l else ''
        if k == 'raw':
            raw.append(l[2:]); continue
        if raw:
            out.append(f'<pre class="olit">{esc(chr(10).join(raw))}</pre>'); raw = []
        if not l:
            continue
        if k == 'warn':
            out.append(f'<p class="warn">{esc(l[2:])}</p>')
        elif k == 'note':
            out.append(f'<p class="note">{esc(l[2:])}</p>')
        elif ' :: ' in l:
            a, b = split2(l)
            out.append(f'<div class="o"><code>{esc(a)}</code><span>{esc(b)}</span></div>')
        else:
            out.append(f'<p class="note">{esc(l)}</p>')
    return f'<div class="opts {cls}">' + ''.join(out) + '</div>'


def terminal(lines, sortie=False, texte=False):
    """Exemples : un terminal ; les avertissements passent dessous, en jaune.
    sortie : « > ligne » = ce qu'affiche la commande ; texte : une ligne sans « :: » est une phrase."""
    term, after, raw = [], [], []
    for l in lines + ['']:
        k = kind(l) if l else ''
        if k == 'raw':
            raw.append(l[2:]); continue
        if raw:
            term.append(lit(raw)); raw = []
        if not l:
            continue
        if k == 'warn':
            after.append(f'<p class="warn">{esc(l[2:])}</p>')
        elif k == 'note':
            term.append(f'<div class="cm">{esc(l)}</div>')
        elif sortie and l.startswith('> '):
            term.append(f'<div class="out">{esc(l[2:])}</div>')
        elif texte and ' :: ' not in l:
            term.append(f'<div class="cm"># {esc(l)}</div>')
        else:
            term.append(cl(*split2(l)))
    return (f'<div class="t">{"".join(term)}</div>' if term else '') + ''.join(after)


def count_cmds(lines):
    n, prev = 0, ''
    for l in lines:
        k = kind(l)
        if k == 'item' or (k == 'raw' and prev != 'raw'):
            n += 1
        prev = k
    return n


def links(names):
    out = []
    for n in names:
        r = resolve(n.split()[0])
        out.append(f'<a href="#f-{r}">{esc(n)}</a>' if r else f'<span>{esc(n)}</span>')
    return ', '.join(out)


pannes_de = {}
for pid, p in pannes.items():
    for c in p['fiches']:
        r = resolve(c)
        if r:
            pannes_de.setdefault(r, []).append(pid)


def fiche(n):
    c = cards[n]
    dvu = ' data-vu="1"' if n in vu else ''
    h = [f'<article class="fiche" id="f-{n}" data-n="{n}" data-c="{c["c"]}"{dvu}>',
         f'<header class="fh"><h3><code>{esc(n)}</code></h3>' + ('<span class="vu">vu en cours</span>' if n in vu else '')
         + '<span class="st"><button type="button" class="s-ok" data-set="ok" aria-pressed="false">Je sais</button>'
           '<button type="button" class="s-rev" data-set="rev" aria-pressed="false">À revoir</button></span></header>',
         f'<p class="desc">{esc(c["desc"])}</p>']
    if c['syn']:
        h.append(f'<p class="syn"><span class="lab">Synopsis</span><code>{esc(c["syn"])}</code></p>')
    if c['base']:
        h.append('<span class="lab">Options et repères</span>' + opts(c['base'], 'base'))
    if c['exemple']:
        h.append('<span class="lab">Exemples</span>' + terminal(c['exemple']))
    if c['ex'] or c['op']:
        ne, no = count_cmds(c['ex']), sum(1 for l in c['op'] if ' :: ' in l and kind(l) == 'item')
        what = ', '.join(x for x in (plural(ne, 'exemple') if ne else '', plural(no, 'option') if no else '') if x)
        h.append(f'<details class="more"><summary>Aller plus loin{" : " + what if what else ""}</summary>'
                 + ('<span class="lab">Autres exemples</span>' + terminal(c['ex']) if c['ex'] else '')
                 + ('<span class="lab">Autres options</span>' + opts(c['op'], 'more-o') if c['op'] else '')
                 + '</details>')
    if n in pannes_de:
        h.append('<p class="errs"><span>Erreurs fréquentes :</span> '
                 + ' · '.join(f'<a href="#p-{pid}">{esc(pannes[pid]["motifs"][0])}</a>' for pid in sorted(pannes_de[n])) + '</p>')
    if c['voir']:
        h.append(f'<p class="voir"><span>Voir aussi :</span> {links(c["voir"])}</p>')
    return ''.join(h) + '</article>'


def panne(pid):
    p = pannes[pid]
    m = p['motifs']
    return (f'<article class="panne" id="p-{pid}" data-c="{p["c"]}" data-m="{esc(m[0])}" data-ms="{esc(chr(10).join(m))}">'
            f'<p class="pm">{esc(m[0])}</p>'
            + (f'<p class="palt">Aussi : {esc(" · ".join(m[1:]))}</p>' if len(m) > 1 else '')
            + f'<p class="cause">{esc(p["cause"])}</p>' + terminal(p['sol'], texte=True)
            + f'<p class="voir"><span>Fiches :</span> {links(p["fiches"])}</p></article>')


def recette(r):
    return (f'<article class="recette" data-c="{r["c"]}" data-f="{esc(r["f"])}"><h3>{esc(r["titre"])}</h3>'
            + terminal(r['lignes'], sortie=True)
            + ''.join(f'<p class="note">{esc(n)}</p>' for n in r['notes']) + '</article>')


nums = sorted(themes)
par_chap = {c: sorted(n for n in cards if cards[n]['c'] == c) for c in nums}

chap_html = []
for c in nums:
    ch, fs = chapters[c], par_chap[c]
    chap_html.append(
        f'<section class="ch" id="{ch["slug"]}" data-c="{c}"><header class="ch-h"><div><h2>{esc(themes[c])}</h2>'
        f'<p class="ch-sub">{esc(ch["sous"])}</p></div><div class="ch-side"><span class="prog" aria-hidden="true"><i></i></span>'
        f'<span class="prog-t">0 / {len(fs)} sues</span><button type="button" class="btn sm" data-revise="{c}">Réviser ce chapitre</button></div></header>'
        f'<div class="ess">{ch["ess"]}</div><div class="cards">' + ''.join(fiche(n) for n in fs) + '</div></section>')

map_rows = ''.join(
    f'<div class="mrow"><a class="ml" href="#{chapters[c]["slug"]}">{esc(chapters[c]["court"])}</a><div class="cells">'
    + ''.join(f'<a class="cell{" sn" if n in vu else ""}" href="#f-{n}" data-n="{n}" aria-label="{n}" title="{n}"></a>' for n in par_chap[c])
    + '</div></div>' for c in nums)

nav = ('<a href="#pieges">Pièges</a>' + ''.join(f'<a href="#{chapters[c]["slug"]}">{esc(chapters[c]["court"])}</a>' for c in nums)
       + '<a href="#je-veux">Je veux…</a><a href="#depannage">Messages d\'erreur</a><a href="#installer">Installer</a>')

INSTALL = f'wget -qO- {SITE}/install | bash'
APT = [f'sudo wget -O /etc/apt/sources.list.d/pense.sources {SITE}/pense.sources :: ajoute le dépôt de pense (son adresse et la clé qui vérifie la signature)',
       'sudo apt update :: apt relit les listes de paquets',
       'sudo apt install pense :: installe pense ; sudo apt upgrade le tient à jour']
USER = 'wget -qO- https://raw.githubusercontent.com/Dutchki/pense/main/install-pense.sh | bash :: puis source ~/.bashrc ; mise à jour : pense --update'

main_html = (
    '<section class="sec" id="pieges"><div class="sec-h"><h2>Les pièges rencontrés en TP</h2>'
    '<p>Les erreurs déjà faites ensemble, à ne plus refaire.</p></div>'
    f'<div class="pieges">{pieges}</div></section>'
    + ''.join(chap_html)
    + '<section class="sec sec-x" id="je-veux"><div class="sec-h"><h2>Je veux… : la tâche, puis la commande</h2>'
      '<p>Quand tu sais ce que tu veux faire mais pas quelle commande taper.</p></div>'
      '<div class="recettes">' + ''.join(recette(r) for r in recettes) + '</div></section>'
    + '<section class="sec sec-x" id="depannage"><div class="sec-h"><h2>Messages d\'erreur : la cause et quoi faire</h2>'
      f'<p>Les {len(pannes)} pannes connues de pense (<code>pense -d</code>), rangées par chapitre. '
      'Colle un message d\'erreur entier dans la recherche : pense retrouve la panne.</p></div>'
      '<div class="pannes">' + ''.join(panne(pid) for pid in sorted(pannes, key=lambda x: (pannes[x]['c'], x))) + '</div></section>'
    + '<section class="sec" id="installer"><div class="sec-h"><h2>pense dans ton terminal</h2>'
      '<p>Les mêmes fiches, avec la commande <code>pense</code> : <code>pense chmod</code>, <code>pense -d "message"</code>, '
      '<code>pense -q</code>. Une ligne l\'installe : avec apt si tu as sudo (mises à jour avec le système), sinon dans ton dossier.</p></div>'
      '<div class="recettes"><article class="inst"><h3>En une ligne</h3>'
    + terminal([INSTALL + " :: télécharge le script d'installation et le lance"])
    + '</article><article class="inst"><h3>Avec apt, pas à pas</h3>' + terminal(APT)
    + '</article><article class="inst"><h3>Sans root, juste pour ton compte</h3>' + terminal([USER])
    + f'</article></div></section>'
)

# ---------------------------------------------------------------- page
h = hashlib.sha256()
for d in ('fiches', 'pannes'):
    for n in listdir(os.path.join(ROOT, d)):
        with open(os.path.join(ROOT, d, n), 'rb') as f:
            h.update(f.read())
for d, _, fs in sorted(os.walk(GUIDE)):
    for n in sorted(fs):
        with open(os.path.join(d, n), 'rb') as f:
            h.update(f.read())
for n in ('alias.txt', 'web/build.py', 'web/index.template.html', 'web/sw.template.js'):
    with open(os.path.join(ROOT, n), 'rb') as f:
        h.update(f.read())
version = h.hexdigest()[:7]
try:
    date = subprocess.check_output(['git', '-C', ROOT, 'log', '-1', '--format=%cs'], stderr=subprocess.DEVNULL, text=True).strip()
except Exception:
    date = ''
date = date or datetime.date.today().isoformat()

extra = json.dumps({'tp': tp, 'alias': alias, 'chap': {c: themes[c] for c in nums}},
                   ensure_ascii=False, separators=(',', ':')).replace('</', '<\\/')
values = {
    '__LEAD__': (f'Les {len(cards)} fiches de pense en {len(nums)} chapitres, avec l\'essentiel à retenir, les pièges des TP '
                 f'et {len(pannes)} messages d\'erreur expliqués. Teste-toi avec les cartes : ce que tu rates revient en priorité.'),
    '__NTP__': str(len(tp)), '__NVU__': str(len(vu & set(cards))), '__NALL__': str(len(cards)),
    '__MAP__': map_rows, '__NAV__': nav, '__MAIN__': main_html, '__EXTRA__': extra,
    '__VERSION__': version, '__DATE__': date, '__REPO__': REPO,
}
with open(os.path.join(WEB, 'index.template.html'), encoding='utf-8') as f:
    page = f.read()
for k, v in values.items():
    page = page.replace(k, v)

os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, 'index.html'), 'w', encoding='utf-8') as f:
    f.write(page)
with open(os.path.join(WEB, 'sw.template.js'), encoding='utf-8') as f:
    sw = f.read().replace('__VERSION__', version)
with open(os.path.join(OUT, 'sw.js'), 'w', encoding='utf-8') as f:
    f.write(sw)
for n in ('manifest.webmanifest', 'icon-192.png', 'icon-512.png', 'apple-touch-icon.png', 'favicon.svg', 'install'):
    shutil.copy(os.path.join(WEB, 'static', n), os.path.join(OUT, n))
open(os.path.join(OUT, '.nojekyll'), 'w').close()    # GitHub Pages : servir les fichiers tels quels

print(f'OK -> {OUT} : {len(cards)} fiches, {len(pannes)} pannes, {len(recettes)} « Je veux… », {len(tp)} questions de TP, '
      f'version {version}, {os.path.getsize(os.path.join(OUT, "index.html")) // 1024} Ko')
