import QtQuick
import LunarLtk
import LunarLtk.Components

GeneralCardItem {
  id: card
  required property string generalName
  property var scene
  property var personalFactions
  readonly property var appearance: {
    const name = dataModel?.known ? dataModel.name : "";
    const normal = Ltk.roomScene?.generalCardPresentation?.appearanceFor(name);
    if (name && personalFactions !== undefined)
      return { picture: normal?.picture, factions: personalFactions };
    return normal;
  }

  dataModel: Ltk.createGeneralCardModel(generalName)

  GuestCardAppearance {
    card: card
    appearance: card.appearance
    inRoom: true
  }
}
