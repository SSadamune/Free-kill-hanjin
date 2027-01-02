// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk

Item {
  id: tag
  objectName: "ziqiaoPortraitStatusLabel"
  required property var entry
  required property bool hovered
  required property bool expanded
  required property bool covered
  required property bool interactive
  required property real inset
  signal activated()

  readonly property string fullTitle: String(entry?.title ?? "")
  readonly property string displayTitle: entry?.displayTitle ?? fullTitle
  // Source aggregates and army orders provide their complete hover text.
  readonly property bool descriptionOnly: hasBaseLine || entry?.id === "slash_count" || entry?.id === "reveal_restriction"
    || entry?.id === "@@command4_effect-turn" || entry?.id === "@@command5_effect-turn"
  readonly property bool hasBaseLine: (entry?.tooltipLines ?? []).some(line => line.tone === "base")
  readonly property bool hasTooltip: displayTitle !== fullTitle || !!entry?.description || !!entry?.tooltipLines || !!entry?.skills
  readonly property string valueSeparator: entry?.value === "失效" ? "" : " "
  readonly property string label: [displayTitle, entry?.value].filter(Boolean).join(valueSeparator)
  readonly property string fullLabel: [fullTitle, entry?.value].filter(Boolean).join(valueSeparator)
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

  function descriptionStartsWithTitle(description) {
    if (!fullTitle) return true
    const text = String(description ?? "").replace(/^\s+/, "")
    return text.startsWith(fullTitle)
      || text.startsWith("〖" + fullTitle + "〗")
      || text.startsWith("【" + fullTitle + "】")
  }

  function tooltipText() {
    if (entry?.skills) {
      return "<html>" + entry.skills.map(skill =>
        "<b>〖" + escapeText(skill.name) + "〗</b>" + skill.description.replace(/\n/g, "<br/>")
      ).join("<br/><br/>") + "</html>"
    }
    const description = entry?.description ?? ""
    const lines = entry?.tooltipLines
    if (lines) {
      const base = tooltip.palette.toolTipBase
      const dark = 0.2126 * base.r + 0.7152 * base.g + 0.0722 * base.b < 0.5
      const hasFullTitle = lines.some(line => String(line?.label ?? "").includes(fullTitle))
      const heading = fullTitle && !descriptionOnly && !hasFullTitle
        ? "<b>" + escapeText(fullTitle) + "：</b><br/>" : ""
      return "<html>" + heading + lines.map(line =>
        escapeText(line.label).replace(/ $/, "&nbsp;") + coloredText(line.value ?? "", line.tone, dark)
          + escapeText(line.suffix ?? "")
      ).join("<br/>") + "</html>"
    }
    if (!description) return displayTitle !== fullTitle ? fullTitle : ""
    if (descriptionOnly || descriptionStartsWithTitle(description)) return description
    return fullTitle ? fullTitle + "：" + description : description
  }

  function coloredText(text, tone, darkBackground) {
    const escaped = escapeText(text);
    if (!tone) return escaped;
    const color = tone === "base" ? "#ffffff" : tone === "gain"
      ? (darkBackground ? "#80e394" : "#117431")
      : (darkBackground ? "#ff8686" : "#b72020");
    return '<font color="' + color + '">' + escaped + "</font>";
  }

  // The drawing can leave the slot. Hover and clicks use only the slot itself.
  Item {
    objectName: "ziqiaoPortraitStatusFace"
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
      id: caption
      objectName: "ziqiaoPortraitStatusCaption"
      anchors.fill: parent
      anchors.leftMargin: 1
      anchors.rightMargin: 1
      clip: true
      FontMetrics { id: metrics; font: caption.font }
      text: {
        if (tag.entry?.id !== "card_count") return tag.coloredLabel
        const label = tag.label
        if (metrics.advanceWidth(label) <= width) return label
        // Refit the plain caption as the slot expands, preserving the full tooltip.
        let end = label.length - 1
        while (end > 0 && metrics.advanceWidth(label.slice(0, end) + "...") > width) --end
        return label.slice(0, end).trim() + "..."
      }
      textFormat: tag.entry?.valueParts ? Text.StyledText : Text.PlainText
      wrapMode: Text.NoWrap
      font.family: Config.libianName
      font.pixelSize: 16
      fontSizeMode: (tag.entry?.skills || tag.entry?.id === "ziqiao_shanzhuan")
        && (tag.expanded || tag.inset === 0) ? Text.HorizontalFit : Text.FixedSize
      minimumPixelSize: tag.entry?.id === "ziqiao_shanzhuan" ? 9 : 10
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
    text: tag.hovered || visible ? tag.tooltipText() : ""
    palette.toolTipBase: tag.hasBaseLine ? "#332922" : tag.palette.toolTipBase
    palette.toolTipText: tag.hasBaseLine ? "#ffffff" : tag.palette.toolTipText
    font.family: "SimHei"
    font.pixelSize: 16
    width: Math.min(implicitWidth, (tag.Window.window?.width ?? Config.winWidth) * 0.4)
    x: (tag.width - width) / 2
    y: -height - 3
  }
}
