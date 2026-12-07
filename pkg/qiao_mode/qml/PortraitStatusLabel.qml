// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk

Item {
  id: tag
  objectName: "qiaoPortraitStatusLabel"
  required property var entry
  required property bool hovered
  required property bool expanded
  required property bool covered
  required property bool interactive
  required property real inset
  signal activated()

  // The portrait slot is narrow: keep at most three Han characters in the
  // title. Four- and five-character titles drop their first two characters;
  // longer ones keep a recognizable suffix. Values (suits, seats and numbers)
  // are never shortened.
  readonly property string fullTitle: String(entry?.title ?? "")
  readonly property string displayTitle: abbreviateTitle(fullTitle)
  readonly property bool titleAbbreviated: displayTitle !== fullTitle
  // Source aggregates already list every origin in the Lua details, so repeating
  // the group title in the tooltip only adds noise.
  readonly property bool sourceAggregate: entry?.id === "slash_count"
    || entry?.id === "reveal_restriction"
  readonly property bool hasTooltip: titleAbbreviated || !!entry?.description || !!entry?.tooltipLines
  readonly property string label: [displayTitle, entry?.value].filter(Boolean).join(" ")
  readonly property string fullLabel: [fullTitle, entry?.value].filter(Boolean).join(" ")
  readonly property string coloredLabel: entry?.valueParts
    ? escapeText(displayTitle) + " " + entry.valueParts.map(part => coloredText(part.text, part.tone, true)).join("")
    : label
  readonly property real foldedWidth: width - 2 * inset
  property real expansion: expanded ? 1 : 0
  Behavior on expansion { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
  z: expanded ? 2 : expansion > 0 ? 1 : 0

  function escapeText(text) {
    return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
  }

  function isHan(text) {
    return /[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]/.test(text)
  }

  function abbreviateTitle(text) {
    const source = String(text ?? "")
    // 中平授予的多个技能各占一枚标签，保留技能名用于区分。
    if (source.endsWith("·中平")) return abbreviateTitle(source.slice(0, -3))
    const chars = Array.from(source)
    const han = []
    for (let i = 0; i < chars.length; ++i) {
      if (isHan(chars[i])) han.push(i)
    }
    if (han.length <= 3) return source

    // Four/five-character names omit their first two characters. Longer names
    // keep the last three Han characters, which keeps equipment and skill
    // suffixes recognizable (青龙偃月刀 → 偃月刀).
    const drop = han.length <= 5 ? 2 : han.length - 3
    const removed = {}
    for (let i = 0; i < drop; ++i) removed[han[i]] = true
    const result = chars.filter((char, index) => !removed[index]).join("")
      .replace(/^[\s·・,，、:：;；\-—]+/, "")
    return result || source
  }

  function descriptionStartsWithTitle(description) {
    if (!fullTitle) return true
    const text = String(description ?? "").replace(/^\s+/, "")
    return text.startsWith(fullTitle)
      || text.startsWith("〖" + fullTitle + "〗")
      || text.startsWith("【" + fullTitle + "】")
  }

  function tooltipText() {
    const description = entry?.description ?? ""
    const lines = entry?.tooltipLines
    if (lines) {
      const base = palette.toolTipBase
      const dark = 0.2126 * base.r + 0.7152 * base.g + 0.0722 * base.b < 0.5
      const hasFullTitle = lines.some(line => String(line?.label ?? "").includes(fullTitle))
      const heading = fullTitle && !sourceAggregate && !hasFullTitle
        ? "<b>" + escapeText(fullTitle) + "：</b><br/>" : ""
      return "<html>" + heading + lines.map(line =>
        escapeText(line.label).replace(/ $/, "&nbsp;") + coloredText(line.value, line.tone, dark)
      ).join("<br/>") + "</html>"
    }
    if (!description) return titleAbbreviated ? fullTitle : ""
    if (sourceAggregate || descriptionStartsWithTitle(description)) return description
    return fullTitle ? fullTitle + "：" + description : description
  }

  function coloredText(text, tone, darkBackground) {
    const escaped = escapeText(text);
    if (!tone) return escaped;
    const color = tone === "gain"
      ? (darkBackground ? "#80e394" : "#117431")
      : (darkBackground ? "#ff8686" : "#b72020");
    return '<font color="' + color + '">' + escaped + "</font>";
  }

  // The drawing can leave the slot. Hover and clicks use only the slot itself.
  Item {
    objectName: "qiaoPortraitStatusFace"
    x: tag.inset - (tag.x + tag.inset) * tag.expansion
    width: tag.foldedWidth + (tag.parent.width - tag.foldedWidth) * tag.expansion
    height: tag.height
    opacity: tag.covered ? 0 : 1
    clip: true

    Rectangle {
      anchors.fill: parent
      radius: 4
      color: "#3C3229"
      opacity: 0.8
      border.color: "white"
      border.width: 1
    }

    Text {
      anchors.fill: parent
      anchors.leftMargin: 1
      anchors.rightMargin: 1
      clip: true
      text: tag.coloredLabel
      textFormat: tag.entry?.valueParts ? Text.StyledText : Text.PlainText
      wrapMode: Text.NoWrap
      font.family: Config.libianName
      font.pixelSize: 16
      font.letterSpacing: -0.6
      verticalAlignment: Text.AlignVCenter
      color: "white"
      style: Text.Outline
    }
  }

  Controls.AbstractButton {
    anchors.fill: parent
    visible: !!(tag.entry?.action || tag.entry?.qml)
    enabled: tag.interactive
    background: null
    contentItem: null
    Accessible.name: tag.fullLabel
    onClicked: tag.activated()
  }

  Controls.ToolTip {
    id: tooltip
    visible: tag.hovered && tag.hasTooltip
    delay: 300
    text: tag.tooltipText()
    font.family: "SimHei"
    font.pixelSize: 16
    width: Math.min(implicitWidth, (tag.Window.window?.width ?? Config.winWidth) * 0.4)
    x: (tag.width - width) / 2
    y: -height - 3
  }
}
