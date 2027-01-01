// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

ZiqiaoCardSelectionBox {
  id: root

  required property var cards
  required property int maxGain

  kind: "poxi"
  groups: [["弃牌堆", cards]]
  poxiType: "AskForCardsChosen"
  maximum: maxGain
  extra: ({ min: 0, max: maxGain, prompt: "#ziqiao__skill_wu015a_2-gain" })
}
