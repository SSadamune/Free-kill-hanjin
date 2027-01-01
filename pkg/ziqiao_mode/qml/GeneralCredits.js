// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library
.import "SkillReferenceLinks.js" as Links

function profile(info, guest, packageName, title, hidden, tr) {
  const face = (guest && info.guest) || info.normal;
  return [
    ["扩展包", tr(packageName) + (hidden ? " · " + tr("Hidden General") : "")],
    [tr("Title"), face?.title || title],
    [tr("Designer"), info.designer],
    [tr("Voice Actor"), info.cv],
    [tr("Illustrator"), face?.printedArtist || face?.illustrator],
  ].filter(row => row[1]);
}

function summary(profile) {
  return profile.map(([label, value], index) =>
    (index ? Links.escapeText(label) + "：" : "") + Links.escapeText(value)).join("<br>");
}

function section(label) {
  return '<p style="margin-top:12px;margin-bottom:5px"><b><font color="#814822">'
    + Links.escapeText(label) + '</font></b></p>';
}

function row(label, value) {
  return (label ? '<font color="#655947">' + Links.escapeText(label) + '</font>　' : "")
    + Links.escapeText(value).replace(/\n/g, "<br>");
}

function writers(rows, entries) {
  for (const e of entries ?? []) {
    const scope = e.scope && !["全将", "全部", "全部台词", "武将本体", "旧专栏整组台词"].includes(e.scope)
      && !e.scope.startsWith("翼从·") ? " · " + e.scope : "";
    rows.push(row("台词创作" + scope, e.author));
  }
}

function credits(info, guest) {
  const rows = [];
  if (info.designer) rows.push(row("技能设计师", info.designer));
  for (const e of info.proposals ?? []) rows.push(row(e.label, e.author));
  if (info.cv) rows.push(row("专栏配音", info.cv));
  writers(rows, info.writers);
  let html = rows.length ? section("创作署名") + rows.join("<br>") : "";
  for (const side of ["normal", "guest"]) {
    const face = info[side];
    if (!face) continue;
    const selected = !!guest === (side === "guest");
    const label = (side === "guest" ? "客将" : "普通") + " · " + face.title;
    const details = [];
    if (face.titleAuthor) details.push(row("称号", face.titleAuthor));
    if (face.illustrator) details.push(row("插画", face.illustrator));
    if (info.guest || details.length)
      html += section(label + (info.guest && selected ? "（当前）" : "")) + details.join("<br>");
  }
  return html;
}

function groupTitle(l) {
  switch (l.kind) {
  case "技能": return "〖" + l.owner + "〗";
  case "阵亡": case "升变": case "灭国": case "交换主将彩蛋": return l.kind;
  case "大旗借用技能": return l.banner + " · 〖" + l.owner + "〗";
  case "技能卡": return l.banner + " · 技能卡（旧版）";
  case "大旗": return "大旗 · " + l.owner;
  case "翼从": return "翼从 · " + l.owner;
  default: return l.kind + " · 〖" + l.owner + "〗";
  }
}

function lines(entries) {
  let lastTitle = "", lastCondition = "", html = "";
  for (const l of entries ?? []) {
    const title = groupTitle(l);
    if (title !== lastTitle) {
      html += section(title);
      lastTitle = title;
      lastCondition = "";
    } else {
      html += "<br>";
    }
    let c = l.condition ?? "";
    if (["普通", "常规", "通用", "旧版", "衍生技专属台词", "二觉衍生技专属台词"].includes(c)) c = "";
    for (const prefix of [l.kind, "衍生技能", l.owner]) {
      if (c.startsWith(prefix + "·")) c = c.slice(prefix.length + 1);
    }
    if (c === l.owner) c = "";
    if (c.startsWith("升变-")) c = c.slice(3);
    if (l.version && l.kind !== "技能卡") c += "（旧版条件）";
    html += row(c && c !== lastCondition ? "〔" + c + "〕" : "", l.text);
    lastCondition = c;
  }
  return html;
}

function transcript(detail, guest, dark) {
  let html = lines(detail.lines);
  for (const wing of detail.retinues ?? []) {
    html += lines(wing.lines);
    const rows = [];
    writers(rows, wing.writers);
    if (rows.length) html += "<br>" + rows.join("<br>");
  }
  if (!html) html = '<p><font color="#696969">专栏未收录文字台词</font></p>';
  html += credits(detail.credits, guest);
  return dark ? html.replace(/color="#814822"/g, 'color="#ffd39a"')
    .replace(/color="#655947"/g, 'color="#e1d5c1"')
    .replace(/color="#696969"/g, 'color="#c5c5cf"') : html;
}
