#!/usr/bin/env python3
"""Makes the app's fonts in assets/fonts from the Google Fonts sources.

Same families and weights as the web app (css/fonts.css). Figtree, Sora and Noto Kufi Arabic come as
variable fonts: each weight the app uses is cut out as a static file, so Flutter picks it by
FontWeight. IBM Plex Sans Arabic already comes in static weights and is copied as is.

Needs fontTools: python3 -m pip install fonttools==4.69.1
Run from the repo root:
  python3 tools/make_fonts.py              downloads the sources (google/fonts at a fixed commit)
  python3 tools/make_fonts.py --src DIR    uses sources already downloaded into DIR
The sources are checked against SHA-256 sums and the output carries no time stamp, so every run
writes the same bytes.
"""
import argparse
import hashlib
import json
import os
import sys
import tempfile
import urllib.request

from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

COMMIT = '731277002495d04cd9790f1ae3eddd88ec55a887'
BASE = f'https://raw.githubusercontent.com/google/fonts/{COMMIT}/ofl/'

# (path in google/fonts, file name, SHA-256)
SOURCES = [
    ('figtree/Figtree%5Bwght%5D.ttf', 'Figtree-VF.ttf', '26ad3db9b31ff7dde67a91ff515d022d2f495cd506590699cf264f0bfe6fb714'),
    ('figtree/OFL.txt', 'OFL-Figtree.txt', '140d37233e7f3ce7313798befa9600893bcceaf41a55fa0fa5ad52f7f657a268'),
    ('sora/Sora%5Bwght%5D.ttf', 'Sora-VF.ttf', '84ff7096ae3ec6c8be47d906d1a0ba4de7f2ce78c615275c77301964a316e16c'),
    ('sora/OFL.txt', 'OFL-Sora.txt', 'ba0b9729c9428ba79a0459ab8ec575791b51509dbec213e383d0316d37fec299'),
    ('notokufiarabic/NotoKufiArabic%5Bwght%5D.ttf', 'NotoKufiArabic-VF.ttf', '494f6b61469d7a02a2d63f0fc4930bb007388d8cfe551de5eb98354e100889f3'),
    ('notokufiarabic/OFL.txt', 'OFL-NotoKufiArabic.txt', '07fc70bfeb985cc1a87a8587d0a0c80bab11c86c9dc3fd95b6f0cb332f983e96'),
    ('ibmplexsansarabic/IBMPlexSansArabic-Regular.ttf', 'IBMPlexSansArabic-Regular.ttf', '6f611412270a132bbac838da9259d4c68569b4175f3b3b8fa3fa36a30b56dab9'),
    ('ibmplexsansarabic/IBMPlexSansArabic-Medium.ttf', 'IBMPlexSansArabic-Medium.ttf', 'b8363ab9f733dfa4f8e96b8b2102c24b5cf4110fb96d1d3d9a9412f6fb49cf74'),
    ('ibmplexsansarabic/IBMPlexSansArabic-SemiBold.ttf', 'IBMPlexSansArabic-SemiBold.ttf', '597bd5502e5997be4414e4c9c88834b30ff3784250c84f20bce2b20e53ebd467'),
    ('ibmplexsansarabic/IBMPlexSansArabic-Bold.ttf', 'IBMPlexSansArabic-Bold.ttf', '691e0c891a38637ae6bbdb69700f8042cb0724a137bee615068ffdb92244f61f'),
    ('ibmplexsansarabic/OFL.txt', 'OFL-IBMPlexSansArabic.txt', '7e6b2818edbd8f6a01ae80641cc8f16a51080d08fb4e532be3a0b6f74adb07da'),
]

STYLE = {400: 'Regular', 500: 'Medium', 600: 'SemiBold', 700: 'Bold'}

# family name, file prefix, variable source or static sources by weight, weights
VARIABLE = [
    ('Figtree', 'Figtree', 'Figtree-VF.ttf', [400, 500, 600, 700]),
    ('Sora', 'Sora', 'Sora-VF.ttf', [500, 600, 700]),
    ('Noto Kufi Arabic', 'NotoKufiArabic', 'NotoKufiArabic-VF.ttf', [500, 600, 700]),
]
STATIC = [('IBM Plex Sans Arabic', 'IBMPlexSansArabic', {w: f'IBMPlexSansArabic-{s}.ttf' for w, s in STYLE.items()})]


def sha256(path):
    with open(path, 'rb') as f:
        return hashlib.sha256(f.read()).hexdigest()


def fetch(src):
    for remote, name, digest in SOURCES:
        path = os.path.join(src, name)
        if not os.path.exists(path):
            with urllib.request.urlopen(BASE + remote, timeout=60) as r, open(path, 'wb') as f:
                f.write(r.read())
        if sha256(path) != digest:
            sys.exit(f'{name}: not the expected file (SHA-256 {sha256(path)})')


def rename(font, family, weight):
    """Names a static cut like Google Fonts names its static files, and marks its weight."""
    style = STYLE[weight]
    ribbi = style in ('Regular', 'Bold')
    ps = f"{family.replace(' ', '')}-{style}"
    name = font['name']
    version = (name.getDebugName(5) or '').split(';')[0].replace('Version ', '')
    names = {
        1: family if ribbi else f'{family} {style}',
        2: style if ribbi else 'Regular',
        3: f"{version};{font['OS/2'].achVendID.strip()};{ps}",
        4: f'{family} {style}',
        6: ps,
    }
    if not ribbi:
        names[16], names[17] = family, style
    where = {(r.platformID, r.platEncID, r.langID) for r in name.names if r.nameID == 1}
    for nid in (1, 2, 3, 4, 6, 16, 17, 21, 22, 25):
        name.removeNames(nameID=nid)
    for nid, value in names.items():
        for p, e, lang in sorted(where):
            name.setName(value, nid, p, e, lang)
    os2 = font['OS/2']
    os2.usWeightClass = weight
    os2.fsSelection = (os2.fsSelection & ~0b1100001) | (1 << 5 if weight == 700 else 1 << 6)
    font['head'].macStyle = (font['head'].macStyle & ~0b11) | (1 if weight == 700 else 0)
    if 'STAT' in font:
        del font['STAT']


def make(src, out):
    os.makedirs(out, exist_ok=True)
    written = []
    for family, prefix, vf, weights in VARIABLE:
        for w in weights:
            font = TTFont(os.path.join(src, vf), recalcTimestamp=False)
            instancer.instantiateVariableFont(font, {'wght': w}, inplace=True)
            rename(font, family, w)
            path = os.path.join(out, f'{prefix}-{w}.ttf')
            font.save(path)
            written.append((family, w, path))
    for family, prefix, files in STATIC:
        for w, name in files.items():
            path = os.path.join(out, f'{prefix}-{w}.ttf')
            with open(os.path.join(src, name), 'rb') as f, open(path, 'wb') as g:
                g.write(f.read())
            written.append((family, w, path))
    for _, name, _ in SOURCES:
        if name.startswith('OFL-'):
            with open(os.path.join(src, name), 'rb') as f, open(os.path.join(out, name), 'wb') as g:
                g.write(f.read())
    return written


def check(written):
    for family, w, path in written:
        font = TTFont(path)
        assert 'fvar' not in font, path
        assert font['OS/2'].usWeightClass == w, path
        assert (font['name'].getDebugName(16) or font['name'].getDebugName(1)) == family, path
        print(f'{os.path.basename(path)}: {family} {w}, {os.path.getsize(path)} bytes')


def coverage(out):
    """Letters of the app's texts that neither font of a stack has (the phone's own fonts draw them)."""
    letters = set()
    for name in os.listdir('assets/i18n'):
        with open(os.path.join('assets/i18n', name), encoding='utf-8') as f:
            for value in json.load(f).values():
                letters.update(value)
    for label, files in [('text', ['Figtree-400.ttf', 'IBMPlexSansArabic-400.ttf']),
                         ('display', ['Sora-600.ttf', 'NotoKufiArabic-600.ttf'])]:
        have = set()
        for f in files:
            have.update(TTFont(os.path.join(out, f)).getBestCmap())
        missing = sorted(c for c in letters if ord(c) not in have and not c.isspace())
        print(f'{label} fonts lack: ' + (' '.join(f'U+{ord(c):04X}' for c in missing) or 'nothing'))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--src', help='folder with the downloaded sources (default: download them)')
    ap.add_argument('--out', default='assets/fonts')
    args = ap.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        src = args.src or tmp
        fetch(src)
        written = make(src, args.out)
    check(written)
    coverage(args.out)


if __name__ == '__main__':
    main()
