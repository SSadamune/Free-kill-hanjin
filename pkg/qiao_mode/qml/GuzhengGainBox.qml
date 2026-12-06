// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

QiaoCardSelectionBox {
  id: root

  required property var cards
  required property int maxGain

  kind: "poxi"
  groups: [["弃牌堆", cards]]
  poxiType: "AskForCardsChosen"
  maximum: maxGain
  initialCount: maxGain
  extra: ({ min: 0, max: maxGain, prompt: "#qiao__skill_wu015a_2-gain" })
}
