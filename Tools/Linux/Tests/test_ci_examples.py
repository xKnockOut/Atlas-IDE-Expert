"""Tests für die CI-Beispiele in docs/Beispiele, docs/Installation.md und den Köpfen der Actions: Wer sie wie
geschrieben übernimmt, muss einen lauffähigen Ablauf bekommen. Geprüft wird nur der Text, ohne Netz."""
import os
import re
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
HEAD_REF = 'ref: ${{ github.event.pull_request.head.sha }}'


def read(path):
    with open(os.path.join(ROOT, path), encoding='utf-8-sig') as f:
        return f.read()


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


if __name__ == '__main__':
    unittest.main()
