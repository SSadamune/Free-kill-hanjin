// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk.Components.Common
import LunarLtk
import LunarLtk.Components

pragma ComponentBehavior: Bound

Column {
  id: root
  required property var draft
  required property bool busy
  required property bool exchanging
  required property int exchangeCount
  readonly property var opening: draft?.opening
  // Mediator.commandGot 的 variant 会把操作和手牌传成 Qt 序列，空表也可能是 {}。
  readonly property var choices: Array.from(draft?.actions ?? [])
  signal operate(string action)
  signal cancelExchange()
  spacing: 4

  function caption() {
    if (draft?.reason) return draft.reason;
    if (draft?.pending) return "移去嵇康发动〖任我〗，或拒绝发动继续选将";
    if (exchanging) return "护民　选取技能描述含“伤害”且可用势力互不重合的武将";
    if (opening?.running) return "谦示　基本牌不足两张，可以展示整手并重摸";
    if (choices.includes("reforge")) return "无法组成双将，可以展示候选并重铸";
    if (draft?.renwo) return "任我　可以选用禁选势力的武将";
    return "";
  }

  Text {
    id: notice
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    font.pixelSize: 16
    color: "#f5da92"
    wrapMode: Text.Wrap
    readonly property string seat: root.draft?.rotated ? "你现在是 " + root.draft.seat + " 号位" : ""
    readonly property string info: root.caption()
    text: [seat, info].filter(s => s.length > 0).join("　")
    visible: text.length > 0
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    visible: !!root.opening
    enabled: false
    spacing: 4
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: "起始手牌\n" + (root.opening?.fixed ? "已保留" : "手气卡 " + (root.opening?.luck ?? 0))
      font.pixelSize: 15
      color: "#f1e7cc"
    }
    Repeater {
      model: Array.from(root.opening?.hand ?? [])
      delegate: CardItem {
        required property int modelData
        cardScale: Math.min(0.68, (root.width - 100) / (Math.max(root.opening?.hand?.length ?? 0, 1) * 98))
        showDetail: false
        selectable: true
        autoBack: false
        dataModel: Ltk.createCardModel(modelData, { known: true })
      }
    }
  }

  Flow {
    width: root.width
    x: (width - childrenRect.width) / 2
    spacing: 8
    layoutDirection: Qt.LeftToRight
    Repeater {
      model: root.exchanging ? ["ys002", "cancel"] : root.choices.filter(x =>
        !["ys001", "ys002", "ys003", "ys004"].includes(x))
      delegate: MetroButton {
        required property string modelData
        objectName: "qiaoYinshiAction-" + modelData
        enabled: !root.busy
        height: root.draft?.pending ? 36 : 31
        width: title.implicitWidth + (root.draft?.pending ? 36 : 16)
        text: ({
          ys006: "发动任我", decline: "拒绝发动", reforge: "展示并重铸",
          ys002: "确认换将（" + root.exchangeCount + "）", cancel: "取消",
          keep: "保留这手", luck: "使用手气卡", stop: "结束〖谦示〗",
          qianshi: root.opening?.running ? "继续〖谦示〗" : "发动〖谦示〗"
        })[modelData] ?? modelData
        onClicked: {
          if (modelData === "cancel") root.cancelExchange();
          else root.operate(modelData);
        }
      }
    }
  }
}
