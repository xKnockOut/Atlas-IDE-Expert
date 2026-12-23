#!/usr/bin/env python3
"""Fehler der roten CI-Läufe eines Pull Requests oder Commits zusammenfassen (#4056).

Je roter Lauf (GitHub Actions) die gescheiterten Jobs mit Schritt und Exit-Code, daraus die Fehlermeldungen
(`::error`, im Log `##[error]`), gescheiterte Tests (`FAIL …`), die Meldungen der Duplikatprüfung („New copy: …“
bzw. „Neue Kopie: …“ mit den Fundstellen) und die letzte Ausgabe vor dem Abbruch. Sammeljobs, die nur Ergebnisse
anderer Jobs auswerten (bauen, check: Zeile „server: success, pruefen: failure“), erscheinen als Folgefehler mit
Verweis auf die eigentlich gescheiterten Jobs. Ein abgebrochener Job ohne Log erscheint nur mit seinem Ergebnis.

Aufruf: python3 Tools/CI/Get-CiFailures.py (--pr <Nummer> | --sha <Commit> | --run <Lauf-ID>) [--repo owner/name]

Exit-Code 0 ohne roten Lauf, 1 mit rotem Lauf. Nur lesend; Netz über `gh api` (REST).
"""

import importlib.util
import os
import re
import sys


def load_helper():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'ci_github.py')
    spec = importlib.util.spec_from_file_location('ci_github', path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


github = load_helper()
RED = github.RED
PROCESS_EXIT = re.compile(r'^##\[error\]Process completed with exit code (\d+)\.$')
DUPLICATE = re.compile(r'^(New copy|Neue Kopie): ')
JOB_RESULT = r'[\w-]+: (?:success|failure|cancelled|skipped)'
RESULTS_LINE = re.compile(r'^%s(?:, %s)*$' % (JOB_RESULT, JOB_RESULT))


def content_lines(log):
    """Ausgabezeilen des Logs ohne die Köpfe der Schritte (##[group]Run … bis ##[endgroup]: Befehl und env)."""
    result = []
    in_header = False
    for line in github.log_lines(log):
        if line.startswith('##[group]'):
            in_header = True
        elif line.startswith('##[endgroup]'):
            in_header = False
        elif not in_header:
            result.append(line)
    return result


def duplicate_blocks(lines):
    blocks = []
    for index, line in enumerate(lines):
        if DUPLICATE.match(line):
            block = [line]
            for follow in lines[index + 1:]:
                if not follow.startswith('  '):
                    break
                block.append(follow)
            blocks.append(block)
    return blocks


def last_output(lines, end):
    """Letzte Ausgabezeile vor dem Abbruch an Position end (ohne Steuerzeilen ##[…])."""
    for line in reversed(lines[:end]):
        if line.strip() and not line.startswith('##['):
            return line.strip()
    return ''


def summarize_log(log):
    """{errors, tests, duplicates, last, exit_code, results} eines Job-Logs."""
    lines = content_lines(log)
    summary = {'errors': [], 'tests': [], 'duplicates': duplicate_blocks(lines), 'last': '', 'exit_code': None,
               'results': {}}
    for index, line in enumerate(lines):
        exit_match = PROCESS_EXIT.match(line)
        if exit_match:
            if summary['exit_code'] is None:
                summary['exit_code'] = int(exit_match.group(1))
                summary['last'] = last_output(lines, index)
        elif line.startswith('##[error]'):
            summary['errors'].append(line[len('##[error]'):])
        elif line.startswith('FAIL '):
            summary['tests'].append(line)
        elif RESULTS_LINE.match(line):
            summary['results'] = dict(pair.split(': ') for pair in line.split(', '))
    return summary


def causes(results, jobs):
    """Namen der roten Jobs hinter den gescheiterten Abhängigkeiten eines Sammeljobs (Matrix: „pruefen (kern)“)."""
    found = []
    for need, result in results.items():
        if result not in RED:
            continue
        matching = [j['name'] for j in jobs if j.get('conclusion') in RED
                    and (j['name'] == need or j['name'].startswith(need + ' ('))]
        found += matching or [need]
    return found


def failed_steps(job):
    return ', '.join('„%s“' % s['name'] for s in job.get('steps', []) if s.get('conclusion') in RED)


def job_lines(job, summary, jobs):
    follow_up = causes(summary['results'], jobs)
    if follow_up:
        return ['  %s: Folgefehler von %s' % (job['name'], ', '.join(follow_up))]
    exit_text = '' if summary['exit_code'] is None else ' (Exit-Code %d)' % summary['exit_code']
    lines = ['  %s: Schritt %s%s – %s' % (job['name'], failed_steps(job) or '?', exit_text, job['html_url'])]
    lines += ['    ::error %s' % e for e in summary['errors']]
    lines += ['    %s' % t for t in summary['tests']]
    for block in summary['duplicates']:
        lines += ['    %s' % b for b in block]
    if summary['last']:
        lines.append('    letzte Ausgabe: %s' % summary['last'])
    return lines


def run_lines(api, repo, run):
    jobs = api.json('repos/%s/actions/runs/%s/jobs?per_page=100' % (repo, run['id']))['jobs']
    lines = ['Lauf „%s“ %s (%s, %s): %s' % (run['name'], run['id'], run['event'], run['head_branch'], run['html_url'])]
    red = [j for j in jobs if j.get('conclusion') in RED]
    if not red:
        lines.append('  %s, kein roter Job%s' % (run['conclusion'], ': Workflow-Datei ungültig?'
                                                 if run['conclusion'] == 'startup_failure' else ''))
    for job in red:
        log, problem = github.job_log(api, repo, job)
        if problem:
            lines.append('  %s – %s' % (problem, job['html_url']))
        else:
            lines += job_lines(job, summarize_log(log), jobs)
    return lines


def runs_to_check(api, repo, opts):
    """(Beschreibung, Läufe) für --run, --pr oder --sha."""
    if opts['--run']:
        run = api.json('repos/%s/actions/runs/%s' % (repo, opts['--run']))
        return 'Lauf %s' % run['id'], [run]
    sha = opts['--sha']
    label = 'Commit'
    if opts['--pr']:
        sha = api.json('repos/%s/pulls/%s' % (repo, opts['--pr']))['head']['sha']
        label = 'PR #%s, Commit' % opts['--pr']
    if not sha:
        raise SystemExit(__doc__)
    runs = api.json('repos/%s/actions/runs?head_sha=%s&per_page=100' % (repo, sha))['workflow_runs']
    return '%s %s' % (label, sha[:8]), runs


def main(argv, api=None, out=sys.stdout):
    opts = github.parse_options(argv, {'--pr': None, '--sha': None, '--run': None, '--repo': None}, (), __doc__)
    api = api or github.GhApi()
    repo = opts['--repo'] or github.default_repo()
    title, runs = runs_to_check(api, repo, opts)
    red = [r for r in runs if r.get('conclusion') in RED]
    pending = [r['name'] for r in runs if r.get('status') != 'completed']
    if pending:
        out.write('%s: noch nicht fertig: %s\n' % (title, ', '.join(pending)))
    if not red:
        out.write('%s: Kein roter Lauf (%d Läufe)\n' % (title, len(runs)))
        return 0
    out.write('%s: %d rote(r) Lauf/Läufe\n' % (title, len(red)))
    for run in red:
        out.write('\n'.join(run_lines(api, repo, run)) + '\n')
    return 1


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv))
    except github.ApiError as error:
        sys.exit(str(error))
