#!/usr/bin/env python3
"""Mutationslauf für eine Unit unter Free Pascal (#3990): zeigt, ob die Tests eine Stelle wirklich prüfen.

Aufruf: Mutate-Fpc.py <Unit.pas> [<Testliste>] [--server <AtlasServer>] [--operators a,b] [--routine <Name>]
                      [--only 3,7] [--lock <Datei>] [--timeout <Sekunden>] [--report <Datei.md>] [--list]

<Testliste> ist eine Datei im Format von Tools/Linux/FpcTests.txt oder eine Komma-Liste von Testunits
("Atlas.Text.Chars.Tests"). Nur eine kleine Teilliste nennen: jeder Mutant baut das Testprogramm neu. Ohne
<Testliste> nimmt das Skript die Testunits aus FpcTests.txt, die die Unit direkt einbinden (Tools/Linux/Tests-For.py
--direct, #4053).

Ablauf: Die Mutanten erzeugt der Server selbst (AtlasServer --mutate <Unit> --format json, Generator
Atlas.Common.Mutation.Generator, derselbe wie im MCP-Werkzeug get_mutants): Vergleiche und Grenzen
(boundary, equality), and/or, not entfernen, +/-, ±1 entfernen, True/False, 0/1, Anweisung entfernen und
Exit(Default). Zuerst läuft die Testliste unverändert und muss grün sein. Danach wird je Mutant die Unit im
Arbeitsbaum geändert, Tools/Linux/Test-Fpc.sh mit der Liste ausgeführt und die Unit wieder hergestellt (auch
bei Abbruch mit Strg+C, kill oder durch das Schließen des Terminals). Ergebnis je Mutant:
  getötet            ein Test schlug fehl oder das Programm stürzte ab (gut)
  überlebt           alle Tests grün: Testlücke oder äquivalenter Mutant
  nicht übersetzbar  Test-Fpc.sh endete mit 2/3 (der Mutant ergibt kein gültiges Pascal)
  Zeitüberschreitung Lauf nach --timeout Sekunden abgebrochen (Standard: zehnmal der grüne Lauf, mindestens
                     30 s; meist eine Endlosschleife, zählt als getötet)
  übersprungen       Versatz passt nicht zum Dateiinhalt

Der Bericht (Markdown, stdout oder --report) nennt je Mutant Zeile, Operator, Routine, Änderung und die
fehlgeschlagenen Tests; nach Strg+C mit den bis dahin geprüften Mutanten. Mit --only lässt sich ein einzelner Mutant nach einem neuen Test erneut prüfen
(Test zuerst rot gegen den Mutanten). --list gibt nur die Mutanten aus, ohne zu bauen.

Voraussetzungen: FPC trunk und der Server aus Tools/Linux/Build-AtlasServer.sh (Standard für --server:
Output/Linux64/Bin/AtlasServer). Mit --lock (oder ATLAS_FPC_LOCK) hält das Skript die Sperre wie flock(1) für
den ganzen Lauf, damit parallele FPC-Läufe auf einer Maschine nicht gleichzeitig übersetzen. Ein Mutant kostet
mit einer Testunit wenige Sekunden (Test-Fpc.sh übersetzt nur die Units, die die Liste braucht). Der Generator kennt die FPC-Symbole nicht:
Code in {$IFDEF}-Zweigen, die unter FPC nicht aktiv sind, überlebt immer; solche Units besser meiden.

Nicht Teil von CI oder Build: ein Werkzeug für gezielte Läufe von Hand. Exit-Code 0 nach dem Lauf (auch mit
Überlebenden), 2 bei Aufruffehlern, wenn der Server keine Mutanten liefert, oder bei roter Ausgangslage.
"""
import argparse
import contextlib
import fcntl
import importlib.util
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))

KILLED = 'getötet'
SURVIVED = 'überlebt'
NOT_COMPILABLE = 'nicht übersetzbar'
TIMEOUT = 'Zeitüberschreitung'
SKIPPED = 'übersprungen'

_BOM = b'\xef\xbb\xbf'
# Der Name endet erst am trennenden ": ": Fallnamen von [TestCase] enthalten oft Leerzeichen.
_FAIL = re.compile(r'^\s*FAIL\s+(.+?): ', re.M)


class NoTests(Exception):
    """Ohne Testliste bindet kein Eintrag aus FpcTests.txt die Unit direkt ein."""


class ServerError(Exception):
    """Der Server fehlt oder lehnt den Aufruf ab (Unit nicht gefunden, unbekannter Operator); mit seiner Meldung."""


class MutantMismatch(Exception):
    """Der Text an den Offsets des Mutanten ist nicht sein Original."""


def parse_mutants(text):
    """Mutanten aus der JSON-Ausgabe von AtlasServer --mutate --format json."""
    return list(json.loads(text).get('mutants', []))


def apply_mutant(text, mutant):
    """Text mit dem Mutanten; die Offsets zählen wie in Delphi UTF-16-Einheiten."""
    data = text.encode('utf-16-le')
    start, end = 2 * mutant['startOffset'], 2 * mutant['endOffset']
    if data[start:end].decode('utf-16-le', 'replace') != mutant['original']:
        raise MutantMismatch('Mutant %s: Original passt nicht zum Text' % mutant['id'])
    return (data[:start] + mutant['replacement'].encode('utf-16-le') + data[end:]).decode('utf-16-le')


class SourceFile:
    """Die zu mutierende Unit: merkt sich den Inhalt und stellt ihn wieder her (BOM und Zeilenenden bleiben)."""

    def __init__(self, path):
        # Ein symbolischer Verweis bliebe sonst beim Ersetzen nicht erhalten.
        self.path = os.path.realpath(path)
        with open(path, 'rb') as f:
            self.original = f.read()
        self.bom = self.original.startswith(_BOM)
        self.text = self.original[len(_BOM) if self.bom else 0:].decode('utf-8')

    def write(self, text):
        with open(self.path, 'wb') as f:
            f.write((_BOM if self.bom else b'') + text.encode('utf-8'))

    def restore(self):
        """Schreibt den Ausgangsinhalt in einem Schritt zurück: Ein Abbruch dabei kürzt die Unit nicht."""
        handle, temp = tempfile.mkstemp(prefix='.', suffix='.tmp', dir=os.path.dirname(self.path))
        try:
            with open(handle, 'wb') as f:
                f.write(self.original)
            shutil.copymode(self.path, temp)
            os.replace(temp, self.path)
        finally:
            with contextlib.suppress(FileNotFoundError):
                os.remove(temp)


def classify(exit_code, timed_out):
    if timed_out:
        return TIMEOUT
    if exit_code == 0:
        return SURVIVED
    if exit_code in (2, 3):
        return NOT_COMPILABLE
    return KILLED


def failed_tests(output):
    """Klasse.Methode bzw. Klasse.Methode[Fall] der fehlgeschlagenen Tests aus der Ausgabe des Testprogramms."""
    result = []
    for name in _FAIL.findall(output):
        method, bracket, case = name.partition('[')
        result.append('.'.join(method.split('.')[-2:]) + bracket + case)
    return result


def direct_tests(unit):
    """Testunits aus FpcTests.txt, die die Unit (Pfad) direkt einbinden, über Tools/Linux/Tests-For.py."""
    spec = importlib.util.spec_from_file_location('tests_for', os.path.join(REPO, 'Tools', 'Linux', 'Tests-For.py'))
    tests_for = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tests_for)
    project = tests_for.Project(REPO)
    return project.tests_for(project.targets([unit]), True)[0]


def test_list(value, directory, unit='', finder=direct_tests):
    """Pfad einer Testliste: eine vorhandene Datei, eine aus der Komma-Liste erzeugte oder ohne value die Tests,
    die unit direkt einbinden (NoTests, wenn es keine gibt)."""
    if value and os.path.isfile(value):
        return value
    names = [s.strip() for s in value.split(',') if s.strip()]
    if not value:
        names = finder(unit)
        if not names:
            raise NoTests('Keine Testunit in FpcTests.txt bindet %s direkt ein: Testliste angeben' % unit)
    path = os.path.join(directory, 'tests.txt')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(names) + '\n')
    return path


def fpc_runner(timeout):
    """Führt Test-Fpc.sh mit der Liste aus: (Exit-Code, Zeitüberschreitung, Ausgabe). timeout ist eine Liste mit
    einem Wert (None = ohne Grenze), damit main sie nach dem grünen Lauf setzen kann."""
    def run(list_path):
        command = [os.path.join(REPO, 'Tools', 'Linux', 'Test-Fpc.sh'), list_path]
        process = subprocess.Popen(command, cwd=REPO, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   text=True, errors='replace', start_new_session=True)
        try:
            output, _ = process.communicate(timeout=timeout[0])
            return process.returncode, False, output
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            output, _ = process.communicate()
            return None, True, output
        except BaseException:
            os.killpg(process.pid, signal.SIGKILL)
            raise
    return run


def mutant_timeout(explicit, green_seconds):
    """Grenze je Mutant: --timeout oder das Zehnfache des grünen Laufs, mindestens 30 s (Endlosschleifen)."""
    return explicit or max(30, int(10 * green_seconds))


def stop_on_signals():
    """Strg+C, kill und das Schließen des Terminals brechen wie KeyboardInterrupt ab; nur das erste Signal zählt, damit
    ein weiteres das Wiederherstellen der Unit nicht unterbricht. Was der Aufrufer ignoriert (nohup), bleibt es."""
    numbers = [n for n in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP) if signal.getsignal(n) != signal.SIG_IGN]

    def stop(number, frame):
        for n in numbers:
            signal.signal(n, signal.SIG_IGN)
        raise KeyboardInterrupt
    for number in numbers:
        signal.signal(number, stop)


def run_mutants(source, mutants, list_path, runner, log=None):
    """Baut und testet je Mutant; die Unit ist danach wieder im Ausgangszustand."""
    results = []
    for mutant in mutants:
        started = time.monotonic()
        result = dict(mutant, failed=[])
        try:
            source.write(apply_mutant(source.text, mutant))
            code, timed_out, output = runner(list_path)
            result['result'] = classify(code, timed_out)
            result['failed'] = failed_tests(output)
        except MutantMismatch:
            result['result'] = SKIPPED
        except KeyboardInterrupt:
            if log:
                log('Abgebrochen nach %d von %d Mutanten' % (len(results), len(mutants)))
            break
        finally:
            source.restore()
        result['seconds'] = time.monotonic() - started
        results.append(result)
        if log:
            log('M%d Z.%d %s: %s (%.0f s)' % (mutant['id'], mutant['line'], mutant['operator'], result['result'],
                                             result['seconds']))
    return results


def _cell(text):
    return '`%s`' % ' '.join(text.split()).replace('|', '\\|') if text else '–'


def markdown(unit, results, seconds):
    count = {r: sum(1 for x in results if x['result'] == r)
             for r in (KILLED, SURVIVED, NOT_COMPILABLE, TIMEOUT, SKIPPED)}
    lines = ['## Mutationslauf %s' % unit, '',
             '| Unit | Mutanten | getötet | überlebt | nicht übersetzbar | Zeitüberschreitung | Laufzeit |',
             '|---|---|---|---|---|---|---|',
             '| %s | %d | %d | %d | %d | %d | %.0f s |' % (unit, len(results), count[KILLED], count[SURVIVED],
                                                       count[NOT_COMPILABLE], count[TIMEOUT], seconds),
             '', '| Nr. | Zeile | Operator | Routine | Änderung | Ergebnis | Fehlgeschlagene Tests |',
             '|---|---|---|---|---|---|---|']
    for r in results:
        lines.append('| %d | %d | %s | %s | %s → %s | %s | %s |' % (
            r['id'], r['line'], r['operator'], r['routine'] or '–', _cell(r['original']), _cell(r['replacement']),
            r['result'], ', '.join(r['failed'][:3]) + (' …' if len(r['failed']) > 3 else '')))
    return '\n'.join(lines) + '\n'


@contextlib.contextmanager
def _locked(path, log):
    """Hält die Sperre (wie flock(1)) für den ganzen Lauf: ein Mutant übersetzt in Sekunden, das Warten auf die
    Sperre je Mutant dauerte länger als der Lauf."""
    if not path:
        yield
        return
    with open(path, 'a') as f:
        log('Warte auf %s' % path)
        fcntl.flock(f, fcntl.LOCK_EX)
        try:
            yield
        finally:
            fcntl.flock(f, fcntl.LOCK_UN)


def server_mutants(server, unit, operators, routine):
    command = [server, '--mutate', unit, '--format', 'json']
    if operators:
        command += ['--operators', operators]
    if routine:
        command += ['--routine', routine]
    try:
        result = subprocess.run(command, capture_output=True, text=True)
    except OSError as e:
        raise ServerError('Server nicht startbar: %s' % e)
    if result.returncode != 0:
        raise ServerError('Der Server lieferte keine Mutanten (Exit-Code %d): %s' % (
            result.returncode, (result.stderr or result.stdout).strip()))
    return parse_mutants(result.stdout)


def _arguments(argv):
    parser = argparse.ArgumentParser(description='Mutationslauf für eine Unit unter FPC (#3990).')
    parser.add_argument('unit')
    parser.add_argument('tests', nargs='?', default='')
    parser.add_argument('--server', default=os.path.join(REPO, 'Output', 'Linux64', 'Bin', 'AtlasServer'))
    parser.add_argument('--operators', default='')
    parser.add_argument('--routine', default='')
    parser.add_argument('--only', default='')
    parser.add_argument('--lock', default=os.environ.get('ATLAS_FPC_LOCK', ''))
    parser.add_argument('--timeout', type=int, default=0)
    parser.add_argument('--report', default='')
    parser.add_argument('--list', action='store_true')
    return parser.parse_args(argv)


def main(argv):
    args = _arguments(argv)
    unit = os.path.abspath(args.unit)
    log = lambda text: print(text, file=sys.stderr, flush=True)  # noqa: E731
    try:
        mutants = server_mutants(args.server, unit, args.operators, args.routine)
    except ServerError as e:
        log(str(e))
        return 2
    if args.only:
        wanted = {int(s) for s in args.only.split(',')}
        mutants = [m for m in mutants if m['id'] in wanted]
    if args.list:
        for m in mutants:
            print('M%d Z.%d %s %s: %s → %s' % (m['id'], m['line'], m['operator'], m['routine'], m['original'],
                                             m['replacement']))
        return 0
    timeout = [None]
    runner = fpc_runner(timeout)
    with _locked(args.lock, log), tempfile.TemporaryDirectory() as directory:
        started = time.monotonic()
        try:
            list_path = test_list(args.tests, directory, unit)
        except NoTests as e:
            log(str(e))
            return 2
        code, _, output = runner(list_path)
        if code != 0:
            log(output[-3000:])
            log('Ausgangslage nicht grün (Exit-Code %s): erst die Tests reparieren' % code)
            return 2
        timeout[0] = mutant_timeout(args.timeout, time.monotonic() - started)
        log('Ausgangslage grün (%.0f s), %d Mutanten, Grenze je Mutant %d s' % (
            time.monotonic() - started, len(mutants), timeout[0]))
        source = SourceFile(unit)
        stop_on_signals()
        try:
            results = run_mutants(source, mutants, list_path, runner, log)
        finally:
            # Traf das Signal gerade beim Wiederherstellen ein, holt dieser Schritt es nach.
            source.restore()
    text = markdown(os.path.relpath(unit, REPO), results, time.monotonic() - started)
    if args.report:
        with open(args.report, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text)
    print(text)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
