import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
import publish_release as pub
from verify_release import CANDIDATE, STABLE, check_path, digest, read_payload


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.archive = self.root / 'test.zip'
        self.remote = self.root / 'remote.git'
        self.sha = 'a' * 40

    def make_zip(self, extra=None):
        files = {'init.lua': 'return {["ziqiao_hanjin"]=1}',
                 'pkg/ziqiao_mode/init.lua': 'return {}'}
        with ZipFile(self.archive, 'w') as z:
            for name, content in (files | (extra or {})).items():
                z.writestr('ziqiao_hanjin/' + name, content)

    def seed(self):
        pub.git(self.root, 'init', '-q', '--bare', '-b', 'master', str(self.remote))
        repo = self.root / 'seed'
        repo.mkdir()
        pub.git(repo, 'init', '-q', '-b', 'master')
        (repo / 'README.md').write_text('placeholder')
        pub.git(repo, 'add', '.')
        pub.git(repo, *pub.BOT, 'commit', '-qm', 'seed')
        pub.git(repo, 'push', '-q', str(self.remote), 'master')

    def stage(self, name, version):
        repo = self.root / name
        repo.mkdir()
        commit, new = pub.prepare(repo, self.remote, version, self.sha, 'feat: 测试', self.archive)
        if new:
            pub.push(repo, commit, version)
        return commit, new

    def test_install_upgrade_retry_rollback(self):
        self.seed()
        self.make_zip({'pkg/old.lua': 'return 1'})
        first, new = self.stage('first', 'v1.0.0')
        self.assertTrue(new)
        self.assertEqual(self.stage('retry', 'v1.0.0'), (first, False))
        client = self.root / 'ziqiao_hanjin'
        pub.git(self.root, 'clone', '-q', str(self.remote), str(client))
        self.assertTrue((client / 'pkg/old.lua').is_file())
        self.make_zip({'pkg/new.lua': 'return 2'})
        with self.assertRaises(ValueError):
            self.stage('collision', 'v1.0.0')
        second, _ = self.stage('second', 'v1.0.1')
        self.assertEqual(pub.git(self.remote, 'rev-parse', second + '^'), first)
        pub.git(client, 'fetch', '-q', 'origin')
        for ref, old in [('origin/master', False), (first, True), (second, False)]:
            pub.git(client, 'checkout', '-q', '--detach', ref)
            self.assertEqual((client / 'pkg/old.lua').exists(), old)
            self.assertEqual((client / 'pkg/new.lua').exists(), not old)
        with self.assertRaises(ValueError):
            self.stage('stale', 'v0.9.9')

    def test_atomic_push_after_race(self):
        self.seed()
        self.make_zip()
        stale = self.root / 'stale'
        stale.mkdir()
        candidate, _ = pub.prepare(stale, self.remote, 'v1.1.0', self.sha, 'fix: stale', self.archive)
        winner, _ = self.stage('winner', 'v1.0.0')
        with self.assertRaises(subprocess.CalledProcessError):
            pub.push(stale, candidate, 'v1.1.0')
        self.assertEqual(pub.git(self.remote, 'rev-parse', 'master'), winner)
        self.assertEqual(pub.git(self.remote, 'tag'), 'v1.0.0')

    def test_zip_paths(self):
        for name in ['qiao/init.lua', 'ziqiao_hanjin/tests/a.lua', 'ziqiao_hanjin/pkg/../a.lua',
                     'ziqiao_hanjin/pkg/.git/config', 'ziqiao_hanjin/pkg/a\\b.lua',
                     'ziqiao_hanjin/pkg/key.pem', 'ziqiao_hanjin/pkg/C:/a.lua']:
            with self.subTest(name=name), self.assertRaises(ValueError):
                check_path(name)
        self.make_zip({'pkg/a.lua': '', 'pkg/A.lua': ''})
        with self.assertRaisesRegex(ValueError, 'collision'):
            read_payload(self.archive)

    def test_missing_module(self):
        self.make_zip({'pkg/a.lua': 'require "packages.ziqiao_hanjin.pkg.absent"'})
        with self.assertRaisesRegex(ValueError, 'Missing module'):
            read_payload(self.archive)

    def test_triggers(self):
        for tag in ('v1.0.0-beta.1', 'v1.0.0-rc.2'):
            self.assertTrue(CANDIDATE.fullmatch(tag))
            self.assertFalse(STABLE.fullmatch(tag))
        with patch.dict(os.environ, {}, clear=True):
            for tag in ('v1.0.0', 'v01.0.0', 'v1.2', 'v1.2.3-rc.4'):
                with self.assertRaises(ValueError):
                    pub.check_source(tag)

    def test_source_gate(self):
        self.seed()
        env = dict(GITHUB_REPOSITORY=pub.SOURCE, GITHUB_REF='refs/tags/v1.0.0',
                   GITHUB_EVENT_NAME='push', HANJIN_PUBLISH_ENABLED='true')
        repo = self.root / 'seed'
        env['GITHUB_SHA'] = pub.git(repo, 'rev-parse', 'HEAD')
        pub.git(repo, *pub.BOT, 'tag', '-a', 'v1.0.0', '-m', 'fix: test\n\nValidation: test record')
        with patch.dict(os.environ, env), patch.object(pub, 'ROOT', repo):
            with self.assertRaises(subprocess.CalledProcessError):
                pub.check_source('v1.0.0')
            pub.git(repo, 'update-ref', 'refs/remotes/origin/main', 'HEAD')
            self.assertIn('Validation:', pub.check_source('v1.0.0'))
            for k, value in [('GITHUB_SHA', self.sha), ('GITHUB_EVENT_NAME', 'pull_request'),
                             ('HANJIN_PUBLISH_ENABLED', 'false'), ('GITHUB_REF', 'refs/heads/main')]:
                with patch.dict(os.environ, {k: value}), self.assertRaises(ValueError):
                    pub.check_source('v1.0.0')

    def test_resume_release_and_reject_overwrite(self):
        self.make_zip()
        a = {'name': self.archive.name, 'digest': 'sha256:' + digest(self.archive)}
        b = self.root / 'manifest.json'
        b.write_text('{}')
        pending = dict(id=42, name='v1.0.0', body='notes', draft=True, prerelease=False, assets=[a])
        complete = dict(pending, assets=[a, {'name': b.name, 'digest': 'sha256:' + digest(b)}])
        live = dict(complete, draft=False)
        with patch.object(pub, 'lookup', side_effect=[pending, complete, live]), patch.object(pub, 'gh') as cli:
            pub.publish_assets('v1.0.0', 'notes', [self.archive, b])
            self.assertEqual(cli.call_args_list[0].args, ('release', 'upload', 'v1.0.0', str(b), '--repo', pub.DEST))
            cli.assert_called_with('api', '--method', 'PATCH', f'repos/{pub.DEST}/releases/42', '-F', 'draft=false')
            self.assertEqual(cli.call_count, 2)
        with patch.object(pub, 'lookup', return_value=live), patch.object(pub, 'gh') as cli:
            pub.publish_assets('v1.0.0', 'notes', [self.archive, b])
            b.write_text('changed')
            with self.assertRaises(ValueError):
                pub.publish_assets('v1.0.0', 'notes', [self.archive, b])
            cli.assert_not_called()

    def test_recheck_draft_after_upload(self):
        self.make_zip()
        pending = dict(id=42, name='v1.0.0', body='notes', draft=True, prerelease=False, assets=[])
        asset = dict(name=self.archive.name, digest='sha256:' + digest(self.archive))
        complete = dict(pending, assets=[asset])
        for change in (dict(body='edited'), dict(name='renamed'), dict(prerelease=True), dict(id=43), None):
            updated = dict(complete, **change) if change else None
            responses = [pending, updated, dict(complete, draft=False)]
            with self.subTest(change=change), patch.object(pub, 'lookup', side_effect=responses), \
                    patch.object(pub, 'gh') as cli:
                with self.assertRaisesRegex(ValueError, 'Release metadata conflict'):
                    pub.publish_assets('v1.0.0', 'notes', [self.archive])
                cli.assert_called_once_with('release', 'upload', 'v1.0.0', str(self.archive), '--repo', pub.DEST)

    def test_starter_asset_is_never_replaced(self):
        self.make_zip()
        starter = dict(name=self.archive.name, state='starter', size=0, digest=None)
        draft = dict(id=42, name='v1.0.0', body='notes', draft=True, prerelease=False, assets=[starter])
        with patch.object(pub, 'lookup', return_value=draft), patch.object(pub, 'gh') as cli:
            with self.assertRaisesRegex(ValueError, 'Refusing to replace assets'):
                pub.publish_assets('v1.0.0', 'notes', [self.archive])
            cli.assert_not_called()
