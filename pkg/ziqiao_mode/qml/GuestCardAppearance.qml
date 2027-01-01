// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

Item {
  id: root
  required property Item card
  required property var appearance
  property bool inRoom: false
  anchors.fill: parent
  readonly property var model: card.dataModel
  readonly property var displayFactions: model?.known ? (appearance?.factions ?? []) : []
  readonly property bool neutralHealth: (inRoom || /^ziqiao_heg__ys00[1-6]$/.test(model?.name ?? ""))
    && !!appearance && !!model?.known
    && !!model.name && model.name !== "anjiang" && displayFactions.length === 0
  readonly property var picture: model?.known ? appearance?.picture : undefined

  Binding {
    target: root.card
    property: "cardFrontSource"
    value: root.picture ?? root.model?.frontSkin ?? ""
  }
  Binding {
    target: root.model
    property: "kingdom"
    when: !!root.model?.known && !!root.appearance
    // 原生牌面按 kingdom 取阴阳鱼贴图。全禁时借用群的灰色资源，势力字单独隐藏。
    value: root.displayFactions[0] ?? (root.neutralHealth ? "qun" : "")
  }
  Binding {
    target: root.model
    property: "subkingdom"
    when: !!root.model?.known && !!root.appearance
    value: root.displayFactions[1] ?? ""
  }
  property alias useDetailIcons: badges.useDetailIcons
  GuestFactionBadges {
    id: badges
    card: root.card
    standalone: root.inRoom && !root.model?.detailed
    factions: root.displayFactions
    hideStockFactions: root.neutralHealth
    visible: !!root.model?.known && (root.model.detailed || standalone)
  }
  Loader {
    anchors.fill: parent
    active: root.displayFactions.length > 0
    sourceComponent: GuestFactionBorder { factions: root.displayFactions }
  }
}
