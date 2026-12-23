"""Tests für Tools/CI/Get-CoverageRun.py (#4056) mit aufgezeichneten Antworten der GitHub-API (fixtures/ci), ohne Netz."""
import io
import os
import tempfile
import unittest
import zipfile

from ci_fixtures import REPO, FakeApi, fixture_json, fixture_text, load_script

gcr = load_script('Get-CoverageRun.py', 'get_coverage_run')


def recorded_answers():
    return {
        REPO + '/actions/workflows/coverage.yml/runs?branch=main&per_page=5': 'coverage-runs.json',
        REPO + '/actions/runs/50012857455/jobs?per_page=100': 'coverage-jobs-50012857455.json',
        REPO + '/actions/jobs/154166569173/logs': 'coverage-log-154166569173.txt',
    }


def run(argv, api):
    out = io.StringIO()
    code = gcr.main(['Get-CoverageRun.py', '--repo', 'xknockout/atlas-ide-expert'] + argv, api=api, out=out)
    return code, out.getvalue()


class CoverageLogTests(unittest.TestCase):
    def test_only_lines_of_the_measuring_step_count(self):
        # Die Unit-Tests der Messwerkzeuge schreiben im selben Job „Abdeckung A: sinkt …“ (Testdaten).
        rows = gcr.coverage_rows(fixture_text('coverage-log-154166569173.txt'))
        self.assertEqual(rows, [('Atlas.IDE.Build', 'sinkt', 93.3, 92.8)])

    def test_missing_area_has_no_measurement(self):
        log = ('2026-12-17T09:58:35.0Z ##[group]Run Tools/Linux/Measure-Coverage.sh "$RUNNER_TEMP/coverage"\n'
               '2026-12-17T09:58:35.1Z ##[endgroup]\n'
               '2026-12-17T09:58:35.2Z Abdeckung Atlas.IDE.Neu: fehlt, Untergrenze 80.0 %, gemessen –\n')
        self.assertEqual(gcr.coverage_rows(log), [('Atlas.IDE.Neu', 'fehlt', 80.0, None)])

    def test_log_without_measuring_step_uses_whole_log(self):
        log = '2026-12-17T09:58:35.2Z Abdeckung Gesamt (erreichte Units): sinkt, Untergrenze 70.0 %, gemessen 69.5 %\n'
        self.assertEqual(gcr.coverage_rows(log), [('Gesamt (erreichte Units)', 'sinkt', 70.0, 69.5)])

    def test_table_shows_distance(self):
        lines = gcr.table_lines([('Atlas.IDE.Build', 'sinkt', 93.3, 92.8), ('X', 'fehlt', 80.0, None)])
        self.assertIn('| Atlas.IDE.Build | 93.3 % | 92.8 % | -0.5 |', lines)
        self.assertIn('| X | 80.0 % | – | fehlt |', lines)


class CoverageRunTests(unittest.TestCase):
    def test_latest_red_run_reports_area_below_floor(self):
        api = FakeApi(recorded_answers())
        code, text = run([], api)
        self.assertEqual(code, 1)
        self.assertIn('50012857455', text)
        self.assertIn('| Atlas.IDE.Build | 93.3 % | 92.8 % | -0.5 |', text)
        self.assertNotIn('| A |', text)

    def test_green_latest_run_exits_zero(self):
        answers = recorded_answers()
        runs = fixture_json('coverage-runs.json')
        runs['workflow_runs'][0]['conclusion'] = 'success'
        answers[REPO + '/actions/workflows/coverage.yml/runs?branch=main&per_page=5'] = runs
        # Der letzte rote Lauf ist dann der zweite; sein Job-Log ist nicht aufgezeichnet, also nur mit --no-log.
        code, text = run(['--no-log'], FakeApi(answers))
        self.assertEqual(code, 0)
        self.assertIn('grün', text)

    def test_branch_and_count_go_into_the_query(self):
        answers = {REPO + '/actions/workflows/coverage.yml/runs?branch=main-merging&per_page=2':
                   {'total_count': 0, 'workflow_runs': []}}
        code, text = run(['--branch', 'main-merging', '--runs', '2'], FakeApi(answers))
        self.assertEqual(code, 0)
        self.assertIn('Keine Läufe', text)

    def test_red_job_without_log_is_named_and_the_others_still_count(self):
        answers = recorded_answers()
        jobs = fixture_json('coverage-jobs-50012857455.json')
        jobs['jobs'].insert(0, {'id': 7, 'name': 'stand', 'conclusion': 'cancelled', 'html_url': 'https://x/7'})
        answers[REPO + '/actions/runs/50012857455/jobs?per_page=100'] = jobs
        answers[REPO + '/actions/jobs/7/logs'] = gcr.ApiError('gh: HTTP 404')
        code, text = run([], FakeApi(answers))
        self.assertEqual(code, 1)
        self.assertIn('stand: cancelled, kein Log (gh: HTTP 404)', text)
        self.assertIn('| Atlas.IDE.Build | 93.3 % | 92.8 % | -0.5 |', text)

    def test_red_run_without_coverage_lines_is_another_failure(self):
        answers = recorded_answers()
        answers[REPO + '/actions/jobs/154166569173/logs'] = (
            '2026-12-17T09:58:35.0Z ##[error]Process completed with exit code 1.\n')
        code, text = run([], FakeApi(answers))
        self.assertEqual(code, 2)
        self.assertIn('keine Zeile', text)


def zipped(name, content):
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, 'w') as archive:
        archive.writestr(name, content)
    return buffer.getvalue()


class CoverageArtifactTests(unittest.TestCase):
    ARTIFACTS = REPO + '/actions/runs/50012857455/artifacts'
    ZIP = REPO + '/actions/artifacts/17100189832/zip'
    LISTING = {'total_count': 1, 'artifacts': [{'id': 17100189832, 'name': 'coverage', 'expired': False}]}

    def test_artifact_is_unpacked_when_reachable(self):
        answers = recorded_answers()
        answers[self.ARTIFACTS] = self.LISTING
        answers[self.ZIP] = zipped('coverage-units.tsv', 'Bereich\tUnit\n')
        with tempfile.TemporaryDirectory() as d:
            code, text = run(['--artifact', d], FakeApi(answers))
            self.assertTrue(os.path.isfile(os.path.join(d, 'coverage-units.tsv')))
        self.assertEqual(code, 1)
        self.assertIn('coverage-units.tsv', text)

    def test_unreachable_artifact_is_only_a_note(self):
        # Hinter dem Proxy der Cloud-Umgebungen leitet GitHub den Download auf einen gesperrten Speicher-Host um.
        answers = recorded_answers()
        answers[self.ARTIFACTS] = self.LISTING
        answers[self.ZIP] = gcr.ApiError('Forbidden (agent proxy)')
        with tempfile.TemporaryDirectory() as d:
            code, text = run(['--artifact', d], FakeApi(answers))
        self.assertEqual(code, 1)
        self.assertIn('nicht abrufbar', text)
        self.assertIn('| Atlas.IDE.Build |', text)


if __name__ == '__main__':
    unittest.main()
