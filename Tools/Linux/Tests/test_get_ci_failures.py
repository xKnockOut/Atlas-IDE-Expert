"""Tests für Tools/CI/Get-CiFailures.py (#4056) mit aufgezeichneten Antworten der GitHub-API (fixtures/ci), ohne Netz."""
import io
import unittest

from ci_fixtures import REPO, FakeApi, fixture_json, fixture_text, load_script

gcf = load_script('Get-CiFailures.py', 'get_ci_failures')

SHA = '1bea9c856b4593905f3d28e1590893550dd4daff'


def prepare_answers():
    """Roter Push auf Prepare/v2.6.0: pruefen (kern) mit zwei Befunden, bauen sammelt nur das Ergebnis."""
    return {
        REPO + '/actions/runs?head_sha=%s&per_page=100' % SHA: 'failures-runs-%s.json' % SHA,
        REPO + '/actions/runs/50108401111/jobs?per_page=100': 'failures-jobs-50108401111.json',
        REPO + '/actions/jobs/154510342483/logs': 'failures-log-154510342483.txt',
        REPO + '/actions/jobs/154529606839/logs': 'failures-log-154529606839.txt',
    }


def run(argv, api):
    out = io.StringIO()
    code = gcf.main(['Get-CiFailures.py', '--repo', 'xknockout/atlas-ide-expert'] + argv, api=api, out=out)
    return code, out.getvalue()


class JobLogTests(unittest.TestCase):
    def test_error_annotations_and_exit_code(self):
        summary = gcf.summarize_log(fixture_text('failures-log-154510342483.txt'))
        self.assertEqual(summary['errors'], [
            'unit-without-test: The exclusion for Core.Linter.Changes is unnecessary: the unit has tests now.',
            'unused-uses: Nothing from Atlas.Common.Pascal.SyntaxTree is used'])
        self.assertEqual(summary['exit_code'], 1)
        self.assertEqual(summary['last'], 'Packages/Atlas.Common: 0 neue Treffer in 600 Dateien')

    def test_annotation_inside_the_script_text_is_no_error(self):
        # Der Kopf des Schritts zeigt das Skript mit print(f"::error …"); das ist keine Meldung.
        summary = gcf.summarize_log(fixture_text('failures-log-154510342483.txt'))
        self.assertFalse(any('print(' in e for e in summary['errors']))

    def test_duplicate_report_with_locations(self):
        summary = gcf.summarize_log(fixture_text('duplicates-log-152571828858.txt'))
        self.assertEqual(summary['duplicates'], [[
            'New copy: 12 lines, 2 versions',
            '  Packages/Atlas.Common/Source/Findings/Atlas.Common.Findings.Baseline.pas:316 Fnv1a (new)',
            '  Packages/Atlas.Common/Source/Findings/Atlas.Common.Findings.Output.Ci.pas:119 Fnv1a (new)']])

    def test_german_duplicate_report(self):
        log = 'Neue Kopie: 9 Zeilen, 3 Fassungen\n  A.pas:1 X (neu)\nfertig\n'
        self.assertEqual(gcf.summarize_log(log)['duplicates'], [['Neue Kopie: 9 Zeilen, 3 Fassungen', '  A.pas:1 X (neu)']])

    def test_failed_tests_and_last_message(self):
        summary = gcf.summarize_log(fixture_text('fpc-log-154394657043.txt'))
        self.assertEqual(len(summary['tests']), 1)
        self.assertTrue(summary['tests'][0].startswith(
            'FAIL Core.CommandLine.Tests.TCommandLineOptionsTests.MonitorKnowsEverySwitch: ETestFailure'))
        self.assertEqual(summary['last'], 'passed 24005 failed 1')

    def test_results_of_collecting_job(self):
        summary = gcf.summarize_log(fixture_text('failures-log-154529606839.txt'))
        self.assertEqual(summary['results'], {'server': 'success', 'pruefen': 'failure'})


class FollowUpTests(unittest.TestCase):
    def test_collecting_job_points_to_the_failed_matrix_jobs(self):
        jobs = fixture_json('failures-jobs-50108401111.json')['jobs']
        self.assertEqual(gcf.causes({'server': 'success', 'pruefen': 'failure'}, jobs), ['pruefen (kern)'])

    def test_unknown_need_is_named_as_is(self):
        self.assertEqual(gcf.causes({'umfang': 'cancelled', 'x': 'success'}, []), ['umfang'])


class CommandTests(unittest.TestCase):
    def test_red_commit_lists_cause_and_follow_up(self):
        code, text = run(['--sha', SHA], FakeApi(prepare_answers()))
        self.assertEqual(code, 1)
        self.assertIn('AtlasServer für Linux', text)
        self.assertIn('pruefen (kern)', text)
        self.assertIn('unused-uses: Nothing from Atlas.Common.Pascal.SyntaxTree is used', text)
        self.assertIn('bauen: Folgefehler von pruefen (kern)', text)
        self.assertNotIn('Erzeugte Dateien', text)

    def test_pull_request_uses_its_head_commit(self):
        answers = prepare_answers()
        answers[REPO + '/pulls/4100'] = {'number': 4100, 'head': {'sha': SHA}}
        code, text = run(['--pr', '4100'], FakeApi(answers))
        self.assertEqual(code, 1)
        self.assertIn(SHA[:8], text)

    def test_single_run_with_duplicates(self):
        answers = {
            REPO + '/actions/runs/49551595137': 'duplicates-run-49551595137.json',
            REPO + '/actions/runs/49551595137/jobs?per_page=100': 'duplicates-jobs-49551595137.json',
            REPO + '/actions/jobs/152571828858/logs': 'duplicates-log-152571828858.txt',
            REPO + '/actions/jobs/152590679867/logs': 'duplicates-log-152590679867.txt',
        }
        code, text = run(['--run', '49551595137'], FakeApi(answers))
        self.assertEqual(code, 1)
        self.assertIn('New copy: 12 lines, 2 versions', text)
        self.assertIn('Atlas.Common.Findings.Output.Ci.pas:119', text)
        self.assertIn('bauen: Folgefehler von pruefen (repo)', text)

    def test_cancelled_job_without_log_does_not_hide_the_others(self):
        # Ein Job, der vor dem Start abgebrochen wurde, hat kein Log (HTTP 404); er steht vor dem gescheiterten.
        answers = prepare_answers()
        jobs = fixture_json('failures-jobs-50108401111.json')
        jobs['jobs'].insert(0, {'id': 7, 'name': 'pruefen (1/3)', 'conclusion': 'cancelled', 'steps': [],
                                'html_url': 'https://github.com/x/y/job/7'})
        answers[REPO + '/actions/runs/50108401111/jobs?per_page=100'] = jobs
        answers[REPO + '/actions/jobs/7/logs'] = gcf.github.ApiError('gh: HTTP 404')
        code, text = run(['--sha', SHA], FakeApi(answers))
        self.assertEqual(code, 1)
        self.assertIn('pruefen (1/3): cancelled, kein Log (gh: HTTP 404) – https://github.com/x/y/job/7', text)
        self.assertIn('unused-uses: Nothing from Atlas.Common.Pascal.SyntaxTree is used', text)

    def test_run_that_never_started_is_red(self):
        # Kaputte Workflow-Datei: Der Lauf endet mit startup_failure und hat keinen Job.
        runs = fixture_json('failures-runs-%s.json' % SHA)
        for item in runs['workflow_runs']:
            item['conclusion'] = 'success'
        broken = runs['workflow_runs'][0]
        broken['conclusion'] = 'startup_failure'
        answers = {REPO + '/actions/runs?head_sha=%s&per_page=100' % SHA: runs,
                   REPO + '/actions/runs/%s/jobs?per_page=100' % broken['id']: {'total_count': 0, 'jobs': []}}
        code, text = run(['--sha', SHA], FakeApi(answers))
        self.assertEqual(code, 1)
        self.assertIn(broken['html_url'], text)
        self.assertIn('startup_failure, kein roter Job', text)

    def test_green_commit_exits_zero(self):
        runs = fixture_json('failures-runs-%s.json' % SHA)
        for item in runs['workflow_runs']:
            item['conclusion'] = 'success'
        answers = {REPO + '/actions/runs?head_sha=%s&per_page=100' % SHA: runs}
        code, text = run(['--sha', SHA], FakeApi(answers))
        self.assertEqual(code, 0)
        self.assertIn('Kein roter Lauf', text)


if __name__ == '__main__':
    unittest.main()
