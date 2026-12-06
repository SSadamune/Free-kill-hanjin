import QtQuick

Item {
  id: root
  objectName: "qiaoRobotPersonalityName"
  visible: false

  required property Item photo
  required property string nickname

  Binding {
    target: root.photo
    property: "screenName"
    when: root.nickname !== ""
    value: root.nickname
  }
}
