// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk

Item {
  id: root
  required property Item card
  required property var appearance
  property bool inRoom: false
  anchors.fill: parent
  readonly property var model: card.dataModel
  readonly property var displayFactions: model?.known ? (appearance?.factions ?? []) : []
  readonly property bool neutralHealth: (inRoom || /^qiao_heg__ys00[1-6]$/.test(model?.name ?? ""))
    && !!appearance && !!model?.known
    && !!model.name && model.name !== "anjiang" && displayFactions.length === 0
  readonly property string knownName: model?.known ? (model.name ?? "") : ""
  readonly property bool rebel: knownName.startsWith("qiao_heg__reb_")
  readonly property string cover: knownName ? (appearance?.cover ?? "") : ""
  readonly property var picture: model?.known ? appearance?.picture : undefined

  Binding {
    target: root.card
    property: "cardFrontSource"
    value: root.picture ?? root.model?.frontSkin ?? ""
  }
  Binding {
    target: root.model
    property: "kingdom"
    when: !!root.knownName && root.knownName !== "anjiang" && !!root.appearance
    // 原生牌面按 kingdom 取阴阳鱼贴图。全禁时借用群的灰色资源，势力字单独隐藏。
    value: root.displayFactions[0] ?? (root.inRoom ? "qun" : "")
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
    factions: root.rebel || root.cover ? [] : root.displayFactions
    hideStockFactions: root.neutralHealth || root.rebel || !!root.cover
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
  Column {
    x: 1
    y: 1
    visible: !!root.cover
    Repeater {
      model: root.cover && root.displayFactions[0] ? [root.cover, root.displayFactions[0]] : []
      Rectangle {
        required property int index
        required property string modelData
        width: 31
        height: 13
        radius: 2
        color: "#df212229"
        Text {
          x: 2
          anchors.verticalCenter: parent.verticalCenter
          font.pixelSize: 10
          font.bold: true
          color: "white"
          text: parent.index === 0 ? "假" : "真"
        }
        Image {
          x: 14
          width: 15
          height: 13
          fillMode: Image.PreserveAspectFit
          source: parent.modelData ? SkinBank.getGeneralCardDir(parent.modelData) + parent.modelData : ""
        }
      }
    }
  }
  Loader {
    anchors.fill: parent
    active: root.displayFactions.length > 0
    sourceComponent: GuestFactionBorder { factions: root.cover ? [root.cover] : root.displayFactions }
  }
}
