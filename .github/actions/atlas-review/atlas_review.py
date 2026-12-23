"""Review-Kommentare aus dem SARIF von AtlasServer --check (#107).

Liest das SARIF, nimmt nur neue Treffer (ohne Baseline alle, mit Baseline baselineState new), legt sie als einen
Pull-Request-Review mit Kommentaren an den geänderten Zeilen an und schreibt eine Zusammenfassung nach
GITHUB_STEP_SUMMARY. Treffer in Zeilen außerhalb des Diffs bekommen keinen Kommentar (die REST-API lehnt sie ab), sie
zählen nur in der Zusammenfassung. Schon gesetzte Kommentare (gleiche Marke) kommen nicht doppelt.

Absichtlich über die REST-API und nicht über SARIF-Upload: Code Scanning braucht bei privaten Repos GitHub Advanced
Security. Fehlt die Schreibberechtigung (z. B. Pull Request aus einem Fork), gibt es nur eine Warnung.

Nur Standardbibliothek; läuft mit dem Python der GitHub-Runner (Windows und Linux).
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from collections import Counter, namedtuple

MARKER_PREFIX = '<!-- atlas-review:'
_MARKER_RE = re.compile(re.escape(MARKER_PREFIX) + r'([^ ]+) -->')
_HUNK_RE = re.compile(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@')
_LEVEL_RANK = {'note': 1, 'none': 1, 'warning': 2, 'error': 3}
_FAIL_ON_RANK = {'never': 99, 'error': 3, 'warning': 2}
_PAGE_LIMIT = 30

Finding = namedtuple('Finding', 'path line rule level message marker')
Selection = namedtuple('Selection', 'comments outside_diff already_posted over_limit')


def commentable_lines(patch):
    """Zeilennummern der rechten Seite (neue Fassung), die im Diff stehen: hinzugefügte und Kontextzeilen."""
    lines = set()
    current = None
    # Nicht splitlines: Es trennt auch an Seitenvorschub, U+0085 und U+2028, danach wären alle Nummern zu hoch.
    rows = (patch or '').split('\n')
    if not rows[-1]:
        rows.pop()
    for text in rows:
        hunk = _HUNK_RE.match(text)
        if hunk:
            current = int(hunk.group(1))
            continue
        if current is None or text.startswith('\\'):
            continue
        if text.startswith('-'):
            continue
        lines.add(current)
        current += 1
    return lines


def load_sarif(path):
    with open(path, encoding='utf-8-sig') as f:
        return json.load(f)


def _marker(result, path, line, rule, message):
    fingerprint = (result.get('partialFingerprints') or {}).get('atlasBaseline/v1')
    if not fingerprint:
        digest = hashlib.sha1('\n'.join((rule, path, str(line), message)).encode('utf-8')).hexdigest()[:16]
        fingerprint = 'h' + digest
    return '{}:{}'.format(path, fingerprint).replace(' ', '%20')


def _is_new(result):
    if result.get('suppressions'):
        return False
    return result.get('baselineState', 'new') == 'new'


def _finding(result):
    locations = result.get('locations') or []
    if not locations:
        return None
    physical = locations[0].get('physicalLocation') or {}
    region = physical.get('region') or {}
    uri = (physical.get('artifactLocation') or {}).get('uri')
    if not uri or not region.get('startLine'):
        return None
    path = urllib.parse.unquote(uri).replace('\\', '/')
    line = int(region['startLine'])
    rule = result.get('ruleId', '')
    # message.text ist der Katalogname der Regel (stabil für Code Scanning), die Meldung dieses Treffers steht in
    # properties.detail. Die Marke bleibt beim Katalognamen, sonst kämen schon gesetzte Kommentare noch einmal.
    title = (result.get('message') or {}).get('text', '')
    detail = (result.get('properties') or {}).get('detail') or title
    return Finding(path, line, rule, result.get('level', 'warning'), detail,
                   _marker(result, path, line, rule, title))


def new_findings(sarif):
    """Neue Treffer aller Läufe; Treffer ohne Stelle (z. B. absent) fallen weg."""
    found = []
    for run in sarif.get('runs') or []:
        for result in run.get('results') or []:
            if not _is_new(result):
                continue
            finding = _finding(result)
            if finding:
                found.append(finding)
    return found


def comment_body(finding):
    return '**Atlas** `{}` ({})\n\n{}\n\n{}{} -->'.format(finding.rule, finding.level, finding.message,
                                                          MARKER_PREFIX, finding.marker)


def markers_in(comments):
    """Marken aus vorhandenen Review-Kommentaren."""
    found = set()
    for comment in comments:
        found.update(_MARKER_RE.findall(comment.get('body') or ''))
    return found


def select_comments(findings, lines_by_path, posted_markers, max_comments):
    comments = []
    outside = already = over = 0
    for finding in findings:
        if finding.line not in lines_by_path.get(finding.path, ()):
            outside += 1
        elif finding.marker in posted_markers:
            already += 1
        elif len(comments) >= max_comments:
            over += 1
        else:
            comments.append({'path': finding.path, 'line': finding.line, 'side': 'RIGHT',
                             'body': comment_body(finding)})
    return Selection(comments, outside, already, over)


def exit_code(findings, fail_on):
    if fail_on not in _FAIL_ON_RANK:
        raise ValueError('fail-on must be error, warning or never, not ' + repr(fail_on))
    limit = _FAIL_ON_RANK[fail_on]
    return 1 if any(_LEVEL_RANK.get(f.level, 2) >= limit for f in findings) else 0


def summary(findings, selection, posted):
    """Zusammenfassung als Markdown; selection None heißt: Der Diff ist nicht bekannt, dazu steht dann nichts darin."""
    rows = ['### Atlas review', '',
            '| | |', '|---|---|',
            '| New findings | {} |'.format(len(findings))]
    if selection is not None:
        rows += ['| Review comments {} | {} |'.format('posted' if posted else 'not posted', len(selection.comments)),
                 '| Outside the diff | {} |'.format(selection.outside_diff),
                 '| Already commented | {} |'.format(selection.already_posted),
                 '| Over the limit | {} |'.format(selection.over_limit)]
    by_rule = Counter((f.rule, f.level) for f in findings)
    if by_rule:
        rows += ['', '| Rule | Level | Count |', '|---|---|---|']
        rows += ['| `{}` | {} | {} |'.format(rule, level, count) for (rule, level), count in sorted(by_rule.items())]
    return '\n'.join(rows) + '\n'


class GitHub:
    def __init__(self, api_url, repository, token):
        self.base = '{}/repos/{}'.format(api_url.rstrip('/'), repository)
        self.token = token

    def request(self, method, path, body=None):
        data = json.dumps(body).encode('utf-8') if body is not None else None
        req = urllib.request.Request(self.base + path, data=data, method=method)
        req.add_header('Accept', 'application/vnd.github+json')
        req.add_header('X-GitHub-Api-Version', '2022-11-28')
        req.add_header('User-Agent', 'atlas-review')
        if self.token:
            req.add_header('Authorization', 'Bearer ' + self.token)
        if data is not None:
            req.add_header('Content-Type', 'application/json')
        with urllib.request.urlopen(req, timeout=60) as response:
            return json.loads(response.read().decode('utf-8') or 'null')

    def pages(self, path):
        items = []
        for page in range(1, _PAGE_LIMIT + 1):
            chunk = self.request('GET', '{}?per_page=100&page={}'.format(path, page))
            items.extend(chunk)
            if len(chunk) < 100:
                break
        return items


def _warn(text):
    print('::warning title=atlas-review::' + text.replace('\n', ' '))


def warn_about_checkout(commit, folder='.'):
    """Warnt, wenn in folder nicht der Head des Pull Requests ausgecheckt ist. Der Standard-Checkout ist der
    Merge-Commit: Hat der Zielbranch dieselbe Datei weiter oben geändert, passen die Zeilen der Befunde nicht zum Diff,
    und Kommentare fehlen oder sitzen falsch."""
    try:
        result = subprocess.run(['git', '-C', folder, 'rev-parse', 'HEAD'], capture_output=True, text=True)
    except OSError:
        return
    if result.returncode == 0 and result.stdout.strip() != commit:
        _warn('The checked out commit is not the head of the pull request, so line numbers may not match the diff. '
              'Check it out with actions/checkout and ref: ${{ github.event.pull_request.head.sha }}')


def post_review(github, pr, commit, findings, max_comments):
    """Legt den Review an; gibt (Selection, gepostet) zurück, None als Selection ohne lesbaren Diff. Fehler der API
    werden zur Warnung. Scheitert erst das Anlegen (Pull Request aus einem Fork), bleibt die Auswahl erhalten."""
    selection = None
    try:
        files = github.pages('/pulls/{}/files'.format(pr))
        lines = {f['filename']: commentable_lines(f.get('patch')) for f in files}
        posted = markers_in(github.pages('/pulls/{}/comments'.format(pr)))
        selection = select_comments(findings, lines, posted, max_comments)
        if not selection.comments:
            return selection, False
        github.request('POST', '/pulls/{}/reviews'.format(pr), {
            'commit_id': commit, 'event': 'COMMENT', 'comments': selection.comments,
            'body': 'Atlas: {} new finding(s) on changed lines.'.format(len(selection.comments))})
        return selection, True
    except urllib.error.HTTPError as error:
        _warn('GitHub API {} {}: no review posted (token without pull-requests: write, '
              'or a pull request from a fork?)'.format(error.code, error.reason))
    except (urllib.error.URLError, OSError, ValueError) as error:
        _warn('GitHub API not reachable, no review posted: {}'.format(error))
    return selection, False


def parse_args(argv):
    parser = argparse.ArgumentParser(description='Atlas findings (SARIF) as pull request review comments')
    parser.add_argument('--sarif', required=True)
    parser.add_argument('--pr', type=int, default=0, help='pull request number; 0 = only the summary')
    parser.add_argument('--commit', default='', help='head commit of the pull request')
    parser.add_argument('--repository', default=os.environ.get('GITHUB_REPOSITORY', ''))
    parser.add_argument('--api-url', default=os.environ.get('GITHUB_API_URL', 'https://api.github.com'))
    parser.add_argument('--fail-on', default='error', choices=sorted(_FAIL_ON_RANK))
    parser.add_argument('--max-comments', type=int, default=50)
    parser.add_argument('--summary-file', default=os.environ.get('GITHUB_STEP_SUMMARY', ''))
    return parser.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    findings = new_findings(load_sarif(args.sarif))
    if args.pr and args.commit:
        warn_about_checkout(args.commit)
    if args.pr and args.repository:
        github = GitHub(args.api_url, args.repository, os.environ.get('ATLAS_REVIEW_TOKEN', ''))
        selection, posted = post_review(github, args.pr, args.commit, findings, args.max_comments)
    else:
        selection, posted = None, False
    text = summary(findings, selection, posted)
    print(text)
    if args.summary_file:
        with open(args.summary_file, 'a', encoding='utf-8') as f:
            f.write(text)
    return exit_code(findings, args.fail_on)


if __name__ == '__main__':
    sys.exit(main())
