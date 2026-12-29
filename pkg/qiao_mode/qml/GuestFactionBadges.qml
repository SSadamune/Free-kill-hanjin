// SPDX-License-Identifier: GPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import Fk

Item {
  id: badges

  required property var factions
  property Item card: null
  property bool standalone: false
  property bool useDetailIcons: false
  property bool hideStockFactions: false
  property real badgeSize: 22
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

  // GeneralCardItem 的两个原生势力图宽 34，阴阳鱼另在 Row 内。
  // 跟踪 children 和宽度，保留同一组 Binding，避免重建委托时短暂恢复原生图。
  readonly property var stockIcons: card ? card.children.filter(child =>
    child instanceof Image && child.width === 34) : []
  readonly property var healthRows: card ? card.children.filter(child => child instanceof Row) : []
  readonly property Item nameLabel: card?.children.find(child =>
    child instanceof Text && child.wrapMode === Text.WrapAnywhere && child !== card.footnoteItem) ?? null

  component StockIcon: Binding {
    property: "visible"
    when: !!target && (badges.clustered || badges.hideStockFactions)
    value: false
  }
  StockIcon { target: badges.stockIcons[0] ?? null }
  StockIcon { target: badges.stockIcons[1] ?? null }

  component HealthOffset: Binding {
    property: "x"
    when: !!target && badges.clustered
    value: badges.x + badges.topOffset + (badges.topCount - 1) * badges.columnStep + badges.badgeSize + 3
  }
  HealthOffset { target: badges.healthRows[0] ?? null }
  HealthOffset { target: badges.healthRows[1] ?? null }
  Binding {
    target: badges.nameLabel
    property: "y"
    when: !!target && badges.clustered
    value: badges.y + badges.height + 1
  }

  function detailSource(key) {
    if (!useDetailIcons || (key !== "han" && key !== "jin")) return "";
    return SkinBank.searchPkgResourceWithExtension("qiao", "/image/card/general/", key) ?? "";
  }

  // v0.5.25 的两个势力字均宽 34，副势力字以左上角为缩放原点。
  // Qt 6.10 在销毁临时 Binding 时可能保留上一个字样。详情卡会复用，
  // 首次接管后持续跟随这张卡，切到包外武将或缺图时显式重算原生路径。
  property bool trackingDetailCard: false
  onUseDetailIconsChanged: if (useDetailIcons) trackingDetailCard = true
  Instantiator {
    model: badges.trackingDetailCard ? badges.stockParts.filter(part =>
      part.role === "faction" && part.item?.width === 34) : []
    delegate: Binding {
      required property var modelData
      target: modelData.item
      property: "source"
      value: {
        const data = badges.card?.dataModel;
        const key = modelData.item?.transformOrigin === Item.TopLeft ? data?.subkingdom : data?.kingdom;
        if (!key) return "";
        return badges.detailSource(key) || SkinBank.getGeneralCardDir(key) + key;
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
        const icon = badges.detailSource(modelData);
        if (icon) return icon;
        const dir = SkinBank.getGeneralCardDir(modelData);
        return dir ? dir + modelData : "";
      }
    }
  }
}
