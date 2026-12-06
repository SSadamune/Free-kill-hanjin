// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQml.Models
import Fk

Item {
  id: badges

  required property var factions
  property Item card: null
  property bool standalone: false
  property bool hideStockFactions: false
  property real badgeSize: 22
  property int stockRevision: 0
  readonly property var cleanFactions: {
    const result = [];
    if (!factions || typeof factions === "string" || typeof factions.length !== "number") return result;
    for (let i = 0; i < factions.length; ++i) {
      const item = factions[i];
      if (typeof item === "string" && item.length > 0 && !result.includes(item))
        result.push(item);
    }
    return result;
  }
  readonly property bool clustered: cleanFactions.length >= 3
  readonly property real columnStep: badgeSize * 18 / 22
  readonly property real rowStep: badgeSize * 15 / 22
  readonly property int topCount: Math.floor(cleanFactions.length / 2)
  readonly property int topOffset: cleanFactions.length % 2 ? columnStep / 2 : 0
  readonly property int bottomOffset: cleanFactions.length % 2 ? 0 : 6

  x: 2
  y: 2
  height: rowStep + badgeSize

  readonly property var factionCodes: ["wei", "shu", "wu", "qun", "han", "jin", "wild"]

  // 原生势力图的 source 是 .../势力名；不能只按宽度识别：牌面子项可能先
  // 创建、后赋值 width/source，枚举时漏掉就会在三、四势力布局下残留两枚
  // 原生势力图。委托直接读取 stockSource/width，换源或补宽度后能重新判断。

  readonly property var stockParts: {
    // 原生武将牌的势力图和姓名是运行时创建的子项；选将/换将会重建这些子项，
    // 必须在每次 childrenChanged 后重新枚举，否则三、四势力时可能漏藏原生
    // 势力字或漏移姓名，出现重复势力字与姓名被遮挡。
    stockRevision;
    if (!card) return [];
    const parts = [];
    for (const child of card.children) {
      if (child instanceof Image) {
        parts.push({ item: child, property: "visible", role: "faction" });
      } else if (child instanceof Row) {
        parts.push({ item: child, property: "x", role: "hp" });
      } else if (child instanceof Text && child.wrapMode === Text.WrapAnywhere) {
        parts.push({ item: child, property: "y", role: "name" });
      }
    }
    return parts;
  }

  Timer {
    id: stockRefresh
    interval: 150
    repeat: false
    onTriggered: ++badges.stockRevision
  }

  function refreshStockSoon() { stockRefresh.restart() }

  onCardChanged: {
    ++stockRevision
    refreshStockSoon()
  }

  Component.onCompleted: {
    Qt.callLater(function() { ++badges.stockRevision })
    refreshStockSoon()
  }

  Connections {
    target: badges.card
    ignoreUnknownSignals: true
    function onChildrenChanged() {
      ++badges.stockRevision
      badges.refreshStockSoon()
    }
  }

  Instantiator {
    model: badges.stockParts
    delegate: Binding {
      required property var modelData
      property bool armed: false
      Component.onCompleted: Qt.callLater(function() { armed = true })
      readonly property var stockItem: modelData.item
      readonly property string stockSource: stockItem ? String(stockItem.source ?? "") : ""
      // 直接在委托内读取 source/width，保证原生图片在创建后再换源时，
      // when 也会重新求值；只在函数里读取时 Binding 不会跟踪该依赖。
      readonly property bool stockFaction: {
        if (modelData.role !== "faction") return true;
        if (!stockItem) return false;
        if (stockSource.length === 0) return stockItem.width === 34;
        const base = stockSource.substring(stockSource.lastIndexOf("/") + 1)
          .split("?")[0].split(".")[0];
        return badges.factionCodes.includes(base);
      }
      target: stockItem
      property: modelData.property
      when: armed && badges.visible && stockFaction
        && (badges.clustered || (badges.hideStockFactions && modelData.role === "faction"))
      value: {
        switch (modelData.role) {
          case "faction": return false;
          case "hp": return badges.x + badges.topOffset + (badges.topCount - 1) * badges.columnStep + badges.badgeSize + 3;
          case "name": return badges.y + badges.height + 1;
        }
      }
    }
  }

  Repeater {
    model: badges.clustered || badges.standalone ? badges.cleanFactions : []

    Image {
      required property int index
      required property string modelData
      x: !badges.clustered ? index * badges.columnStep
        : index < badges.topCount ? badges.topOffset + index * badges.columnStep
        : badges.bottomOffset + (index - badges.topCount) * badges.columnStep
      y: !badges.clustered || index < badges.topCount ? 0 : badges.rowStep
      width: badges.badgeSize
      height: badges.badgeSize
      fillMode: Image.PreserveAspectFit
      source: {
        const dir = SkinBank.getGeneralCardDir(modelData);
        return dir ? dir + modelData : "";
      }
    }
  }
}
