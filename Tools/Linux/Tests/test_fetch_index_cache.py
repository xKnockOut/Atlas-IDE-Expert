"""Tests für Tools/Linux/Fetch-IndexCache.sh (#2995; Aufruf: python -m unittest discover Tools/Linux/Tests).

Das Skript darf nie scheitern: Ohne Datei im Release, bei anderer Formatversion, fremdem Pfad oder beschädigtem Paket
bleibt alles beim Alten (Exit-Code 0), nur ein passendes Paket landet im Cache-Ordner.
"""
import os
import shutil
import subprocess
import tempfile
import unittest

_SCRIPT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', 'Fetch-IndexCache.sh'))
_REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
_ASSET = 'AtlasIndex-f{}-x86_64-linux.tar.xz'


def run(*args, assets=None, extra_env=None):
    env = dict(os.environ)
    env.pop('ATLAS_INDEX_CACHE', None)
    if assets is not None:
        env['ATLAS_ASSET_DIR'] = assets
    env.update(extra_env or {})
    return subprocess.run(['bash', _SCRIPT, *args], capture_output=True, text=True, env=env, timeout=120)


def format_version():
    return run('--format-version').stdout.strip()


class FetchIndexCacheTests(unittest.TestCase):
    def setUp(self):
        self.work = tempfile.mkdtemp(prefix='fetch-index-')
        self.addCleanup(shutil.rmtree, self.work, ignore_errors=True)
        self.format = format_version()
        self.cache = os.path.join(self.work, 'cache')
        self.assets = os.path.join(self.work, 'assets')
        self.target = os.path.join(self.work, 'ziel')
        os.makedirs(self.assets)
        self.make_cache(self.cache, 'AAAA1111', 'Projekt A')

    def make_cache(self, root, name, content):
        folder = os.path.join(root, 'Index', '37.0', name)
        os.makedirs(os.path.join(folder, 'x.prozesse'), exist_ok=True)
        for file, text in (('index-%s.atlasidx' % self.format, content), ('index-%s.atlasidx.lock' % self.format, ''),
                           ('projekt.txt', '/irgendwo/A.dproj'), ('benutzt.stamp', '')):
            with open(os.path.join(folder, file), 'w', encoding='utf-8') as handle:
                handle.write(text)
        return folder

    def pack(self, root=None):
        args = ['--pack', self.cache, self.assets]
        if root:
            args += ['--root', root]
        result = run(*args)
        self.assertEqual(0, result.returncode, result.stderr)
        return os.path.join(self.assets, _ASSET.format(self.format))

    def cached_file(self, root, name='AAAA1111'):
        return os.path.join(root, 'Index', '37.0', name, 'index-%s.atlasidx' % self.format)

    def test_format_version_is_a_number(self):
        self.assertTrue(self.format.isdigit(), self.format)

    def test_help_lists_the_options(self):
        result = run('--help')
        self.assertEqual(0, result.returncode)
        for option in ('--cache-dir', '--pack', '--format-version', '--force'):
            self.assertIn(option, result.stdout)

    def test_unknown_option_is_a_usage_error(self):
        self.assertEqual(2, run('--gibt-es-nicht').returncode)

    def test_pack_leaves_out_locks_and_process_folders(self):
        archive = self.pack()
        listing = subprocess.run(['tar', 'tJf', archive], capture_output=True, text=True).stdout
        self.assertIn('./Index/37.0/AAAA1111/index-%s.atlasidx' % self.format, listing)
        self.assertNotIn('.lock', listing)
        self.assertNotIn('.prozesse', listing)
        self.assertIn('./path.txt', listing)

    def test_roundtrip_installs_the_cache(self):
        self.pack(root=_REPO)
        result = run('--cache-dir', self.target, assets=self.assets)
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertIn('1 Caches', result.stderr)
        with open(self.cached_file(self.target), encoding='utf-8') as handle:
            self.assertEqual('Projekt A', handle.read())

    def test_existing_cache_stays_unless_forced(self):
        self.pack(root=_REPO)
        self.make_cache(self.target, 'AAAA1111', 'eigener Stand')
        result = run('--cache-dir', self.target, assets=self.assets)
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertIn('schon vorhanden', result.stderr)
        with open(self.cached_file(self.target), encoding='utf-8') as handle:
            self.assertEqual('eigener Stand', handle.read())
        run('--cache-dir', self.target, '--force', assets=self.assets)
        with open(self.cached_file(self.target), encoding='utf-8') as handle:
            self.assertEqual('Projekt A', handle.read())

    def test_other_checkout_folder_is_skipped(self):
        self.pack(root='/home/runner/work/anderswo')
        result = run('--cache-dir', self.target, assets=self.assets)
        self.assertEqual(0, result.returncode)
        self.assertIn('nicht übernommen', result.stderr)
        self.assertFalse(os.path.exists(self.target))

    def test_missing_asset_changes_nothing(self):
        result = run('--cache-dir', self.target, assets=self.assets)
        self.assertEqual(0, result.returncode)
        self.assertIn('baut den Index selbst auf', result.stderr)
        self.assertFalse(os.path.exists(self.target))

    def test_damaged_asset_changes_nothing(self):
        archive = self.pack(root=_REPO)
        with open(archive, 'rb') as handle:
            head = handle.read(300)
        with open(archive, 'wb') as handle:
            handle.write(head)
        result = run('--cache-dir', self.target, assets=self.assets)
        self.assertEqual(0, result.returncode)
        self.assertIn('beschädigt', result.stderr)
        self.assertFalse(os.path.exists(self.cached_file(self.target)))

    def test_other_format_inside_the_asset_is_skipped(self):
        archive = self.pack(root=_REPO)
        unpacked = os.path.join(self.work, 'entpackt')
        os.makedirs(unpacked)
        subprocess.run(['tar', 'xJf', archive, '-C', unpacked], check=True)
        with open(os.path.join(unpacked, 'format.txt'), 'w', encoding='utf-8') as handle:
            handle.write('1\n')
        subprocess.run(['tar', 'cJf', archive, '-C', unpacked, '.'], check=True)
        result = run('--cache-dir', self.target, assets=self.assets)
        self.assertEqual(0, result.returncode)
        self.assertIn('Format 1 statt %s' % self.format, result.stderr)
        self.assertFalse(os.path.exists(self.target))

    def test_cache_dir_defaults_to_the_server_folder(self):
        self.pack(root=_REPO)
        home = os.path.join(self.work, 'home')
        os.makedirs(home)
        result = run(assets=self.assets, extra_env={'HOME': home, 'XDG_CACHE_HOME': ''})
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertTrue(os.path.exists(self.cached_file(os.path.join(home, '.cache', 'Atlas'))))


if __name__ == '__main__':
    unittest.main()
