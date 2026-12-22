"""Tests für die CI-Beispiele in docs/Beispiele, docs/Installation.md und den Köpfen der Actions: Wer sie wie
geschrieben übernimmt, muss einen lauffähigen Ablauf bekommen. Geprüft wird nur der Text, ohne Netz."""
import glob
import os
import re
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
HEAD_REF = 'ref: ${{ github.event.pull_request.head.sha }}'


def read(path):
    with open(os.path.join(ROOT, path), encoding='utf-8-sig') as f:
        return f.read()


def pipelines():
    """Vollständige Abläufe unter docs/Beispiele (GitHub Actions und Azure Pipelines) als (Name, Text)."""
    for path in sorted(glob.glob(os.path.join(ROOT, 'docs', 'Beispiele', '*.yml'))):
        name = os.path.relpath(path, ROOT)
        yield name, read(name)


class ExamplesTests(unittest.TestCase):
    def test_findings_at_lines_come_from_the_head_of_the_pull_request(self):
        # Ohne ref checkt actions/checkout den Merge-Commit aus. Ist der Zielbranch in derselben Datei weiter, passen
        # dessen Zeilennummern nicht zum Diff des Pull Requests.
        for path in ('.github/actions/atlas-review/action.yml', '.github/workflows/atlas-review-test.yml',
                     'docs/Beispiele/github-action-review.yml', 'docs/Beispiele/github-action-annotations.yml',
                     'docs/Installation.md', 'docs/en/Installation.md'):
            with self.subTest(path):
                text = read(path)
                checkouts = re.findall(r'uses: actions/checkout@\S+((?:\n(?!#? *- ).*)*)', text)
                self.assertEqual(1, len(checkouts))
                self.assertIn(HEAD_REF, checkouts[0])

    def test_hosted_runners_fetch_the_server(self):
        # Auf windows-latest liegt keine AtlasServer.exe, auch nicht im Arbeitsordner.
        for name, text in pipelines():
            if 'windows-latest' not in text:
                continue
            with self.subTest(name):
                self.assertRegex(text, r'/setup-atlas@v|/releases/latest/download')
                self.assertNotIn('.\\AtlasServer.exe', text)

    def test_used_step_outputs_belong_to_a_step_with_that_id(self):
        texts = [(path, read(path)) for path in ('docs/Installation.md', 'docs/en/Installation.md',
                                                 '.github/actions/setup-atlas/action.yml')]
        for name, text in texts + list(pipelines()):
            for step in sorted(set(re.findall(r'\bsteps\.([\w-]+)\.outputs', text))):
                with self.subTest('%s: %s' % (name, step)):
                    self.assertRegex(text, r'\bid: %s\b' % re.escape(step))

    def test_format_github_is_shown_with_a_version_that_knows_it(self):
        # Das Format gibt es ab 2.6.0; ältere Versionen melden „Unbekanntes Format“ und schreiben Text.
        for path in ('docs/Installation.md', 'docs/en/Installation.md', '.github/actions/setup-atlas/action.yml'):
            text = read(path)
            for block in re.findall(r'uses: \S+/setup-atlas@(?:(?!uses: ).)*?--format github', text, re.DOTALL):
                with self.subTest(path):
                    versions = [tuple(int(part) for part in v) for v in re.findall(r'\bv(\d+)\.(\d+)\.(\d+)\b', block)]
                    self.assertTrue(versions)
                    self.assertGreaterEqual(min(versions), (2, 6, 0))


if __name__ == '__main__':
    unittest.main()
