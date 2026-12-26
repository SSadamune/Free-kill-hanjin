// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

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

  SelectionBoxFit { box: root }
  SelectionGeneralTooltip { box: root }

  SelectionAscensionBadges {
    cards: generalCardList
    selectionModel: root.dataModel
    eligible: root.dataModel.extraData.ascensions ?? ({})
    loyaltyEligible: root.dataModel.extraData.loyaltyAscensions ?? ({})
    yingqiPairs: root.dataModel.extraData.yingqiPairs ?? ({})
    yingqiBonuses: root.dataModel.extraData.yingqiBonuses ?? ({})
    pairing: root.dataModel.extraData.pairing ?? ({})
    displayFactions: root.scene?.displayCardFactions ?? ({})
  }

  property var draggingCard: null

  property bool waitingForRedraw: false

  readonly property bool twoRows: dataModel.generals.length > 8
  readonly property int columns: twoRows ? Math.ceil(dataModel.generals.length / 2) : dataModel.generals.length
  readonly property int cardHeight: 130
  readonly property int redrawHeight: 26
  readonly property int redrawGap: 2
  property int firstRowExtra: 0
  property int secondRowExtra: 0

  // Only a redrawable slot can receive another redrawable card. Keep its
  // row stable after a redraw, even if the replacement loses the button.
  Component.onCompleted: {
    const { offers, guests } = dataModel.extraData;
    if (!guests?.length) return;
    offers.forEach((name, index) => {
      if (!guests.includes(name)) return;
      if (index < columns) firstRowExtra = redrawHeight + redrawGap;
      else secondRowExtra = redrawHeight + redrawGap;
    });
    body.forceLayout();
  }

  onShown: arrangeCards()

  function updateData(message) {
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
      item.dataModel = root.dataModel.generalDict[idx];
      arrangeCards();
    }
  }

  Component {
    id: freeAssignment
    QiaoFreeAssign {}
  }

  title.text: dataModel.promptText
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
      width: Math.max(3, root.columns) * 97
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
      width: parent.width
      // A selected guest keeps its redraw button below the card.
      height: root.cardHeight + Math.max(root.firstRowExtra, root.secondRowExtra) + 12

      Row {
        id: resultArea
        anchors.horizontalCenter: parent.horizontalCenter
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
      }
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
          enabled: root.dataModel.canConvert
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
          enabled: !root.waitingForRedraw && root.dataModel.feasible;

          onClicked: root.dataModel.accepted();
        }

        MetroButton {
          id: detailBtn
          enabled: root.dataModel.result?.length > 0
          text: Lua.tr("Show General Detail")
          onClicked: root.scene.showInfoPopup(
            Qt.createComponent("LunarLtk.Pages.InfoPopups", "GeneralDetail"),
            { generals: root.dataModel.result }
          );
        }
      }
    }
  }

  Repeater {
    id: generalCardList
    model: root.dataModel.generals.length

    QiaoGeneralCard {
      id: card
      readonly property string modelData: dataModel.name
      required property int index
      dataModel: root.dataModel.generalDict[index]
      generalName: dataModel.name
      selectable: {
        const result = root.dataModel.resultInt?.map(e => Number(e));
        if (result) {
          return result.includes(index) || root.dataModel.generalFilter(index);
        }
        return false;
      }
      draggable: !root.draggingCard || root.draggingCard === this

      MetroButton {
        // The card may be dimmed or moving between the offer and result areas.
        // Keep its action independently clickable and attached to its position.
        parent: root
        readonly property string original: root.dataModel.extraData.offers[card.index]
        x: card.x + (card.width - width) / 2
        y: card.y + card.height + root.redrawGap
        width: 66
        height: root.redrawHeight
        z: 4
        visible: !card.dragging && (root.dataModel.extraData.guests || []).indexOf?.(original) >= 0
        enabled: !root.waitingForRedraw
        text: "重抽"
        onClicked: {
          root.waitingForRedraw = true;
          ClientInstance.notifyServer("PushRequest", "updatemini,redraw," + (card.index + 1) + "," + original);
        }
      }

      onClicked: {
        if (!selectable) return;
        root.dataModel.selectGeneralCard(index);
        root.arrangeCards();
      }

      onRightClicked: {
        if (root.freeAssignmentEnabled) {
          root.scene.showInfoPopup(freeAssignment, {
            dataModel: root.dataModel, index,
          });
        }
      }

      opacity: dragging ? 0.5 : 1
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
      if (diff < 50) {
        root.dataModel.moveGeneral(index, true, idx);
      } else {
        root.dataModel.moveGeneral(index, false);
      }
    } else {
      root.dataModel.moveGeneral(index, false);
    }
  }

  function arrangeCards() {
    if (!root.dataModel) return;
    let item, magnet, pos, i;

    for (i = 0; i < generalMagnetList.count; i++) {
      item = generalCardList.itemAt(i);
      if (!item) break;
      if (item.dragging) {
        item.z = 999;
        continue;
      }
      const resultIdx = root.dataModel.resultInt.findIndex(e => Number(e) === i);
      if (resultIdx !== -1) {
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
