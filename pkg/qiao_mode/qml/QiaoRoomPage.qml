// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk
import Fk.Pages.Common
import Fk.Widgets as W

RoomPage {
  id: page
  Component { id: waiting; WaitingRoom {} }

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
    // 展开时面板移到房间下，tmpParent 保留对应的座位或旁观者头像。
    readonly property var area: page.gameContent?.areaHandler ?? null
    panel: area?.visible ? area.tmpItem : null
    playerId: area?.tmpParent?.playerid ?? 0
    onTap: button => button.clicked(button)
    onSend: kind => page.gameContent.givePresent(kind, playerId)
  }
}
