// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as Controls
import Fk
import Fk.Pages.Common
import Fk.Widgets as W
import "SkillReferenceLinks.js" as SkillLinks

RoomPage {
  id: page
  Component { id: waiting; WaitingRoom {} }

  // 房间菜单绕过大厅的 customPages。只接管武将一览，切到将池等页面时恢复原绑定。
  Binding {
    property Loader overviewLoader: null
    Component.onCompleted: {
      for (const popup of page.data) {
        if (!(popup instanceof Controls.Popup)) continue;
        overviewLoader = SkillLinks.findChild(popup.contentItem,
          child => child instanceof Loader && "overviewType" in child);
        if (overviewLoader) break;
      }
    }
    target: overviewLoader
    property: "sourceComponent"
    when: overviewLoader?.overviewType === "Generals"
    value: Qt.createComponent("ZiqiaoGeneralsOverview.qml")
  }

  // 与 Lobby.handleEnterRoom 同步设置，再加载原生等候室。开局、返回房间和
  // 继续游戏仍由 RoomPage 切换 gameContent。
  gameComponent: Component {
    W.PageBase {
      signal menuButtonClicked()
      Component.onCompleted: addCallback(Command.EnterRoom, (_, data) => {
        const settings = data[2];
        Config.roomCapacity = data[0];
        Config.roomTimeout = data[1] - 1;
        Config.heg = settings.gameMode.includes("heg_mode");
        Config.headerName = settings.roomName + (settings.roomId === undefined ? "" : "[" + settings.roomId + "]");
        Config.observing = !!settings.isObserver;
        App.setBusy(false);
        page.gameComponent = waiting;
      })
    }
  }

  EggHold {
    // 新版 PlayerActions 自带目标，旁观席的外层 Item 没有 playerid。
    // 内置核心则由展开前的头像提供目标。
    readonly property var area: page.gameContent?.areaHandler ?? null
    panel: area?.visible ? area.tmpItem : null
    playerId: panel?.playerid ?? area?.tmpParent?.playerid ?? 0
    onTap: button => button.clicked(button)
    onSend: kind => page.gameContent.givePresent(kind, playerId)
  }
}
