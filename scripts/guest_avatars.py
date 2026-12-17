"""Prepare profile photos from guest illustrations, keeping the original JPEG bytes."""
from pathlib import Path
import re
import shutil

GENERALS = Path(__file__).resolve().parents[1] / 'image/generals'


def guest_avatars():
    """Both the current qiao_heg__ and older qiao__ art use the same profile namespace."""
    avatars = {}
    seen = {}
    for source in sorted((GENERALS / 'guest').glob('*.jpg')):
        match = re.fullmatch(r'qiao(?:_heg)?__([a-zA-Z0-9_]+)', source.stem)
        if not match:
            raise ValueError(f'Unknown guest illustration ID: {source.name}')
        name = 'qiao_guest__' + match[1]
        if len(name) > 64:
            raise ValueError(f'Avatar ID too long for UserInfo: {source.name}')
        if name.lower() in seen:
            raise ValueError(f'Duplicate guest avatar: {seen[name.lower()]}, {source.name}')
        seen[name.lower()] = source.name
        avatars[GENERALS / (name + '.jpg')] = source
    return avatars


if __name__ == '__main__':
    avatars = guest_avatars()
    for target, source in avatars.items():
        if not target.exists() or target.read_bytes() != source.read_bytes():
            shutil.copyfile(source, target)
            print(f'Updated {target.name}')
    print(f'{len(avatars)} guest avatars')
