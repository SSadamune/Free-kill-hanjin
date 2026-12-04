// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Item {
  id: root
  required property Item card
  required property var appearance
  property bool inRoom: false
  anchors.fill: parent
  readonly property var model: card.dataModel
  readonly property var guestFactions: model?.known ? (appearance?.guestFactions ?? []) : []
  readonly property var visibleFactions: guestFactions
  readonly property var displayFactions: {
    if (!model?.known) return [];
    const list = appearance?.factions;
    const result = [];
    if (!list || typeof list === "string" || typeof list.length !== "number") return result;
    for (let i = 0; i < list.length; ++i) {
      const item = list[i];
      if (typeof item === "string" && item.length > 0 && !result.includes(item))
        result.push(item);
    }
    return result;
  }
  readonly property bool wild: displayFactions.includes("wild") || model?.kingdom === "wild"
  readonly property var borderFactions: {
    if (!model?.known) return [];
    if (wild) return ["wild"];
    if (guestFactions.length === 0) return [];
    // 客将边框只画本局可用势力，不能把已禁用的登记客籍重新画回来。
    return displayFactions;
  }
  readonly property var picture: model?.known ? appearance?.picture : undefined

  Binding {
    target: root.card
    property: "cardFrontSource"
    value: root.picture ?? root.model?.frontSkin ?? ""
  }
  Binding {
    target: root.model
    property: "kingdom"
    when: root.model !== null && root.model !== undefined && root.displayFactions.length > 0
    value: root.displayFactions[0] || root.model?.kingdom || ""
  }
  Binding {
    target: root.model
    property: "subkingdom"
    when: root.model !== null && root.model !== undefined && root.displayFactions.length > 0
    value: root.displayFactions.length > 1 ? root.displayFactions[1] : ""
  }
  GuestFactionBadges {
    card: root.card
    standalone: root.inRoom && !root.model?.detailed
    factions: root.displayFactions
    visible: !!root.model?.known && (root.model.detailed || standalone)
  }
  Loader {
    anchors.fill: parent
    active: root.inRoom && root.borderFactions.length > 0
    sourceComponent: GuestFactionBorder { factions: root.borderFactions }
  }
}
