"""Prepare a local distribution commit by default. Only a stable tag can publish."""
import argparse
import io
import json
import os
import re
import shutil
import subprocess
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from zipfile import ZipFile

from verify_release import PACKAGE, PREVIEW, ROOT, STABLE, digest, read_payload, require, verify

SOURCE = 'SSadamune/Free-kill-hanjin'
DEST = f'SSadamune/{PACKAGE}'
REMOTE = f'https://github.com/{DEST}.git'
BOT = ['-c', 'user.name=Hanjin Release', '-c', 'user.email=41898282+github-actions[bot]@users.noreply.github.com']


def git(cwd, *args, binary=False):
    raw = subprocess.check_output(['git', '-c', 'core.autocrlf=false', *args], cwd=cwd)
    return raw if binary else raw.decode('utf-8').strip()


def check_source(tag):
    require(STABLE.fullmatch(tag), 'Only vX.Y.Z can publish')
    env = os.environ
    require(env.get('GITHUB_REPOSITORY') == SOURCE and env.get('GITHUB_EVENT_NAME') == 'push'
            and env.get('GITHUB_REF') == 'refs/tags/' + tag and env.get('HANJIN_PUBLISH_ENABLED') == 'true',
            'Publishing is disabled or the trigger does not match')
    ref = 'refs/tags/' + tag
    sha = git(ROOT, 'rev-parse', 'HEAD')
    require(git(ROOT, 'cat-file', '-t', ref) == 'tag', 'Use an annotated release tag')
    require(git(ROOT, 'rev-parse', ref + '^{commit}') == sha == env['GITHUB_SHA'], 'Tag mismatch')
    git(ROOT, 'merge-base', '--is-ancestor', sha, 'refs/remotes/origin/main')
    notes = git(ROOT, 'for-each-ref', '--format=%(contents)', ref)
    require(re.match(r'^(feat|fix): \S', notes), 'Use feat: or fix: followed by a player-facing summary')
    require(re.search(r'^Validation: \S.+', notes, re.M), 'Record validation evidence in the tag')
    return notes


def prepare(repo, remote, tag, sha, notes, archive, preview=False):
    """Build from an empty index. Never copy or delete a working checkout of master."""
    require(STABLE.fullmatch(tag) and re.fullmatch('[0-9a-f]{40}', sha), 'Invalid release identity')
    files = read_payload(archive)
    title, summary = notes.splitlines()[0].split(': ', 1)
    require(title in ('feat', 'fix') and summary.strip(), 'Missing update summary')
    message = f'{title}: {tag} {summary}\n\nSource: {SOURCE}@{sha}\nZIP-SHA256: {digest(archive)}'
    git(repo, 'init', '-q', '-b', 'master')
    git(repo, 'remote', 'add', 'origin', str(remote))
    git(repo, 'fetch', '-q', '--tags', 'origin', 'refs/heads/master:refs/remotes/origin/master')
    parent = git(repo, 'rev-parse', 'refs/remotes/origin/master')
    top = set(git(repo, 'ls-tree', '--name-only', parent).splitlines())
    require(top <= {'README.md', 'LICENSE', 'init.lua', 'pkg', 'image', 'audio'}, 'Unknown distribution files')
    files['README.md'] = (ROOT / 'docs/development/distribution-readme.md').read_bytes()
    if 'LICENSE' in top:
        files['LICENSE'] = git(repo, 'show', parent + ':LICENSE', binary=True)
    for name, data in files.items():
        path = repo / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    git(repo, 'add', '--force', '--', '.')
    tree = git(repo, 'write-tree')
    tags = [] if preview else git(repo, 'tag', '--list', 'v*').splitlines()
    if tag in tags:
        commit = git(repo, 'rev-parse', f'refs/tags/{tag}^{{commit}}')
        require(commit == parent and git(repo, 'rev-parse', commit + '^{tree}') == tree
                and git(repo, 'log', '-1', '--format=%B', commit) == message,
                'Refusing to overwrite an existing version or replay a stale release')
        return commit, False
    version = tuple(map(int, tag[1:].split('.')))
    for old in tags:
        if STABLE.fullmatch(old):
            require(tuple(map(int, old[1:].split('.'))) < version, 'Version must increase')
    commit = git(repo, *BOT, 'commit-tree', tree, '-p', parent, '-m', message)
    with ZipFile(io.BytesIO(git(repo, 'archive', '--format=zip', commit, binary=True))) as exported:
        names = {n for n in exported.namelist() if not n.endswith('/')}
        require(names == files.keys() and all(exported.read(n) == files[n] for n in names),
                'Git snapshot and ZIP do not match')
    return commit, True


def push(repo, commit, tag):
    git(repo, '-c', 'credential.helper=', '-c', 'credential.helper=!gh auth git-credential',
        'push', '--atomic', 'origin', f'{commit}:refs/heads/master', f'{commit}:refs/tags/{tag}')


def gh(*args):
    return subprocess.check_output(['gh', *args], text=True, encoding='utf-8').strip()


def lookup(tag):
    pages = json.loads(gh('api', '--paginate', '--slurp', f'repos/{DEST}/releases?per_page=100'))
    matches = [r for page in pages for r in page if r['tag_name'] == tag]
    require(len(matches) <= 1, 'Ambiguous GitHub release')
    return matches[0] if matches else None


def checked_assets(release, tag, notes, release_id=None):
    require(release and release.get('id') and (release_id is None or release['id'] == release_id)
            and release['name'] == tag and not release['prerelease']
            and (release['body'] or '').replace('\r\n', '\n').strip() == notes.strip(),
            'Release metadata conflict')
    return {a['name']: a.get('digest') for a in release['assets']}


def publish_assets(tag, notes, assets):
    expected = {p.name: 'sha256:' + digest(p) for p in assets}
    release = lookup(tag)
    if not release:
        gh('release', 'create', tag, '--repo', DEST, '--verify-tag', '--draft',
           '--title', tag, '--notes', notes)
        release = lookup(tag)
    present = checked_assets(release, tag, notes)
    release_id = release['id']
    require(present.items() <= expected.items(), 'Refusing to replace assets')
    missing = [str(p) for p in assets if p.name not in present]
    if missing:
        require(release['draft'], 'Incomplete public release')
        gh('release', 'upload', tag, *missing, '--repo', DEST)
        release = lookup(tag)
        present = checked_assets(release, tag, notes, release_id)
    require(present == expected, 'Upload verification failed')
    if release['draft']:
        # A deleted draft can be replaced under the same tag. Publish only the ID we verified.
        gh('api', '--method', 'PATCH', f'repos/{DEST}/releases/{release_id}', '-F', 'draft=false')
        live = lookup(tag)
        require(checked_assets(live, tag, notes, release_id) == expected, 'Published assets differ')
        require(not live['draft'], 'Release still in draft')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--publish', action='store_true')
    parser.add_argument('--check-source', action='store_true')
    args = parser.parse_args()
    tag = os.environ['GITHUB_REF_NAME'] if args.publish or args.check_source else 'v0.0.0'
    notes = check_source(tag) if args.publish or args.check_source else 'feat: 本地发行预演'
    if args.check_source:
        return
    lock = verify(PREVIEW)
    sha = git(ROOT, 'rev-parse', 'HEAD')
    with tempfile.TemporaryDirectory() as directory:
        repo = Path(directory)
        commit, new = prepare(repo, REMOTE, tag, sha, notes, PREVIEW, preview=not args.publish)
        print(f'{tag} source={sha} distribution={commit} new={new}')
        if not args.publish:
            print('Dry run only. No remote changes.')
            return

        zip_file = PREVIEW.with_name(f'{PACKAGE}-{tag}.zip')
        shutil.copyfile(PREVIEW, zip_file)
        checksum = zip_file.with_suffix('.zip.sha256')
        checksum.write_text(f'{digest(zip_file)}  {zip_file.name}\n', encoding='ascii')
        manifest = PREVIEW.with_name('release-manifest.json')
        timestamp = int(git(repo, 'log', '-1', '--format=%ct', commit))
        metadata = dict(version=tag, source_repository=SOURCE, source_commit=sha,
                        distribution_repository=DEST, distribution_commit=commit,
                        built_at=datetime.fromtimestamp(timestamp, timezone.utc).isoformat(),
                        sha256=digest(zip_file), dependencies=lock)
        manifest.write_text(json.dumps(metadata, indent=2) + '\n', encoding='utf-8')
        if new:
            require(not lookup(tag), 'Release already exists without matching Git history')
            push(repo, commit, tag)
        body = f'{notes}\n\n开发仓提交 {sha}\n\n服务器同步请使用发行仓提交 {commit}。'
        publish_assets(tag, body, [zip_file, checksum, manifest])


if __name__ == '__main__':
    main()
