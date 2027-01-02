// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls.Basic as Controls

import Fk
import Fk.Components.Common
import LunarLtk
import LunarLtk.Components
import LunarLtk.Models.Popups
import LunarLtk.Pages.Popups

pragma ComponentBehavior: Bound

GraphicsBox {
  id: root

  required property ChooseGeneralModel dataModel

  // Dynamic CustomDialog instances do not inherit the room page's bare
  // `roomScene` context. Use the public singleton route set by RoomBase.qml.
  readonly property var scene: Ltk.roomScene
  readonly property bool freeAssignmentEnabled: dataModel.extraData.freeAssign
    ?? Lua.client.getSettings("enableFreeAssign")

  property alias generalCardList: generalCardList

  SelectionBoxFit { id: fit; box: root }
  onHeightChanged: Qt.callLater(() => { fit.fit(); arrangeCards(); })
  SelectionGeneralTooltip { box: root; fixedCard: farmerSlot.item }

  SelectionAscensionBadges {
    cards: generalCardList
    selectionModel: root.dataModel
    eligible: root.dataModel.extraData.ascensions ?? ({})
    loyaltyEligible: root.dataModel.extraData.loyaltyAscensions ?? ({})
    yingqiPairs: root.dataModel.extraData.yingqiPairs ?? ({})
    yingqiBonuses: root.dataModel.extraData.yingqiBonuses ?? ({})
    pairing: root.dataModel.extraData.pairing ?? ({})
    displayFactions: root.yinshi?.legalFactions ?? root.scene?.displayCardFactions ?? ({})
  }

  property var draggingCard: null

  // 第三框独立于双将模型，不参与配将、珠联璧合和体力计算。
  readonly property var skillChoices: dataModel.extraData.skillChoices
  readonly property string farmerRetinue: dataModel.extraData.farmerRetinue ?? ""
  readonly property int minimumColumns: yinshi || skillChoices ? 5 : farmerRetinue ? 4 : 3
  property int extraIndex: -1
  readonly property string extraName: extraIndex < 0 ? "" : dataModel.extraData.offers[extraIndex]
  readonly property var extraSkills: Array.from(skillChoices?.[extraName] ?? [])
  property string extraSkill: ""

  function selectExtra(index) {
    if (index === extraIndex) return;
    if (index >= 0) dataModel.moveGeneral(index, false);
    extraIndex = index;
    extraSkill = extraSkills[0] ?? "";
  }

  function confirmDraft() {
    if (extraIndex < 0) {
      dataModel.accepted();
      return;
    }
    Ltk.roomModel.replyToServer({
      generals: Array.from(dataModel.result),
      extraSkill: { general: extraName, skill: extraSkill }
    });
  }

  property bool waitingForRedraw: false
  property int assigning: -1
  readonly property var yinshi: dataModel.extraData.yinshi
  readonly property bool choosing: !waitingForRedraw && !exchanging && !yinshi?.opening?.running
  property bool exchanging: false
  property var exchangeCards: []

  function codeFor(name) {
    return /^ziqiao_heg__ys00[1-6]$/.test(name ?? "") ? name.slice(-5) : "";
  }

  function canExchange(name) {
    if (exchangeCards.includes(name)) return true;
    const map = yinshi?.exchange ?? {};
    if (!map[name]?.length) return false;
    return !exchangeCards.some(other => map[other]?.some(k => map[name].includes(k)));
  }

  function stopExchange() {
    exchanging = false;
    exchangeCards = [];
  }

  function act(action) {
    if (waitingForRedraw) return;
    if (action === "ys002" && !exchanging) {
      exchanging = true;
      return;
    }
    waitingForRedraw = true;
    const args = action === "ys002" ? exchangeCards : [];
    ClientInstance.notifyServer("PushRequest", ["updatemini", "yinshi", action, ...args].join(","));
  }

  readonly property bool twoRows: dataModel.generals.length > 8
  readonly property int columns: twoRows ? Math.ceil(dataModel.generals.length / 2) : dataModel.generals.length
  readonly property int cardHeight: 130
  readonly property int redrawHeight: 26
  readonly property int redrawGap: 2
  property int firstRowExtra: 0
  property int secondRowExtra: 0

  // 隐士换牌可能带来新客将。仅为出现过重抽按钮的行留位，重抽后不收起。
  function reserveRedrawSpace() {
    const { offers, guests } = dataModel.extraData;
    offers.forEach((name, index) => {
      if (!guests?.includes?.(name)) return;
      if (index < columns) firstRowExtra = redrawHeight + redrawGap;
      else secondRowExtra = redrawHeight + redrawGap;
    });
    body.forceLayout();
  }

  Component.onCompleted: reserveRedrawSpace()
  onShown: arrangeCards()

  function updateData(message) {
    if (message[0] === "yinshi") {
      const update = message[1];
      const before = dataModel.extraData.offers;
      dataModel.extraData = update;
      if (update.yinshi?.prompt) dataModel.prompt = update.yinshi.prompt;
      reserveRedrawSpace();
      update.offers.forEach((name, i) => {
        if (before[i] !== name) {
          if (assigning !== i) dataModel.moveGeneral(i, false);
          dataModel.changeGeneral(i, Ltk.createGeneralCardModel(name));
        }
      });
      // 旁人发动〖肇始〗只更新座次和补偿，保留本人的配将与护民草选。
      if (waitingForRedraw) stopExchange();
      assigning = -1;
      waitingForRedraw = false;
      Qt.callLater(arrangeCards);
      return;
    }
    const [slot, original, next, extra] = message;
    const index = slot - 1;
    if (dataModel.extraData.offers[index] !== original) return;
    dataModel.extraData = extra;
    if (next !== original) {
      dataModel.moveGeneral(index, false);
      dataModel.changeGeneral(index, Ltk.createGeneralCardModel(next));
    }
    waitingForRedraw = false;
  }

  Connections {
    target: root.dataModel
    function onGeneralChanged(idx, newName) {
      const item = generalCardList.itemAt(idx);
      if (idx === root.extraIndex) root.selectExtra(-1);
      item.dataModel = root.dataModel.generalDict[idx];
      arrangeCards();
    }
  }

  Component {
    id: freeAssignment
    ZiqiaoFreeAssign {
      onAssigned: name => {
        if (!root.choosing || !root.freeAssignmentEnabled || root.dataModel.extraData.offers[index] !== original) return;
        root.assigning = index;
        root.waitingForRedraw = true;
        ClientInstance.notifyServer("PushRequest", ["updatemini", "assign", index + 1, original, name].join(","));
      }
    }
  }

  title.text: dataModel.promptText
  title.font.pixelSize: dataModel.promptText.includes("\n") ? 14 : 18
  width: generalArea.width + body.anchors.leftMargin + body.anchors.rightMargin
  height: body.implicitHeight + body.anchors.topMargin +
          body.anchors.bottomMargin

  Column {
    id: body
    anchors.fill: parent
    anchors.margins: 40
    anchors.bottomMargin: 20

    Item {
      id: generalArea
      readonly property int secondRowY: root.cardHeight + root.firstRowExtra + 8
      width: Math.max(root.minimumColumns, root.columns) * 97
      height: root.twoRows ? secondRowY + root.cardHeight + root.secondRowExtra
                           : root.cardHeight + root.firstRowExtra
      z: 1

      Repeater {
        id: generalMagnetList
        model: root.dataModel.generals.length

        Item {
          required property int index
          width: 93
          height: root.cardHeight
          x: {
            let ret = (index % root.columns) * 98;
            if ((root.skillChoices || root.farmerRetinue) && root.columns < root.minimumColumns)
              ret += (root.minimumColumns - root.columns) * 49;
            if (index >= root.columns && root.dataModel.generals.length % 2 === 1)
              ret += 50;
            return ret;
          }
          y: index < root.columns ? 0 : generalArea.secondRowY
        }
      }
    }

    Item {
      id: splitLine
      width: parent.width - 80
      height: 12
      anchors.horizontalCenter: parent.horizontalCenter
      clip: true
    }

    Item {
      objectName: "ziqiaoSelectionSlots"
      width: parent.width
      // A selected guest keeps its redraw button below the card.
      height: root.cardHeight + Math.max(root.firstRowExtra, root.secondRowExtra) + 12

      Row {
        id: resultArea
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.skillChoices ? 24 : 0
        anchors.top: parent.top
        spacing: 10

        Repeater {
          id: resultList
          model: root.dataModel.choiceNum

          Rectangle {
            color: "#1D1E19"
            radius: 3
            width: 93
            height: root.cardHeight
          }
        }

        // 兵种只供预览，不进入候选列表、双将磁吸槽或回包。
        Loader {
          id: farmerSlot
          active: !!root.farmerRetinue
          visible: active
          sourceComponent: ZiqiaoGeneralCard {
            objectName: "ziqiaoFarmerRetinue"
            generalName: root.farmerRetinue
            draggable: false
            onClicked: selected = false
            footnoteVisible: true
            footnote: "兵种·锁定"
          }
        }

        Item {
          visible: !!root.skillChoices
          width: 241
          height: root.cardHeight

          Rectangle {
            id: extraSlot
            objectName: "ziqiaoExtraSkillSlot"
            x: 24
            width: 93
            height: root.cardHeight
            radius: 3
            color: "#1D1E19"
            Text {
              anchors.centerIn: parent
              visible: root.extraIndex < 0
              text: "额外技能\n（可选）"
              horizontalAlignment: Text.AlignHCenter
              color: root.draggingCard?.canOfferSkill ? "#ffda87" : "#b4ab99"
              font.pixelSize: 16
            }
          }

          Column {
            anchors.left: extraSlot.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater {
              model: root.extraSkills
              Controls.RadioButton {
                id: option
                required property string modelData
                objectName: "ziqiaoExtraSkill-" + modelData
                width: 112
                height: Math.min(36, Math.floor((root.cardHeight + 4) / root.extraSkills.length) - 4)
                text: Lua.tr(modelData)
                checked: root.extraSkill === modelData
                onClicked: root.extraSkill = modelData
                indicator: Rectangle {
                  x: 9
                  anchors.verticalCenter: parent.verticalCenter
                  width: 16
                  height: 16
                  radius: 8
                  color: "#211e19"
                  border.color: option.checked ? "#ffda87" : "#c5bcaa"
                  Rectangle {
                    anchors.centerIn: parent
                    width: 8
                    height: 8
                    radius: 4
                    visible: option.checked
                    color: "#ffda87"
                  }
                }
                contentItem: Text {
                  leftPadding: 27
                  text: option.text
                  font.pixelSize: 17
                  fontSizeMode: Text.Fit
                  verticalAlignment: Text.AlignVCenter
                  color: option.checked ? "#ffda87" : "white"
                }
                background: Rectangle {
                  radius: 4
                  color: option.checked || option.hovered ? "#674b2f" : "#302e29"
                  border.color: option.checked ? "#ffda87" : "#796d58"
                }
              }
            }
          }
        }
      }
    }

    YinshiChoices {
      id: yinshiChoices
      width: generalArea.width
      visible: !!root.yinshi
      draft: root.yinshi
      busy: root.waitingForRedraw
      exchanging: root.exchanging
      exchangeCount: root.exchangeCards.length
      onOperate: action => root.act(action)
      onCancelExchange: root.stopExchange()
    }

    Item {
      id: buttonArea
      width: parent.width
      height: 40

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        spacing: 8

        MetroButton {
          id: convertBtn
          visible: !root.dataModel.convertDisabled
          // 发动〖任我〗只更新个人配将表，原生 canConvert 依赖的牌名可能完全不变。
          enabled: root.choosing && (root.yinshi
            ? root.dataModel.generals.some(name => Ltk.getSameGenerals(name).length > 0)
            : root.dataModel.canConvert)
          text: Lua.tr("Same General Convert")
          onClicked: {
            root.scene.showInfoPopup(
              Qt.createComponent("LunarLtk.Pages.InfoPopups", "SameConvert"),
              { dataModel: root.dataModel }
            );
          }
        }

        MetroButton {
          id: fightButton
          text: Lua.tr("OK")
          width: 120
          height: 35
          enabled: root.choosing && root.dataModel.feasible
            && (root.extraIndex < 0 || root.extraSkills.includes(root.extraSkill))

          onClicked: root.confirmDraft()
        }

        MetroButton {
          id: detailBtn
          enabled: root.dataModel.result?.length > 0 || root.extraIndex >= 0 || !!root.farmerRetinue
          text: Lua.tr("Show General Detail")
          onClicked: root.scene.showInfoPopup(
            Qt.createComponent("LunarLtk.Pages.InfoPopups", "GeneralDetail"),
            { generals: [...root.dataModel.result, root.farmerRetinue || root.extraName].filter(Boolean) }
          );
        }
      }
    }
  }

  Repeater {
    id: generalCardList
    model: root.dataModel.generals.length

    ZiqiaoGeneralCard {
      id: card
      readonly property string modelData: dataModel.name
      required property int index
      dataModel: root.dataModel.generalDict[index]
      generalName: dataModel.name
      readonly property string original: root.dataModel.extraData.offers[index] ?? ""
      readonly property bool canOfferSkill: generalName === original && !!root.skillChoices?.[original]?.length
      readonly property string hermitCode: root.codeFor(original)
      readonly property var removal: root.yinshi?.removed?.[original]
      readonly property bool consumed: !!removal
      readonly property bool activated: removal === true && hermitCode !== "" && hermitCode !== "ys005"
      readonly property bool blocked: !!root.yinshi?.blocked?.[generalName]
      personalFactions: root.yinshi?.factions?.[generalName]
      chosenInBox: root.exchanging && root.exchangeCards.includes(original)
      selectable: {
        if (consumed || blocked) return false;
        if (root.exchanging) return root.canExchange(original);
        if (hermitCode && hermitCode !== "ys005") return true;
        const result = root.dataModel.resultInt?.map(e => Number(e));
        if (result) {
          return result.includes(index) || canOfferSkill || root.dataModel.generalFilter(index);
        }
        return false;
      }
      draggable: root.choosing && !consumed && !blocked && (!hermitCode || hermitCode === "ys005")
        && (!root.draggingCard || root.draggingCard === this)

      // 与武将牌平级，圆钮独立接收触摸，避免同时打开牌面详情。
      YinshiSkillButton {
        parent: root
        objectName: "ziqiaoYinshiSlot-" + card.index
        x: card.x + (card.width - width) / 2
        y: card.y + card.height - height - 8
        z: 4
        text: ({ ys001: "肇始", ys002: "护民", ys003: "纡料", ys004: "谦示", ys006: "任我" })[card.hermitCode] ?? ""
        visible: text !== "" && !card.consumed && !root.exchanging
        enabled: !root.waitingForRedraw && yinshiChoices.choices.includes(card.hermitCode)
        onClicked: root.act(card.hermitCode)
      }

      Rectangle {
        parent: root
        x: card.x + (card.width - width) / 2
        y: card.y + card.height - height - 17
        z: 4
        width: statusText.implicitWidth + 12
        height: 22
        radius: 4
        color: "#dd25190f"
        visible: !root.exchanging && !card.dragging && !card.activated
          && (card.consumed || card.hermitCode === "ys005")
        Text {
          id: statusText
          objectName: "ziqiaoYinshiStatus-" + card.index
          anchors.centerIn: parent
          font.pixelSize: 15
          color: "#ffe4ac"
          text: card.consumed ? "已移去" : "仅副将"
        }
      }

      // 沿用原生 CardItem.prohibitText 的竖排水印。
      Text {
        parent: root
        objectName: "ziqiaoYinshiWatermark-" + card.index
        visible: card.activated
        x: card.x + (card.width - width) / 2
        y: card.y + (card.height - height) / 2
        z: 4
        width: 20
        font.family: Config.libianName
        font.pixelSize: 18
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAnywhere
        lineHeight: 18
        lineHeightMode: Text.FixedHeight
        opacity: 0.9
        color: "snow"
        style: Text.Outline
        styleColor: "#00ac49"
        text: "已发动"
      }

      MetroButton {
        parent: root
        objectName: "ziqiaoGuestRedraw-" + card.index
        x: card.x + (card.width - width) / 2
        y: card.y + card.height + root.redrawGap
        width: 80
        height: root.redrawHeight
        z: 4
        visible: !card.dragging && !root.exchanging && !card.consumed
          && !!root.dataModel.extraData.guests?.includes?.(card.original)
        enabled: root.choosing && !card.consumed
        text: "重抽"
        onClicked: {
          root.waitingForRedraw = true;
          ClientInstance.notifyServer("PushRequest", "updatemini,redraw," + (card.index + 1) + "," + card.original);
        }
      }

      onClicked: {
        if (consumed || root.waitingForRedraw) return;
        if (!root.exchanging && (blocked || (hermitCode && hermitCode !== "ys005"))) {
          root.scene.showInfoPopup(Qt.createComponent("LunarLtk.Pages.InfoPopups", "GeneralDetail"),
            { generals: [generalName] });
          return;
        }
        if (!selectable) return;
        if (root.exchanging) {
          root.exchangeCards = root.exchangeCards.includes(original)
            ? root.exchangeCards.filter(n => n !== original) : [...root.exchangeCards, original];
          return;
        }
        if (!root.choosing) return;
        if (root.extraIndex === index) root.selectExtra(-1);
        else if (canOfferSkill && !root.dataModel.resultInt.includes(index) && !root.dataModel.generalFilter(index))
          root.selectExtra(index);
        else root.dataModel.selectGeneralCard(index);
        root.arrangeCards();
      }

      onRightClicked: {
        if (root.freeAssignmentEnabled && root.choosing && !consumed) {
          root.scene.showInfoPopup(freeAssignment, {
            index, original,
          });
        }
      }

      opacity: consumed ? 0.28 : dragging ? 0.5 : 1
      onDraggingChanged: {
        if (dragging) root.draggingCard = this;
      }
      onXChanged : {
        if (!dragging) return;
        root.arrangeCards();
      }
      onYChanged : {
        if (!dragging) return;
        root.arrangeCards();
      }
      onReleased: {
        root.updateCardDragging(index);
        root.draggingCard = null;
        root.arrangeCards();
      }
    }
  }

  function updateCardDragging(index) {
    const item = generalCardList.itemAt(index);
    if (!choosing || item.consumed) return;
    if (skillChoices) {
      const point = extraSlot.mapFromItem(item, item.width / 2, item.height / 2);
      if (extraSlot.contains(point)) {
        if (item.canOfferSkill) selectExtra(index);
        return;
      }
      if (extraIndex === index) selectExtra(-1);
    }
    if (item.y > splitLine.y && item.selectable) {
      let i, magnet, pos, itemdiff;
      let diff = 17308, idx = -1;
      for (i = 0; i < resultList.count; i++) {
        magnet = resultList.itemAt(i);
        pos = root.mapFromItem(resultArea, magnet.x, magnet.y);
        itemdiff = Math.max(Math.abs(pos.x - item.x), Math.abs(pos.y - item.y));
        if (itemdiff < diff) {
          diff = itemdiff;
          idx = i;
        };
      }
      if (diff < 50 && !(item.hermitCode === "ys005" && idx === 0)) {
        root.dataModel.moveGeneral(index, true, idx);
      } else {
        root.dataModel.moveGeneral(index, false);
      }
    } else {
      root.dataModel.moveGeneral(index, false);
    }
  }

  function arrangeCards() {
    if (!root.dataModel || !generalMagnetList || !generalCardList) return;
    // 主将被取消或重抽时，原生模型会把仅剩的副将左移，管宁须退回候选。
    const first = dataModel.resultInt[0];
    if (first !== undefined && codeFor(dataModel.generals[first]) === "ys005")
      dataModel.moveGeneral(first, false);
    let item, magnet, pos, i;

    for (i = 0; i < generalMagnetList.count; i++) {
      item = generalCardList.itemAt(i);
      if (!item) break;
      if (item.dragging) {
        item.z = 999;
        continue;
      }
      const resultIdx = root.dataModel.resultInt.findIndex(e => Number(e) === i);
      if (i === root.extraIndex) {
        pos = root.mapFromItem(extraSlot, 0, 0);
      } else if (resultIdx !== -1) {
        magnet = resultList.itemAt(resultIdx);
        pos = root.mapFromItem(resultArea, magnet.x, magnet.y);
      } else {
        magnet = generalMagnetList.itemAt(i);
        pos = root.mapFromItem(generalMagnetList.parent, magnet.x, magnet.y);
      }
      item.origX = pos.x;
      item.origY = pos.y;
      item.goBack(true);
    }

    setHegemonyData();
  }

  function updateCompanion(gcard1, gcard2, overwrite) {
    if (Ltk.isCompanionWith(gcard1.modelData, gcard2.modelData)) {
      gcard1.dataModel.hasCompanion = true;
    } else if (overwrite) {
      gcard1.dataModel.hasCompanion = false;
    }
  }

  function setHegemonyData(){
    if (!root.dataModel || !root.dataModel.hegemony) return;

    let item, i;

    // 国战小标记
    const result = root.dataModel.resultInt ?? [];
    const selectedItem = result.slice(0, 2).map(idx => generalCardList.itemAt(idx));

    // 主副将认定
    for (i = 0; i < generalCardList.count; i++) {
      item = generalCardList.itemAt(i);
      item.dataModel.inPosition = 0;
    }
    if (selectedItem[0]) {
      if (selectedItem[0].dataModel.mainMaxHp !== 0) {
        selectedItem[0].dataModel.inPosition = 1;
      } else if (selectedItem[0].dataModel.deputyMaxHp !== 0) {
        selectedItem[0].dataModel.inPosition = -1;
      }
      if (selectedItem[1]) {
        if (selectedItem[1].dataModel.mainMaxHp !== 0) {
          selectedItem[1].dataModel.inPosition = -1;
        } else if (selectedItem[1].dataModel.deputyMaxHp !== 0) {
          selectedItem[1].dataModel.inPosition = 1;
        }
      }
    }

    // 珠联璧合
    for (i = 0; i < generalCardList.count; i++) {
      item = generalCardList.itemAt(i);

      if (selectedItem[0]) { // 有主将
        if (selectedItem[1]) { // 有副将
          if (selectedItem[0] === item) {
            updateCompanion(item, selectedItem[1], true);
          } else if (selectedItem[1] === item) {
            updateCompanion(item, selectedItem[0], true);
          } else {
            item.dataModel.hasCompanion = false;
          }
        } else {
          if (selectedItem[0] !== item) {
            updateCompanion(item, selectedItem[0], true);
          } else {
            for (let j = 0; j < generalCardList.count; j++) {
              updateCompanion(item, generalCardList.itemAt(j), false);
            }
          }
        }
      } else {
        for (let j = 0; j < generalCardList.count; j++) {
          updateCompanion(item, generalCardList.itemAt(j), false);
        }
      }
    }
  }
}
