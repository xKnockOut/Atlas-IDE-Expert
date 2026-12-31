#!/usr/bin/env python3
"""Stand der Entwicklung (höchster Branch Prepare/v*, ohne einen solchen main-merging) in den aktuellen
Branch mergen und die wiederkehrenden Konflikte selbst lösen.

Parallele Pull Requests ändern immer dieselben Stellen. Dieses Skript löst davon, was
sich ohne Urteil lösen lässt, und lässt alles andere als Konflikt stehen:

- Erzeugte Dateien (Einstellungsdoku, Regeldoku, Schema- und Katalog-Units, Testprojekte): Stand des
  Integrationsbranches übernehmen und danach mit Update-ConfigDoc.ps1, Update-RuleCatalog.ps1 und
  Update-TestProjects.ps1 neu erzeugen. Von Hand gelöst wären sie sofort wieder veraltet.
  Auf Prepare/** bleibt es beim übernommenen Stand: Dort erzeugt sie die CI, ein Pull Request ändert sie nicht.
- Reine Ergänzungen beider Seiten an derselben Stelle (Listen in .dpr/.dpk/.dproj,
  Tools/Linux/FpcTests.txt, Tabellenzeilen und Aufzählungen in Markdown): beide behalten, erst
  die eigenen Zeilen, dann die fremden; doppelte Zeilen nur einmal.
- Zeilen in Markdown, die sich nur in Zahlen unterscheiden (Regelzahlen im README):
  Stand des Integrationsbranches, die Zahlen erzeugt Update-RuleCatalog.ps1 neu.
- Die Baseline wortgleicher Rümpfe (atlas-duplicates.json): Stand des Integrationsbranches,
  danach mit AtlasServer --check . --check-duplicates --update-baseline neu geschrieben
  (Output/Linux64/Bin/AtlasServer oder AtlasServer im PATH). Gruppen, die dabei gegenüber dem
  Integrationsbranch neu sind oder wachsen, nennt das Skript: Sie stammen aus dem eigenen Branch,
  und Tools/Check-Baselines.ps1 lässt sie in der CI nur mit „Neue Kopien: …“ im Pull Request durch.
- Die Liste der Aufwärm-Routinen (Tools/TestWarmUps.baseline.json): Stand des
  Integrationsbranches, danach mit Check-TestWarmUps.ps1 -Update aus dem Quelltext neu geschrieben.

Was übrig bleibt (geänderte Zeilen auf beiden Seiten, Quelltext, JSON), meldet das
Skript; der Merge bleibt dann offen.

Aufruf aus dem Wurzelordner des Repositorys:

    python3 Tools/Merge-Integration.py              # Stand der Entwicklung einmergen
    python3 Tools/Merge-Integration.py --ziel main  # anderer Branch
    python3 Tools/Merge-Integration.py --kein-commit
    python3 Tools/Merge-Integration.py --selbsttest

Liegen auf origin/<eigener Branch> neue Commits, die hier fehlen, mergt das Skript sie zuerst ein; der
nächste Push geht dann ohne „non-fast-forward“ durch.

Exit-Code 0: gemergt (oder nichts zu tun), 1: Konflikte bleiben, 2: Dateien müssen noch
neu erzeugt werden (pwsh fehlt), 3: Vorbedingung verletzt.
"""

import argparse
import fnmatch
import json
import os
import re
import shutil
import subprocess
import sys

# Erzeugte Dateien und das Werkzeug, das sie schreibt.
ABGELEITET = [
    ('docs/Konfiguration.md', 'config'),
    ('docs/en/Configuration.md', 'config'),
    ('docs/Einstellungen.md', 'config'),
    ('docs/en/Settings.md', 'config'),
    ('Packages/Atlas.Plugin/Source/Settings/Atlas.Plugin.Settings.SchemaData.pas', 'config'),
    ('Packages/Atlas.Plugin/Source/Settings/Atlas.Plugin.Settings.PluginSchemaData.pas', 'config'),
    ('Packages/Atlas.Plugin/Source/Settings/Atlas.Plugin.Settings.ProfileData.pas', 'config'),
    ('Packages/Atlas.Common/Source/Configuration/Internals/Atlas.Common.Configuration.Internals.ScopeData.pas',
     'config'),
    ('Application/Source/Features/Mcp/Internals/Mcp.Internals.DocsIndexData.pas', 'config'),
    ('docs/Regeln.md', 'rules'),
    ('docs/en/Rules.md', 'rules'),
    ('Application/Source/Features/Rules/Internals/Rules.Internals.Catalog.Data*.pas', 'rules'),
    ('Tests/Atlas.Tests.dpr', 'tests'),
    ('Tests/Atlas.Tests.dproj', 'tests'),
    ('Tests/Atlas.Plugin.Tests.dpr', 'tests'),
    ('Tests/Atlas.Plugin.Tests.dproj', 'tests'),
    ('atlas-duplicates.json', 'duplicates'),
    ('Tools/TestWarmUps.baseline.json', 'warmups'),
]

WERKZEUGE = {
    'config': ['Tools/Update-ConfigDoc.ps1'],
    'rules': ['Tools/Update-RuleCatalog.ps1'],
    # Unit-Listen der Testprojekte: aus dem Verzeichnisbaum (#4385).
    'tests': ['Tools/Update-TestProjects.ps1'],
    # Liste der Aufwärm-Routinen: aus dem Quelltext neu geschrieben, darf nur sinken.
    'warmups': ['Tools/Check-TestWarmUps.ps1', '-Update'],
}

# Diese Dateien erzeugt auf Prepare/** die CI (Tools/Update-Generated.ps1).
CI_ERZEUGT = {'config', 'rules', 'tests'}

# Baseline wortgleicher Rümpfe: schreibt AtlasServer, nicht pwsh.
DUPLIKATE_AUFRUF = ['--check', '.', '--check-duplicates', '--update-baseline']


def neue_kopien(alt, neu):
    """Gruppen in neu (atlas-duplicates.json als dict), die alt nicht kennt oder die dort weniger Fassungen
    haben. Wiedererkannt am Fingerabdruck, sonst an einer gemeinsamen Fassung; wie Tools/Check-Baselines.ps1."""
    if alt.get('minLines') != neu.get('minLines'):
        return []
    nach_hash, nach_fassung = {}, {}
    for gruppe in alt.get('groups', []):
        anzahl = len(gruppe.get('members', []))
        nach_hash[gruppe.get('hash')] = anzahl
        for fassung in gruppe.get('members', []):
            nach_fassung[fassung] = max(nach_fassung.get(fassung, 0), anzahl)
    befunde = []
    for gruppe in neu.get('groups', []):
        fassungen = gruppe.get('members', [])
        bekannt = [nach_hash[gruppe.get('hash')]] if gruppe.get('hash') in nach_hash else []
        bekannt += [nach_fassung[f] for f in fassungen if f in nach_fassung]
        if not bekannt:
            befunde.append(f'neu: {", ".join(fassungen)}')
        elif len(fassungen) > max(bekannt):
            befunde.append(f'{max(bekannt)} -> {len(fassungen)} Fassungen: {", ".join(fassungen)}')
    return befunde


def atlas_server():
    for kandidat in ('Output/Linux64/Bin/AtlasServer', 'Output/Win64/Bin/AtlasServer.exe'):
        if os.path.isfile(kandidat):
            return kandidat
    return shutil.which('AtlasServer')

# Dateien, in denen reine Ergänzungen beider Seiten zusammen stehen bleiben dürfen.
ERGAENZBAR = ['*.md', '*.dpr', '*.dpk', '*.dproj', 'Tools/Linux/FpcTests.txt']

# Dateien, in denen Zeilen mit nur anderen Zahlen den Stand des Ziels nehmen.
NUR_ZAHLEN = ['*.md']


def git(*args, check=True, capture=True):
    result = subprocess.run(['git', *args], capture_output=capture, text=True, encoding='utf-8')
    if check and result.returncode != 0:
        sys.stderr.write(result.stderr or '')
        raise SystemExit(f'git {" ".join(args)} fehlgeschlagen ({result.returncode})')
    return result


def passt(pfad, muster):
    return any(fnmatch.fnmatchcase(pfad, m) or fnmatch.fnmatchcase(os.path.basename(pfad), m) for m in muster)


def werkzeug_fuer(pfad):
    for muster, werkzeug in ABGELEITET:
        if fnmatch.fnmatchcase(pfad, muster):
            return werkzeug
    return None


def ohne_zahlen(zeilen):
    return [re.sub(r'\d+', '#', z.rstrip('\r\n')) for z in zeilen]


# Ein Eintrag, den beide Seiten gleich hinzufügen, steht nur einmal da: Listenpunkt oder Tabellenzeile in Markdown,
# Element in .dproj, Unit in .dpr/.dpk, Zeile in FpcTests.txt, Zeile einer TSV-Datei. Andere Zeilen (Leerzeilen, Fließtext, Überschriften)
# bleiben immer stehen, auch wenn beide Seiten sie haben.
LISTENEINTRAG = re.compile(r"^\s*(\||[-*+] |\d+\. |<[A-Za-z]|[\w.]+ in |\w+(\.\w+)+[,;]?$|[^\t\r\n]+\t)")


def eintraege(zeilen):
    """Fasst Zeilen zu Einträgen zusammen: Einrückung tiefer als die erste Zeile des Eintrags und schließende
    XML-Elemente gehören zum Eintrag davor (<DCCReference …> mit <Form> und </DCCReference>, Folgezeilen eines
    Listenpunkts). Leerzeilen sind eigene Einträge."""
    gruppen = []
    tiefe = None
    for zeile in zeilen:
        kern = zeile.rstrip('\r\n')
        einzug = len(kern) - len(kern.lstrip())
        folge = (gruppen and kern.strip() and tiefe is not None
                 and (einzug > tiefe or kern.lstrip().startswith('</')))
        if folge:
            gruppen[-1].append(zeile)
            continue
        gruppen.append([zeile])
        tiefe = einzug if kern.strip() else None
    return gruppen


def fremde_eintraege(eigen, fremd):
    """Zeilen der fremden Seite ohne Listeneinträge, die die eigene Seite schon gleich enthält."""
    def schluessel(gruppe):
        return tuple(z.rstrip('\r\n') for z in gruppe)

    bekannt = {schluessel(g) for g in eintraege(eigen)}
    aus = []
    for gruppe in eintraege(fremd):
        if schluessel(gruppe) in bekannt and LISTENEINTRAG.match(gruppe[0]):
            continue
        aus.extend(gruppe)
    return aus


def loese_bloecke(text, erg, zahlen):
    """Löst Konfliktblöcke (diff3) im Text. Liefert (neuer Text, offen, Zahlen übernommen)."""
    zeilen = text.splitlines(keepends=True)
    aus = []
    offen = 0
    zahlen_genommen = False
    i = 0
    while i < len(zeilen):
        z = zeilen[i]
        if not z.startswith('<<<<<<< '):
            aus.append(z)
            i += 1
            continue
        anfang = i
        teile = {'eigen': [], 'basis': [], 'fremd': []}
        teil = 'eigen'
        i += 1
        ende = None
        while i < len(zeilen):
            z = zeilen[i]
            kern = z.rstrip('\r\n')
            if kern.startswith('||||||| ') or kern == '|||||||':
                teil = 'basis'
            elif kern == '=======':
                teil = 'fremd'
            elif kern.startswith('>>>>>>> '):
                ende = i
                break
            else:
                teile[teil].append(z)
            i += 1
        if ende is None:
            # Unvollständiger Block: unverändert lassen.
            aus.extend(zeilen[anfang:])
            offen += 1
            break
        i = ende + 1
        eigen, basis, fremd = teile['eigen'], teile['basis'], teile['fremd']
        if erg and not basis:
            aus.extend(eigen)
            aus.extend(fremde_eintraege(eigen, fremd))
            continue
        if zahlen and len(eigen) == len(fremd) and ohne_zahlen(eigen) == ohne_zahlen(fremd):
            aus.extend(fremd)
            zahlen_genommen = True
            continue
        aus.extend(zeilen[anfang:ende + 1])
        offen += 1
    return ''.join(aus), offen, zahlen_genommen


def lies(pfad):
    with open(pfad, 'rb') as datei:
        roh = datei.read()
    bom = roh.startswith(b'\xef\xbb\xbf')
    return roh[3:].decode('utf-8') if bom else roh.decode('utf-8'), bom


def schreib(pfad, text, bom):
    with open(pfad, 'wb') as datei:
        datei.write((b'\xef\xbb\xbf' if bom else b'') + text.encode('utf-8'))


def branches_auf_origin():
    """Namen der Branches Prepare/v* auf origin."""
    zeilen = git('ls-remote', '--heads', 'origin', 'Prepare/v*').stdout.splitlines()
    return [zeile.split('refs/heads/', 1)[1] for zeile in zeilen if 'refs/heads/' in zeile]


def stand_der_entwicklung(branches):
    """Branch, auf dem gearbeitet wird; dieselbe Regel wie Tools/CI/Get-DevelopmentBranch.py (dort über die API)."""
    prepare = [name for name in branches if name.startswith('Prepare/v')]
    return max(prepare, key=lambda name: [int(zahl) for zahl in re.findall(r'\d+', name)], default='main-merging')


def hier_erzeugen(werkzeuge, ziel):
    """Werkzeuge, die nach dem Merge laufen: auf Prepare/** ohne die, deren Dateien die CI dort erzeugt."""
    return werkzeuge - CI_ERZEUGT if ziel.startswith('Prepare/') else set(werkzeuge)


def hole(ziel):
    git('fetch', 'origin', f'+refs/heads/{ziel}:refs/remotes/origin/{ziel}')
    ref = f'refs/remotes/origin/{ziel}'
    # Flacher Klon: so lange vertiefen, bis es eine gemeinsame Basis gibt.
    for tiefe in (200, 1000):
        if git('merge-base', 'HEAD', ref, check=False).returncode == 0:
            return ref
        git('fetch', f'--deepen={tiefe}', 'origin', f'+refs/heads/{ziel}:refs/remotes/origin/{ziel}', check=False)
    if git('merge-base', 'HEAD', ref, check=False).returncode != 0:
        if os.path.exists(os.path.join(git('rev-parse', '--git-dir').stdout.strip(), 'shallow')):
            git('fetch', '--unshallow', 'origin', f'+refs/heads/{ziel}:refs/remotes/origin/{ziel}')
        if git('merge-base', 'HEAD', ref, check=False).returncode != 0:
            raise SystemExit(f'Keine gemeinsame Basis mit {ref}')
    return ref


def selbsttest():
    """Prüft das Lösen der Konfliktblöcke ohne Git (CI)."""
    def block(eigen, basis, fremd):
        return '<<<<<<< HEAD\r\n' + eigen + '||||||| basis\r\n' + basis + '=======\r\n' + fremd + '>>>>>>> ziel\r\n'

    faelle = [
        # Reine Ergänzungen: beide behalten, doppelte einmal.
        ('a\r\n' + block('  F in f,\r\n  G in g,\r\n', '', '  G in g,\r\n  O in o,\r\n') + 'z\r\n', True, False,
         'a\r\n  F in f,\r\n  G in g,\r\n  O in o,\r\nz\r\n', 0, False),
        # Beide ändern dieselbe Zeile: offen.
        (block('x := 2;\r\n', 'x := 1;\r\n', 'x := 3;\r\n'), True, False, None, 1, False),
        # Nur Zahlen verschieden: Stand des Ziels.
        (block('mit 346 Regeln\r\n', 'mit 345 Regeln\r\n', 'mit 347 Regeln\r\n'), True, True,
         'mit 347 Regeln\r\n', 0, True),
        # Leerzeilen und Fließtext beider Seiten bleiben stehen (Abschnitte in docs/features).
        (block('## A\r\n\r\nText a\r\n\r\n', '', '## B\r\n\r\nText b\r\n\r\n'), True, False,
         '## A\r\n\r\nText a\r\n\r\n## B\r\n\r\nText b\r\n\r\n', 0, False),
        # Mehrzeilige DCCReference-Blöcke bleiben ganz, ein gleicher Block beider Seiten steht einmal da.
        (block('    <DCCReference Include="A.pas">\r\n        <Form>A</Form>\r\n    </DCCReference>\r\n'
               '    <DCCReference Include="G.pas"/>\r\n', '',
               '    <DCCReference Include="B.pas">\r\n        <Form>B</Form>\r\n    </DCCReference>\r\n'
               '    <DCCReference Include="G.pas"/>\r\n'), True, False,
         '    <DCCReference Include="A.pas">\r\n        <Form>A</Form>\r\n    </DCCReference>\r\n'
         '    <DCCReference Include="G.pas"/>\r\n'
         '    <DCCReference Include="B.pas">\r\n        <Form>B</Form>\r\n    </DCCReference>\r\n', 0, False),
        # Gleiche Tabellenzeile und gleicher Listenpunkt nur einmal, Folgezeile gehört zum Punkt.
        (block('| `A` | a |\r\n- x\r\n  weiter\r\n', '', '| `A` | a |\r\n- x\r\n  anders\r\n'), True, False,
         '| `A` | a |\r\n- x\r\n  weiter\r\n- x\r\n  anders\r\n', 0, False),
        # Zeilen der Unit-Zuordnung (TSV): beide behalten, gleiche nur einmal.
        (block('Atlas.IDE.Base\tA\ta.pas\tx\r\nAtlas.IDE.Base\tB\tb.pas\tx\r\n', '',
               'Atlas.IDE.Base\tB\tb.pas\tx\r\nAtlas.IDE.Base\tC\tc.pas\tx\r\n'), True, False,
         'Atlas.IDE.Base\tA\ta.pas\tx\r\nAtlas.IDE.Base\tB\tb.pas\tx\r\nAtlas.IDE.Base\tC\tc.pas\tx\r\n', 0, False),
        # Text verschieden trotz gleicher Zahl der Zeilen: offen.
        (block('346 Regeln, a\r\n', '345 Regeln\r\n', '347 Regeln, b\r\n'), True, True, None, 1, False),
    ]
    fehler = 0
    for nr, (text, erg, zahlen, erwartet, offen_soll, zahlen_soll) in enumerate(faelle, 1):
        neu, offen, genommen = loese_bloecke(text, erg, zahlen)
        if erwartet is None:
            erwartet = text
        if (neu, offen, genommen) != (erwartet, offen_soll, zahlen_soll):
            print(f'Fall {nr}: erwartet {erwartet!r}/{offen_soll}/{zahlen_soll}, erhalten {neu!r}/{offen}/{genommen}')
            fehler += 1
    def gruppe(kennung, *fassungen):
        return {'hash': kennung, 'lines': 6, 'members': list(fassungen)}
    alt = {'minLines': 6, 'groups': [gruppe('a', 'A:X', 'B:X'), gruppe('b', 'C:Y', 'D:Y', 'E:Y')]}
    for nr, (gruppen, soll) in enumerate([
            ([gruppe('a', 'A:X', 'B:X')], 0),                   # entfernt
            ([gruppe('a', 'A2:X', 'B:X')], 0),                  # Datei umbenannt
            ([gruppe('c', 'A:X', 'B:X')], 0),                   # Rumpf in beiden Kopien gleich geändert
            ([gruppe('a', 'A:X', 'B:X', 'F:X')], 1),            # wächst
            ([gruppe('d', 'G:Z', 'H:Z')], 1)], 1):              # neu, obwohl die Summe sinkt
        erhalten = len(neue_kopien(alt, {'minLines': 6, 'groups': gruppen}))
        if erhalten != soll:
            print(f'Kopien-Fall {nr}: {erhalten} Befunde statt {soll}')
            fehler += 1
    for pfad, soll in [('docs/Einstellungen.md', 'config'),
                       ('Application/Source/Features/Rules/Internals/Rules.Internals.Catalog.Data.De.Architecture.pas', 'rules'),
                       ('Tests/Atlas.Tests.dproj', 'tests'),
                       ('atlas-duplicates.json', 'duplicates'),
                       ('README.md', None)]:
        if werkzeug_fuer(pfad) != soll:
            print(f'{pfad}: Werkzeug {werkzeug_fuer(pfad)} statt {soll}')
            fehler += 1
    for branches, soll in [(['Prepare/v2.9.0', 'Prepare/v2.10.0', 'Prepare/v2.6.0'], 'Prepare/v2.10.0'),
                           (['Prepare/alt'], 'main-merging'),
                           ([], 'main-merging')]:
        if stand_der_entwicklung(branches) != soll:
            print(f'{branches}: Stand {stand_der_entwicklung(branches)} statt {soll}')
            fehler += 1
    # Auf Prepare/** erzeugt die CI; ein Pull Request mit neu erzeugten Dateien scheitert dort.
    for ziel, soll in [('Prepare/v2.6.0', {'duplicates', 'warmups'}),
                       ('main-merging', {'config', 'rules', 'tests', 'duplicates', 'warmups'})]:
        if hier_erzeugen({'config', 'rules', 'tests', 'duplicates', 'warmups'}, ziel) != soll:
            print(f'{ziel}: erzeugt {hier_erzeugen({"config", "rules", "tests", "duplicates", "warmups"}, ziel)} statt {soll}')
            fehler += 1
    print('Selbsttest ' + ('fehlgeschlagen' if fehler else 'in Ordnung'))
    return 1 if fehler else 0


def main():
    if '--selbsttest' in sys.argv[1:]:
        return selbsttest()
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--ziel', default='', help='Branch auf origin, der eingemergt wird; '
                        'Vorgabe: höchster Branch Prepare/v*, ohne einen solchen main-merging')
    parser.add_argument('--kein-commit', action='store_true', help='Merge vorbereiten, nicht committen')
    parser.add_argument('--ohne-fetch', action='store_true', help='origin/<ziel> nicht neu holen (Tests)')
    args = parser.parse_args()

    os.chdir(git('rev-parse', '--show-toplevel').stdout.strip())
    if git('status', '--porcelain', '--untracked-files=no').stdout.strip():
        print('Arbeitskopie hat ungesicherte Änderungen; erst committen.')
        return 3

    args.ziel = args.ziel or stand_der_entwicklung(branches_auf_origin())
    if not args.ohne_fetch:
        code = eigenen_stand_einholen(args.ziel)
        if code:
            return code

    ref = f'refs/remotes/origin/{args.ziel}' if args.ohne_fetch else hole(args.ziel)
    if git('merge-base', '--is-ancestor', ref, 'HEAD', check=False).returncode == 0:
        print(f'{args.ziel} ist schon enthalten.')
        return 0
    return einmergen(ref, args.ziel, args.kein_commit, args.ziel)


def kopien_melden(ref, name):
    """Nennt Gruppen der neu geschriebenen Duplikat-Baseline, die gegenüber ref neu sind oder wachsen."""
    stand = git('show', f'{ref}:atlas-duplicates.json', check=False)
    if stand.returncode != 0:
        return
    with open('atlas-duplicates.json', encoding='utf-8-sig') as datei:
        befunde = neue_kopien(json.loads(stand.stdout.lstrip('\ufeff')), json.load(datei))
    if befunde:
        print(f'Hinweis: Kopien, die {name} nicht hat (zusammenlegen oder im Pull Request mit „Neue Kopien: …“ '
              'begründen, sonst scheitert Tools/Check-Baselines.ps1):')
        for befund in befunde:
            print(f'  {befund}')


def eigenen_stand_einholen(ziel):
    """Holt Commits, die inzwischen auf dem eigenen Branch auf origin liegen (etwa aus einer anderen
    Arbeitskopie). Ohne das scheiterte der nächste Push als „non-fast-forward“."""
    branch = git('rev-parse', '--abbrev-ref', 'HEAD').stdout.strip()
    if branch == 'HEAD':
        return 0
    if git('fetch', 'origin', f'+refs/heads/{branch}:refs/remotes/origin/{branch}', check=False).returncode != 0:
        return 0  # Branch noch nicht auf origin
    ref = f'refs/remotes/origin/{branch}'
    if git('merge-base', '--is-ancestor', ref, 'HEAD', check=False).returncode == 0:
        return 0
    print(f'origin/{branch} hat neue Commits, sie werden zuerst eingemergt.')
    return einmergen(ref, f'origin/{branch}', False, ziel)


def einmergen(ref, name, kein_commit, ziel):
    merge = git('-c', 'merge.conflictStyle=diff3', 'merge', '--no-ff', '--no-commit', '-m',
                f'{name} eingemergt', ref, check=False)
    print(merge.stdout.strip())

    konflikte = [p for p in git('diff', '--name-only', '--diff-filter=U').stdout.splitlines() if p]
    neu_erzeugen = set()
    geloest = []
    offen = []
    for pfad in konflikte:
        werkzeug = werkzeug_fuer(pfad)
        if werkzeug:
            git('checkout', '--theirs', '--', pfad)
            git('add', '--', pfad)
            neu_erzeugen.add(werkzeug)
            geloest.append(f'{pfad} (erzeugt, Stand {name})')
            continue
        erg = passt(pfad, ERGAENZBAR)
        zahlen = passt(pfad, NUR_ZAHLEN)
        if not (erg or zahlen) or not os.path.isfile(pfad):
            offen.append(pfad)
            continue
        try:
            text, bom = lies(pfad)
        except UnicodeDecodeError:
            offen.append(pfad)
            continue
        neu, rest, zahlen_genommen = loese_bloecke(text, erg, zahlen)
        if neu != text:
            schreib(pfad, neu, bom)
        if zahlen_genommen:
            neu_erzeugen.add('rules')
        if rest:
            offen.append(f'{pfad} ({rest} Stellen)')
        else:
            git('add', '--', pfad)
            geloest.append(pfad)

    # Haben beide Seiten die Quellen geändert (Schema, Regelkatalog), passen die erzeugten Dateien keiner Seite.
    basis = git('merge-base', 'HEAD', ref).stdout.strip()
    eigene = git('diff', '--name-only', basis, 'HEAD').stdout.splitlines()
    fremde = git('diff', '--name-only', basis, ref).stdout.splitlines()

    def beide(*praefixe):
        return any(p.startswith(praefixe) for p in eigene) and any(p.startswith(praefixe) for p in fremde)

    if beide('schemas/', 'Setup/Profile/', 'docs/features/'):
        neu_erzeugen.add('config')
    if beide('Packages/Atlas.Common/Katalog/'):
        neu_erzeugen.add('rules')

    neu_erzeugen = hier_erzeugen(neu_erzeugen, ziel)

    for zeile in geloest:
        print(f'gelöst: {zeile}')

    pwsh = shutil.which('pwsh')
    fehlt = []
    for werkzeug in sorted(neu_erzeugen):
        if werkzeug == 'duplicates':
            server = atlas_server()
            if not server:
                fehlt.append('AtlasServer ' + ' '.join(DUPLIKATE_AUFRUF))
            elif subprocess.run([server, *DUPLIKATE_AUFRUF]).returncode != 0:
                offen.append('atlas-duplicates.json: AtlasServer meldet Fehler')
            else:
                git('add', '--', 'atlas-duplicates.json')
                kopien_melden(ref, name)
            continue
        skript = WERKZEUGE[werkzeug]
        if not pwsh:
            fehlt.append('pwsh ' + ' '.join(skript))
            continue
        lauf = subprocess.run([pwsh, '-NoProfile', '-File', *skript])
        if lauf.returncode != 0:
            offen.append(f'{skript[0]} meldet Fehler')
    if neu_erzeugen and pwsh:
        git('add', '-u')

    eigener_changelog = git('diff', '-U0', basis, 'HEAD', '--', 'CHANGELOG.md').stdout.splitlines()
    if sum(z.startswith('+- ') for z in eigener_changelog) > sum(z.startswith('-- ') for z in eigener_changelog):
        print('Hinweis: Dieser Branch ändert CHANGELOG.md; Einträge gehören nach changelog.d/ (siehe dortige README.md).')

    if offen:
        print('Offene Konflikte:')
        for pfad in offen:
            print(f'  {pfad}')
        print('Von Hand lösen, git add, dann git commit --no-edit.')
        return 1
    if fehlt:
        print('Erzeugte Dateien noch neu schreiben, dann git add -u und git commit --no-edit:')
        for befehl in fehlt:
            print(f'  {befehl}')
        return 2
    if kein_commit:
        print('Merge vorbereitet, nicht committet.')
        return 0
    git('commit', '--no-edit')
    print(f'{name} eingemergt.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
