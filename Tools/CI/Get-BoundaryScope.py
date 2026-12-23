#!/usr/bin/env python3
"""Entscheidet, ob der Selbsttest der Modulgrenzen (Tools/Test-PackageDependencies.ps1) laufen muss.

Der Selbsttest prüft das Prüfskript Check-PackageDependencies.ps1 mit absichtlichen Verstößen, nicht den Quelltext, und
kostet etwa 80 Läufer-Minuten. Er läuft deshalb nur, wenn sich seit dem Vergleichsstand etwas ändert, das ihn betrifft:
die Prüfung, ihre Fälle, der Workflow, die Verträge in Base, atlas.json (ohne Ausnahmen, die kein Fall nennt) oder eine
gelöschte bzw. verschobene Unit, die ein Fall beim Namen nennt.

Aufruf (Job umfang in package-dependencies.yml):

    python3 Tools/CI/Get-BoundaryScope.py --event <Ereignis> --branch <Branch> [--root <Ordner>] [--repo owner/name]

Vergleichsstand:
    pull_request  erster Elter des Merge-Commits, also der Stand des Ziels
    push          letzter grüner Lauf dieses Workflows auf dem Branch. Nicht der Stand vor dem Push: Einen wartenden Lauf
                  ersetzt der neueste, die Änderung des ersetzten Laufs fiele sonst unter den Tisch.
    sonst         keiner (Merge Queue, von Hand): Der Selbsttest läuft.
Ohne Vergleichsstand (neuer Branch, API nicht erreichbar) läuft er ebenfalls.

Ausgabe: grenzen=true oder grenzen=false auf stdout (für GITHUB_OUTPUT), der Grund auf stderr. Netz nur bei push über
`gh api` (REST, GH_TOKEN mit actions: read).
"""

import importlib.util
import json
import os
import re
import subprocess
import sys
from urllib.parse import quote


def load_helper():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'ci_github.py')
    spec = importlib.util.spec_from_file_location('ci_github', path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


github = load_helper()
ApiError = github.ApiError
WORKFLOW = 'package-dependencies.yml'
SELFTEST = 'Tools/Test-PackageDependencies.ps1'
SETTINGS = 'atlas.json'
AFFECTING = re.compile(r'^(Tools/(Check|Test)-PackageDependencies\.ps1$|\.github/workflows/package-dependencies\.yml$|'
                       r'Packages/Atlas\.IDE\.Base/Source/Foundation/|Tools/AdapterRoles\.known\.txt$|'
                       r'Tests/Data/Architecture/)')
USAGE = 'Aufruf: Get-BoundaryScope.py --event <Ereignis> --branch <Branch> [--root <Ordner>] [--repo owner/name]'


class Repository:
    """Lesender Zugriff auf den Checkout über git."""

    def __init__(self, root):
        self.root = root

    def run(self, *args):
        return subprocess.run(['git', '-C', self.root, '-c', 'core.quotepath=off', *args], capture_output=True,
                              text=True, encoding='utf-8')

    def text(self, *args):
        result = self.run(*args)
        if result.returncode != 0:
            raise SystemExit('git %s: %s' % (' '.join(args), result.stderr.strip()))
        return result.stdout

    def fetch(self, sha):
        """True, wenn der Commit da ist; ein flacher Checkout holt ihn nach."""
        if self.run('cat-file', '-e', sha + '^{commit}').returncode == 0:
            return True
        return self.run('fetch', '-q', '--depth=1', 'origin', sha).returncode == 0

    def read(self, path):
        with open(os.path.join(self.root, path), encoding='utf-8-sig') as f:
            return f.read()


def last_green_commit(api, repo, branch, log):
    """Commit des letzten grünen Laufs nach einem Push auf branch, sonst None."""
    path = 'repos/%s/actions/workflows/%s/runs?branch=%s&event=push&status=success&per_page=1' % (
        repo, WORKFLOW, quote(branch, safe=''))
    try:
        runs = api.json(path)['workflow_runs']
    except ApiError as error:
        print(error, file=log)
        return None
    return runs[0]['head_sha'] if runs else None


def base_of(options, repository, api, log):
    """Vergleichsstand oder None."""
    if options['--event'] == 'pull_request':
        return repository.text('rev-parse', 'HEAD^1').strip()
    if options['--event'] == 'push':
        repo = options['--repo'] or github.default_repo()
        sha = last_green_commit(api or github.GhApi(), repo, options['--branch'], log)
        if sha and repository.fetch(sha):
            return sha
    return None


def named_settings(text, cases):
    """atlas.json ohne die Ausnahmen (allow), deren Modul kein Fall nennt."""
    settings = json.loads(text)
    for rule in settings.get('rules', {}).values():
        if isinstance(rule, dict) and 'allow' in rule:
            rule['allow'] = [entry for entry in rule['allow'] if '.'.join(entry.split('.')[:3]) in cases]
    return settings


def settings_changed(repository, base, cases):
    old = repository.run('show', '%s:%s' % (base, SETTINGS))
    if old.returncode != 0:
        return True
    return named_settings(old.stdout.lstrip('\ufeff'), cases) != named_settings(repository.read(SETTINGS), cases)


def reason_since(repository, base):
    """Grund für den Selbsttest seit base; leer ohne betroffene Änderung."""
    # Ohne Umbenennungen: Sonst fehlte der alte Pfad eines Vertrags, der aus Foundation in einen anderen Ordner wandert.
    for path in repository.text('diff', '--name-only', '--no-renames', base, 'HEAD').splitlines():
        if AFFECTING.match(path):
            return '%s geändert' % path
    cases = repository.read(SELFTEST)
    if settings_changed(repository, base, cases):
        return '%s geändert' % SETTINGS
    # Gelöschte oder umbenannte Units zählen nur, wenn ein Fall sie beim Namen nennt.
    for line in repository.text('diff', '--name-status', '-M', '--diff-filter=DR', base, 'HEAD', '--',
                                'Packages').splitlines():
        old = line.split('\t')[1]
        name, extension = os.path.splitext(os.path.basename(old))
        if extension == '.pas' and name in cases:
            return '%s gelöscht oder verschoben, der Selbsttest nennt %s' % (old, name)
    return ''


def main(argv, api=None, out=sys.stdout, log=sys.stderr):
    options = github.parse_options(argv, {'--event': '', '--branch': '', '--root': '.', '--repo': ''}, (), USAGE)
    repository = Repository(options['--root'])
    base = base_of(options, repository, api, log)
    reason = reason_since(repository, base) if base else 'kein Vergleichsstand'
    if reason:
        print('Selbsttest nötig: %s' % reason, file=log)
    else:
        print('Keine Änderung seit %s, die den Selbsttest betrifft; er läuft nachts.' % base[:8], file=log)
    print('grenzen=%s' % ('true' if reason else 'false'), file=out)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
