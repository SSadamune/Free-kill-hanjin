"""从核过的汉晋专栏 JSON 生成正式图鉴资料，不改武将定义和技能。"""
import argparse
import hashlib
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets/bilibili articles/generals/武将资料-完整版.json'
DATA = ROOT / 'pkg/ziqiao_mode/data'
KINDS = {'技能', '旧版技能', '衍生技', '大旗', '技能卡', '大旗借用技能',
         '翼从', '升变', '灭国', '交换主将彩蛋', '阵亡'}


def check(ok, message):
    if not ok:
        raise ValueError(message)


def lua(value, indent=0):
    """数据只含字符串、字符串数组和表。引号与反斜线按 Lua 字面量转义。"""
    if isinstance(value, str):
        check(not re.search(r'[\x00-\x08\x0b\x0c\x0e-\x1f]', value), repr(value))
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, list):
        fields = [lua(v, indent + 1) for v in value]
    else:
        fields = []
        for k, v in value.items():
            if indent and not v:
                continue
            key = k if re.fullmatch('[A-Za-z][A-Za-z0-9_]*', k) else '[' + lua(k) + ']'
            fields.append(f'{key} = {lua(v, indent + 1)}')
    if not fields:
        return '{}'
    if indent >= 2:
        return '{ ' + ', '.join(fields) + ' }'
    space = '  ' * indent
    return '{\n' + ''.join(f'{space}  {f},\n' for f in fields) + space + '}'


def credit(g, part):
    return g['credits'][part]['entries']


def design_author(author):
    name = author.removesuffix('[三国杀设计吧]').removesuffix('(三国杀设计吧)')
    return '拉拉' if name == '拉普拉斯' else name


def skill_designer(g):
    # 参考版本、参考修改案和直接署名的含义不同，按逐将确认结果处理。
    special = {
        'QUN081': '乔剪', 'SHU054': '司天&翊策改', 'WEI058': '司天',
        'AM(WU122)': '乔剪改', 'AM(QUN&WEI&WU035)': '乔剪改',
        'WU018': '西凉', 'SHU027': '西凉', 'QUN234': '西凉',
    }
    if g['design_id'] in special:
        return special[g['design_id']]

    names = []
    for e in credit(g, 'skill_prototype') or credit(g, 'general_design'):
        name = design_author(e['author']).replace('、', '&')
        if e['role'] in ('修改原案', '修改案', '修改或调整'):
            name += '改'
        names.append(name)
    if names:
        return '&'.join(names)
    for e in g['credits']['other_credits']:
        if e['role'].startswith(('技能启发', '设定启发', '设计思路启发')):
            return '紫乔&' + e['author'].replace('、', '&')
    return '乔剪'


def performers(g):
    result = []
    for entry in credit(g, 'voice_actor'):
        note = entry.get('note', '')
        label = next((text for word, text in [('联合', '联合配音'), ('部分', '部分台词'),
                                               ('交换主将', '交换主将彩蛋')] if word in note), '')
        result.append(entry['author'] + (f'（{label}）' if label else ''))
    return '、'.join(result)


def face(g, side):
    card = g[side]
    if not card['applicable']:
        return None
    gid = g['program_id']
    image_id = gid if side == 'normal' else 'ziqiao_guest__' + gid.removeprefix('ziqiao_heg__')
    path = f'image/generals/{image_id}.jpg'
    # 归档时客将图仍在 guest/。旧路径只用于核对来源，始终检查当前发布图的哈希。
    allowed = {path}
    if side == 'guest':
        allowed.add(f'image/generals/guest/{gid}.jpg')
    check(card['local_image_path'].replace('\\', '/') in allowed and card['match_status'] == '同图', path)
    check(hashlib.sha256((ROOT / path).read_bytes()).hexdigest() == card['local_image_sha256'],
          f'插画已变，请复审后再导入 {path}')
    artist = card['local_illustrator']
    check(bool(artist) == card['local_illustrator_applicable'] and artist not in ('XXX', '佚名'), path)
    title = card.get('preferred_title') or card['title_opus']
    check(title, f'缺少称号 {path}')
    author = card.get('title_author')
    for e in credit(g, 'title_author'):
        if e['scope'].startswith('未细分'):
            author = e['author'] + '（未分版本）'
    # 图鉴左栏只放卡底署名。完整插画说明（含加笔、构图等）保留在可滚动的资料里。
    printed = card['illustrator_card']
    short = printed if artist and printed and artist.startswith(printed + '（') else None
    return dict(title=title, titleAuthor=author, illustrator=artist, printedArtist=short)


def design_label(e):
    role, scope = e['role'], e['scope']
    if scope == '原案' or scope == '通用':
        return role
    if scope in ('整体/原案', '全将原案', '整体原案', '本体原案'):
        return '原案'
    if '原案' in scope or '修改' in scope or '调整' in scope or '原设' in scope:
        return scope
    if scope == '技能':
        return role
    return ('〖' + scope + '〗' if '（' not in scope else scope) + role


def voice_line(line, skill=None):
    kind = line['voice_kind']
    check(kind in KINDS and line['text'].strip(), line['line_id'])
    # 所属武将由外层 ID 确定。借用技、衍生技不可使用容器技能的 ID。
    if kind in ('衍生技', '大旗借用技能'):
        skill = line['related_skill_id']
    elif kind != '技能':
        skill = None
    if kind in ('技能', '衍生技', '大旗借用技能'):
        check(skill and skill.startswith('ziqiao__'), line['line_id'])
    return dict(kind=kind, owner=line['voice_owner'], condition=line['condition'],
                text=line['text'], skill=skill, banner=line.get('banner_name'),
                version=line.get('version_relation'), source=line['line_id'])


def new_generals(d):
    """隐世和妙仙分包发布。用原归档中已核对的候选图校验正式编号下的插画。"""
    for entry in d['yinshi_generals']:
        code = entry['design_id'].lower()
        folder = 'ziqiao_yinshi' if code.startswith('ys') else 'ziqiao_miaoxian'
        if not (ROOT / 'pkg' / folder / 'init.lua').exists():
            continue
        check(entry['is_yinshi'] and not entry['program_id'], code)
        gid = 'ziqiao_heg__' + code
        skills = [dict(skill, skill_id=f'ziqiao__skill_{code}_{i}')
                  for i, skill in enumerate(entry['skills'], 1)]
        g = dict(entry, program_id=gid, skills=skills)
        for side, image in [('normal', gid), ('guest', 'ziqiao_guest__' + code)]:
            card = entry[side]
            if not card['applicable']:
                continue
            candidate = card['unregistered_local_candidate']
            check(candidate['visual_match'] == '同图', image)
            artist = card['illustrator_card']
            if artist in ('XXX', '佚名'):
                artist = None
            g[side] = dict(card, local_image_path=f'image/generals/{image}.jpg',
                           local_image_sha256=candidate['sha256'], match_status='同图',
                           local_illustrator=artist, local_illustrator_applicable=bool(artist))
        yield g


def archive_record(record):
    """仅转换原始专栏归档中的标识与图片文件名，保留来源文字和文件哈希。"""
    for field in ('program_id', 'skill_id', 'related_skill_id'):
        value = record.get(field)
        if isinstance(value, str) and value.startswith('qiao_'):
            record[field] = 'ziqiao_' + value.removeprefix('qiao_')
    path = record.get('local_image_path')
    if isinstance(path, str):
        record['local_image_path'] = path.replace('\\', '/').replace('/qiao_', '/ziqiao_')
    return record


def collect(d):
    credits, voices, wings = {}, {}, {}
    counts = Counter()
    line_ids = set()
    for item in d['extra_items']:
        if item['item_type'] != 'retinue':
            continue
        check(item.get('local_illustrator_applicable') is False and not any(item.get(k) for k in
              ('illustrator_text', 'illustrator_card', 'local_illustrator')), '翼从画师应留空，请使用复审定稿')
        key = Path(item['local_image_path']).stem
        check(key.startswith('ziqiao_heg__retinue_'), key)
        credits[key] = {}
        wings[item['related_design_id'], item['name'].split('（')[0]] = key
    counts['retinues'] = len(credits)
    credits[wings['JIN014', '文虎']]['designer'] = '谦豫'
    original = Counter()
    for g in [*d['main_generals'], *new_generals(d)]:
        gid = g['program_id']
        check(re.fullmatch('ziqiao_heg__[a-z0-9_]+', gid) and gid not in credits, gid)
        normal, guest = face(g, 'normal'), face(g, 'guest')
        check(normal, gid)
        counts['generals'] += 1
        counts['guest'] += int(bool(guest))
        art = sum(1 for v in (normal, guest) if v and v['illustrator'])
        counts['art'] += art
        if not g['is_yinshi']:
            original['generals'] += 1
            original['art'] += art
        info = dict(normal=normal, guest=guest,
                    designer=skill_designer(g),
                    proposals=[dict(label=design_label(e), author=design_author(e['author']))
                               for e in credit(g, 'skill_prototype')],
                    cv=performers(g), writers=[], retinues=[])
        credits[gid] = info
        for e in credit(g, 'taici_author'):
            scope = e.get('scope', '')
            writer = dict(scope=scope, author=e['author'])
            if scope.startswith('翼从·'):
                wing = wings[g['design_id'], scope.split('·')[1]]
                entries = credits[wing].setdefault('writers', [])
                if writer not in entries:
                    entries.append(writer)
            else:
                info['writers'].append(writer)

        lines = [(l, s['skill_id']) for s in g['skills'] for l in s['lines']]
        lines.extend((l, None) for l in g['special_lines'] + g['death_lines'])
        # 同一翼从在不同统领下重复引用。保留来源和归属，翼从本身只建一组。
        by_wing = {}
        for line, skill in lines:
            key = line['line_id']
            check(key not in line_ids and line['related_design_id'] == g['design_id'], key)
            line_ids.add(key)
            entry = voice_line(line, skill)
            if entry['kind'] == '翼从':
                wing = wings[g['design_id'], entry['owner']]
                by_wing.setdefault(wing, []).append(entry)
            else:
                voices.setdefault(gid, []).append(entry)
        for wing, group in by_wing.items():
            info['retinues'].append(wing)
            if wing not in voices:
                voices[wing] = group
            else:
                for first, other in zip(voices[wing], group, strict=True):
                    check(all(first[k] == other[k] for k in other if k != 'source'), wing)
                    first['source'] += '|' + other['source']
    counts['references'] = len(line_ids)
    counts['lines'] = sum(map(len, voices.values()))
    for k, v in [('main_generals', 'generals'), ('labeled_main_cards', 'art')]:
        check(d['metadata']['counts'][k] == original[v], k)
    return credits, voices, counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path, nargs='?', default=SOURCE, help='武将资料-完整版.json')
    parser.add_argument('--check', action='store_true', help='验证来源和生成文件完全一致，不写入')
    args = parser.parse_args()
    # Git for Windows may check out text files with CRLF.
    raw = args.source.read_bytes().replace(b'\r\n', b'\n')
    credits, lines, counts = collect(json.loads(raw, object_hook=archive_record))
    header = ('-- 由 scripts/import_general_metadata.py 从武将资料-完整版.json 生成。\n'
              f'-- SHA-256 {hashlib.sha256(raw).hexdigest()}\n')
    for name, rows in [('general_credits', credits), ('general_voice_lines', lines)]:
        path = DATA / (name + '.lua')
        text = header + 'return ' + lua(dict(sorted(rows.items()))) + '\n'
        if args.check:
            check(path.read_text(encoding='utf-8') == text, f'需重新生成 {path}')
        else:
            DATA.mkdir(parents=True, exist_ok=True)
            path.write_bytes(text.encode('utf-8'))
    print(dict(counts))


if __name__ == '__main__':
    main()
