#!/usr/bin/env python3
"""Erzeugt das Testprogramm für den FPC-Lauf (Test-Fpc.sh).

Aufruf: New-FpcTestProgram.py <Repo> <Programm.dpr> <Liste>

Das erzeugte Programm führt alle Tests aus; mit dem Namen einer Testunit (oder mehrerer, mit Komma getrennt) als
erstem Argument nur die dieser Units.

<Liste> nennt je Zeile eine Testunit (Leerzeilen und Zeilen mit # zählen nicht). Das Programm ruft jede
[Test]-Methode und jeden [TestCase] dieser Units auf, mit [Setup] und [TearDown] der Klasse; [Ignore]-Tests
entfallen. Wie in DUnitX teilen sich alle Tests einer Klasse eine Instanz. Es zählt bestandene und fehlgeschlagene
Tests, schreibt fehlgeschlagene mit Meldung auf stdout und endet mit Exit-Code 1, wenn einer fehlschlug. Den Rest
(DUnitX-Attribute entfernen, Umwandlung für FPC) erledigt Convert-ForFpc.py --tests.

Ergibt ein [Test] oder [TestCase] keinen Aufruf (Schreibweise, die das Skript nicht kennt), endet es mit Exit-Code 2 und
nennt die Methode: Der Test fehlte sonst unbemerkt, und der Lauf wäre trotzdem grün. Ebenso bei fehlender Testunit.
"""
import itertools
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


class LostTest(Exception):
    """Ein [Test] oder [TestCase] ergibt keinen Aufruf."""


TEST_ATTRIBUTE = re.compile(r'\[(Test|TestCase)\b', re.I)
CODE_PART = re.compile(r"'[^']*'|//.*|.", re.S)


def code_only(text):
    """text ohne Zeichenketten und Kommentar bis zum Zeilenende; für das Zählen von Klammern."""
    return ''.join(p for p in CODE_PART.findall(text) if not p.startswith(("'", '//')))


def without_comment(line):
    return ''.join(p for p in CODE_PART.findall(line) if not p.startswith('//')).rstrip()


def complete(text):
    """Ist das Attribut bzw. der Kopf der Methode zu Ende: alle Klammern zu und der Kopf mit Semikolon?"""
    code = code_only(text)
    if any(code.count(a) > code.count(b) for a, b in ('()', '[]')):
        return False
    return text.startswith('[') or ';' in code


def declarations(body):
    """Zeilen des Klassenrumpfs; Attribute und Methodenköpfe über mehrere Zeilen zu einer zusammengesetzt."""
    pending = ''
    for line in body.split('\n'):
        text = line.strip()
        if pending:
            pending += ' ' + without_comment(text)
        elif re.match(r'(?i)\[|((class\s+)?(procedure|function|constructor|destructor)\b)', text):
            pending = without_comment(text)
        else:
            yield text
            continue
        if complete(pending):
            yield pending
            pending = ''
    if pending:
        yield pending


def test_calls(name, attrs, types):
    """[(Name, Aufruf)] der Methode name mit den Attributen attrs und den Parametertypen types."""
    if not types:
        return [(name, name)]
    cases = re.findall(r"\[TestCase\('([^']*)'\s*,\s*'((?:[^']|'')*)'(?:\s*,\s*'([^']*)')?\)\]", attrs)
    if not cases or len(cases) != len(re.findall(r'(?i)\[TestCase\b', attrs)):
        raise LostTest('%s: Parameter ohne lesbaren TestCase' % name)
    calls = []
    for case, args, sep in cases:
        values = args.replace("''", "'").split(sep or ',')
        call = '%s(%s)' % (name, ', '.join(literal(v, types[i]) for i, v in enumerate(values)))
        calls.append((name + '[' + case + ']', call))
    return calls


def fixture_calls(cls, body):
    """(Klasse, Name, Aufruf, Setup, TearDown) je Test der Testklasse cls mit dem Rumpf body."""
    setup = teardown = None
    tests = []
    attrs = ''
    for text in declarations(body):
        if text.startswith('['):
            attrs += ' ' + text
            continue
        if not text or text.startswith('//'):
            continue
        method = re.match(r'(?i)procedure\s+(\w+)\s*(\((.*)\))?\s*;', text)
        if method and re.search(r'\[Setup\]', attrs, re.I):
            setup = method.group(1)
        elif method and re.search(r'\[TearDown\]', attrs, re.I):
            teardown = method.group(1)
        elif TEST_ATTRIBUTE.search(attrs) and not re.search(r'\[Ignore\b', attrs) and not skipped_category(attrs):
            if not method:
                raise LostTest('%s: [Test] vor "%s"' % (cls, text))
            try:
                tests += test_calls(method.group(1), attrs, parameter_types(method.group(3)))
            except LostTest as e:
                raise LostTest('%s.%s' % (cls, e))
        attrs = ''
    return [(cls, name, call, setup, teardown) for name, call in tests]


def calls_of(path):
    """(Klasse, Name, Aufruf, Setup, TearDown) je Test der Unit; LostTest, wenn einer verloren ginge."""
    with open(path, encoding='utf-8-sig') as f:
        src = f.read().replace('\r\n', '\n')
    intf = src[:re.search(r'(?im)^implementation\b', src).start()]
    result = []
    rest = ''
    end = 0
    # Die Klasse endet mit "end;" am Zeilenanfang: Ein "end;" in einem Kommentar (<summary> mit Beispielcode)
    # schnitte sonst die Klasse ab, und ihre Tests fehlten ohne Meldung.
    fixtures = re.finditer(r'\[TestFixture[^\]]*\](?:\s*\[[^\]]*\])*\s*(\w+)\s*=\s*class\b(.*?)^[ \t]*end;', intf,
                           re.S | re.M)
    for fixture in fixtures:
        rest += intf[end:fixture.start()]
        end = fixture.end()
        result += fixture_calls(fixture.group(1), fixture.group(2))
    if re.search(r'(?im)^\s*\[(Test|TestCase)\b', rest + intf[end:]):
        raise LostTest('[Test] außerhalb einer erkannten Testklasse')
    return result


PART_SIZE = 500
PART_HEAD = '{$mode delphi}{$H+}{$modeswitch unicodestrings}{$warnings off}{$hints off}{$notes off}'


def ascii_only(text):
    """Quelltext der erzeugten Units ist ASCII (Testnamen mit Umlauten erscheinen nur in Fehlermeldungen)."""
    return re.sub(r'[^\x00-\x7f]', '?', text)


def test_procedure(number, instance, cls, test, call, setup, teardown):
    # Eine Instanz je Klasse wie in DUnitX: Ein Feld, das weder Setup noch TearDown zurücksetzen, fällt so auch hier auf
    # und nicht erst im Lauf unter Delphi.
    # Wie der LeakMonitor unter Delphi (Atlas.Tests.LeakMonitor): Jeder Test beginnt mit deutschen Texten; die Sprache
    # gilt prozessweit, und ein Test, der Einstellungen anwendet (TShellSettings.SetLoose), ließe sonst nachfolgende
    # Tests je nach Reihenfolge englisch prüfen.
    lines = ['procedure T%d;' % number, 'begin', '  TAtlasLocale.Use(TTextLanguage.German);', '  try',
             '    if %s = nil then' % instance, '      %s := %s.Create;' % (instance, cls)]
    if setup:
        lines.append('    %s.%s;' % (instance, setup))
    lines += ['    try', '      %s.%s;' % (instance, call), '    finally']
    if teardown:
        lines.append('      %s.%s;' % (instance, teardown))
    lines += ['    end;', '    Inc(Passed);', '  except',
              '    on E: ETestPass do Inc(Passed);',
              "    on E: Exception do begin Inc(Failed); WriteLn('FAIL %s.%s: ', E.ClassName, ': ', E.Message); end;"
              % (cls, test.replace("'", "''")),
              '  end;', 'end;', '']
    return lines


def parts_of(calls):
    """calls in Teile zu höchstens PART_SIZE Tests; eine Klasse bleibt ganz in einem Teil (eine Instanz)."""
    parts = []
    for _, group in itertools.groupby(calls, key=lambda c: c[0]):
        tests = list(group)
        if not parts or len(parts[-1]) + len(tests) > PART_SIZE:
            parts.append([])
        parts[-1] += tests
    return parts


def write_file(path, lines):
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(ascii_only('\n'.join(lines)) + '\n')


def write_part(directory, number, part):
    """AtlasFpcTestsPart<N>.pas mit den Tests aus part: Eine einzige Unit mit allen Tests braucht über 10 GB
    Speicher im Compiler; je Teil bleibt er klein."""
    units, classes = [], []
    for call in part:
        unit = call[0].rsplit('.', 1)[0]
        if unit not in units:
            units.append(unit)
        if call[0] not in classes:
            classes.append(call[0])
    lines = ['unit AtlasFpcTestsPart%d;' % number, PART_HEAD, '', 'interface', '',
             "/// Fuehrt die Tests dieses Teils aus; AOnly nennt Testunits mit Komma getrennt ('' = alle).",
             'procedure Run(const AOnly: string);', '', 'implementation', '', 'uses', '  SysUtils, DUnitX.TestFramework,',
             '  Atlas.Common.Localization.Texts, AtlasFpcTestsCounts,', '  ' + ',\n  '.join(units) + ';', '', 'var']
    lines += ['  F%d: %s;' % (n, cls) for n, cls in enumerate(classes, 1)] + ['']
    for n, call in enumerate(part, 1):
        lines += test_procedure(n, 'F%d' % (classes.index(call[0]) + 1), *call)
    lines += ['procedure Run(const AOnly: string);', 'begin']
    for n, call in enumerate(part, 1):
        lines.append("  if Wanted(AOnly, '%s') then T%d;" % (call[0].rsplit('.', 1)[0], n))
        if n == len(part) or part[n][0] != call[0]:
            lines.append('  FreeAndNil(F%d);' % (classes.index(call[0]) + 1))
    lines += ['end;', '', 'end.']
    write_file(os.path.join(directory, 'AtlasFpcTestsPart%d.pas' % number), lines)


def main():
    units = read_list(LIST)
    index = index_units()
    missing = [u for u in units if u.lower() not in index]
    if missing:
        sys.stderr.write('Testunit nicht gefunden: %s\n' % ', '.join(missing))
        sys.exit(2)
    calls, lost = [], []
    for u in units:
        # Mit dem Unit-Namen davor: Gleichnamige Testklassen in zwei Units verdecken sich sonst je nach uses-Reihenfolge.
        try:
            calls.extend((u + '.' + c[0],) + c[1:] for c in calls_of(index[u.lower()]))
        except LostTest as e:
            lost.append('%s: %s' % (u, e))
    if lost:
        sys.stderr.write('Tests ohne Aufruf:\n  %s\n' % '\n  '.join(lost))
        sys.exit(2)
    directory = os.path.dirname(os.path.abspath(PROGRAM))
    parts = parts_of(calls)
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
    # Zeichenketten streng vergleichen wie Atlas.Tests.dpr (#4046): DUnitX und sein Ersatz vergleichen sonst ohne
    # Groß-/Kleinschreibung.
    # Randomize wie dort, weil Tests ihre Arbeitsordner mit Random benennen. FPC nimmt unter Linux die Sekunde als
    # Startwert; erst mit der Prozessnummer unterscheiden sich zwei zugleich gestartete Läufe.
    lines = ['program %s;' % name, '', 'uses', '  SysUtils, DUnitX.TestFramework, Atlas.Common.Localization.Texts, AtlasFpcTestsCounts,',
             '  ' + ',\n  '.join(['AtlasFpcTestsPart%d' % n for n in range(len(parts))] + units) + ';', '', 'begin',
             '  Randomize;', '  RandSeed := RandSeed xor LongInt(GetProcessID);',
             '  Assert.IgnoreCaseDefault := False;']
    lines += ['  AtlasFpcTestsPart%d.Run(ParamStr(1));' % n for n in range(len(parts))]
    lines += ["  WriteLn('passed ', Passed, ' failed ', Failed);", '  if Failed > 0 then', '    Halt(1);', 'end.']
    with open(PROGRAM, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')
    sys.stderr.write('%d Testunits, %d Tests in %d Teilen\n' % (len(units), len(calls), len(parts)))


main()
