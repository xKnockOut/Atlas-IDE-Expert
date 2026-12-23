#!/usr/bin/env python3
"""Nachtlauf der Testabdeckung (coverage.yml) auswerten (#4056).

Listet die letzten Läufe von coverage.yml auf einem Branch (Vorgabe main) und liest für den letzten roten Lauf aus
dem Job-Log die Zeilen „Abdeckung <Bereich>: sinkt, Untergrenze …, gemessen …“ von Tools/Linux/Check-Coverage.py.
Das Artefakt coverage-units.tsv ist nicht überall abrufbar (z. B. hinter einem Proxy), das Job-Log schon.

Aufruf: python3 Tools/CI/Get-CoverageRun.py [--branch main] [--runs 5] [--repo owner/name] [--no-log]
                                            [--artifact <Ordner>]

--artifact entpackt das Artefakt coverage des roten Laufs in den Ordner, wenn es erreichbar ist; sonst nur ein Hinweis.

Exit-Code: 0, wenn der jüngste abgeschlossene Lauf grün ist; 1, wenn er rot ist und ein Bereich unter seiner
Untergrenze liegt; 2, wenn er aus einem anderen Grund rot ist (keine Zeile „Abdeckung …“ im Log). Nur lesend;
Netz über `gh api` (REST), Anmeldung wie bei gh (GH_TOKEN oder gh auth login).
"""

import importlib.util
import io
import os
import re
import sys
import zipfile


def load_helper():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'ci_github.py')
    spec = importlib.util.spec_from_file_location('ci_github', path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


github = load_helper()
ApiError = github.ApiError
RED = github.RED
WORKFLOW = 'coverage.yml'
ARTIFACT = 'coverage'
# Schritt in coverage.yml, der die Abdeckung misst und prüft; andere Schritte (Unit-Tests der Messwerkzeuge) schreiben
# dieselben Zeilen mit Testdaten.
MEASURE_STEP = 'Measure-Coverage'
COVERAGE_LINE = re.compile(r'^Abdeckung (.+): (sinkt|fehlt), Untergrenze (\S+) %, gemessen (\S+)(?: %)?$')


def step_lines(lines, marker):
    """Zeilen des Schritts, dessen Kopf „##[group]Run …“ marker enthält; ohne solchen Schritt alle Zeilen."""
    start = next((i for i, line in enumerate(lines) if line.startswith('##[group]Run ') and marker in line), None)
    if start is None:
        return lines
    end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith('##[group]Run ')), len(lines))
    return lines[start:end]


def percent(text):
    try:
        return float(text)
    except ValueError:
        return None


def coverage_rows(log):
    """[(Bereich, Status, Untergrenze, gemessen oder None)] aus dem Schritt, der die Abdeckung misst."""
    rows = []
    for line in step_lines(github.log_lines(log), MEASURE_STEP):
        match = COVERAGE_LINE.match(line.strip())
        if match:
            rows.append((match.group(1), match.group(2), percent(match.group(3)), percent(match.group(4))))
    return rows


def number(value):
    return '–' if value is None else '%.1f %%' % value


def table_lines(rows):
    lines = ['| Bereich | Untergrenze | gemessen | Abstand |', '|---|---:|---:|---:|']
    for area, status, floor, value in rows:
        distance = status if value is None or floor is None else '%+.1f' % (value - floor)
        lines.append('| %s | %s | %s | %s |' % (area, number(floor), number(value), distance))
    return lines


def run_line(run):
    return '%s  %s  %-17s  %-9s  %s  %s' % (run['id'], run['created_at'].replace('T', ' ')[:16], run['event'],
                                           run.get('conclusion') or run['status'], run['head_sha'][:8],
                                           run['html_url'])


def red_run_rows(api, repo, run, out):
    """Bereiche unter der Untergrenze aus den roten Jobs des Laufs (Tabelle nach out)."""
    jobs = api.json('repos/%s/actions/runs/%s/jobs?per_page=100' % (repo, run['id']))['jobs']
    rows = []
    for job in [j for j in jobs if j.get('conclusion') in RED]:
        log, problem = github.job_log(api, repo, job)
        if problem:
            out.write('\n%s\n' % problem)
        rows += coverage_rows(log)
    if rows:
        out.write('\nLetzter roter Lauf %s (%s):\n\n%s\n' % (run['id'], run['html_url'], '\n'.join(table_lines(rows))))
    else:
        out.write('\nLetzter roter Lauf %s: keine Zeile „Abdeckung …“ im Job-Log, anderer Fehler (%s)\n'
                  % (run['id'], run['html_url']))
    return rows


def fetch_artifact(api, repo, run, folder, out):
    """Entpackt das Artefakt coverage des Laufs nach folder; ist es nicht abrufbar, nur ein Hinweis."""
    listing = api.json('repos/%s/actions/runs/%s/artifacts' % (repo, run['id']))['artifacts']
    artifact = next((a for a in listing if a['name'] == ARTIFACT and not a.get('expired')), None)
    if artifact is None:
        out.write('\nArtefakt %s fehlt oder ist abgelaufen\n' % ARTIFACT)
        return
    try:
        data = api.binary('repos/%s/actions/artifacts/%s/zip' % (repo, artifact['id']))
    except ApiError as error:
        # Die Umleitung nennt eine signierte Download-Adresse; sie gehört nicht in die Ausgabe.
        reason = re.sub(r'"?https?://\S+', '<Adresse>', str(error))
        out.write('\nArtefakt %s nicht abrufbar (%s); die Tabelle oben stammt aus dem Job-Log\n' % (ARTIFACT, reason))
        return
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        archive.extractall(folder)
        out.write('\nArtefakt %s in %s: %s\n' % (ARTIFACT, folder, ', '.join(sorted(archive.namelist()))))


def options(argv):
    return github.parse_options(argv, {'--branch': 'main', '--runs': '5', '--repo': None, '--artifact': None},
                                ('--no-log',), __doc__)


def main(argv, api=None, out=sys.stdout):
    opts = options(argv)
    api = api or github.GhApi()
    repo = opts['--repo'] or github.default_repo()
    runs = api.json('repos/%s/actions/workflows/%s/runs?branch=%s&per_page=%s'
                    % (repo, WORKFLOW, opts['--branch'], opts['--runs']))['workflow_runs']
    if not runs:
        out.write('Keine Läufe von %s auf %s\n' % (WORKFLOW, opts['--branch']))
        return 0
    out.write('Läufe von %s auf %s:\n%s\n' % (WORKFLOW, opts['--branch'], '\n'.join(run_line(r) for r in runs)))
    completed = [r for r in runs if r['status'] == 'completed']
    latest = completed[0] if completed else None
    if latest is None or latest['conclusion'] not in RED:
        out.write('\nJüngster abgeschlossener Lauf ist grün.\n' if latest else '\nNoch kein Lauf abgeschlossen.\n')
        return 0
    if opts['--no-log']:
        return 2
    rows = red_run_rows(api, repo, latest, out)
    if opts['--artifact']:
        fetch_artifact(api, repo, latest, opts['--artifact'], out)
    return 1 if rows else 2


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv))
    except ApiError as error:
        sys.exit(str(error))
