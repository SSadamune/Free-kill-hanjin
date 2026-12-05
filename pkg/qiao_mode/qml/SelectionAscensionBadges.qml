// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk
import LunarLtk

QtObject {
  id: root

  required property Repeater cards
  required property var eligible
  property var loyaltyEligible: ({})
  property var selectionModel: null
  property var yingqiPairs: ({})
  property var yingqiBonuses: ({})
  property var pairing: ({})
  property var displayFactions: ({})
  property int selectionRevision: 0

  function attach(card, index) {
    if (card && !card.children.some(child => child.objectName === "qiaoSelectionBadges")) {
      badges.createObject(card, { card, cardIndex: index });
    }
  }

  function selectedIndices() {
    root.selectionRevision;
    return Array.from(root.selectionModel?.resultInt ?? [], Number)
      .filter(idx => Number.isInteger(idx) && idx >= 0);
  }

  function cardNameAt(idx) {
    return root.selectionModel?.generals?.[idx]
      ?? root.cards?.itemAt(idx)?.dataModel?.name ?? "";
  }

  function isLegalPair(a, b) {
    if (!a || !b || a === b) return false;
    const partners = root.pairing?.[a];
    return Array.isArray(partners) && partners.includes(b);
  }

  function hasLegalCompanion(cardIndex, cardName) {
    if (!cardName) return false;
    const selected = selectedIndices();
    // 下方已选框不做组合合法性过滤：自由选将强行拼出的组合仍显示珠联璧合。
    if (selected.includes(cardIndex)) return true;
    if (selected.length >= 2) return false;
    const card = root.cards?.itemAt(cardIndex);
    if (!card?.dataModel) return false;
    const check = idx => {
      if (idx === cardIndex) return false;
      const otherName = root.cardNameAt(idx);
      if (!root.isLegalPair(cardName, otherName)) return false;
      const other = root.cards?.itemAt(idx);
      return !!(other?.dataModel && Ltk.isCompanionWith(cardName, otherName));
    };
    if (selected.length === 1) return check(selected[0]);
    const count = root.cards?.count ?? 0;
    for (let i = 0; i < count; ++i) {
      if (check(i)) return true;
    }
    return false;
  }

  function loyaltyKingdomsFor(cardIndex, name) {
    const base = loyaltyList(root.loyaltyEligible?.[name]);
    if (base.length === 0) return [];
    root.selectionRevision;
    const selected = selectedIndices();
    if (selected.length < 2) return base;
    if (!selected.includes(cardIndex)) return [];
    const partner = selected.find(idx => idx !== cardIndex);
    const partnerName = partner === undefined ? "" : cardNameAt(partner);
    const partnerFactions = partnerName ? (root.displayFactions?.[partnerName] ?? []) : [];
    if (!partnerFactions.length) return base;
    const result = base.filter(kingdom => partnerFactions.includes(kingdom));
    return result;
  }

  function showAscension(cardIndex, name) {
    if (root.eligible?.[name] !== true) return false;
    const raw = root.loyaltyEligible?.[name];
    if (raw === undefined || raw === null) return true;
    const base = loyaltyList(raw);
    if (base.length === 0) return raw === true;
    if (selectedIndices().length < 2) return true;
    return selectedIndices().includes(cardIndex) && loyaltyKingdomsFor(cardIndex, name).length > 0;
  }

  function combineYingqiStatus(statuses) {
    const unique = [];
    for (const status of statuses ?? []) {
      if (status && !unique.includes(status)) unique.push(status);
    }
    if (!unique.length) return "";
    if (unique.length === 1) return unique[0];
    const guaranteed = unique.filter(status => status !== "conditional");
    if (!guaranteed.length) return "conditional";
    return guaranteed.length === 1 ? guaranteed[0] : "active";
  }

  function yingqiStatusFor(cardIndex, cardName) {
    root.selectionRevision;
    const map = root.yingqiPairs;
    if (!map || !cardName) return "";
    const count = root.cards?.count ?? 0;
    const nameAt = idx => {
      const fromModel = root.selectionModel?.generals?.[idx];
      if (fromModel) return fromModel;
      return root.cards?.itemAt(idx)?.dataModel?.name ?? "";
    };
    const pairStatus = (main, deputy) => (main && deputy && main !== deputy) ? (map[main]?.[deputy] ?? "") : "";
    const selected = Array.from(root.selectionModel?.resultInt ?? [], Number)
      .filter(idx => Number.isInteger(idx) && idx >= 0 && idx < count);

    if (selected.length >= 2) {
      const mainIdx = selected[0];
      const deputyIdx = selected[1];
      if (cardIndex !== mainIdx && cardIndex !== deputyIdx) return "";
      // 已选框不按组合合法性过滤，自由选将强行拼出的组合也显示应期。
      return pairStatus(nameAt(mainIdx), nameAt(deputyIdx));
    }

    if (selected.length === 1) {
      const selIdx = selected[0];
      const selName = nameAt(selIdx);
      if (cardIndex === selIdx) {
        const statuses = [];
        for (let i = 0; i < count; ++i) {
          if (i === selIdx) continue;
          const status = pairStatus(selName, nameAt(i));
          if (status) statuses.push(status);
        }
        return combineYingqiStatus(statuses);
      }
      // 上方候选牌只考虑能与已选武将合法组合的应期目标。
      const forward = root.isLegalPair(selName, cardName) ? pairStatus(selName, cardName) : "";
      const reverse = root.isLegalPair(cardName, selName) ? pairStatus(cardName, selName) : "";
      return combineYingqiStatus([forward, reverse]);
    }

    const statuses = [];
    for (let i = 0; i < count; ++i) {
      if (i === cardIndex) continue;
      const other = nameAt(i);
      const forward = root.isLegalPair(cardName, other) ? pairStatus(cardName, other) : "";
      const reverse = root.isLegalPair(other, cardName) ? pairStatus(other, cardName) : "";
      if (forward) statuses.push(forward);
      if (reverse) statuses.push(reverse);
    }
    return combineYingqiStatus(statuses);
  }

  function yingqiCaption(status) {
    if (!status) return "";
    if (status === "jinqi") return Lua.tr("qiao_selection_can_jinqi");
    return Lua.tr("qiao_selection_can_yingqi");
  }

  function loyaltyList(value) {
    if (Array.isArray(value)) return value;
    if (value && typeof value === "object") {
      return Object.keys(value)
        .sort((a, b) => Number(a) - Number(b))
        .map(key => value[key])
        .filter(item => typeof item === "string" && item.length > 0);
    }
    return [];
  }

  function ascensionCaption(name, loyalty) {
    const list = loyaltyList(loyalty);
    if (list.length > 0) {
      const factions = list.map(kingdom => Lua.tr(kingdom)).join("");
      return Lua.tr("qiao_selection_pledge_loyalty") + "：" + factions;
    }
    return Lua.tr(loyalty === true
      ? "qiao_selection_can_pledge_loyalty" : "qiao_selection_can_ascend");
  }

  onYingqiPairsChanged: ++selectionRevision

  Component.onCompleted: {
    for (let i = 0; i < cards.count; ++i) attach(cards.itemAt(i), i);
  }

  readonly property Connections cardChanges: Connections {
    target: root.cards
    function onItemAdded(index, item) {
      root.attach(item, index);
      ++root.selectionRevision;
    }
    function onItemRemoved() { ++root.selectionRevision; }
  }

  readonly property Connections modelChanges: Connections {
    target: root.selectionModel
    ignoreUnknownSignals: true
    function onResultIntChanged() { ++root.selectionRevision; }
    function onResultChanged() { ++root.selectionRevision; }
    function onGeneralsChanged() { ++root.selectionRevision; }
    function onGeneralChanged() { ++root.selectionRevision; }
    function onExtraDataChanged() { ++root.selectionRevision; }
  }

  readonly property Component badges: Component {
    Column {
      id: tags
      objectName: "qiaoSelectionBadges"
      required property Item card
      required property int cardIndex
      readonly property Item nativeCompanion: card.children.find(child => child instanceof Image
        && /-companions(?:\.png)?$/i.test(child.source.toString())) ?? null
      readonly property string yingqiStatus: root.yingqiStatusFor(tags.cardIndex, tags.card.dataModel?.name ?? "")

      anchors.right: parent.right
      anchors.rightMargin: 1
      anchors.bottom: parent.bottom
      // Leave 16 pixels for the package badge and a 2-pixel gap.
      anchors.bottomMargin: 18
      z: 2
      spacing: 2

      readonly property string cardName: tags.card.dataModel?.name ?? ""
      readonly property var loyaltyKingdoms: root.loyaltyKingdomsFor(tags.cardIndex, tags.cardName)
      readonly property int yingqiBonus: {
        root.selectionRevision;
        const selected = root.selectedIndices();
        if (selected.length !== 2 || !selected.includes(tags.cardIndex) || !tags.yingqiStatus) return 0;
        const partner = selected.find(index => index !== tags.cardIndex);
        const name = root.selectionModel?.generals?.[partner] ?? root.cards?.itemAt(partner)?.dataModel?.name;
        return root.yingqiBonuses[tags.cardName]?.[name] ?? 0;
      }
      readonly property int baseMaxHp: Ltk.getGeneralData(tags.cardName)?.maxHp
        ?? tags.card.dataModel?.maxHp ?? 0

      // 应期：选中组合满足条件时，司马懿的单独阴阳鱼由 3 个半格改为 5 个
      // 半格（2.5 个阴阳鱼）；取消选择后恢复牌面数值。
      Binding {
        target: tags.card.dataModel
        property: "maxHp"
        when: tags.yingqiBonus > 0
        value: tags.baseMaxHp + tags.yingqiBonus
      }

      Binding {
        target: tags.card.dataModel
        property: "hp"
        when: tags.yingqiBonus > 0
        value: tags.baseMaxHp + tags.yingqiBonus
      }

      Binding {
        target: tags.nativeCompanion
        property: "visible"
        when: tags.nativeCompanion !== null
        value: false
      }

      SelectionBadge {
        objectName: "qiaoAscensionBadge"
        caption: root.ascensionCaption(tags.cardName, tags.loyaltyKingdoms)
        visible: root.showAscension(tags.cardIndex, tags.cardName)
      }

      SelectionBadge {
        objectName: "qiaoCompanionBadge"
        caption: Lua.tr("Companions")
        visible: (tags.card.dataModel?.hasCompanion ?? false)
          && root.hasLegalCompanion(tags.cardIndex, tags.cardName)
      }

      SelectionBadge {
        objectName: "qiaoPairBonusBadge"
        caption: root.yingqiCaption(tags.yingqiStatus)
        visible: caption !== ""
      }
    }
  }

  component SelectionBadge: Rectangle {
    id: badge
    required property string caption
    anchors.right: parent.right
    width: label.implicitWidth + 24
    height: 17
    color: "transparent"

    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: "#001e1a15" }
      GradientStop { position: 0.42; color: "#a61e1a15" }
      GradientStop { position: 1; color: "#cf1e1a15" }
    }

    Text {
      id: label
      anchors.right: parent.right
      anchors.rightMargin: 7
      anchors.verticalCenter: parent.verticalCenter
      text: badge.caption
      color: "#ffe6b1"
      font.pixelSize: 11
      font.bold: true
    }

    Rectangle {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: 2
      height: parent.height - 4
      color: "#d9b477"
    }
  }
}
