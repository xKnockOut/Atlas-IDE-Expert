"""Tests für .github/actions/atlas-review/atlas_review.py (#107; Aufruf: python -m unittest discover Tools/Linux/Tests).

Die Action macht aus dem SARIF von AtlasServer --check Review-Kommentare an den geänderten Zeilen eines Pull Requests.
Geprüft wird die reine Logik ohne Netz: Diff-Zeilen, neue Treffer gegen die Baseline, Auswahl der Kommentare,
Zusammenfassung und Exit-Code.
"""
import importlib.util
import io
import json
import os
import subprocess
import tempfile
import unittest
import unittest.mock
import urllib.error
from contextlib import redirect_stdout

_SCRIPT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..', '.github', 'actions',
                                       'atlas-review', 'atlas_review.py'))


def load():
    spec = importlib.util.spec_from_file_location('atlas_review', _SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


ar = load()

PATCH = '\n'.join([
    '@@ -1,3 +1,4 @@',
    ' unit A;',
    '-old',
    '+new1',
    '+new2',
    ' end.',
    '@@ -20,2 +21,2 @@ procedure X;',
    ' a',
    '-b',
    '+c',
])


def result(rule='W1', level='warning', uri='Source/A%20B.pas', line=2, state=None, suppressed=False, fp=None):
    item = {'ruleId': rule, 'level': level, 'message': {'text': 'Message ' + rule},
            'locations': [{'physicalLocation': {'artifactLocation': {'uri': uri, 'uriBaseId': '%SRCROOT%'},
                                                'region': {'startLine': line}}}]}
    if state:
        item['baselineState'] = state
    if suppressed:
        item['suppressions'] = [{'kind': 'external'}]
    if fp:
        item['partialFingerprints'] = {'atlasBaseline/v1': fp}
    return item


def sarif(*results):
    return {'version': '2.1.0', 'runs': [{'tool': {'driver': {'name': 'Atlas'}}, 'results': list(results)}]}


class CommentableLinesTests(unittest.TestCase):
    def test_added_and_context_lines_on_the_right_side(self):
        self.assertEqual({1, 2, 3, 4, 21, 22}, ar.commentable_lines(PATCH))

    def test_without_patch_no_lines(self):
        # Binärdateien und sehr große Diffs liefert die API ohne patch.
        self.assertEqual(set(), ar.commentable_lines(None))

    def test_no_newline_marker_is_ignored(self):
        patch = '@@ -1 +1 @@\n-a\n\\ No newline at end of file\n+b'
        self.assertEqual({1}, ar.commentable_lines(patch))

    def test_only_line_feeds_separate_lines(self):
        # Seitenvorschub, U+0085 und U+2028 stehen in Quelltext innerhalb einer Zeile; splitlines trennte dort.
        for char in ('\f', '\v', '\x85', '\u2028', '\r'):
            with self.subTest(repr(char)):
                patch = '@@ -1,3 +1,4 @@\n unit A;\n+{%s}\n+x\n end.' % char
                self.assertEqual({1, 2, 3, 4}, ar.commentable_lines(patch))

    def test_trailing_line_feed_adds_no_line(self):
        self.assertEqual({1}, ar.commentable_lines('@@ -0,0 +1 @@\n+a\n'))


class NewFindingsTests(unittest.TestCase):
    def test_reads_path_line_rule_level_and_message(self):
        found = ar.new_findings(sarif(result()))
        self.assertEqual(1, len(found))
        self.assertEqual(('Source/A B.pas', 2, 'W1', 'warning', 'Message W1'),
                         (found[0].path, found[0].line, found[0].rule, found[0].level, found[0].message))

    def test_message_is_the_detail_of_the_finding(self):
        # message.text ist der allgemeine Katalogname (für Code Scanning), properties.detail nennt den Bezeichner.
        plain = result()
        detailed = result()
        detailed['properties'] = {'detail': 'Variable "A" is not used'}
        found = ar.new_findings(sarif(plain, detailed))
        self.assertEqual(['Message W1', 'Variable "A" is not used'], [f.message for f in found])
        self.assertIn('Variable "A" is not used', ar.comment_body(found[1]))

    def test_detail_does_not_change_the_marker_of_posted_comments(self):
        detailed = result()
        detailed['properties'] = {'detail': 'Variable "A" is not used'}
        found = ar.new_findings(sarif(result(), detailed))
        self.assertEqual(found[0].marker, found[1].marker)

    def test_baseline_unchanged_absent_and_suppressed_are_not_new(self):
        found = ar.new_findings(sarif(result(state='unchanged'), result(state='absent'), result(suppressed=True),
                                      result(rule='N', state='new')))
        self.assertEqual(['N'], [f.rule for f in found])

    def test_result_without_region_is_skipped(self):
        item = result()
        del item['locations'][0]['physicalLocation']['region']
        self.assertEqual([], ar.new_findings(sarif(item)))

    def test_backslashes_become_slashes(self):
        found = ar.new_findings(sarif(result(uri='Source\\A.pas')))
        self.assertEqual('Source/A.pas', found[0].path)

    def test_marker_uses_baseline_fingerprint_when_present(self):
        with_fp = ar.new_findings(sarif(result(fp='abc:1')))[0]
        without_fp = ar.new_findings(sarif(result()))[0]
        self.assertIn('abc:1', with_fp.marker)
        self.assertNotEqual(with_fp.marker, without_fp.marker)


class SelectCommentsTests(unittest.TestCase):
    def findings(self):
        return ar.new_findings(sarif(result(line=2), result(rule='W2', line=10), result(rule='W3', uri='Other.pas')))

    def test_only_lines_in_the_diff_get_comments(self):
        selection = ar.select_comments(self.findings(), {'Source/A B.pas': {2}}, set(), 50)
        self.assertEqual([('Source/A B.pas', 2)], [(c['path'], c['line']) for c in selection.comments])
        self.assertEqual('RIGHT', selection.comments[0]['side'])
        self.assertEqual(2, selection.outside_diff)

    def test_already_posted_markers_are_skipped(self):
        found = self.findings()
        selection = ar.select_comments(found, {'Source/A B.pas': {2}}, {found[0].marker}, 50)
        self.assertEqual([], selection.comments)
        self.assertEqual(1, selection.already_posted)

    def test_limit_caps_the_comments(self):
        found = ar.new_findings(sarif(result(line=1), result(line=2), result(line=3)))
        selection = ar.select_comments(found, {'Source/A B.pas': {1, 2, 3}}, set(), 2)
        self.assertEqual(2, len(selection.comments))
        self.assertEqual(1, selection.over_limit)

    def test_body_names_rule_level_message_and_marker(self):
        found = self.findings()
        body = ar.select_comments(found, {'Source/A B.pas': {2}}, set(), 50).comments[0]['body']
        for part in ('W1', 'warning', 'Message W1', found[0].marker):
            self.assertIn(part, body)


class MarkersTests(unittest.TestCase):
    def test_markers_are_read_back_from_existing_comment_bodies(self):
        found = ar.new_findings(sarif(result()))[0]
        body = ar.comment_body(found)
        self.assertEqual({found.marker}, ar.markers_in([{'body': body}, {'body': 'other'}, {'body': None}]))


class ExitCodeTests(unittest.TestCase):
    def test_fail_on_levels(self):
        warn = ar.new_findings(sarif(result(level='warning')))
        err = ar.new_findings(sarif(result(level='error')))
        note = ar.new_findings(sarif(result(level='note')))
        self.assertEqual(0, ar.exit_code(warn, 'error'))
        self.assertEqual(1, ar.exit_code(err, 'error'))
        self.assertEqual(1, ar.exit_code(warn, 'warning'))
        self.assertEqual(0, ar.exit_code(note, 'warning'))
        self.assertEqual(0, ar.exit_code(err, 'never'))

    def test_unknown_fail_on_is_rejected(self):
        with self.assertRaises(ValueError):
            ar.exit_code([], 'sometimes')


class SummaryTests(unittest.TestCase):
    def test_summary_counts_new_findings_and_comments(self):
        found = ar.new_findings(sarif(result(line=2), result(rule='W2', line=10)))
        selection = ar.select_comments(found, {'Source/A B.pas': {2}}, set(), 50)
        text = ar.summary(found, selection, posted=True)
        self.assertIn('| New findings | 2 |', text)
        self.assertIn('| Review comments posted | 1 |', text)
        self.assertIn('| Outside the diff | 1 |', text)
        self.assertIn('| `W2` | warning | 1 |', text)

    def test_summary_without_diff_says_nothing_about_it(self):
        # Ohne Pull Request oder ohne lesbaren Diff ist nicht bekannt, welche Zeilen geändert sind.
        text = ar.summary(ar.new_findings(sarif(result())), None, posted=False)
        self.assertIn('| New findings | 1 |', text)
        self.assertNotIn('Outside the diff', text)
        self.assertIn('| `W1` | warning | 1 |', text)

    def test_summary_without_findings(self):
        selection = ar.select_comments([], {}, set(), 50)
        self.assertIn('| New findings | 0 |', ar.summary([], selection, posted=False))


def http_error(code, reason):
    return urllib.error.HTTPError('u', code, reason, {}, None)


class FakeGitHub:
    """Antwortet wie die REST-API; error wirft bei jedem lesenden Aufruf, post_error beim Anlegen des Reviews."""
    def __init__(self, files, comments=(), error=None, post_error=None):
        self.files, self.comments, self.error, self.posts = files, list(comments), error, []
        self.post_error = post_error

    def pages(self, path):
        if self.error:
            raise self.error
        return self.files if path.endswith('/files') else self.comments

    def request(self, method, path, body=None):
        if self.post_error:
            raise self.post_error
        self.posts.append((method, path, body))


class PostReviewTests(unittest.TestCase):
    def test_posts_one_review_with_comments_on_diff_lines(self):
        found = ar.new_findings(sarif(result(line=2), result(rule='W2', line=10)))
        github = FakeGitHub([{'filename': 'Source/A B.pas', 'patch': PATCH}])
        selection, posted = ar.post_review(github, 7, 'abc123', found, 50)
        self.assertTrue(posted)
        method, path, body = github.posts[0]
        self.assertEqual(('POST', '/pulls/7/reviews', 'abc123', 'COMMENT'), (method, path, body['commit_id'],
                                                                             body['event']))
        self.assertEqual([2], [c['line'] for c in body['comments']])

    def test_nothing_new_posts_nothing(self):
        found = ar.new_findings(sarif(result(line=2)))
        github = FakeGitHub([{'filename': 'Source/A B.pas', 'patch': PATCH}],
                            [{'body': ar.comment_body(found[0])}])
        selection, posted = ar.post_review(github, 7, 'abc123', found, 50)
        self.assertFalse(posted)
        self.assertEqual([], github.posts)
        self.assertEqual(1, selection.already_posted)

    def test_unreadable_diff_becomes_a_warning_not_an_exception(self):
        out = io.StringIO()
        found = ar.new_findings(sarif(result(line=2)))
        with redirect_stdout(out):
            selection, posted = ar.post_review(FakeGitHub([], error=http_error(403, 'Forbidden')), 7, 'abc', found, 50)
        self.assertFalse(posted)
        self.assertIsNone(selection)
        self.assertIn('::warning', out.getvalue())

    def test_forbidden_review_keeps_the_split_between_diff_and_rest(self):
        # Pull Request aus einem Fork: Lesen geht, Anlegen des Reviews nicht. Die Zusammenfassung ist dann alles.
        found = ar.new_findings(sarif(result(line=2), result(rule='W2', line=10)))
        github = FakeGitHub([{'filename': 'Source/A B.pas', 'patch': PATCH}], post_error=http_error(403, 'Forbidden'))
        out = io.StringIO()
        with redirect_stdout(out):
            selection, posted = ar.post_review(github, 7, 'abc', found, 50)
        self.assertFalse(posted)
        self.assertIn('::warning', out.getvalue())
        text = ar.summary(found, selection, posted)
        self.assertIn('| Review comments not posted | 1 |', text)
        self.assertIn('| Outside the diff | 1 |', text)


class CheckoutTests(unittest.TestCase):
    """Der Standard-Checkout ist der Merge-Commit; seine Zeilennummern passen nicht zum Diff des Pull Requests."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = folder.name

    def git(self, *args):
        return subprocess.run(['git', '-C', self.root, '-c', 'user.name=Test', '-c', 'user.email=test@example.invalid',
                               *args], check=True, capture_output=True, text=True).stdout.strip()

    def warning(self, commit):
        out = io.StringIO()
        with redirect_stdout(out):
            ar.warn_about_checkout(commit, self.root)
        return out.getvalue()

    def test_other_commit_than_the_head_warns(self):
        self.git('init', '-q')
        self.git('commit', '-q', '--allow-empty', '-m', 'Head')
        head = self.git('rev-parse', 'HEAD')
        self.assertEqual('', self.warning(head))
        self.git('commit', '-q', '--allow-empty', '-m', 'Merge')
        text = self.warning(head)
        self.assertTrue(text.startswith('::warning'))
        self.assertIn('ref: ${{ github.event.pull_request.head.sha }}', text)

    def test_folder_without_git_says_nothing(self):
        self.assertEqual('', self.warning('abc123'))


class PagesTests(unittest.TestCase):
    def test_reads_until_a_page_is_not_full(self):
        github = ar.GitHub('https://api.example.invalid/', 'o/r', '')
        chunks = [list(range(100)), list(range(100, 200)), [200]]
        paths = []

        def request(method, path, body=None):
            paths.append((method, path))
            return chunks[len(paths) - 1]
        github.request = request
        self.assertEqual(list(range(201)), github.pages('/pulls/7/files'))
        self.assertEqual([('GET', '/pulls/7/files?per_page=100&page=%d' % page) for page in (1, 2, 3)], paths)


class MainTests(unittest.TestCase):
    """Der Schritt in der Action: Exit-Code nach fail-on, Zusammenfassung in der Datei, Review über die API."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.sarif = os.path.join(folder.name, 'a.sarif')
        self.summary = os.path.join(folder.name, 'summary.md')
        with open(self.sarif, 'w', encoding='utf-8') as f:
            json.dump(sarif(result(level='error')), f)

    def run_main(self, *args):
        out = io.StringIO()
        with redirect_stdout(out):
            code = ar.main(['--sarif', self.sarif, '--summary-file', self.summary, '--repository', 'o/r', *args])
        self.output = out.getvalue()
        return code

    def test_new_error_fails_the_step(self):
        self.assertEqual(1, self.run_main('--fail-on', 'error'))
        self.assertEqual(1, self.run_main())
        self.assertEqual(0, self.run_main('--fail-on', 'never'))

    def test_summary_is_appended_to_the_file(self):
        with open(self.summary, 'w', encoding='utf-8') as f:
            f.write('vorher\n')
        self.run_main('--fail-on', 'never')
        with open(self.summary, encoding='utf-8') as f:
            text = f.read()
        self.assertTrue(text.startswith('vorher\n'))
        self.assertIn('| New findings | 1 |', text)

    def test_pull_request_gets_a_review_and_the_step_still_fails(self):
        github = FakeGitHub([{'filename': 'Source/A B.pas', 'patch': PATCH}])
        with unittest.mock.patch.object(ar, 'GitHub', return_value=github) as create:
            code = self.run_main('--pr', '7', '--commit', 'abc123', '--api-url', 'https://api.example.invalid')
        self.assertEqual(1, code)
        self.assertIn('::warning', self.output)
        self.assertEqual(('https://api.example.invalid', 'o/r'), create.call_args.args[:2])
        self.assertEqual('abc123', github.posts[0][2]['commit_id'])


class LoadSarifTests(unittest.TestCase):
    def test_bom_is_accepted(self):
        with tempfile.TemporaryDirectory() as tmp:
            name = os.path.join(tmp, 'a.sarif')
            with open(name, 'w', encoding='utf-8-sig') as f:
                json.dump(sarif(result()), f)
            self.assertEqual(1, len(ar.new_findings(ar.load_sarif(name))))


if __name__ == '__main__':
    unittest.main()
