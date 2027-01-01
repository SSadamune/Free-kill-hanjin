"""Exercise group recovery with independent native-runner stand-ins."""
import contextlib
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
import test as runner
from test_groups import read_latest, run_groups, select_groups, write_json


CHILD = """import json
import os
import sys
import time

group = os.environ['ZIQIAO_TEST_GROUP']
if group == 'startup':
    print('Main[C] cannot load fixture', flush=True)
    sys.exit(2)

def emit(**fields):
    line = 'ZIQIAO_TEST ' + json.dumps(fields, ensure_ascii=False) + '\\n'
    sys.stdout.buffer.write(line.encode('utf-8'))
    sys.stdout.buffer.flush()

emit(event='suite', count=1)
emit(event='start', name='TestFixture.testExample')
if group == 'hung':
    time.sleep(60)
if group in ('failed', 'localized'):
    emit(event='end', failure='武将牌校验失败' if group == 'localized' else 'wrong result')
    emit(event='summary', ran=1, passed=0, failed=1, errors=0, skipped=0)
    sys.exit(1)
emit(event='end')
emit(event='summary', ran=1, passed=1, failed=0, errors=0, skipped=0)
"""


class TestGroups(unittest.TestCase):
    def test_robot_timeout_is_specific_to_single_suite_and_can_be_overridden(self):
        robot = ['--file', str(runner.ROBOT_SUITE)]
        with tempfile.TemporaryDirectory() as tmp, patch.object(runner, 'RUNTIME', Path(tmp)), \
                patch.object(runner, 'run_locked', return_value=0) as run:
            (Path(tmp) / 'FreeKill.exe').touch()
            for options, expected in ((robot, 480), (robot + ['--timeout', '90'], 90),
                                      (['--skills', 'test'], 60), (['--group', 'robot'], None)):
                with self.subTest(options=options), patch.object(sys, 'argv', ['test.py', *options]):
                    self.assertEqual(runner.main(), 0)
                    self.assertEqual(run.call_args.args[0].timeout, expected)

    def test_cp1252_diagnostic_preserves_failure_and_runs_next_group(self):
        groups = [
            {'name': name, 'expected_seconds': 1, 'timeout_seconds': 4, 'suites': ['fixture']}
            for name in ('localized', 'normal')
        ]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            with io.TextIOWrapper(io.BytesIO(), encoding='cp1252', write_through=True) as output:
                with contextlib.redirect_stdout(output):
                    exit_code = run_groups(groups, [sys.executable, '-c', CHILD], root, root, {}, {}, None)
                console = output.buffer.getvalue().decode('cp1252')
            self.assertEqual(exit_code, 1)
            self.assertIn(r'\u6b66\u5c06\u724c', console)
            saved = read_latest(root)
            self.assertEqual(saved['localized']['status'], 'failed')
            self.assertIn('武将牌校验失败', saved['localized']['issues'][0])
            self.assertIn('武将牌校验失败', Path(saved['localized']['log']).read_text(encoding='utf-8'))
            self.assertEqual(saved['normal']['status'], 'passed')
            self.assertEqual(select_groups(groups, None, True, saved), [groups[0]])

    def test_timeout_and_errors_leave_following_groups_runnable(self):
        groups = [
            {'name': name, 'expected_seconds': 1, 'timeout_seconds': 2, 'suites': ['fixture']}
            for name in ('hung', 'startup', 'failed', 'normal')
        ]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            latest = {'older': {'status': 'failed'}}
            with contextlib.redirect_stdout(io.StringIO()) as output:
                exit_code = run_groups(groups, [sys.executable, '-c', CHILD],
                                       root, root / 'reports', latest, {'revision': 'sample'}, None)
            self.assertEqual(exit_code, 1)
            self.assertEqual(latest['hung']['current_test'], 'TestFixture.testExample')
            self.assertEqual(latest['startup']['status'], 'startup_error')
            self.assertEqual(latest['failed']['status'], 'failed')
            self.assertEqual(latest['normal']['status'], 'passed')
            self.assertIn('FAIL TestFixture.testExample: wrong result', output.getvalue())
            self.assertIn('Retry: python scripts/test.py --group hung --group startup --group failed',
                          output.getvalue())
            saved = read_latest(root / 'reports')
            self.assertEqual(saved, latest)
            self.assertEqual([g['name'] for g in select_groups(groups, None, True, saved)],
                             ['hung', 'startup', 'failed'])
            self.assertTrue(all(Path(saved[g['name']]['log']).is_file() for g in groups))

    def test_selective_retry_updates_only_groups_that_ran(self):
        groups = [
            {'name': name, 'expected_seconds': 1, 'timeout_seconds': 2, 'suites': ['fixture']}
            for name in ('normal', 'hung')
        ]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            latest = {group['name']: {'status': 'timeout', 'revision': 'old'} for group in groups}
            write_json(root / 'latest.json', latest)
            selected = select_groups(groups, ['normal'], False, read_latest(root))
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(run_groups(selected, [sys.executable, '-c', CHILD], root, root,
                                            latest, {'revision': 'new'}, None), 0)
            saved = read_latest(root)
            self.assertEqual(saved['normal']['revision'], 'new')
            self.assertEqual(saved['hung'], {'status': 'timeout', 'revision': 'old'})
            self.assertEqual(select_groups(groups, None, True, saved), [groups[1]])
