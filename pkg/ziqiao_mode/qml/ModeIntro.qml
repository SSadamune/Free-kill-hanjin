pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Fk
import Fk.Pages.Lobby as Lobby
import Fk.Widgets as W

Text {
  id: root

  required property string description
  required property string modeName
  required property bool lockedMode
  required property int fixedCapacity
  property Item lobby: null
  property Item playerCountRow: null
  readonly property bool activeForMode: lobby?.config?.gameMode === modeName
  readonly property bool locksPlayerCount: activeForMode && fixedCapacity > 0

  Layout.fillWidth: true
  text: description
  textFormat: Text.StyledText
  color: Config.inkColor
  linkColor: Config.accentColor
  font.pixelSize: 16
  wrapMode: Text.Wrap
  onLinkActivated: link => Qt.openUrlExternally(link)

  HoverHandler {
    cursorShape: root.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
  }

  function findChild(item, matches) {
    if (matches(item)) return item;
    for (const child of item.children) {
      const found = findChild(child, matches);
      if (found) return found;
    }
    return null;
  }

  Component.onCompleted: {
    if (!lockedMode) return;
    // The stock lobby uses its room settings page's spin row to send capacity.
    for (let item = parent; item; item = item.parent) {
      if (!(item instanceof Lobby.CreateRoom)) continue;
      lobby = item;
      const generalSettings = findChild(item, child => child instanceof Lobby.RoomGeneralSettings);
      if (generalSettings) {
        playerCountRow = findChild(generalSettings, child =>
          child instanceof W.SpinRow && child.title === Lua.tr("Player num"));
      }
      break;
    }
    Qt.callLater(updateRoomSettings);
  }

  Binding {
    target: root.playerCountRow
    property: "enabled"
    when: root.playerCountRow !== null && root.locksPlayerCount
    value: false
  }

  Connections {
    target: root.lockedMode ? Config : null
    function onCurSchemeChanged() { Qt.callLater(root.updateRoomSettings); }
  }

  function updateRoomSettings() {
    if (activeForMode && playerCountRow) {
      // CreateRoom expands these same per-package lists when it sends the request.
      lobby.config.ziqiaoLockedBanScheme = Config.curScheme;
      lobby.config.ziqiaoLockedHiddenPacks = Config.serverHiddenPacks;
      if (locksPlayerCount) playerCountRow.value = fixedCapacity;
      lobby.updateFeasible();
    }
  }
}
