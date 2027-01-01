// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Fk
import "PortraitFraming.js" as PortraitFraming

// 在原生 PhotoBase 的双倍分辨率图层内拼接，随主副将各自的 Image 进入遮罩。
Item {
  id: portrait
  required property url source
  required property var frames
  readonly property url topPicture: {
    const id = PortraitFraming.groupId(source);
    return id ? (SkinBank.getGeneralExtraPic(id, "portraitTop/") ?? "") : "";
  }
  clip: true

  Item {
    width: 103
    height: 332
    transform: Scale { xScale: portrait.width / 103; yScale: portrait.height / 332 }

    Repeater {
      model: portrait.frames
      delegate: Item {
        id: panel
        required property int index
        required property var modelData
        readonly property real topY: portrait.frames?.[index - 1]?.[3] ?? 0
        readonly property real bottomY: modelData[3] ?? 332
        readonly property real angle: Math.atan(modelData[4] ?? 0) * 180 / Math.PI
        readonly property real zoom: 103 / modelData[2]
        z: -index

        // 上一段覆盖下一段。旋转裁剪框后反向旋转原画，使人物保持直立。
        Item {
          width: 340
          height: 332
          x: 51.5 - width / 2
          y: panel.bottomY - height
          transformOrigin: Item.Bottom
          rotation: panel.angle
          clip: true
          // PhotoBase 隐藏原图层供遮罩采样，隐式 layer 会随之隐藏。
          // 斜切段显式取纹理再旋转，末段直接绘制。
          ShaderEffectSource {
            anchors.fill: parent
            sourceItem: panel.angle !== 0 ? slice : null
            hideSource: true
          }
          Item {
            id: slice
            anchors.fill: parent
            Item {
              x: parent.width / 2
              y: parent.height
              transformOrigin: Item.TopLeft
              rotation: -panel.angle
              Image {
                source: portrait.source
                x: -panel.modelData[0] * panel.zoom
                y: panel.topY - panel.bottomY - panel.modelData[1] * panel.zoom
                width: 250 * panel.zoom
                height: 292 * panel.zoom
              }
              // 上段小脸的增强图覆盖原画，沿用同一斜切框。缺图或加载失败时保留原画。
              Image {
                objectName: "ziqiaoPortraitDetail"
                source: panel.index === 0 ? portrait.topPicture : ""
                visible: status === Image.Ready
                x: -51.5
                y: -panel.bottomY
                width: 103
                height: panel.bottomY + 51.5 * Math.abs(panel.modelData[4] ?? 0)
                fillMode: Image.PreserveAspectCrop
                clip: true
              }
            }
          }
        }
        Rectangle {
          visible: panel.bottomY < 332
          width: 130
          height: 2.8
          x: 51.5 - width / 2
          y: panel.bottomY - height / 2
          rotation: panel.angle
          color: "#36261c"
          Rectangle { anchors.centerIn: parent; width: parent.width; height: 1.5; color: "#dbba79" }
        }
      }
    }
  }
}
