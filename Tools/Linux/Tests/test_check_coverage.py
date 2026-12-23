"""Tests für Tools/Linux/Check-Coverage.py (Aufruf: python -m unittest discover Tools/Linux/Tests)."""
import importlib.util
import json
import os
import tempfile
import unittest

_PATH = os.path.join(os.path.dirname(__file__), '..', 'Check-Coverage.py')
_SPEC = importlib.util.spec_from_file_location('check_coverage', _PATH)
cc = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(cc)

HEADER = 'Bereich\tUnit\tDatei\tZeilen\tausgeführt\tAbdeckung\n'


def units_file(directory, rows):
    path = os.path.join(directory, 'coverage-units.tsv')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(HEADER)
        for area, total, hit in rows:
            f.write('%s\tU\tU.pas\t%d\t%d\t%.1f\n' % (area, total, hit, 100.0 * hit / total))
    return path


def baseline_file(directory, data):
    path = os.path.join(directory, 'CoverageBaseline.json')
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f)
    return path


class CheckCoverageTests(unittest.TestCase):
    def test_areas_add_up_per_area_and_total(self):
        with tempfile.TemporaryDirectory() as d:
            areas = cc.read_areas(units_file(d, [('A', 100, 90), ('A', 100, 70), ('B', 50, 50)]))
        self.assertEqual(areas, {'A': (200, 160), 'B': (50, 50)})
        values = cc.measured(areas)
        self.assertAlmostEqual(values['A'], 80.0)
        self.assertAlmostEqual(values['total'], 84.0)

    def test_floor_is_rounded_down(self):
        self.assertEqual(cc.floor_tenth(71.2999), 71.2)
        self.assertEqual(cc.floor_tenth(98.0), 98.0)
        self.assertEqual(cc.floor_tenth(0.0), 0.0)

    def test_drop_beyond_tolerance_fails(self):
        base = {'tolerance': 0.5, 'total': 80.0, 'areas': {'A': 90.0}}
        rows = cc.evaluate(base, {'A': 89.4, 'total': 85.0})
        self.assertEqual([r[0] for r in cc.failed(rows)], ['A'])

    def test_drop_within_tolerance_passes(self):
        base = {'tolerance': 0.5, 'total': 80.0, 'areas': {'A': 90.0}}
        self.assertEqual(cc.failed(cc.evaluate(base, {'A': 89.6, 'total': 80.0})), [])

    def test_missing_area_fails(self):
        base = {'tolerance': 0.5, 'total': 80.0, 'areas': {'A': 90.0, 'B': 50.0}}
        rows = cc.evaluate(base, {'A': 90.0, 'total': 80.0})
        self.assertEqual([(r[0], r[3]) for r in cc.failed(rows)], [('B', 'fehlt')])

    def test_new_area_is_reported_not_failed(self):
        base = {'tolerance': 0.5, 'total': 80.0, 'areas': {}}
        rows = cc.evaluate(base, {'N': 10.0, 'total': 80.0})
        self.assertEqual(cc.failed(rows), [])
        self.assertIn(('N', None, 10.0, 'neu'), rows)

    def test_gain_of_a_point_suggests_raising(self):
        base = {'tolerance': 0.5, 'total': 80.0, 'areas': {'A': 90.0}}
        rows = {r[0]: r[3] for r in cc.evaluate(base, {'A': 91.0, 'total': 80.5})}
        self.assertEqual(rows['A'], 'anheben')
        self.assertEqual(rows['total'], 'ok')

    def test_update_only_raises_and_adds(self):
        base = {'tolerance': 0.5, 'total': 80.0, 'areas': {'A': 90.0, 'B': 50.0}}
        new = cc.updated(base, {'A': 89.0, 'B': 55.55, 'C': 7.0, 'total': 81.27})
        self.assertEqual(new['areas'], {'A': 90.0, 'B': 55.5, 'C': 7.0})
        self.assertEqual(new['total'], 81.2)
        self.assertEqual(new['tolerance'], 0.5)

    def test_update_keeps_margin_below_measurement(self):
        new = cc.updated({'tolerance': 0.5, 'total': 0.0, 'areas': {}}, {'A': 91.34, 'B': 1.0, 'total': 90.12}, 2.0)
        self.assertEqual(new['areas'], {'A': 89.3, 'B': 0.0})
        self.assertEqual(new['total'], 88.1)

    def test_missing_baseline_is_not_an_error(self):
        with tempfile.TemporaryDirectory() as d:
            units = units_file(d, [('A', 100, 80)])
            path = os.path.join(d, 'fehlt.json')
            self.assertEqual(cc.main(['x', units, path]), 0)
            self.assertEqual(cc.main(['x', units, path, '--update', '--margin', '2']), 0)
            with open(path, encoding='utf-8') as f:
                self.assertEqual(json.load(f)['areas'], {'A': 78.0})

    def test_main_exit_codes_and_summary(self):
        with tempfile.TemporaryDirectory() as d:
            units = units_file(d, [('A', 100, 80)])
            summary = os.path.join(d, 'summary.md')
            good = baseline_file(d, {'tolerance': 0.3, 'total': 79.0, 'areas': {'A': 79.5}})
            self.assertEqual(cc.main(['x', units, good, '--summary', summary]), 0)
            with open(summary, encoding='utf-8') as f:
                text = f.read()
            self.assertIn('| A | 79.5 % | 80.0 % | ok |', text)
            bad = baseline_file(d, {'tolerance': 0.3, 'total': 79.0, 'areas': {'A': 85.0}})
            self.assertEqual(cc.main(['x', units, bad]), 1)

    def test_main_update_writes_file(self):
        with tempfile.TemporaryDirectory() as d:
            units = units_file(d, [('A', 100, 80)])
            path = baseline_file(d, {'tolerance': 0.3, 'total': 70.0, 'areas': {'A': 60.0}})
            self.assertEqual(cc.main(['x', units, path, '--update']), 0)
            with open(path, encoding='utf-8') as f:
                data = json.load(f)
            self.assertEqual(data['areas']['A'], 80.0)
            self.assertEqual(data['total'], 80.0)

    def canonical_baseline(self, directory):
        """Basisdatei im Format von --update (indent 2, LF) mit drei Bereichen."""
        path = os.path.join(directory, 'CoverageBaseline.json')
        cc.write_baseline(path, cc.updated({'tolerance': 0.3, 'total': 70.0,
                                             'areas': {'A': 60.0, 'B': 50.0, 'C': 40.0}}, {'total': 0.0}))
        return path

    def test_update_area_raises_only_that_area(self):
        with tempfile.TemporaryDirectory() as d:
            path = self.canonical_baseline(d)
            with open(path, encoding='utf-8') as f:
                before = f.read().splitlines()
            units = units_file(d, [('A', 100, 80), ('B', 100, 90), ('C', 100, 10)])
            self.assertEqual(cc.main(['x', units, path, '--update', '--area', 'A', '--area', 'C']), 0)
            with open(path, encoding='utf-8') as f:
                after = f.read().splitlines()
        changed = [(a, b) for a, b in zip(before, after) if a != b]
        # A steigt auf 80, C bleibt (gemessen 10 < 40, nie senken), B und Gesamt bleiben unberührt.
        self.assertEqual(changed, [('    "A": 60.0,', '    "A": 80.0,')])
        self.assertEqual(len(before), len(after))

    def test_update_area_keeps_hand_written_format(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, 'CoverageBaseline.json')
            text = '{\n  "tolerance": 0.3,\n  "total": 70,\n  "areas": {"A (Hosting)": 60, "B": 50.25}\n}\n'
            with open(path, 'w', encoding='utf-8', newline='\n') as f:
                f.write(text)
            units = units_file(d, [('A (Hosting)', 100, 75), ('B', 100, 90)])
            self.assertEqual(cc.main(['x', units, path, '--update', '--area', 'A (Hosting)', '--margin', '1']), 0)
            with open(path, encoding='utf-8') as f:
                self.assertEqual(f.read(), text.replace('"A (Hosting)": 60', '"A (Hosting)": 74.0'))

    def test_update_area_adds_a_new_area(self):
        with tempfile.TemporaryDirectory() as d:
            path = self.canonical_baseline(d)
            units = units_file(d, [('N', 100, 55)])
            self.assertEqual(cc.main(['x', units, path, '--update', '--area', 'N']), 0)
            with open(path, encoding='utf-8') as f:
                data = json.load(f)
        self.assertEqual(data['areas'], {'A': 60.0, 'B': 50.0, 'C': 40.0, 'N': 55.0})
        self.assertEqual(data['total'], 70.0)

    def test_update_area_not_measured_fails(self):
        with tempfile.TemporaryDirectory() as d:
            path = self.canonical_baseline(d)
            with open(path, encoding='utf-8') as f:
                before = f.read()
            units = units_file(d, [('A', 100, 80)])
            self.assertEqual(cc.main(['x', units, path, '--update', '--area', 'Fehlt']), 2)
            with open(path, encoding='utf-8') as f:
                self.assertEqual(f.read(), before)

    def test_area_without_update_checks_only_that_area(self):
        # Teilmessung (#4052): B, C und Gesamt fehlen in der Messung, geprüft wird nur A.
        with tempfile.TemporaryDirectory() as d:
            path = self.canonical_baseline(d)
            summary = os.path.join(d, 'summary.md')
            units = units_file(d, [('A', 100, 80)])
            self.assertEqual(cc.main(['x', units, path, '--area', 'A', '--summary', summary]), 0)
            with open(summary, encoding='utf-8') as f:
                rows = [line for line in f.read().splitlines() if line.startswith('| ') and '%' in line]
        self.assertEqual(rows, ['| A | 60.0 % | 80.0 % | Untergrenze anheben |'])

    def test_area_is_found_in_any_spelling(self):
        # Wie Tests-For.py und get_test_coverage: Groß-/Kleinschreibung egal, gemeldet wird die Schreibung der Liste.
        with tempfile.TemporaryDirectory() as d:
            path = self.canonical_baseline(d)
            summary = os.path.join(d, 'summary.md')
            units = units_file(d, [('A', 100, 80)])
            self.assertEqual(cc.main(['x', units, path, '--area', 'a', '--summary', summary]), 0)
            with open(summary, encoding='utf-8') as f:
                self.assertIn('| A | 60.0 % | 80.0 % |', f.read())
            self.assertEqual(cc.main(['x', units, path, '--update', '--area', 'a']), 0)
            with open(path, encoding='utf-8') as f:
                self.assertEqual(json.load(f)['areas']['A'], 80.0)

    def test_area_without_update_fails_below_its_floor(self):
        with tempfile.TemporaryDirectory() as d:
            path = self.canonical_baseline(d)
            units = units_file(d, [('A', 100, 50), ('B', 100, 10), ('N', 100, 5)])
            self.assertEqual(cc.main(['x', units, path, '--area', 'A']), 1)
            # C hat eine Untergrenze, Z keine: beide fehlen in der Messung.
            self.assertEqual(cc.main(['x', units, path, '--area', 'C']), 1)
            self.assertEqual(cc.main(['x', units, path, '--area', 'Z']), 1)
            # N ist neu (ohne Untergrenze, aber gemessen).
            self.assertEqual(cc.main(['x', units, path, '--area', 'N']), 0)


if __name__ == '__main__':
    unittest.main()
