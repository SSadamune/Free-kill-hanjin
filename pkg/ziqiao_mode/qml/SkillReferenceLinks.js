// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

const closingQuote = { "【": "】", "〖": "〗", "“": "”", "「": "」", "『": "』", "《": "》" };
const skillContext = /(?:发动|习得|失效的|技能[为是]?)$/;
const possessionContext = /(?:拥有|获得|失去)$/;
const markContext = /(?:[枚个]|消耗|补充|移去|弃去|获得|持有)$/;
const cardContext = /(?:张|使用|打出|当作|响应|转化为|牌名[为是]?)$/;

function escapeText(text) {
  return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

// Name translations may color a prefix such as 君. Preserve that formatting
// while escaping the name itself and any unrecognized markup.
function nameText(text) {
  return escapeText(text).replace(
    /&lt;font\s+color\s*=\s*(["'])(#[\da-f]{6}|[a-z]+)\1\s*&gt;(.*?)&lt;\/font\s*&gt;/gi,
    '<font color="$2">$3</font>'
  );
}

function createCatalog(raw) {
  const names = new Map();
  const skills = new Map();
  for (const entry of [...raw.skills, ...(raw.generals ?? [])]) {
    skills.set(entry.id, entry);
    for (const name of [entry.title, ...(entry.aliases ?? [])]) {
      if (!names.has(name)) names.set(name, []);
      names.get(name).push(entry);
    }
  }
  for (const [alias, original] of Object.entries(raw.skillAliases ?? {})) {
    if (skills.has(original)) skills.set(alias, skills.get(original));
  }
  const variants = raw.variants ?? {};
  const words = Array.from(new Set([...names.keys(), ...Object.keys(raw.cards), ...Object.keys(variants)]));
  words.sort((a, b) => b.length - a.length);
  const pattern = words.map(word => word.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|");
  return { names, skills, cards: raw.cards, variants, omissions: raw.omissions ?? {},
    pattern: pattern ? new RegExp(pattern, "g") : null };
}

function target(catalog, name, source, before, after) {
  const opener = before.slice(-1);
  const quoted = !!closingQuote[opener] && closingQuote[opener] === after[0];
  const left = quoted ? before.slice(0, -1) : before;
  const right = quoted ? after.slice(1) : after;
  const isSkill = /^技能/.test(right) || skillContext.test(left);
  const isCard = cardContext.test(left) || /^牌(?:名|面)/.test(right);
  const entries = catalog.names.get(name) ?? [];
  const card = Object.prototype.hasOwnProperty.call(catalog.cards, name) || !!catalog.variants[name];

  if (card && (isCard || (quoted && opener === "【" && !isSkill))) return "ziqiao-card";

  const matched = entries.filter(entry => (
    quoted || entry.bare || isSkill || possessionContext.test(left)
    || (entry.term && (markContext.test(left) || /^标记/.test(right)))
  ));
  const exact = matched.filter(entry => entry.title === name);
  const candidates = exact.length > 0 ? exact : matched;
  if (candidates.length > 0) {
    const pages = candidates.filter(entry => entry.page);
    const tips = candidates.filter(entry => !entry.page);
    if (pages.length > 0 && (!isSkill || tips.length === 0)) {
      if (pages.some(entry => entry.id === source)) return null;
      return "ziqiao-page";
    }
    if (tips.some(entry => entry.id === source)) return null;
    return "ziqiao-tip";
  }
  if (card && quoted && entries.length === 0) return "ziqiao-card";
  return null;
}

function renderLinks(catalog, description, source, theme) {
  if (!catalog.pattern) return description;
  // Process visible text only. Existing Qt rich text and anchors retain their
  // formatting, including descriptions that already support native links.
  const tags = /(<\/?(?:a|b|br|em|font|i|img|li|ol|p|span|strong|style|sub|sup|u|ul)\b[^>]*>)/ig;
  let protectedText = false;
  return description.split(tags).map((part, index) => {
    if (index % 2) {
      if (/^<\/?(?:a|style)\b/i.test(part)) protectedText = part[1] !== "/";
      return part;
    }
    if (protectedText) return part;
    // 牌面用尖括号标出条件，例如 <孤军>。在插入链接之前保留这两个字面符号。
    part = part.replace(/<([\u3400-\u9fff]+)>/g, "&lt;$1&gt;");
    return part.replace(catalog.pattern, (name, offset) => {
      const before = part.slice(0, offset);
      const kind = target(catalog, name, source, before, part.slice(offset + name.length));
      if (!kind) return name;
      let targetName = name;
      if (kind === "ziqiao-card") {
        const qualifier = before.match(/(应变|合纵)[【〖]?$/)?.[1];
        const variant = (qualifier ? name + "·" + qualifier : name).replace(/·合$/, "·合纵");
        if (catalog.variants[variant]) targetName = variant;
      }
      const href = kind + ":" + encodeURIComponent(targetName) + ":" + encodeURIComponent(source);
      const color = kind === "ziqiao-page" ? theme.page : theme.tip;
      return '<a href="' + href + '" style="color:' + color + ';">' + escapeText(name) + "</a>";
    }).replace(/\r?\n/g, "<br/>");
  }).join("");
}

function render(catalog, description, source, theme) {
  // A read-only preview has no link targets. Keep the full card text.
  if (!catalog) return description.replace(/<([\u3400-\u9fff]+)>/g, "&lt;$1&gt;").replace(/\r?\n/g, "<br/>");
  source = catalog.skills.get(source)?.id ?? source;
  const omission = catalog.omissions[source];
  const target = omission && catalog.skills.get(omission.target);
  if (target && lookup(catalog, target.title, source, false).some(entry => entry.id === target.id)) {
    const shortened = omission.fragments.reduce((text, fragment) => text.replace(fragment, ""), description);
    const rendered = renderLinks(catalog, shortened, source, theme);
    const href = "ziqiao-tip:" + encodeURIComponent(target.title) + ":" + encodeURIComponent(source);
    if (rendered.includes('href="' + href + '"')) return rendered;
  }
  return renderLinks(catalog, description, source, theme);
}

function lookup(catalog, name, source, page) {
  const sourceSkill = catalog.skills.get(source);
  const sourceId = sourceSkill?.id ?? source;
  const eligible = (catalog.names.get(name) ?? []).filter(entry => entry.id !== sourceId && !!entry.page === page);
  const exact = eligible.filter(entry => entry.title === name);
  const candidates = exact.length > 0 ? exact : eligible;
  const related = Array.from(sourceSkill?.related ?? [], id => catalog.skills.get(id)?.id ?? id);
  const linked = candidates.filter(entry => related.includes(entry.id));
  const results = linked.length > 0 ? linked : candidates;
  return results.filter((entry, index) => (
    !entry.description || results.findIndex(other => other.description === entry.description) === index
  ));
}

function entriesText(catalog, theme, entries) {
  return entries.map(entry => {
    const title = entry.variant && entries.length > 1 ? entry.variant + " " + entry.title : entry.title;
    const heading = title ? "<b>" + nameText(title) + "</b><br/>" : "";
    return heading + render(catalog, entry.description, entry.id, theme);
  }).join("<br/><br/>");
}

// 房间菜单和录像页都通过原生弹窗里的 Loader 切换图鉴。
function findOverviewLoader(page, popupType, loaderType) {
  for (const popup of page?.data ?? []) {
    if (!(popup instanceof popupType)) continue;
    const loader = findChild(popup.contentItem, child => child instanceof loaderType && "overviewType" in child);
    if (loader) return loader;
  }
  return null;
}

function findChild(item, predicate) {
  for (const child of item?.children ?? []) {
    if (predicate(child)) return child;
    const match = findChild(child, predicate);
    if (match) return match;
  }
  return null;
}

function commanderRows(catalog, theme, sources) {
  const abilities = [], retinues = new Map(), limitedAbilities = [], limitedRetinues = [];
  function link(href, text, color) {
    return '<a href="' + escapeText(href) + '" style="color:' + color + ';">' + nameText(text) + '</a>';
  }
  for (const source of sources) {
    const general = catalog.skills.get(source.key);
    const spec = general?.commander;
    if (!spec) continue;
    const muted = source.active === false;
    const card = catalog.variants[spec.label] ? spec.label : spec.card;
    abilities.push(link(general.id, general.title, muted ? "grey" : theme.page) + "-"
      + link("ziqiao-card:" + encodeURIComponent(card), spec.label, muted ? "grey" : theme.tip));
    if (spec.limited) limitedAbilities.push(general.title);
    for (const id of Array.from(source.retinues ?? [])) {
      const troop = catalog.skills.get(id);
      if (!troop || retinues.has(id)) continue;
      retinues.set(id, link(id, troop.title, theme.page));
      if (troop.limitedRetinue) limitedRetinues.push(troop.title);
    }
  }
  function heading(title, term, limited) {
    return link("ziqiao-rule:" + encodeURIComponent(term) + ":" + encodeURIComponent(limited.join("、")), title, theme.tip);
  }
  return heading("统领", "统领能力", limitedAbilities) + "：" + (abilities.join("；") || "无") + "<br/>"
    + heading("翼从", "翼从", limitedRetinues) + "：" + (Array.from(retinues.values()).join("；") || "无");
}

function commanderRule(catalog, href) {
  if (!href.startsWith("ziqiao-rule:")) return null;
  const [, term, limited] = href.split(":").map(decodeURIComponent);
  const entry = catalog.skills.get(term);
  if (!entry) return null;
  let description = entry.description;
  if (term === "统领能力") description += "灰色的统领当前不提供这项能力。";
  if (limited) description += (term === "统领能力" ? "本页限一统领：" : "本页偏将：") + limited + "。";
  return { id: entry.id, title: entry.title, description };
}

function playerText(catalog, theme, visibleSkills, tr, describe, commanders = []) {
  const names = new Set(visibleSkills.map(skill => skill.orig_name));
  const rows = [];
  const commander = commanders.length || names.has("ziqiao_commander_ability") ? commanderRows(catalog, theme, commanders) : "";
  for (const skill of visibleSkills) {
    if (skill.orig_name === "ziqiao_commander_ability" && commander) {
      rows.push(commander);
      continue;
    }
    const body = render(catalog, skill.description, skill.orig_name, theme);
    if (skill.preview_position) {
      const position = skill.preview_position === "main" ? "主将位" : "副将位";
      const source = nameText(tr(skill.preview_general));
      rows.push('<font color="#B1BFCF"><b>' + nameText(skill.name) + "</b>（" + source + " · "
        + position + "预览）" + body + "</font>");
      continue;
    }
    const invalid = skill.name.endsWith(tr("skill_invalidity"));
    const color = invalid ? "grey" : "#9FD49C";
    const heading = '<font color="' + color + '" size="5"><b>' + nameText(skill.name) + "</b></font> ";
    rows.push(heading + (invalid ? '<font color="grey">' + body + "</font>" : body));
    for (const related of Array.from(skill.related_skills ?? [])) {
      if (names.has(related)) continue;
      rows.push('<font color="pink"><b>' + nameText(tr(related)) + "</b> "
        + render(catalog, describe(related), related, theme) + "</font>");
    }
  }
  if (commander && !names.has("ziqiao_commander_ability")) rows.push(commander);
  return rows.join("<br/>");
}

function generalText(catalog, theme, groups, tr, showSummary) {
  const rows = [];
  for (const { name, detail, title, factions } of groups) {
    if (showSummary) {
      const hegemony = name.startsWith("hs__") || name.startsWith("ld__") || name.includes("heg__");
      let hp = detail.hp + "/" + detail.maxHp;
      if (detail.hp === detail.maxHp) {
        hp = detail.hp;
        if (hegemony) {
          hp = detail.mainMaxHp || detail.deputyMaxHp
            ? (detail.hp + detail.mainMaxHp) / 2 + "/" + (detail.hp + detail.deputyMaxHp) / 2
            : detail.hp / 2;
        }
      }
      const kingdoms = (factions ?? [detail.kingdom]).map(tr).join("／");
      const heading = nameText([kingdoms, title ?? tr(name), hp].filter(part => part !== "").join(" "));
      rows.push(catalog ? heading : "<b>" + heading + "</b>");
    }
    if (detail.headnote) rows.push('<font color="lightslategrey">' + tr(detail.headnote) + "</font>");
    const general = catalog?.skills.get(name);
    const lord = general?.lord && catalog.skills.get(general.lord);
    if (lord) {
      rows.push('<a href="' + escapeText(lord.id) + '" style="color:' + theme.page + ';">'
        + nameText(tr("ziqiao_lord_ascension") + " · " + lord.title) + "</a>");
    }
    if (general?.commander) {
      rows.push(commanderRows(catalog, theme, [{ key: name, retinues: general.commander.retinues }]));
    }
    if (detail.companions.length > 0) {
      rows.push('<font color="' + (catalog ? "slategrey" : "#b1bfcf") + '"><b>' + escapeText(tr("Companions")) + "</b> "
        + Array.from(detail.companions, value => nameText(tr(value))).join(" ") + "</font>");
    }
    for (const skill of detail.skill) {
      if (!showSummary && skill.name.startsWith("#")) continue;
      const body = "<b>" + nameText(tr(skill.name)) + "</b> "
        + render(catalog, skill.description, skill.name, theme);
      rows.push(skill.is_related_skill ? '<font color="#BD8BDE">' + body + "</font>" : body);
    }
    if (detail.endnote) rows.push('<font color="lightslategrey">' + tr(detail.endnote) + "</font>");
    if (showSummary && catalog) rows.push("");
  }
  return rows.join("<br/>");
}

function replaceText(component, viewport, original, properties) {
  if (!viewport || !original) return;
  const replacement = component.createObject(viewport.contentItem, Object.assign({
    viewport,
    width: Qt.binding(() => original.width),
    x: original.x,
    textColor: original.color,
  }, properties));
  if (!replacement) return;
  original.visible = false;
  viewport.contentHeight = Qt.binding(() => replacement.height);
}
