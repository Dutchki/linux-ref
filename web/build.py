#!/usr/bin/env python3
"""Fabrique la version web de pense (dossier site/) à partir des mêmes fichiers que
l'outil du terminal : fiches/, pannes/ et alias.txt.
Le dépôt apt (site/apt/, site/pense.sources) est ajouté par paquet/build-apt.sh.

Usage :  python3 web/build.py [dossier_de_sortie]      (par défaut : site/)
Sur GitHub, c'est fait automatiquement à chaque modification (onglet Actions).
"""
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(ROOT, 'web')
OUT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(ROOT, 'site')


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
    for k, v in secs.items():
        while v and not v[-1].strip():
            v.pop()
        while v and not v[0].strip():
            v.pop(0)
    return secs


def listdir(d):
    return sorted(n for n in os.listdir(d) if not n.startswith('.'))


def main():
    themes, cards = {}, {}
    for name in listdir(os.path.join(ROOT, 'fiches')):
        s = sections(os.path.join(ROOT, 'fiches', name))
        cat = (s.get('cat') or ['99 Autres'])[0]
        num, _, theme = cat.partition(' ')
        themes[num] = theme
        cards[name] = {
            'cat': num,
            'desc': ' '.join(s.get('desc', [])),
            'syn': ' '.join(s.get('syntaxe', [])),
            'base': s.get('base', []),
            'exemple': s.get('exemple', []),
            'ex': s.get('ex', []),
            'op': s.get('op', []),
            'voir': ' '.join(s.get('voir', [])),
        }

    alias = {}
    with open(os.path.join(ROOT, 'alias.txt'), encoding='utf-8') as f:
        for line in f:
            parts = line.split()
            if len(parts) == 2 and not line.startswith('#') and parts[1] in cards:
                alias[parts[0]] = parts[1]

    pannes = {}
    for pid in listdir(os.path.join(ROOT, 'pannes')):
        s = sections(os.path.join(ROOT, 'pannes', pid))
        pannes[pid] = {
            'motifs': [m for m in s.get('motif', []) if m.strip()],
            'cause': ' '.join(s.get('cause', [])),
            'sol': s.get('solution', []),
            'fiches': [c for c in re.split(r'[ ,]+', ' '.join(s.get('fiches', []))) if c],
        }

    # Version : empreinte du contenu ; date : dernier commit (sinon aujourd'hui)
    h = hashlib.sha256()
    for d in ('fiches', 'pannes'):
        for n in listdir(os.path.join(ROOT, d)):
            with open(os.path.join(ROOT, d, n), 'rb') as f:
                h.update(f.read())
    for n in ('alias.txt', 'web/index.template.html', 'web/sw.template.js'):
        with open(os.path.join(ROOT, n), 'rb') as f:
            h.update(f.read())
    version = h.hexdigest()[:7]
    try:
        date = subprocess.check_output(['git', '-C', ROOT, 'log', '-1', '--format=%cs'],
                                       stderr=subprocess.DEVNULL, text=True).strip()
    except Exception:
        date = ''
    date = date or datetime.date.today().isoformat()

    data = {
        'version': version, 'date': date,
        'repo': 'https://github.com/Dutchki/pense',
        'install': 'wget -qO- https://pense.aslak.fr/install | bash',
        'user': 'wget -qO- https://raw.githubusercontent.com/Dutchki/pense/main/install-pense.sh | bash',
        'apt': [
            'sudo wget -O /etc/apt/sources.list.d/pense.sources https://pense.aslak.fr/pense.sources'
            ' :: ajoute le dépôt de pense aux sources d\'apt (son adresse et la clé qui vérifie la signature)',
            'sudo apt update :: apt relit les listes de paquets, dont celle de pense',
            'sudo apt install pense :: installe pense ; ensuite, sudo apt upgrade le tient à jour',
        ],
        'themes': themes, 'cards': cards, 'alias': alias, 'pannes': pannes,
    }
    js = json.dumps(data, ensure_ascii=False, separators=(',', ':')).replace('</', '<\\/')

    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(WEB, 'index.template.html'), encoding='utf-8') as f:
        page = f.read()
    page = page.replace('__DATA__', js).replace('__VERSION__', version)
    with open(os.path.join(OUT, 'index.html'), 'w', encoding='utf-8') as f:
        f.write(page)
    with open(os.path.join(WEB, 'sw.template.js'), encoding='utf-8') as f:
        sw = f.read().replace('__VERSION__', version)
    with open(os.path.join(OUT, 'sw.js'), 'w', encoding='utf-8') as f:
        f.write(sw)
    for n in ('manifest.webmanifest', 'icon-192.png', 'icon-512.png', 'apple-touch-icon.png', 'favicon.svg', 'install'):
        shutil.copy(os.path.join(WEB, 'static', n), os.path.join(OUT, n))
    # GitHub Pages : servir les fichiers tels quels
    open(os.path.join(OUT, '.nojekyll'), 'w').close()

    print(f'OK -> {OUT} : {len(cards)} fiches, {len(pannes)} pannes, {len(alias)} alias, '
          f'version {version}, {os.path.getsize(os.path.join(OUT, "index.html")) // 1024} Ko')


if __name__ == '__main__':
    main()
