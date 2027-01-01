// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk

Item {
  id: frame
  required property Item photo
  anchors.horizontalCenter: parent.horizontalCenter
  anchors.horizontalCenterOffset: -0.15
  // 挂在分隔图内，纵向位置按整张武将牌的坐标计算。
  y: 8 - parent.y
  width: 19
  height: 74
  readonly property bool hasDeputy: !!photo?.deputyGeneral && photo.deputyGeneral !== "unknown"
  visible: hasDeputy

  // 势力框跟随角色公开势力，不从暗置武将反推势力。
  readonly property string faction: ["wei", "shu", "wu", "qun", "han", "jin", "god", "wild"]
    .includes(photo?.kingdom) ? photo.kingdom : ""

  function lookup(key) {
    return SkinBank.searchPkgResourceWithExtension("ziqiao_hanjin", "/image/photo/deputy/", key) ?? "";
  }

  component FrameImage: Image {
    anchors.fill: parent
    // 九张原图共用 709×709 画布；不指定 sourceSize，以原始像素裁取。
    sourceClipRect: Qt.rect(252, 51, 164, 628)
    fillMode: Image.PreserveAspectFit
    mipmap: true
  }

  FrameImage {
    id: primary
    source: frame.hasDeputy && frame.faction ? frame.lookup(frame.faction) : ""
  }

  FrameImage {
    source: frame.hasDeputy && (primary.status === Image.Null || primary.status === Image.Error)
      ? frame.lookup("unknown") : ""
  }
}
