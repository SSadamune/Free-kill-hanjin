// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk
import LunarLtk
import LunarLtk.Components
import "SkillReferenceLinks.js" as Links

Rectangle {
  id: tip
  objectName: "ziqiaoSelectionGeneralTooltip"
  required property Item box
  property Item fixedCard: null

  // Both selection pages move the same card between the offer and result rows.
  // Observe the native hover state without taking its tap or drag gestures.
  readonly property Item card: box?.visible && !box.draggingCard && !Ltk.roomScene?.infoPopup?.visible
    ? fixedCard?.hoverHandler?.hovered ? fixedCard
      : box.children.find(item => item instanceof GeneralCardItem && item.hoverHandler?.hovered) ?? null
    : null
  readonly property string general: card?.dataModel?.known && !card.pressed && !card.goBackAnim?.running
    && card.dataModel.name !== "anjiang" ? card.dataModel.name : ""
  property bool ready: false
  onGeneralChanged: {
    ready = false;
    delay.stop();
    if (general) delay.start();
  }
  Timer {
    id: delay
    interval: 300
    onTriggered: tip.ready = true
  }

  // Use room coordinates so fitting a tall selection does not shrink the text.
  parent: box?.parent ?? null
  z: (box?.z ?? 0) + 1
  visible: ready && general !== ""
  color: "#302419"
  border.color: "#a98a5b"
  radius: 5
  readonly property real roomWidth: parent?.width ?? 0
  readonly property real roomHeight: parent?.height ?? 0
  // Prefer the margin outside the box. In narrower rooms use the larger
  // space beside the hovered card, leaving the card itself unobstructed.
  readonly property real boxLeft: box ? box.x + box.width * (1 - box.scale) / 2 : 0
  readonly property real boxRight: box ? boxLeft + box.width * box.scale : 0
  readonly property bool outside: Math.max(boxLeft, roomWidth - boxRight) >= 316
  readonly property real start: !card || outside ? boxLeft : card.mapToItem(parent, 0, 0).x
  readonly property real end: !card || outside ? boxRight : start + card.width * box.scale
  readonly property bool onRight: roomWidth - end >= start
  readonly property real space: onRight ? roomWidth - end : start
  width: Math.max(0, Math.min(420, space - 16))
  height: Math.max(0, Math.min(body.implicitHeight + 24, roomHeight - 16))
  x: onRight ? end + 8 : start - width - 8
  y: card ? Math.max(8, Math.min(card.mapToItem(parent, 0, 0).y, roomHeight - height - 8)) : 0

  Item {
    id: viewport
    anchors.fill: parent
    anchors.margins: 12
    clip: true
    Text {
      id: body
      width: parent.width
      color: "#f0dfb2"
      font.pixelSize: 16
      wrapMode: Text.Wrap
      textFormat: Text.RichText
      text: {
        if (!tip.visible) return "";
        const name = tip.general;
        const factions = tip.card?.personalFactions ?? Ltk.roomScene?.generalCardPresentation?.appearanceFor(name).factions;
        return Links.generalText(null, null, [{name, factions, detail: Ltk.getGeneralDetail(name)}],
          key => Lua.tr(key), true);
      }
      y: -Math.min(tip.offset, tip.overflow)
    }
  }

  // Scroll long descriptions while the pointer stays on the card.
  readonly property real overflow: Math.max(0, body.height - viewport.height)
  property real offset: 0
  onVisibleChanged: offset = 0
  Rectangle {
    visible: tip.overflow > 0
    color: "#a98a5b"
    radius: 2
    width: 4
    x: tip.width - 8
    height: viewport.height * viewport.height / Math.max(1, body.height)
    y: viewport.y - body.y * viewport.height / Math.max(1, body.height)
  }
  WheelHandler {
    parent: tip.box
    enabled: tip.visible && tip.overflow > 0
    onWheel: event => {
      const delta = event.pixelDelta.y || event.angleDelta.y / 2;
      tip.offset = Math.min(tip.overflow, Math.max(0, -body.y - delta));
    }
  }
}
