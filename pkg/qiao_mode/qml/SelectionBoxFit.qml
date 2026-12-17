// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// RoomBase positions dialogs above the dashboard before emitting shown().
// Keep that position where possible, using the full room for tall selections.
QtObject {
  id: layout
  required property Item box
  readonly property real roomHeight: box?.parent?.height ?? 0

  function fit() {
    if (roomHeight <= 16 || box.height <= 0) return;
    box.scale = Math.min(1, (roomHeight - 16) / box.height);
    const inset = (box.height - box.height * box.scale) / 2;
    box.y = Math.max(8 - inset, Math.min(box.y, roomHeight - 8 - box.height + inset));
  }

  onRoomHeightChanged: fit()

  readonly property Connections popup: Connections {
    target: layout.box
    function onShown() { layout.fit(); }
  }
}
