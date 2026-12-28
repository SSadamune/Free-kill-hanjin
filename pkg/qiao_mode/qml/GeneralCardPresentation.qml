// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk
import Fk.Components.Common as Common
import LunarLtk
import LunarLtk.Components as Components
import LunarLtk.Components.Photo as PhotoParts
import "GuestIllustration.js" as GuestIllustration
import "PortraitFraming.js" as PortraitFraming

QtObject {
  id: root
  required property bool enabledInContext
  property var factions: ({})
  property var registeredGuests: ({})
  property bool inRoom: false
  readonly property var spyCovers: Lua.ev('require("packages.qiao.pkg.qiao_mode.rules.special_identity").covers') ?? ({})

  function sanitizeFactions(list) {
    const result = [];
    if (!list || typeof list === "string" || typeof list.length !== "number") return result;
    for (let i = 0; i < list.length; ++i) {
      const item = list[i];
      if (typeof item === "string" && item.length > 0 && !result.includes(item))
        result.push(item);
    }
    return result;
  }

  function printedFactions(name) {
    const printed = Ltk.getGeneralData(name);
    if (printed.kingdom === "wild") return ["wild"];
    const key = JSON.stringify(name);
    const extra = Lua.ev(`Fk.generals[${key}] and Fk.generals[${key}].qiaoKingdoms and json.encode(Fk.generals[${key}].qiaoKingdoms)`);
    let list;
    if (typeof extra === "string" && extra.length > 0) {
      try { list = JSON.parse(extra); } catch (e) { list = null; }
    }
    return sanitizeFactions(Array.isArray(list) ? list : [printed.kingdom, printed.subkingdom]);
  }

  function appearanceFor(name) {
    if (!name || name === "anjiang") return { factions: [] };
    const cover = spyCovers[name];
    if (cover) {
      return { factions: [Ltk.getGeneralData(name).kingdom], cover: cover };
    }
    if (/^qiao_heg__ys00[1-6]$/.test(name))
      return { picture: GuestIllustration.picture(name, enabledInContext), factions: [] };
    if (inRoom) {
      const resolved = factions?.[name];
      return {
        picture: GuestIllustration.picture(name, enabledInContext),
        factions: resolved === undefined ? printedFactions(name) : sanitizeFactions(resolved),
      };
    }
    const guests = enabledInContext ? sanitizeFactions(registeredGuests?.[name]) : [];
    return {
      picture: GuestIllustration.picture(name, guests.length > 0),
      factions: guests.length > 0 ? guests : printedFactions(name),
    };
  }

  // Core and utility create their delegates dynamically. Attach once at the
  // room's visual roots, including the separate overlay used by info popups.
  function watch(item) {
    if (!(item instanceof Item) || item.objectName === "qiaoAppearanceWatcher") return;
    if (item instanceof Components.GeneralCardItem) {
      if (!item.children.some(child => child instanceof GuestCardAppearance))
        fullCard.createObject(item, { card: item });
    } else if (item instanceof Components.CompactGeneralCardItem) {
      if (item.children.some(child => child.objectName === "qiaoCompactGeneralArtwork")) return;
      const art = item.children.find(child => child instanceof Image && "useSmallPic" in child);
      if (art) compactCard.createObject(item, { card: item, art });
    } else if (item instanceof Components.PhotoBase) {
      const layer = item.children.find(child => child.maskSource === item.photoMask)?.source;
      if (!layer || item.children.some(child => child.objectName === "qiaoGuestPortrait")) return;
      const portraits = layer.children.filter(child => child instanceof Image);
      const skins = layer.children.filter(child => child instanceof PhotoParts.SkinMedia);
      if (portraits.length === 2)
        portraits.forEach((art, index) => portrait.createObject(item,
          { photo: item, art, skin: skins[index] ?? null, deputy: index === 1 }));
    } else if (item instanceof Components.CardItem) {
      if (!item.children.some(child => child.objectName === "qiaoGeneralCardArtwork"))
        generalAsCard.createObject(item, { card: item });
    } else if (inRoom && item instanceof Common.Avatar && item.parent?.parent?.modelData?._general !== undefined) {
      if (!item.children.some(child => child.objectName === "qiaoCompactGeneralArtwork"))
        compactCard.createObject(item, { art: item, skillAvatar: true });
    } else if (!(item instanceof Image || item instanceof Text)) {
      if (!item.children.some(child => child.objectName === "qiaoAppearanceWatcher"))
        containerWatcher.createObject(item);
      watchChildren(item);
    }
  }

  function watchChildren(item) {
    for (const child of item?.children ?? []) watch(child);
  }

  readonly property Component containerWatcher: Component {
    Item {
      id: watcher
      objectName: "qiaoAppearanceWatcher"
      function scan() { root.watchChildren(parent); }
      Connections {
        target: watcher.parent
        function onChildrenChanged() { Qt.callLater(watcher.scan); }
      }
    }
  }

  readonly property Component fullCard: Component {
    GuestCardAppearance {
      appearance: root.appearanceFor(card.dataModel?.known ? card.dataModel.name : "")
      inRoom: root.inRoom
      z: 1
    }
  }

  readonly property Component compactCard: Component {
    Item {
      id: compact
      objectName: "qiaoCompactGeneralArtwork"
      property Item card: null
      required property Image art
      property bool skillAvatar: false
      readonly property string name: skillAvatar ? art.general
        : (card?.dataModel?.known ? card.dataModel.name : "")
      readonly property var appearance: root.appearanceFor(name)
      readonly property Binding source: Binding {
        target: compact.art
        property: "source"
        when: compact.name !== ""
        value: compact.appearance.picture
          ?? SkinBank.getGeneralExtraPic(compact.name, "avatar/")
          ?? SkinBank.getGeneralPicture(compact.name)
      }
      readonly property Binding crop: Binding {
        target: compact.art
        property: "sourceClipRect"
        when: !!compact.appearance.picture
        value: Qt.rect(0, 0, 0, 0)
      }
      readonly property Binding fill: Binding {
        target: compact.art
        property: "fillMode"
        when: !!compact.appearance.picture
        value: Image.PreserveAspectCrop
      }
      GuestFactionBadges {
        visible: root.inRoom
        standalone: true
        badgeSize: compact.skillAvatar ? 13 : 17
        factions: compact.appearance.factions
      }
    }
  }

  readonly property Component portrait: Component {
    Item {
      id: portraitArtwork
      objectName: "qiaoGuestPortrait"
      required property Item photo
      required property Image art
      property Item skin: null
      required property bool deputy
      readonly property string name: deputy ? photo.deputyGeneral : photo.general
      readonly property var appearance: root.appearanceFor(name)
      x: photo.photoMask.x + (deputy ? photo.photoMask.width / 2 : 0)
      y: photo.photoMask.y
      z: 1
      Binding {
        target: portraitArtwork.art
        property: "source"
        // Qt 6.10 can leave the previous guest image in the native Image
        // when a conditional override is released after concealing a general.
        value: {
          const name = portraitArtwork.name;
          if (!name) return "";
          if (name === "anjiang") return SkinBank.getGeneralPicture(name);
          const usesDualArt = portraitArtwork.deputy || !!portraitArtwork.photo.deputyGeneral;
          return portraitArtwork.appearance.picture
            ?? (usesDualArt ? SkinBank.getGeneralExtraPic(name, "dual/") : undefined)
            ?? SkinBank.getGeneralPicture(name);
        }
      }
      readonly property bool split: root.inRoom && !!photo.deputyGeneral
      readonly property var frames: split ? PortraitFraming.groupFrames(art.source) : null
      // 进入原生图片图层，复用圆角、阵亡变色和姓名覆盖层。
      Loader {
        parent: portraitArtwork.art
        anchors.fill: parent
        active: !!portraitArtwork.frames
        sourceComponent: MultiPortrait {
          source: portraitArtwork.art.source
          frames: portraitArtwork.frames
        }
      }
      Binding {
        target: portraitArtwork.art
        property: "sourceClipRect"
        when: portraitArtwork.split
        value: PortraitFraming.clipRect(portraitArtwork.art.source)
      }
      Binding {
        target: portraitArtwork.skin
        property: "visible"
        when: root.inRoom && portraitArtwork.skin !== null
        value: false
      }
      GuestFactionBadges {
        // The battlefield Photo already shows the character's native faction.
        visible: root.inRoom && !(portraitArtwork.photo instanceof Components.Photo)
        standalone: true
        badgeSize: portraitArtwork.photo.deputyGeneral ? 15 : 19
        factions: portraitArtwork.appearance.factions
      }
    }
  }

  readonly property Component generalAsCard: Component {
    Item {
      id: illustration
      objectName: "qiaoGeneralCardArtwork"
      required property Item card
      readonly property string graphic: card.dataModel?.picName ?? ""
      readonly property string generalName: card.dataModel?.known && graphic.startsWith("general:")
        ? graphic.slice(8) : ""
      readonly property var appearance: root.appearanceFor(generalName)
      Binding {
        target: illustration.card
        property: "cardFrontSource"
        when: illustration.generalName !== ""
        value: illustration.appearance.picture ?? SkinBank.getGeneralPicture(illustration.generalName)
      }
      GuestFactionBadges {
        // Poker-style cards use the left corner for suit and rank.
        x: illustration.card.width - 38 * (illustration.card.cardScale ?? 1)
        visible: root.inRoom
        standalone: true
        badgeSize: 14 * (illustration.card.cardScale ?? 1)
        factions: illustration.appearance.factions
      }
    }
  }
}
