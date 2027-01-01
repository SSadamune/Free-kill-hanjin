// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk

Text {
  property int cards: 0
  property int targets: 0

  text: [cards > 0 ? Lua.tr("ziqiao_choose_more_cards").replace("%arg", cards) : "",
    targets > 0 ? Lua.tr("ziqiao_choose_more_targets").replace("%arg", targets) : ""]
    .filter(Boolean).join("　")
  color: "#ff5353"
  font.family: Config.libianName
  font.pixelSize: 18
  font.bold: true
  style: Text.Outline
  styleColor: "#321515"
  horizontalAlignment: Text.AlignHCenter
  textFormat: Text.PlainText
  wrapMode: Text.Wrap
  visible: text !== ""
}
