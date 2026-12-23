"""Gemeinsamer Zugang der Skripte in Tools/CI zur GitHub-REST-API über `gh api` (#4056).

GraphQL ist in den Cloud-Umgebungen gesperrt, deshalb nur REST. Anmeldung wie bei gh (GH_TOKEN oder gh auth login);
das Skript speichert kein Token. Die Skripte laden dieses Modul über load_helper() aus ihrem eigenen Ordner, damit
sie auch mit `python3 -I` laufen (dann steht der Ordner des Skripts nicht in sys.path).
"""

import json
import os
import re
import subprocess

TIMESTAMP = re.compile(r'^\ufeff?\d{4}-\d\d-\d\dT[\d:.]+Z ?')
ANSI = re.compile(r'\x1b\[[0-9;]*m')
# startup_failure: Der Lauf kam nicht zustande (ungültige Workflow-Datei) und hat keine Jobs.
RED = ('failure', 'timed_out', 'cancelled', 'startup_failure')


class ApiError(Exception):
    """Ein Aufruf von `gh api` ist gescheitert."""


class GhApi:
    """GitHub-REST über `gh api`; Pfade relativ zu https://api.github.com/."""

    def binary(self, path):
        result = subprocess.run(['gh', 'api', path], capture_output=True)
        if result.returncode != 0:
            raise ApiError('gh api %s: %s' % (path, result.stderr.decode('utf-8', 'replace').strip()))
        return result.stdout

    def text(self, path):
        return self.binary(path).decode('utf-8')

    def json(self, path):
        return json.loads(self.text(path))

    def send(self, method, path, body):
        result = subprocess.run(['gh', 'api', '-X', method, path, '--input', '-'], capture_output=True,
                                input=json.dumps(body).encode('utf-8'))
        if result.returncode != 0:
            raise ApiError('gh api -X %s %s: %s %s' % (method, path, result.stdout.decode('utf-8', 'replace').strip(),
                                                      result.stderr.decode('utf-8', 'replace').strip()))
        return json.loads(result.stdout or b'{}')


def default_repo():
    """owner/name aus GITHUB_REPOSITORY oder der URL von origin."""
    if os.environ.get('GITHUB_REPOSITORY'):
        return os.environ['GITHUB_REPOSITORY']
    url = subprocess.run(['git', 'remote', 'get-url', 'origin'], capture_output=True, text=True).stdout.strip()
    match = re.search(r'github\.com[:/]([^/]+/[^/]+?)(?:\.git)?$', url) or re.search(r'/([^/]+/[^/]+?)(?:\.git)?$', url)
    if not match:
        raise SystemExit('Repository unbekannt: --repo owner/name angeben')
    return match.group(1)


def job_log(api, repo, job):
    """(Log, '') eines Jobs, ohne abrufbares Log ('', Meldung). Ein Job, der vor dem Start abgebrochen wurde, hat
    keines (HTTP 404); das darf die Auswertung der übrigen Jobs nicht abbrechen."""
    try:
        return api.text('repos/%s/actions/jobs/%s/logs' % (repo, job['id'])), ''
    except ApiError as error:
        return '', '%s: %s, kein Log (%s)' % (job['name'], job['conclusion'], error)


def log_lines(log):
    """Zeilen eines Job-Logs ohne Zeitstempel und Farbcodes."""
    return [ANSI.sub('', TIMESTAMP.sub('', line)) for line in log.splitlines()]


def parse_options(argv, defaults, flags, usage):
    """Einfache Optionen --name wert und Schalter; unbekannte brechen mit usage ab."""
    result = dict(defaults)
    result.update({flag: False for flag in flags})
    args = list(argv[1:])
    while args:
        name = args.pop(0)
        if name in flags:
            result[name] = True
        elif name in defaults and args:
            result[name] = args.pop(0)
        else:
            raise SystemExit(usage)
    return result
