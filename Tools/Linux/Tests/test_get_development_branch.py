"""Tests für Tools/CI/Get-DevelopmentBranch.py (Antworten der GitHub-API ohne Netz) und für die Nachtläufe, die ihren
Stand damit wählen: Beide messen denselben Branch und melden Rot auf dieselbe Weise."""
import io
import os
import re
import unittest

from ci_fixtures import REPO, FakeApi, load_script

gdb = load_script('Get-DevelopmentBranch.py', 'get_development_branch')
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
NIGHTLY = ('coverage.yml', 'module-boundaries-nightly.yml')
REFS = REPO + '/git/matching-refs/heads/Prepare/v'


def ref(branch, sha='0' * 40):
    return {'ref': 'refs/heads/' + branch, 'object': {'type': 'commit', 'sha': sha}}


def run(answers):
    out = io.StringIO()
    code = gdb.main(['Get-DevelopmentBranch.py', '--repo', 'xknockout/atlas-ide-expert'], api=FakeApi(answers), out=out)
    return code, out.getvalue()


def workflow(name):
    with open(os.path.join(ROOT, '.github', 'workflows', name), encoding='utf-8') as f:
        return f.read()


def jobs(text):
    """Text je Job eines Workflows, ohne Kommentarzeilen."""
    body = '\n'.join(line for line in text.split('\njobs:\n')[1].splitlines() if not line.lstrip().startswith('#'))
    parts = re.split(r'^  ([\w-]+):$', body, flags=re.M)
    return dict(zip(parts[1::2], parts[2::2]))


class DevelopmentBranchTests(unittest.TestCase):
    def test_highest_prepare_branch_wins_by_number(self):
        # Als Text stünde v2.9.0 hinter v2.10.0.
        code, text = run({REFS: [[ref('Prepare/v2.10.0', 'a' * 40), ref('Prepare/v2.5.0'), ref('Prepare/v2.9.0')]]})
        self.assertEqual((0, 'branch=Prepare/v2.10.0\nsha=%s\n' % ('a' * 40)), (code, text))

    def test_main_merging_without_a_prepare_branch(self):
        code, text = run({REFS: [[]], REPO + '/git/ref/heads/main-merging': ref('main-merging', 'b' * 40)})
        self.assertEqual((0, 'branch=main-merging\nsha=%s\n' % ('b' * 40)), (code, text))

    def test_api_error_ends_red_without_output(self):
        # Ohne Stand darf kein Nachtlauf still etwas anderes messen.
        code, text = run({REFS: gdb.ApiError('HTTP 502')})
        self.assertEqual((1, ''), (code, text))


class NightlyWorkflowTests(unittest.TestCase):
    def test_nightly_runs_check_the_development_branch(self):
        for name in NIGHTLY:
            with self.subTest(name):
                parts = jobs(workflow(name))
                self.assertIn('Tools/CI/Get-DevelopmentBranch.py', parts.pop('stand'))
                for job, text in parts.items():
                    self.assertIn('ref: ${{ needs.stand.outputs.sha }}', text, job)

    def test_nightly_runs_report_red(self):
        for name in NIGHTLY:
            with self.subTest(name):
                parts = jobs(workflow(name))
                report = parts['melden']
                measured = [job for job in parts if job not in ('stand', 'melden')]
                self.assertIn('needs: [stand, %s]' % ', '.join(measured), report)
                self.assertIn('issues: write', report)
                self.assertNotIn('pull-requests: write', report)
                self.assertRegex(report, r'GITHUB_REF_NAME="\$BRANCH" GITHUB_SHA="\$SHA" python3 '
                                         r'Tools/CI/Melde-Integrationsstand\.py')
                self.assertIn('--ergebnis "${{ needs.%s.result }}" --zeitplan' % measured[0], report)

    def test_a_manual_coverage_run_measures_the_chosen_branch_and_does_not_report(self):
        parts = jobs(workflow('coverage.yml'))
        self.assertIn('echo "branch=$GITHUB_REF_NAME"', parts['stand'])
        self.assertIn('echo "sha=$GITHUB_SHA"', parts['stand'])
        self.assertIn("github.event_name == 'schedule'", parts['melden'])


if __name__ == '__main__':
    unittest.main()
