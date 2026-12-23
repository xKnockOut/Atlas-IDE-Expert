#!/usr/bin/env python3
"""Pull Request mergen, wenn er grün ist (#4056; Ablauf in docs/Zusammenfuehren.md, „Mergen, wenn grün“).

Prüft den Head-Commit des Pull Requests und mergt nur mit dem Schalter --merge; ohne ihn meldet das Skript nur, ob
alle Bedingungen erfüllt sind. Es mergt nie von selbst, etwa aus einem Workflow.

1. Check-Runs des Head-Commits: Die Pflichtprüfungen check, bauen und fpc-tests sind da (Prepare/** hat keinen
   Branch-Schutz, der sie verlangt; kurz nach einem Push gibt es sie noch nicht), alle Check-Runs sind abgeschlossen
   mit success oder skipped; neutral nur bei „Delphi-Bau und Tests“ (ohne Delphi-Runner meldet dieser Job neutral).
   Bei wiederholten Läufen zählt der jüngste je Name. Commit-Status (Statuses-API), falls vorhanden, muss success sein.
2. mergeable_state lesen, bis er clean ist: Nach einem Merge auf der Basis steht er eine Weile auf unknown (Vorgabe:
   höchstens 300 s, alle 15 s). dirty heißt Konflikt: Basis einmergen. Ändert sich der Head unterdessen, bricht es ab.
3. Squash-Merge mit festem sha des geprüften Heads: Wurde inzwischen gepusht, lehnt GitHub den Merge ab.

Danach Hinweise: „Closes #N“ gegen eine Basis, die nicht der Standardbranch ist, und „Löst #N“ schließt GitHub nicht
(Issue von Hand schließen); geänderte Delphi-Dateien ohne Label „Ungebaut in Delphi (nur FPC)“.

Aufruf: python3 Tools/CI/Merge-WhenGreen.py --pr <Nummer> [--merge] [--wait 300] [--interval 15] [--repo owner/name]

Exit-Code: 0 gemergt bzw. (ohne --merge) mergebar; 1 Prüfungen nicht grün oder ein Aufruf der API vor dem Merge
gescheitert (nichts gemergt); 2 nicht mergebar (geschlossen, Konflikt, anderer Zustand, Zeit abgelaufen, Head geändert);
3 GitHub lehnt den Merge ab. Lassen sich danach nur die Hinweise nicht ermitteln, bleibt es bei 0. Netz über `gh api`
(REST).
"""

import importlib.util
import os
import re
import sys
import time


def load_helper():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'ci_github.py')
    spec = importlib.util.spec_from_file_location('ci_github', path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


github = load_helper()
# Pflichtprüfungen wie im Branch-Schutz von main-merging (docs/Zusammenfuehren.md). GitHub legt die Check-Runs eines
# wartenden Laufs und der Jobs hinter needs erst beim Start an; ohne diese Liste gälte ein solcher Head als grün.
REQUIRED_CHECKS = ('check', 'bauen', 'fpc-tests')
NEUTRAL_ALLOWED = ('Delphi-Bau und Tests',)
OK_CONCLUSIONS = ('success', 'skipped')
FPC_ONLY_LABEL = 'Ungebaut in Delphi (nur FPC)'
DELPHI_FILE = re.compile(r'\.(pas|dpr|dpk|dproj|dfm|fmx|inc)$', re.IGNORECASE)
CLOSING = re.compile(r'\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\s+#(\d+)', re.IGNORECASE)
# Deutsche Schlüsselwörter kennt GitHub nicht: Solche Issues bleiben auch gegen den Standardbranch offen.
CLOSING_DE = re.compile(r'\b(?:löst|behebt|schließt)\s+#(\d+)', re.IGNORECASE)
MERGEABLE = ('clean', 'has_hooks')


class Stop(Exception):
    """Abbruch mit Exit-Code und Meldung."""

    def __init__(self, code, message):
        super().__init__(message)
        self.code = code


def missing_checks(check_runs, required):
    """Pflichtprüfungen, zu denen es am Head-Commit noch keinen Check-Run gibt."""
    names = {item['name'] for item in check_runs}
    return ['%s: noch nicht gestartet' % name for name in required if name not in names]


def check_problems(check_runs, neutral_allowed):
    """Liste „Name: Zustand“ der Check-Runs, die einem Merge im Weg stehen (jüngster Lauf je Name)."""
    latest = {}
    for item in sorted(check_runs, key=lambda c: c['id']):
        latest[item['name']] = item
    problems = []
    for name, item in latest.items():
        if item['status'] != 'completed':
            problems.append('%s: %s' % (name, item['status']))
        elif item['conclusion'] not in OK_CONCLUSIONS and not (
                item['conclusion'] == 'neutral' and name in neutral_allowed):
            problems.append('%s: %s' % (name, item['conclusion']))
    return problems


def status_problems(status):
    if not status.get('total_count'):
        return []
    return ['%s: %s' % (s['context'], s['state']) for s in status.get('statuses', []) if s['state'] != 'success']


def hints(pr, default_branch, files):
    """Was nach dem Merge von Hand bleibt."""
    result = []
    body = pr.get('body') or ''
    issues = set(CLOSING_DE.findall(body))
    if pr['base']['ref'] != default_branch:
        issues |= set(CLOSING.findall(body))
    if issues:
        result.append('GitHub schließt hier nicht selbst (Basis %s, Standardbranch %s): Issue(s) %s von Hand '
                      'schließen (mit Kommentar)' % (pr['base']['ref'], default_branch,
                                                     ', '.join('#' + i for i in sorted(issues, key=int))))
    labels = [label['name'] for label in pr.get('labels', [])]
    if FPC_ONLY_LABEL not in labels and any(DELPHI_FILE.search(f['filename']) for f in files):
        result.append('Delphi-Dateien geändert: Label „%s“ setzen, falls nur unter FPC gebaut' % FPC_ONLY_LABEL)
    return result


class Merger:
    def __init__(self, api, repo, opts, out, sleep):
        self.api, self.repo, self.opts, self.out, self.sleep = api, repo, opts, out, sleep
        self.base = 'repos/%s/pulls/%s' % (repo, opts['--pr'])

    def read_pull(self):
        return self.api.json(self.base)

    def read_check_runs(self, sha):
        """Alle Check-Runs des Commits; die API liefert höchstens 100 je Seite."""
        runs = []
        page = 1
        while True:
            answer = self.api.json('repos/%s/commits/%s/check-runs?per_page=100&page=%d' % (self.repo, sha, page))
            runs += answer['check_runs']
            if len(runs) >= answer['total_count']:
                return runs
            if not answer['check_runs']:
                raise Stop(1, 'Check-Runs unvollständig gelesen (%d von %d)' % (len(runs), answer['total_count']))
            page += 1

    def verify_checks(self, sha):
        runs = self.read_check_runs(sha)
        problems = missing_checks(runs, REQUIRED_CHECKS) + check_problems(runs, NEUTRAL_ALLOWED)
        problems += status_problems(self.api.json('repos/%s/commits/%s/status' % (self.repo, sha)))
        if problems:
            raise Stop(1, 'Prüfungen nicht grün:\n  ' + '\n  '.join(problems))
        self.out.write('Prüfungen grün (%d Check-Runs)\n' % len(runs))

    def wait_until_clean(self, pr, sha):
        waited = 0
        while pr['mergeable_state'] not in MERGEABLE:
            state = pr['mergeable_state']
            if state == 'dirty':
                raise Stop(2, 'mergeable_state dirty: Konflikt mit der Basis, Basis einmergen')
            if state != 'unknown' or waited >= int(self.opts['--wait']):
                raise Stop(2, 'mergeable_state %s nach %d s, nicht mergebar' % (state, waited))
            interval = int(self.opts['--interval'])
            self.sleep(interval)
            waited += interval
            pr = self.read_pull()
            if pr['head']['sha'] != sha:
                raise Stop(2, 'Head geändert (%s statt %s): erneut prüfen' % (pr['head']['sha'][:8], sha[:8]))
        self.out.write('mergeable_state %s\n' % pr['mergeable_state'])
        return pr

    def merge(self, sha):
        try:
            result = self.api.send('PUT', self.base + '/merge', {'merge_method': 'squash', 'sha': sha})
        except github.ApiError as error:
            raise Stop(3, 'Merge abgelehnt: %s' % error)
        self.out.write('Gemergt (Squash): %s\n' % (result.get('sha') or '')[:8])

    def show_hints(self, pr):
        """Hinweise nach dem Merge; ein Fehler beim Lesen ändert am Ergebnis nichts mehr."""
        try:
            default_branch = self.api.json('repos/%s' % self.repo)['default_branch']
            files = self.api.json(self.base + '/files?per_page=100')
        except github.ApiError as error:
            self.out.write('Hinweise nicht ermittelt: %s\n' % error)
            return
        for hint in hints(pr, default_branch, files):
            self.out.write('Hinweis: %s\n' % hint)

    def run(self):
        pr = self.read_pull()
        if pr['state'] != 'open' or pr.get('merged'):
            raise Stop(2, 'PR #%s ist nicht offen' % self.opts['--pr'])
        sha = pr['head']['sha']
        self.out.write('PR #%s, Head %s, Basis %s\n' % (self.opts['--pr'], sha[:8], pr['base']['ref']))
        self.verify_checks(sha)
        pr = self.wait_until_clean(pr, sha)
        if not self.opts['--merge']:
            self.out.write('Alle Bedingungen erfüllt; mergen mit --merge\n')
        else:
            self.merge(sha)
        self.show_hints(pr)
        return 0


def main(argv, api=None, out=sys.stdout, sleep=time.sleep):
    opts = github.parse_options(argv, {'--pr': None, '--repo': None, '--wait': '300', '--interval': '15'},
                                ('--merge',), __doc__)
    if not opts['--pr']:
        raise SystemExit(__doc__)
    merger = Merger(api or github.GhApi(), opts['--repo'] or github.default_repo(), opts, out, sleep)
    try:
        return merger.run()
    except Stop as stop:
        out.write('%s\n' % stop)
        return stop.code


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv))
    except github.ApiError as error:
        sys.exit(str(error))
