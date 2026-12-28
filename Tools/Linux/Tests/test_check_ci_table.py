"""Tests für die Tabelle Tools/CI/check-ci.json: AtlasServer --check-ci nennt daraus die Prüfskripte, die nach einer
Änderung noch laufen müssen. Fehlt dort ein Skript der CI oder eine Art von Änderung, meldet das Werkzeug zu wenig,
und der Pull Request wird erst in der CI rot. Geprüft wird nur der Text der Workflows und der Skripte."""
import json
import os
import re
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))

# Workflows, die einen Pull Request auf Code prüfen.
WORKFLOWS = ('.github/workflows/package-dependencies.yml', '.github/workflows/linux-server.yml')

SCRIPT = re.compile(r'\bTools/[\w./-]+\.(?:ps1|py|sh|mjs)\b')

SELF_TEST = 'Selbsttest eines Werkzeugs, prüft keine geänderte Quelldatei'
NO_KIND = 'hängt an Dateien, für die die Tabelle keine Art hat: '
BY_CHECK_CI = 'macht --check-ci selbst: '
NO_CHECK = 'prüft nichts: '
# Skripte dieser Workflows, die bewusst nicht in der Tabelle stehen.
NOT_IN_TABLE = {
    'Tools/Benchmark/lib.test.mjs': SELF_TEST,
    'Tools/Benchmark/ready-lib.test.mjs': SELF_TEST,
    'Tools/Check-ReleaseCandidate.ps1': SELF_TEST,
    'Tools/Merge-Integration.py': SELF_TEST,
    'Tools/New-CandidateChecklist.ps1': SELF_TEST,
    'Tools/Rename-Units.py': SELF_TEST,
    'Tools/Test-Experimental.ps1': SELF_TEST,
    'Tools/Test-PackageDependencies.ps1': SELF_TEST,
    'Tools/Test-ReleasePackage.ps1': SELF_TEST,
    'Tools/Test-VersionFileSignature.ps1': SELF_TEST,
    'Tools/Build-Docs.ps1': NO_KIND + 'docs/**',
    'Tools/Check-KnownHangs.ps1': NO_KIND + 'Setup/known-hangs.json',
    'Tools/Get-ReleaseNotes.ps1': NO_KIND + 'changelog.d/**',
    'Tools/Update-ArchitectureMap.ps1': NO_KIND + 'HTML-Vorlagen',
    'Tools/Update-Changelog.ps1': NO_KIND + 'changelog.d/**',
    'Tools/Update-ThirdPartyNotices.ps1': NO_KIND + 'Tools/Linux/**',
    'Tools/Update-WhatsNew.ps1': NO_KIND + 'changelog.d/**',
    'Tools/Check-GeneratedUntouched.ps1': BY_CHECK_CI + 'geänderte erzeugte Dateien',
    'Tools/Linux/Check-PluginPackages.sh': BY_CHECK_CI + 'Treffer je Plugin-Package',
    'Tools/CI/Get-BoundaryScope.py': NO_CHECK + 'wählt die Prüfläufe',
    'Tools/CI/Melde-Integrationsstand.py': NO_CHECK + 'meldet einen roten Stand',
    'Tools/Linux/Build-AtlasServer.sh': NO_CHECK + 'baut den Server',
    'Tools/Linux/Fetch-IndexCache.sh': NO_CHECK + 'holt den Index-Cache',
    'Tools/Linux/Test-Fpc.sh': 'Testlauf statt Prüfskript',
    'Tools/Update-Generated.ps1': NO_CHECK + 'erzeugt die Dateien neu, Pull Requests ändern sie nicht',
}

# Prüfungen, die alle .pas-Dateien lesen, deren Ergebnis sich aber nur mit den Arten uses und newUnit ändern kann.
ONLY_USES = {
    'Tools/Check-FeatureCycles.ps1': 'liest nur die uses-Klauseln',
    'Tools/Check-TestCoverage.ps1': 'liest außerhalb von Tests/ nur uses-Klauseln und die Liste der Units',
    'Tools/Check-HostingBaseline.ps1': 'zählt ohne -Metrics nur, welche Hosting-Units eine Testunit einbindet',
    'Tools/Update-TestProjects.ps1': 'liest nur uses-Klauseln, die Liste der Units und die erste Zeile der .dfm',
}


def read(path):
    with open(os.path.join(ROOT, path), encoding='utf-8-sig') as f:
        return f.read()


def table():
    return json.loads(read('Tools/CI/check-ci.json'))['scripts']


def kinds():
    return {entry['script']: set(entry['when']) for entry in table()}


def workflow_scripts():
    """Skripte, die die Workflows ausführen (ohne Kommentarzeilen)."""
    found = set()
    for path in WORKFLOWS:
        for line in read(path).splitlines():
            if not line.lstrip().startswith('#'):
                found.update(SCRIPT.findall(line))
    return found


def reads(script, extension):
    """Sucht das Skript Dateien mit dieser Endung ('*.pas', endswith('.pas'), Bash: *.pas)?"""
    return re.search(r"""(?:\*|endswith\(')\.%s\b""" % extension, read(script)) is not None


class CheckCiTableTests(unittest.TestCase):
    def test_every_script_of_the_workflows_is_in_the_table_or_has_a_reason(self):
        scripts = workflow_scripts()
        self.assertGreater(len(scripts), 40)
        self.assertEqual([], sorted(scripts - set(kinds()) - set(NOT_IN_TABLE)))

    def test_exceptions_are_current(self):
        self.assertEqual([], sorted(set(NOT_IN_TABLE) - workflow_scripts()))
        self.assertEqual([], sorted(set(NOT_IN_TABLE) & set(kinds())))
        self.assertEqual([], sorted(set(ONLY_USES) - set(kinds())))

    def test_the_table_names_only_scripts_the_ci_runs(self):
        names = [entry['script'] for entry in table()]
        self.assertEqual(sorted(set(names)), sorted(names))
        self.assertEqual([], sorted(set(names) - workflow_scripts()))

    def test_scripts_reading_units_are_named_for_every_changed_unit(self):
        for script, when in kinds().items():
            with self.subTest(script):
                if script in ONLY_USES:
                    self.assertLessEqual({'uses', 'newUnit'}, when, ONLY_USES[script])
                elif reads(script, 'pas'):
                    self.assertIn('unit', when)

    def test_scripts_reading_projects_are_named_for_changed_projects(self):
        for script, when in kinds().items():
            if reads(script, 'dproj'):
                with self.subTest(script):
                    self.assertIn('project', when)

    def test_form_belongs_only_to_scripts_reading_forms(self):
        for script, when in kinds().items():
            if 'form' in when:
                with self.subTest(script):
                    self.assertTrue(reads(script, 'dfm'))


if __name__ == '__main__':
    unittest.main()
