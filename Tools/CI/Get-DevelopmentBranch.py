#!/usr/bin/env python3
"""Stand der Entwicklung für Nachtläufe: der höchste Branch Prepare/v*, ohne einen solchen main-merging.

Ein Zeitplan läuft immer auf dem Standardbranch (main). coverage.yml und module-boundaries-nightly.yml prüfen aber den
Stand, an dem gerade gearbeitet wird; beide fragen ihn hier ab, damit sie denselben meinen.

Aufruf: python3 Tools/CI/Get-DevelopmentBranch.py [--repo owner/name] >> "$GITHUB_OUTPUT"

Ausgabe: branch=<Name> und sha=<Commit>. Exit-Code 1 ohne Ausgabe, wenn die GitHub-API nicht antwortet. Nur lesend; Netz
über `gh api` (REST), Anmeldung wie bei gh (GH_TOKEN oder gh auth login).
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
ApiError = github.ApiError
PREFIX = 'refs/heads/'
PREPARE = 'Prepare/v'
FALLBACK = 'main-merging'


def version(ref):
    """Zahlen des Branchnamens als Sortierschlüssel: v2.10.0 liegt über v2.9.0."""
    return [int(number) for number in re.findall(r'\d+', ref['ref'])]


def development_branch(api, repo):
    """(Branch, Commit) des Stands, an dem gearbeitet wird."""
    refs = api.json('repos/%s/git/matching-refs/heads/%s' % (repo, PREPARE))
    ref = max(refs, key=version) if refs else api.json('repos/%s/git/ref/heads/%s' % (repo, FALLBACK))
    return ref['ref'][len(PREFIX):], ref['object']['sha']


def main(argv, api=None, out=None):
    options = github.parse_options(argv, {'--repo': ''}, (), __doc__)
    out = out or sys.stdout
    try:
        branch, sha = development_branch(api or github.GhApi(), options['--repo'] or github.default_repo())
    except ApiError as error:
        print('Stand der Entwicklung unbekannt: %s' % error, file=sys.stderr)
        return 1
    print('branch=%s\nsha=%s' % (branch, sha), file=out)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
