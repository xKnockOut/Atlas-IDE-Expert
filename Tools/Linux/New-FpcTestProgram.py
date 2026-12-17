#!/usr/bin/env python3
"""Erzeugt das Testprogramm für den FPC-Lauf (Test-Fpc.sh).

Aufruf: New-FpcTestProgram.py <Repo> <Programm.dpr> <Liste>

Das erzeugte Programm führt alle Tests aus; mit dem Namen einer Testunit (oder mehrerer, mit Komma getrennt) als
erstem Argument nur die dieser Units.

<Liste> nennt je Zeile eine Testunit (Leerzeilen und Zeilen mit # zählen nicht). Das Programm ruft jede
[Test]-Methode und jeden [TestCase] dieser Units auf, mit [Setup] und [TearDown] der Klasse; [Ignore]-Tests
entfallen. Es zählt bestandene und fehlgeschlagene Tests, schreibt fehlgeschlagene mit Meldung auf stdout
und endet mit Exit-Code 1, wenn einer fehlschlug. Den Rest (DUnitX-Attribute entfernen, Umwandlung für
FPC) erledigt Convert-ForFpc.py --tests.
"""
import os
import re
import sys

REPO, PROGRAM, LIST = sys.argv[1], sys.argv[2], sys.argv[3]
SKIP_DIRS = ('/.git', '/Output', '/Referenzprojekt')
# Kategorien, deren Tests entfallen (Komma-Liste), z. B. Benchmark unter Valgrind (Measure-Coverage.sh).
SKIP_CATEGORIES = {c.strip().lower() for c in os.environ.get('ATLAS_FPC_SKIP_CATEGORIES', '').split(',') if c.strip()}


def skipped_category(attrs):
    return any(c.lower() in SKIP_CATEGORIES for c in re.findall(r"\[Category\('([^']*)'\)\]", attrs, re.I))


def read_list(path):
    with open(path, encoding='utf-8-sig') as f:
        return [s.strip() for s in f if s.strip() and not s.strip().startswith('#')]


def index_units():
    found = {}
    for d, _, files in os.walk(REPO):
        rel = d[len(REPO):].replace('\\', '/') + '/'
        if any(s + '/' in rel for s in SKIP_DIRS):
            continue
        for f in files:
            if f.lower().endswith('.pas'):
                found.setdefault(f[:-4].lower(), os.path.join(d, f))
    return found


def literal(value, typ):
    value = value.strip()
    t = typ.lower()
    if t in ('string', 'unicodestring', 'char'):
        if len(value) >= 2 and value[0] == "'" and value[-1] == "'":
            return value
        return "'" + value.replace("'", "''") + "'"
    if t == 'boolean':
        return 'True' if value.lower() == 'true' else 'False'
    return value


def parameter_types(text):
    types = []
    if not text:
        return types
    for group in text.split(';'):
        g = re.sub(r'(?i)^\s*(const|var)\s+', '', group)
        names, typ = g.split(':')
        types.extend(typ.strip() for _ in names.split(','))
    return types


def calls_of(path):
    """(Klasse, Name, Aufruf, Setup, TearDown) je Test der Unit."""
    with open(path, encoding='utf-8-sig') as f:
        src = f.read().replace('\r\n', '\n')
    intf = src[:re.search(r'(?im)^implementation\b', src).start()]
    result = []
    # Die Klasse endet mit "end;" am Zeilenanfang: Ein "end;" in einem Kommentar (<summary> mit Beispielcode)
    # schnitte sonst die Klasse ab, und ihre Tests fehlten ohne Meldung.
    fixtures = re.finditer(r'\[TestFixture[^\]]*\](?:\s*\[[^\]]*\])*\s*(\w+)\s*=\s*class\b(.*?)^[ \t]*end;', intf,
                           re.S | re.M)
    for fixture in fixtures:
        cls, body = fixture.group(1), fixture.group(2)
        setup = teardown = None
        tests = []
        attrs = []
        for line in body.split('\n'):
            s = line.strip()
            if s.startswith('['):
                attrs.append(s)
                continue
            m = re.match(r'(?i)procedure\s+(\w+)\s*(\((.*)\))?\s*;', s)
            if m:
                name, joined = m.group(1), ' '.join(attrs)
                if re.search(r'\[Setup\]', joined, re.I):
                    setup = name
                elif re.search(r'\[TearDown\]', joined, re.I):
                    teardown = name
                elif re.search(r'\[(Test|TestCase)\b', joined) and not re.search(r'\[Ignore\b', joined) \
                        and not skipped_category(joined):
                    types = parameter_types(m.group(3))
                    cases = re.findall(r"\[TestCase\('([^']*)'\s*,\s*'((?:[^']|'')*)'(?:\s*,\s*'([^']*)')?\)\]", joined)
                    if types and cases:
                        for case, args, sep in cases:
                            values = args.replace("''", "'").split(sep or ',')
                            call = '%s(%s)' % (name, ', '.join(literal(v, types[i]) for i, v in enumerate(values)))
                            tests.append((name + '[' + case + ']', call))
                    elif not types:
                        tests.append((name, name))
                attrs = []
            elif s and not s.startswith('//'):
                attrs = []
        result.extend((cls, name, call, setup, teardown) for name, call in tests)
    return result


PART_SIZE = 500
PART_HEAD = '{$mode delphi}{$H+}{$modeswitch unicodestrings}{$warnings off}{$hints off}{$notes off}'


def ascii_only(text):
    """Quelltext der erzeugten Units ist ASCII (Testnamen mit Umlauten erscheinen nur in Fehlermeldungen)."""
    return re.sub(r'[^\x00-\x7f]', '?', text)


def test_procedure(number, cls, test, call, setup, teardown):
    # Wie der LeakMonitor unter Delphi (Atlas.Tests.LeakMonitor): Jeder Test beginnt mit deutschen Texten; die Sprache
    # gilt prozessweit, und ein Test, der Einstellungen anwendet (TShellSettings.SetLoose), ließe sonst nachfolgende
    # Tests je nach Reihenfolge englisch prüfen.
    lines = ['procedure T%d;' % number, 'var', '  F: %s;' % cls, 'begin', '  TAtlasLocale.Use(TTextLanguage.German);',
             '  F := %s.Create;' % cls, '  try', '    try']
    if setup:
        lines.append('      F.%s;' % setup)
    lines += ['      try', '        F.%s;' % call, '      finally']
    if teardown:
        lines.append('        F.%s;' % teardown)
    lines += ['      end;', '      Inc(Passed);', '    except',
              '      on E: ETestPass do Inc(Passed);',
              "      on E: Exception do begin Inc(Failed); WriteLn('FAIL %s.%s: ', E.ClassName, ': ', E.Message); end;"
              % (cls, test.replace("'", "''")),
              '    end;', '  finally', '    F.Free;', '  end;', 'end;', '']
    return lines


def write_file(path, lines):
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(ascii_only('\n'.join(lines)) + '\n')


def write_part(directory, number, part):
    """AtlasFpcTestsPart<N>.pas mit den Tests aus part: Eine einzige Unit mit allen Tests braucht über 10 GB
    Speicher im Compiler; je Teil bleibt er klein."""
    units = []
    for call in part:
        unit = call[0].rsplit('.', 1)[0]
        if unit not in units:
            units.append(unit)
    lines = ['unit AtlasFpcTestsPart%d;' % number, PART_HEAD, '', 'interface', '',
             "/// Fuehrt die Tests dieses Teils aus; AOnly nennt Testunits mit Komma getrennt ('' = alle).",
             'procedure Run(const AOnly: string);', '', 'implementation', '', 'uses', '  SysUtils, DUnitX.TestFramework,',
             '  Atlas.Common.Localization.Texts, AtlasFpcTestsCounts,', '  ' + ',\n  '.join(units) + ';', '']
    for n, call in enumerate(part, 1):
        lines += test_procedure(n, *call)
    lines += ['procedure Run(const AOnly: string);', 'begin']
    lines += ["  if Wanted(AOnly, '%s') then T%d;" % (call[0].rsplit('.', 1)[0], n) for n, call in enumerate(part, 1)]
    lines += ['end;', '', 'end.']
    write_file(os.path.join(directory, 'AtlasFpcTestsPart%d.pas' % number), lines)


def main():
    units = read_list(LIST)
    index = index_units()
    missing = [u for u in units if u.lower() not in index]
    if missing:
        sys.stderr.write('Testunit nicht gefunden: %s\n' % ', '.join(missing))
        sys.exit(2)
    calls = []
    for u in units:
        # Mit dem Unit-Namen davor: Gleichnamige Testklassen in zwei Units verdecken sich sonst je nach uses-Reihenfolge.
        calls.extend((u + '.' + c[0],) + c[1:] for c in calls_of(index[u.lower()]))
    directory = os.path.dirname(os.path.abspath(PROGRAM))
    parts = [calls[i:i + PART_SIZE] for i in range(0, len(calls), PART_SIZE)]
    for number, part in enumerate(parts):
        write_part(directory, number, part)
    write_file(os.path.join(directory, 'AtlasFpcTestsCounts.pas'),
               ['unit AtlasFpcTestsCounts;', PART_HEAD, '', 'interface', '', 'var', '  Passed, Failed: Integer;', '',
                '/// Gehoert AUnit zu AOnly (Komma-Liste von Testunits, leer = alle)?',
                'function Wanted(const AOnly, AUnit: string): Boolean;', '', 'implementation', '', 'uses', '  SysUtils;',
                '', 'function Wanted(const AOnly, AUnit: string): Boolean;', 'begin',
                "  Result := (AOnly = '') or (Pos(',' + LowerCase(AUnit) + ',', ',' + LowerCase(AOnly) + ',') > 0);",
                'end;', '', 'end.'])
    name = os.path.splitext(os.path.basename(PROGRAM))[0]
    # Die Testunits stehen im Programm, damit Convert-ForFpc.py sie samt ihrer Units findet; die Teile liegen schon
    # als Quelltext neben dem Programm (Test-Fpc.sh kopiert sie nach Src).
    # Keine eigene Codepage setzen: DelphiCompat stellt DefaultSystemCodePage auf UTF-8 wie im Linux-Server. Format
    # der FPC-RTL rechnet über AnsiString; mit 1252 würden Zeichen außerhalb davon umschrieben (→ zu ->), was unter
    # Delphi nicht passiert.
    # Mit dem Namen einer Testunit als erstem Argument läuft nur diese Unit (Absturz oder Fehlschlag eingrenzen).
    # Zeichenketten streng vergleichen wie Atlas.Tests.dpr (#4046): DUnitX und sein Ersatz vergleichen in
    # Assert.AreEqual(string, string) sonst ohne Groß-/Kleinschreibung.
    lines = ['program %s;' % name, '', 'uses', '  SysUtils, DUnitX.TestFramework, Atlas.Common.Localization.Texts, AtlasFpcTestsCounts,',
             '  ' + ',\n  '.join(['AtlasFpcTestsPart%d' % n for n in range(len(parts))] + units) + ';', '', 'begin',
             '  Assert.IgnoreCaseDefault := False;']
    lines += ['  AtlasFpcTestsPart%d.Run(ParamStr(1));' % n for n in range(len(parts))]
    lines += ["  WriteLn('passed ', Passed, ' failed ', Failed);", '  if Failed > 0 then', '    Halt(1);', 'end.']
    with open(PROGRAM, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')
    sys.stderr.write('%d Testunits, %d Tests in %d Teilen\n' % (len(units), len(calls), len(parts)))


main()
