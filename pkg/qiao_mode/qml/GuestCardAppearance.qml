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
  readonly property bool neutralHealth: inRoom && !!appearance && !!model?.known
    && !!model.name && model.name !== "anjiang" && displayFactions.length === 0
  readonly property string knownName: model?.known ? (model.name ?? "") : ""
  readonly property bool rebel: knownName.startsWith("qiao_heg__reb_")
  readonly property bool spy: knownName === "qiao_heg__weixu_songxian"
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
  GuestFactionBadges {
    card: root.card
    standalone: root.inRoom && !root.model?.detailed
    factions: root.rebel ? [] : root.displayFactions
    hideStockFactions: root.neutralHealth || root.rebel
    visible: !!root.model?.known && (root.model.detailed || standalone)
  }
  Image {
    x: 2
    y: 2
    width: 22
    height: 22
    visible: root.rebel
    fillMode: Image.PreserveAspectFit
    source: root.rebel ? "../../../image/kingdom/" + root.knownName + ".png" : ""
  }
  Loader {
    anchors.fill: parent
    active: root.displayFactions.length > 0
    sourceComponent: GuestFactionBorder { factions: root.spy ? ["qun"] : root.displayFactions }
  }
}
