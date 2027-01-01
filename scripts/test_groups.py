"""Schedule and report independent FreeKill test groups."""
import json
import os
import re
import subprocess
import sys
import time
from contextlib import suppress
from pathlib import Path
from uuid import uuid4

EVENT_PREFIX = b'ZIQIAO_TEST '
FAILURE_STATES = {'failed', 'timeout', 'startup_error'}
CRITICAL = re.compile(rb'Main\[(?:C|F)\]')
PROGRESS_INTERVAL = 5


def read_groups(suite):
    groups = json.loads(suite.with_name('groups.json').read_text(encoding='utf-8'))
    names = set()
    suites = set()
    for group in groups:
        name = group['name']
        if not re.fullmatch(r'[a-z][a-z0-9-]*', name) or name in names:
            raise ValueError(f'invalid or repeated test group: {name}')
        names.add(name)
        if not group['suites'] or not 0 < group['expected_seconds'] <= group['timeout_seconds']:
            raise ValueError(f'invalid suite list or time budget for {name}')
        for member in group['suites']:
            if (not re.fullmatch(r'[a-z0-9_]+', member) or member in suites
                    or not suite.with_name(f'{member}.lua').is_file()):
                raise ValueError(f'invalid, missing or repeated suite: {member}')
            suites.add(member)
    if not groups:
        raise ValueError('no test groups registered')
    return groups


def read_latest(directory):
    try:
        return json.loads((directory / 'latest.json').read_text(encoding='utf-8'))
    except FileNotFoundError:
        return {}


def select_groups(groups, names, rerun_failed, latest):
    if rerun_failed:
        return [group for group in groups
                if latest.get(group['name'], {}).get('status') in FAILURE_STATES]
    if names:
        return [group for group in groups if group['name'] in names]
    return groups


def write_json(path, value):
    temp = path.with_suffix('.tmp')
    temp.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    temp.replace(path)


def print_console(message, *, flush=False):
    # Windows redirects may use a legacy code page. Escape only the characters
    # it cannot display, leaving the original diagnostic in the log and report.
    encoding = sys.stdout.encoding
    if encoding:
        message = message.encode(encoding, errors='backslashreplace').decode(encoding)
    print(message, flush=flush)


class Progress:
    def __init__(self, label):
        self.label = label
        self.total = None
        self.completed = 0
        self.current = None
        self.summary = None
        self.critical = False
        self.issues = []
        self.pending_line = b''

    def issue(self, text):
        self.issues.append(text)
        print_console(f'{self.label} {text}', flush=True)

    def show(self, elapsed):
        total = '?' if self.total is None else self.total
        current = f' - {self.current}' if self.current else ''
        print_console(f'{self.label} {self.completed}/{total} tests, {elapsed:.0f}s{current}', flush=True)

    def line(self, raw):
        if raw.startswith(EVENT_PREFIX):
            try:
                event = json.loads(raw[len(EVENT_PREFIX):].decode('utf-8', errors='replace'))
            except ValueError:
                self.critical = True
                self.issue('invalid native progress event')
                return
            if event['event'] == 'suite':
                self.total = event['count']
            elif event['event'] == 'start':
                self.current = event['name']
            elif event['event'] == 'end':
                self.completed += 1
                if 'failure' in event:
                    self.issue(f'FAIL {self.current}: {event["failure"]}')
                self.current = None
            elif event['event'] == 'summary':
                self.summary = {key: event[key] for key in ('ran', 'passed', 'failed', 'errors', 'skipped')}
            return
        if CRITICAL.search(raw):
            self.critical = True
            self.issue(raw.decode('utf-8', errors='replace').strip())
        if b'stack traceback:' in raw:
            self.critical = True

    def drain(self, stream, limit=None):
        remaining = limit
        while remaining is None or remaining > 0:
            part = stream.readline(65536)
            if not part:
                break
            if remaining is not None:
                remaining -= len(part)
            self.pending_line += part[:65536 - len(self.pending_line)]
            if part.endswith(b'\n'):
                self.line(self.pending_line)
                self.pending_line = b''

    def passed(self):
        summary = self.summary
        return (not self.critical and not self.issues and summary and summary['ran'] > 0
                and summary['failed'] == summary['errors'] == 0
                and summary['ran'] == summary['passed']
                and summary['ran'] + summary['skipped'] == self.completed == self.total)


def run_group(command, runtime, log, group, label, timeout):
    progress = Progress(label)
    started = time.monotonic()
    timed_out = False
    returncode = None
    with log.open('wb') as output, log.open('rb') as reader:
        env = {**os.environ, 'ZIQIAO_TEST_GROUP': group['name'],
               'ZIQIAO_TEST_SUITES': json.dumps(group['suites'])}
        try:
            process = subprocess.Popen(command, cwd=runtime, env=env, stdout=output,
                                       stderr=subprocess.STDOUT)
        except OSError as error:
            progress.issue(f'launch failed: {error}')
        else:
            deadline = started + timeout
            next_report = started + PROGRESS_INTERVAL
            try:
                while process.poll() is None:
                    now = time.monotonic()
                    if now >= deadline:
                        timed_out = True
                        break
                    progress.drain(reader, 1024 * 1024)
                    if now >= next_report:
                        progress.show(now - started)
                        next_report = now + PROGRESS_INTERVAL
                    try:
                        process.wait(timeout=min(0.2, max(0, deadline - time.monotonic())))
                    except subprocess.TimeoutExpired:
                        pass
            finally:
                if process.poll() is None:
                    with suppress(ProcessLookupError):
                        process.kill()
                returncode = process.wait()
            progress.drain(reader)
            if progress.pending_line:
                progress.line(progress.pending_line)

    if timed_out:
        where = f' during {progress.current}' if progress.current else ''
        progress.issue(f'timed out after {timeout}s{where}')
        status = 'timeout'
    elif progress.total is None:
        if returncode is not None:
            progress.issue(f'FreeKill exited before starting LuaUnit (exit {returncode})')
        status = 'startup_error'
    elif returncode or not progress.passed():
        if not progress.issues:
            progress.issue(f'non-successful or incomplete LuaUnit run (exit {returncode})')
        status = 'failed'
    else:
        status = 'passed'
    return {
        'status': status, 'seconds': round(time.monotonic() - started, 3),
        'timeout_seconds': timeout, 'completed': progress.completed, 'total': progress.total,
        'luaunit_summary': progress.summary, 'exit_code': returncode,
        'current_test': progress.current, 'issues': progress.issues,
        'log': str(log),
    }


def run_groups(groups, command, runtime, directory, latest, revision, timeout_override):
    run_dir = directory / (time.strftime('%Y%m%d-%H%M%S') + '-' + uuid4().hex[:8])
    run_dir.mkdir(parents=True)
    results = {}
    for index, group in enumerate(groups, 1):
        name = group['name']
        timeout = timeout_override if timeout_override is not None else group['timeout_seconds']
        label = f'[{index}/{len(groups)} {name}]'
        prior = sum(result['status'] == 'passed' for result in results.values())
        print(f'{label} starting; {index - 1} groups finished ({prior} passed), '
              f'expected {group["expected_seconds"]}s, timeout {timeout}s', flush=True)
        result = run_group(command, runtime, run_dir / f'{name}.log', group, label, timeout)
        result.update(revision)
        results[name] = result
        latest[name] = result
        write_json(directory / 'latest.json', latest)
        write_json(run_dir / 'summary.json', results)
        print(f'{label} {result["status"]}: {result["completed"]}/{result["total"] or "?"} '
              f'tests in {result["seconds"]:.1f}s', flush=True)

    print('\nGroup results')
    for name, result in results.items():
        print(f'  {name}: {result["status"]}, {result["completed"]}/{result["total"] or "?"} '
              f'tests, {result["seconds"]:.1f}s - {Path(result["log"]).name}')
    print_console(f'Report: {run_dir / "summary.json"}')
    failures = [name for name, result in results.items() if result['status'] in FAILURE_STATES]
    if failures:
        options = ' '.join(f'--group {name}' for name in failures)
        print(f'Retry: python scripts/test.py {options}')
    return int(bool(failures))
