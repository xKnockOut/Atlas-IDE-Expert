"""Tests für Tools/CI/Merge-WhenGreen.py (#4056) mit aufgezeichneten Antworten der GitHub-API (fixtures/ci), ohne Netz.

Grundlage ist der aufgezeichnete PR #4082 (inzwischen gemergt); Zustand und mergeable_state setzt der Test je Fall."""
import io
import os
import re
import unittest

from ci_fixtures import HERE, REPO, FakeApi, fixture_json, load_script

mwg = load_script('Merge-WhenGreen.py', 'merge_when_green')

PULL = REPO + '/pulls/4082'
SHA = fixture_json('merge-pull-4082.json')['head']['sha']
CHECKS = REPO + '/commits/%s/check-runs?per_page=100&page=1' % SHA
CHECKS_PAGE_2 = CHECKS[:-1] + '2'
STATUS = REPO + '/commits/%s/status' % SHA
MERGE = 'PUT ' + PULL + '/merge'


def pull(state):
    data = fixture_json('merge-pull-4082.json')
    data.update({'state': 'open', 'merged': False, 'mergeable_state': state})
    return data


def answers(*states):
    return {
        PULL: [pull(s) for s in states],
        CHECKS: 'merge-check-runs-4082.json',
        STATUS: 'merge-status-4082.json',
        REPO: {'default_branch': 'main'},
        PULL + '/files?per_page=100': 'merge-files-4082.json',
    }


def check(name, conclusion, status='completed', ident=1):
    return {'id': ident, 'name': name, 'status': status, 'conclusion': conclusion}


class Runner:
    def __init__(self, api):
        self.api = api
        self.sleeps = []

    def run(self, *argv):
        out = io.StringIO()
        code = mwg.main(['Merge-WhenGreen.py', '--repo', 'xknockout/atlas-ide-expert', '--pr', '4082'] + list(argv),
                        api=self.api, out=out, sleep=self.sleeps.append)
        return code, out.getvalue()


class CheckRunTests(unittest.TestCase):
    def test_recorded_green_pull_request_has_no_problems(self):
        runs = fixture_json('merge-check-runs-4082.json')['check_runs']
        self.assertEqual(mwg.check_problems(runs, mwg.NEUTRAL_ALLOWED), [])

    def test_running_checks_block(self):
        runs = fixture_json('merge-check-runs-4084.json')['check_runs']
        problems = mwg.check_problems(runs, mwg.NEUTRAL_ALLOWED)
        self.assertIn('fpc-tests: in_progress', problems)
        self.assertEqual(len(problems), 6)

    def test_neutral_only_for_the_delphi_build(self):
        problems = mwg.check_problems([check('Delphi-Bau und Tests', 'neutral'), check('bauen', 'neutral', ident=2)],
                                      mwg.NEUTRAL_ALLOWED)
        self.assertEqual(problems, ['bauen: neutral'])

    def test_failure_blocks(self):
        self.assertEqual(mwg.check_problems([check('check', 'failure')], mwg.NEUTRAL_ALLOWED), ['check: failure'])

    def test_every_other_conclusion_blocks(self):
        for conclusion in ('cancelled', 'timed_out', 'action_required', 'stale', 'startup_failure'):
            with self.subTest(conclusion):
                self.assertEqual(mwg.check_problems([check('bauen', conclusion)], mwg.NEUTRAL_ALLOWED),
                                 ['bauen: ' + conclusion])

    def test_rerun_replaces_older_result(self):
        runs = [check('bauen', 'failure', ident=1), check('bauen', 'success', ident=2)]
        self.assertEqual(mwg.check_problems(runs, mwg.NEUTRAL_ALLOWED), [])


class RequiredCheckTests(unittest.TestCase):
    """Pflichtprüfungen: GitHub legt die Check-Runs wartender Läufe und hinter needs erst später an."""

    def test_recorded_green_pull_request_has_all_of_them(self):
        runs = fixture_json('merge-check-runs-4082.json')['check_runs']
        self.assertEqual(mwg.missing_checks(runs, mwg.REQUIRED_CHECKS), [])

    def test_missing_ones_are_named(self):
        self.assertEqual(mwg.missing_checks([check('check', 'success')], mwg.REQUIRED_CHECKS),
                         ['bauen: noch nicht gestartet', 'fpc-tests: noch nicht gestartet'])

    def test_names_are_the_jobs_of_the_workflows(self):
        # Ohne name: heißt der Check-Run wie der Job. Umbenannte Jobs müssen hier und im Branch-Schutz nachziehen.
        folder = os.path.join(HERE, '..', '..', '..', '.github', 'workflows')
        for workflow, jobs in (('package-dependencies.yml', ['check']), ('linux-server.yml', ['bauen', 'fpc-tests'])):
            with open(os.path.join(folder, workflow), encoding='utf-8') as f:
                text = f.read()
            for job in jobs:
                with self.subTest(job):
                    self.assertIn(job, mwg.REQUIRED_CHECKS)
                    block = re.search(r'^  %s:\n((?:    .*\n|\n)+)' % re.escape(job), text, re.MULTILINE)
                    self.assertIsNotNone(block)
                    self.assertNotRegex(block.group(1), r'(?m)^    name:')
        self.assertEqual(len(mwg.REQUIRED_CHECKS), 3)


class MergeTests(unittest.TestCase):
    def test_without_merge_switch_nothing_is_merged(self):
        runner = Runner(FakeApi(answers('unknown', 'clean')))
        code, text = runner.run()
        self.assertEqual(code, 0)
        self.assertEqual(runner.api.sent, [])
        self.assertEqual(len(runner.sleeps), 1)
        self.assertIn('--merge', text)

    def test_merge_is_squash_with_fixed_sha(self):
        api = FakeApi(answers('clean'))
        api.answers[MERGE] = {'merged': True, 'sha': 'abc1234567', 'message': 'Pull Request successfully merged'}
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 0)
        self.assertEqual(api.sent, [('PUT', PULL + '/merge', {'merge_method': 'squash', 'sha': SHA})])
        self.assertIn('abc12345', text)

    def test_red_checks_stop_before_polling(self):
        api = FakeApi(answers('clean'))
        api.answers[CHECKS] = {'total_count': 1, 'check_runs': [check('fpc-tests', 'failure')]}
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 1)
        self.assertEqual(api.sent, [])
        self.assertIn('fpc-tests: failure', text)

    def test_head_whose_required_checks_have_not_started_is_not_merged(self):
        # Kurz nach einem Push gibt es nur die Check-Runs von server.yml; die anderen Läufe warten noch.
        api = FakeApi(answers('clean'))
        api.answers[CHECKS] = {'total_count': 3, 'check_runs': [
            check('uebersprungen', 'success'), check('build-test', 'skipped', ident=2),
            check('Delphi-Bau und Tests', 'neutral', ident=3)]}
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 1)
        self.assertEqual(api.sent, [])
        for name in mwg.REQUIRED_CHECKS:
            self.assertIn(name + ': noch nicht gestartet', text)

    def test_head_without_any_check_is_not_merged(self):
        api = FakeApi(answers('clean'))
        api.answers[CHECKS] = {'total_count': 0, 'check_runs': []}
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 1)
        self.assertEqual(api.sent, [])
        self.assertIn('check: noch nicht gestartet', text)

    def test_red_check_on_the_second_page_blocks(self):
        api = FakeApi(answers('clean'))
        first = fixture_json('merge-check-runs-4082.json')
        first['total_count'] = len(first['check_runs']) + 1
        api.answers[CHECKS] = first
        api.answers[CHECKS_PAGE_2] = {'total_count': first['total_count'],
                                      'check_runs': [check('zusatz', 'failure', ident=99)]}
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 1)
        self.assertEqual(api.sent, [])
        self.assertIn('zusatz: failure', text)

    def test_incomplete_list_of_checks_blocks(self):
        api = FakeApi(answers('clean'))
        first = fixture_json('merge-check-runs-4082.json')
        first['total_count'] = 130
        api.answers[CHECKS] = first
        api.answers[CHECKS_PAGE_2] = {'total_count': 130, 'check_runs': []}
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 1)
        self.assertEqual(api.sent, [])
        self.assertIn('17 von 130', text)

    def test_unread_hints_do_not_turn_a_merge_into_a_failure(self):
        api = FakeApi(answers('clean'))
        api.answers[MERGE] = {'merged': True, 'sha': 'abc1234567', 'message': 'Pull Request successfully merged'}
        api.answers[PULL + '/files?per_page=100'] = mwg.github.ApiError('HTTP 502')
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 0)
        self.assertIn('Gemergt (Squash)', text)
        self.assertIn('Hinweise nicht ermittelt: HTTP 502', text)

    def test_failed_commit_status_blocks(self):
        api = FakeApi(answers('clean'))
        api.answers[STATUS] = {'state': 'failure', 'total_count': 1, 'statuses': [
            {'context': 'extern', 'state': 'failure'}]}
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 1)
        self.assertIn('extern: failure', text)

    def test_conflict_asks_to_merge_the_base(self):
        api = FakeApi(answers('dirty'))
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 2)
        self.assertEqual(api.sent, [])
        self.assertIn('Basis einmergen', text)

    def test_other_states_are_not_mergeable_and_not_waited_for(self):
        # unstable: eine Prüfung ist rot oder läuft; blocked: Branch-Schutz; behind: Basis ist weiter.
        for state in ('unstable', 'blocked', 'behind', 'draft'):
            with self.subTest(state):
                runner = Runner(FakeApi(answers(state, 'clean')))
                code, text = runner.run('--merge')
                self.assertEqual(code, 2)
                self.assertEqual(runner.api.sent, [])
                self.assertEqual(runner.sleeps, [])
                self.assertIn(state, text)

    def test_unknown_state_times_out(self):
        runner = Runner(FakeApi(answers('unknown')))
        code, text = runner.run('--merge', '--wait', '30', '--interval', '10')
        self.assertEqual(code, 2)
        self.assertEqual(runner.api.sent, [])
        self.assertEqual(runner.sleeps, [10, 10, 10])
        self.assertIn('unknown', text)

    def test_new_head_while_waiting_stops(self):
        api = FakeApi(answers('unknown'))
        moved = pull('clean')
        moved['head']['sha'] = '0' * 40
        api.answers[PULL] = [pull('unknown'), moved]
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 2)
        self.assertEqual(api.sent, [])
        self.assertIn('Head', text)

    def test_closed_pull_request_is_not_touched(self):
        api = FakeApi(answers('clean'))
        api.answers[PULL] = fixture_json('merge-pull-4082.json')
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 2)
        self.assertIn('nicht offen', text)

    def test_refused_merge_exits_three(self):
        api = FakeApi(answers('clean'))
        api.answers[MERGE] = mwg.github.ApiError('Head branch was modified')
        code, text = Runner(api).run('--merge')
        self.assertEqual(code, 3)
        self.assertIn('Head branch was modified', text)


class HintTests(unittest.TestCase):
    def test_closes_against_other_base_needs_manual_close(self):
        hints = mwg.hints({'body': 'Closes #4056\nfixes #12', 'base': {'ref': 'Prepare/v2.6.0'}, 'labels': []},
                          'main', [])
        self.assertIn('#4056', hints[0])
        self.assertIn('#12', hints[0])

    def test_german_keyword_never_closes_by_itself(self):
        # GitHub kennt nur englische Schlüsselwörter; „Löst #N“ schließt auch gegen den Standardbranch nichts.
        hints = mwg.hints({'body': 'Löst #4083', 'base': {'ref': 'main'}, 'labels': []}, 'main', [])
        self.assertEqual(len(hints), 1)
        self.assertIn('#4083', hints[0])

    def test_closes_against_default_branch_closes_itself(self):
        self.assertEqual(mwg.hints({'body': 'Closes #4056', 'base': {'ref': 'main'}, 'labels': []}, 'main', []), [])

    def test_delphi_files_without_label_get_a_hint(self):
        hints = mwg.hints({'body': '', 'base': {'ref': 'main'}, 'labels': []}, 'main',
                          [{'filename': 'Application/Source/A.pas'}])
        self.assertEqual(len(hints), 1)
        self.assertIn(mwg.FPC_ONLY_LABEL, hints[0])

    def test_recorded_pull_request_has_the_label(self):
        data = fixture_json('merge-pull-4082.json')
        self.assertEqual(mwg.hints(data, 'Prepare/v2.6.0', fixture_json('merge-files-4082.json')), [])


if __name__ == '__main__':
    unittest.main()
