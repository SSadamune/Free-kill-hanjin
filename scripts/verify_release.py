"""Validate the exact install tree before exposing it to Git or players."""
import argparse
import json
import re
import subprocess
from pathlib import Path
from zipfile import ZipFile

from build_release import ROOT, RELEASE_ENTRIES, build
from verify_image_assets import check_assets, check_guest_images, check_release, digest

PACKAGE = 'ziqiao_hanjin'
PREVIEW = ROOT / '.dev/release/preview.zip'
NUMBER = r'(?:0|[1-9][0-9]*)'
STABLE = re.compile(rf'v{NUMBER}\.{NUMBER}\.{NUMBER}')
CANDIDATE = re.compile(STABLE.pattern + rf'-(?:beta|rc)\.{NUMBER}')
IMPORT = re.compile(r"""\brequire\s*\(?\s*["']packages[./]ziqiao_hanjin[./]([a-zA-Z0-9_./-]+)["']""")
EXTENSIONS = {'pkg': {'.lua', '.qml', '.js'}, 'image': {'.jpg', '.png', '.svg', '.webp'},
              'audio': {'.mp3', '.ogg', '.wav'}}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def check_path(name):
    parts = name.split('/')
    require(len(parts) >= 2 and parts[0] == PACKAGE, f'Unexpected package root: {name}')
    for item in parts:
        require(item and not item.startswith('.') and not item.endswith((' ', '.'))
                and not re.search(r'[\\:\x00-\x1f*?"<>|]', item), f'Unsafe component: {name}')
    relative = '/'.join(parts[1:])
    require(relative == 'init.lua' or (len(parts) >= 3 and
            Path(relative).suffix in EXTENSIONS.get(parts[1], set())), f'Unexpected file: {name}')
    return relative


def read_payload(path):
    files = {}
    seen = set()
    with ZipFile(path) as z:
        for entry in z.infolist():
            name = check_path(entry.filename)
            require(name.casefold() not in seen, f'Path collision: {name}')
            require((entry.external_attr >> 28) in (0, 8), f'Non-file entry: {name}')
            seen.add(name.casefold())
            files[name] = z.read(entry)
    require('init.lua' in files and 'pkg/ziqiao_mode/init.lua' in files, 'Missing package entry')
    require(b'["ziqiao_hanjin"]' in files['init.lua'], 'Unexpected extension ID')
    for name, content in files.items():
        if not name.endswith('.lua'):
            continue
        text = content.decode('utf-8')
        require(not re.search(r'packages[./](?:qiao|ziqiao-hanjin)[./]', text), f'Old ID in {name}')
        for module in IMPORT.findall(text):
            if module.endswith(('.', '/')):  # dynamic module prefix
                continue
            stem = module.replace('.', '/')
            require(stem + '.lua' in files or stem + '/init.lua' in files,
                    f'Missing module {module} required by {name}')
    return files


def dependencies():
    lock = json.loads((ROOT / 'dependencies.lock.json').read_text(encoding='utf-8'))
    packages = lock['packages']
    require(lock['runtime'] == '0.5.28', 'Review runtime before changing the release baseline')
    require(sorted(p['name'] for p in packages) == ['hegemony', 'utility'], 'Unexpected dependencies')
    for p in packages:
        require(p['url'] == f"https://gitee.com/qsgs-fans/{p['name']}.git" and
                re.fullmatch('[0-9a-f]{40}', p['commit']), 'Invalid dependency lock')
    return {'runtime': lock['runtime'], 'packages': packages}


def verify(path):
    lock = dependencies()
    files = read_payload(path)
    entries = subprocess.check_output(['git', 'ls-tree', '-rz', 'HEAD', '--', *RELEASE_ENTRIES],
                                      cwd=ROOT).decode('utf-8').split('\0')
    tracked = set()
    for entry in filter(None, entries):
        header, name = entry.split('\t', 1)
        require(header.startswith('100644 blob '), f'Unexpected Git mode: {name}')
        if Path(name).name != '.gitkeep':
            tracked.add(name)
    require(files.keys() == tracked, f'ZIP differs from tracked paths: {sorted(tracked ^ files.keys())[:5]}')
    subprocess.run(['git', 'diff', '--quiet', 'HEAD', '--', *RELEASE_ENTRIES, 'dependencies.lock.json'],
                   cwd=ROOT, check=True)
    errors = check_assets() + check_guest_images() + check_release(path)
    require(not errors, '\n'.join(errors))
    print(f'Validated {len(files)} runtime files. SHA-256 {digest(path)}')
    return lock


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--zip', type=Path, help='check an existing build instead of rebuilding')
    parser.add_argument('--candidate', help='build a beta or rc artifact only')
    args = parser.parse_args()
    if args.candidate:
        require(CANDIDATE.fullmatch(args.candidate), 'Expected vX.Y.Z-beta.N or vX.Y.Z-rc.N')
        PREVIEW = PREVIEW.with_name(f'{PACKAGE}-{args.candidate}.zip')
    verify(args.zip or build(PREVIEW))
