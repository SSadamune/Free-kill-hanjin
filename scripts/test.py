"""Run FreeKill's native LuaUnit tests with the bundled game runtime."""
import argparse
from pathlib import Path
import re
import subprocess
import sys
from runtime_lock import RuntimeLockError, runtime_lock
from setup_dependencies import verify
from test_groups import read_groups, read_latest, run_groups, select_groups

ROOT = Path(__file__).resolve().parent.parent
RUNTIME = ROOT / '.dev/runtime/FreeKill-release'
FULL_SUITE = ROOT / 'tests/all.lua'
ROBOT_SUITE = ROOT / 'tests/robot_ai.lua'
ROBOT_TIMEOUT = 480
RESULTS = ROOT / '.dev/test-results'


def prepare_runtime():
    try:
        verify()
    except (OSError, RuntimeError, subprocess.CalledProcessError) as error:
        print(f'FAIL: {error}', file=sys.stderr)
        return 1
    sync = subprocess.run([
        'powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', str(ROOT / 'scripts/dev.ps1'), '-Action', 'sync',
    ], cwd=ROOT)
    return sync.returncode


def run_targeted(args, exe, suite):
    if args.skills is not None:
        command = [str(exe), '--testskills', args.skills]
    else:
        command = [str(exe), '--testfile', suite.as_posix()]
    try:
        result = subprocess.run(command, cwd=RUNTIME, capture_output=True, timeout=args.timeout)
    except subprocess.TimeoutExpired as error:
        partial = (error.stdout or b'') + (error.stderr or b'')
        if partial:
            print(partial.decode('utf-8', errors='replace'), end='')
        print(f'FAIL: tests exceeded {args.timeout}s', file=sys.stderr)
        return 1
    output = (result.stdout + result.stderr).decode('utf-8', errors='replace')
    # Preserve diagnostics even when the Windows console banner uses another encoding.
    for line in output.splitlines():
        if line:
            print(line)
    if result.returncode:
        print(f'FAIL: FreeKill exited with code {result.returncode}', file=sys.stderr)
        return 1
    if re.search(r'Main\[(?:C|F)\]', output) or 'stack traceback:' in output:
        print('FAIL: runtime reported a critical Lua/load error', file=sys.stderr)
        return 1
    if not re.search(r'Ran [1-9]\d* tests? .*\b0 failures\b', output):
        print('FAIL: no successful non-empty LuaUnit summary found', file=sys.stderr)
        return 1
    return 0


def run_locked(args, exe, suite, groups):
    if groups is None:
        preparation = prepare_runtime()
        return preparation or run_targeted(args, exe, suite)

    latest = read_latest(RESULTS)
    if args.rerun_failed and not latest:
        raise ValueError(f'no previous group results in {RESULTS / "latest.json"}')
    selected = select_groups(groups, args.group, args.rerun_failed, latest)
    if args.rerun_failed and not selected:
        print('No recorded groups to retry.')
        return 0
    preparation = prepare_runtime()
    if preparation:
        return preparation
    revision = {
        'revision': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
        'dirty': bool(subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT)),
    }
    return run_groups(selected, [str(exe), '--testfile', suite.as_posix()], RUNTIME,
                      RESULTS, latest, revision, args.timeout)


def positive_seconds(value):
    seconds = int(value)
    if seconds <= 0:
        raise argparse.ArgumentTypeError('expected a positive timeout in seconds')
    return seconds


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    suite_options = parser.add_mutually_exclusive_group()
    suite_options.add_argument('--skills', help='Comma-separated skill names (native addTest cases)')
    suite_options.add_argument('--file', type=Path, help='External LuaUnit suite; defaults to tests/all.lua')
    group_options = parser.add_mutually_exclusive_group()
    group_options.add_argument('--group', action='append', help='Run a named test group (repeatable)')
    group_options.add_argument('--rerun-failed', action='store_true', help='Retry groups with unresolved failures')
    group_options.add_argument('--list-groups', action='store_true', help='Show group names, suite counts and time budgets')
    parser.add_argument(
        '--timeout', type=positive_seconds,
        help=f'Timeout in seconds per group or targeted run (default: {ROBOT_TIMEOUT} for tests/robot_ai.lua, '
             '60 for other targeted runs)',
    )
    args = parser.parse_args()
    suite = None if args.skills is not None else (args.file or FULL_SUITE).resolve()
    if suite is not None and not suite.is_file():
        parser.error(f'Missing suite: {suite}')
    full = suite == FULL_SUITE.resolve()
    if not full and (args.group or args.rerun_failed or args.list_groups):
        parser.error('group options require the default full suite')
    try:
        groups = read_groups(suite) if full else None
        if args.list_groups:
            for group in groups:
                print(f'{group["name"]}: {len(group["suites"])} suites, '
                      f'expected {group["expected_seconds"]}s, timeout {group["timeout_seconds"]}s')
            return 0
        if args.group:
            unknown = set(args.group) - {group['name'] for group in groups}
            if unknown:
                parser.error(f'Unknown group: {", ".join(sorted(unknown))}. See --list-groups.')
        exe = RUNTIME / 'FreeKill.exe'
        if not exe.is_file():
            parser.error(f'Missing runtime: {exe}')
        if not full and args.timeout is None:
            args.timeout = ROBOT_TIMEOUT if suite == ROBOT_SUITE else 60
        with runtime_lock(RUNTIME):
            return run_locked(args, exe, suite, groups)
    except (OSError, RuntimeLockError, ValueError, subprocess.CalledProcessError) as error:
        print(f'FAIL: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
