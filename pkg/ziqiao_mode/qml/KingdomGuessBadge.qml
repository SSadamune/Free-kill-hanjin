// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk

Item {
  id: root
  objectName: "ziqiaoKingdomGuess"

  required property Item photo
  required property var options
  property var guesses: []
  property Item popupParent: null
  signal guessed(var kingdoms)

  readonly property bool ownSeat: !Config.observing && photo.playerid === Cpp.self.id
  readonly property bool active: photo.playerid !== 0 && photo.playerid !== -1
    && !ownSeat && !photo.dead && photo.kingdom === "unknown" && (options?.length ?? 0) > 0
  readonly property bool interactive: active && (!photo.dataModel
    || photo.dataModel.state !== "candidate" || !photo.selectable)
  readonly property var currentGuesses: {
    const list = Array.isArray(guesses) ? guesses
      : (typeof guesses === "string" && guesses !== "unknown" ? [guesses] : []);
    const result = [];
    for (const kingdom of list) {
      if (kingdom && kingdom !== "unknown" && (options ?? []).includes(kingdom)
        && !result.includes(kingdom)) result.push(kingdom);
    }
    return result;
  }
  readonly property string displayText: currentGuesses.length === 0
    ? "？" : currentGuesses.map(labelFor).join("")
  readonly property alias popupMenu: menu

  x: 1
  y: 1
  width: Math.max(22, currentGuesses.length * 19 + 4)
  height: 22
  z: 12
  visible: active
  enabled: interactive

  function labelFor(kingdom) {
    if (!kingdom || kingdom === "unknown") return "？";
    if (kingdom === "wild") return "野";
    return Lua.tr(kingdom);
  }

  function iconSourceFor(kingdom) {
    if (!kingdom || kingdom === "unknown") return "";
    const dir = SkinBank.getGeneralCardDir(kingdom);
    return dir ? dir + kingdom : "";
  }

  function toggle(kingdom) {
    const next = currentGuesses.slice();
    if (!kingdom || kingdom === "unknown") {
      next.length = 0;
    } else {
      const index = next.indexOf(kingdom);
      if (index >= 0) next.splice(index, 1);
      else next.push(kingdom);
    }
    root.guessed(next);
  }

  function openMenu() {
    if (!interactive) return;
    const host = popupParent ?? Controls.Overlay.overlay ?? photo.parent;
    if (!host) return;
    menu.parent = host;
    const widthHint = Math.max(34, menu.implicitWidth);
    const heightHint = Math.max(30, menu.implicitHeight);
    const below = host.mapFromItem(root, 0, root.height + 2);
    const maxX = Math.max(0, host.width - widthHint - 4);
    const maxY = Math.max(0, host.height - heightHint - 4);
    let targetY = below.y;
    if (targetY > maxY) {
      targetY = Math.max(0, host.mapFromItem(root, 0, -heightHint - 2).y);
    }
    menu.x = Math.max(0, Math.min(below.x, maxX));
    menu.y = Math.max(0, Math.min(targetY, maxY));
    menu.open();
  }

  onActiveChanged: if (!active && menu.visible) menu.close()
  onInteractiveChanged: if (!interactive && menu.visible) menu.close()

  Connections {
    target: root.photo
    function onKingdomChanged() {
      if (root.photo.kingdom !== "unknown") {
        menu.close();
        if (root.currentGuesses.length > 0) root.guessed([]);
      }
    }
  }

  Rectangle {
    anchors.fill: parent
    radius: 4
    color: root.currentGuesses.length === 0
      ? (hover.hovered ? "#cc342d24" : "#b824201a")
      : "#e624201a"
    border.width: 1
    border.color: root.currentGuesses.length === 0
      ? (hover.hovered ? "#d9b477" : "#88a6967a")
      : "#d9b477"

    Row {
      id: badgeIcons
      objectName: "ziqiaoKingdomGuessIcon"
      anchors.centerIn: parent
      spacing: 1

      Repeater {
        model: root.currentGuesses

        Image {
          required property string modelData
          width: 19
          height: 19
          fillMode: Image.PreserveAspectFit
          source: root.iconSourceFor(modelData)
        }
      }
    }

    Text {
      id: badgeLabel
      objectName: "ziqiaoKingdomGuessText"
      anchors.centerIn: parent
      visible: root.currentGuesses.length === 0
      text: "？"
      color: "#f3e5c2"
      font.pixelSize: 13
      font.bold: true
      style: Text.Outline
      styleColor: "#1a1714"
    }
  }

  HoverHandler {
    id: hover
    enabled: root.interactive
    cursorShape: Qt.PointingHandCursor
  }

  MouseArea {
    objectName: "ziqiaoKingdomGuessTrigger"
    anchors.fill: parent
    enabled: root.interactive
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      if (menu.visible) menu.close();
      else root.openMenu();
    }
  }

  Controls.Popup {
    id: menu
    objectName: "ziqiaoKingdomGuessMenu"
    padding: 3
    closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
    background: Rectangle {
      radius: 5
      color: "#ee26221c"
      border.width: 1
      border.color: "#a6967a"
    }

    contentItem: Column {
      spacing: 2

      Repeater {
        id: optionRepeater
        model: root.options

        Rectangle {
          id: optionItem
          required property string modelData
          objectName: "ziqiaoKingdomGuessOption_" + modelData
          readonly property string kingdom: modelData
          readonly property bool selected: root.currentGuesses.includes(modelData)
          width: 28
          height: 24
          radius: 4
          color: selected ? "#cc5b4a30" : (optionArea.containsMouse ? "#aa3f3629" : "#66312a21")
          border.width: 1
          border.color: selected ? "#f0cf88" : "#66a6967a"

          Image {
            id: optionIcon
            anchors.centerIn: parent
            width: 19
            height: 19
            fillMode: Image.PreserveAspectFit
            visible: optionItem.modelData !== "unknown" && status === Image.Ready
            source: root.iconSourceFor(optionItem.modelData)
          }

          Text {
            anchors.centerIn: parent
            visible: optionItem.modelData === "unknown" || optionIcon.status !== Image.Ready
            text: root.labelFor(optionItem.modelData)
            color: "#f3e5c2"
            font.pixelSize: 13
            font.bold: true
            style: Text.Outline
            styleColor: "#1a1714"
          }

          MouseArea {
            id: optionArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggle(optionItem.modelData)
          }
        }
      }
    }
  }
}
