// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import LunarLtk
import LunarLtk.Pages.Popups

ChooseGeneralBox {
  id: root

  // The native buttons expect roomScene in their context. CustomDialog creates
  // this box outside the room's QML context, so supply the current room here.
  readonly property Item roomScene: Ltk.roomScene
  title.font.pixelSize: dataModel.promptText.includes("\n") ? 14 : 18

  SelectionBoxFit { box: root }
  SelectionGeneralTooltip { box: root }

  SelectionAscensionBadges {
    cards: root.generalCardList
    selectionModel: root.dataModel
    eligible: root.dataModel.extraData.ascensions ?? ({})
    loyaltyEligible: root.dataModel.extraData.loyaltyAscensions ?? ({})
    yingqiPairs: root.dataModel.extraData.yingqiPairs ?? ({})
    yingqiBonuses: root.dataModel.extraData.yingqiBonuses ?? ({})
    pairing: root.dataModel.extraData.pairing ?? ({})
    displayFactions: root.roomScene?.displayCardFactions ?? ({})
  }
}
