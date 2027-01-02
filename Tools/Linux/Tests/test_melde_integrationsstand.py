"""Tests von Tools/CI/Melde-Integrationsstand.py mit einem nachgestellten gh."""
import importlib.util
import json
import os
import subprocess
import sys
import unittest
from unittest import mock

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'CI', 'Melde-Integrationsstand.py')
REPO = 'repos/eigner/projekt'
SHA = 'a' * 40
ENV = {'GITHUB_REPOSITORY': 'eigner/projekt', 'GITHUB_SHA': SHA, 'GITHUB_REF_NAME': 'Prepare/v2.6.0',
       'GITHUB_RUN_ID': '7', 'GITHUB_SERVER_URL': 'https://github.com'}


def run(*args, issues=()):
    """Führt das Skript aus; liefert die schreibenden Aufrufe als {Pfad: Text} und die gelesenen Pfade."""
    written, read = {}, []

    def gh(command, input=None, **_):
        path = next(part for part in command[2:] if part.startswith('repos/'))
        answer = None
        if input is not None:
            written[path] = input
        else:
            read.append(path)
        if path.startswith(REPO + '/issues?'):
            answer = list(issues)
        elif path.endswith('/pulls'):
            answer = [{'number': 12, 'title': 'Letzter', 'merged_at': '2027-01-01'}]
        return subprocess.CompletedProcess(command, 0, json.dumps(answer) if answer is not None else '', '')

    with mock.patch.dict(os.environ, ENV), mock.patch('subprocess.run', gh), \
            mock.patch.object(sys, 'argv', [SCRIPT, '--workflow', 'Nachtlauf', *args]):
        spec = importlib.util.spec_from_file_location('melde', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        module.main()
    return written, read


class ReportTests(unittest.TestCase):
    def test_a_push_names_the_merged_pull_request_and_comments_it(self):
        written, _ = run('--ergebnis', 'failure')
        self.assertIn('Zuletzt gemergt: #12 (Letzter)', written[REPO + '/issues'])
        self.assertIn('Nach dem Merge dieses Pull Requests', written[REPO + '/issues/12/comments'])

    def test_a_scheduled_run_only_opens_the_issue(self):
        # Seit dem letzten Nachtlauf sind viele Pull Requests gemergt; der letzte ist selten der Verursacher.
        written, read = run('--ergebnis', 'failure', '--zeitplan')
        self.assertEqual([REPO + '/issues'], list(written))
        self.assertIn('seit dem letzten grünen Nachtlauf', written[REPO + '/issues'])
        self.assertNotIn('#12', written[REPO + '/issues'])
        self.assertNotIn('zuletzt gemergte', written[REPO + '/issues'])
        self.assertFalse([path for path in read if path.endswith('/pulls')])

    def test_a_scheduled_run_comments_its_open_issue_without_a_pull_request(self):
        body = f'<!-- integrationsstand workflow="Nachtlauf" branch="Prepare/v2.6.0" sha="{"b" * 40}" -->'
        written, _ = run('--ergebnis', 'failure', '--zeitplan', issues=[{'number': 5, 'body': body}])
        self.assertEqual([REPO + '/issues/5/comments'], list(written))
        self.assertIn('Weiterhin rot mit aaaaaaaa.', written[REPO + '/issues/5/comments'])
        self.assertNotIn('#12', written[REPO + '/issues/5/comments'])


if __name__ == '__main__':
    unittest.main()
