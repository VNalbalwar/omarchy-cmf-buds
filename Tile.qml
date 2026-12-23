import QtQuick
import qs.Commons

// A pressable tile: inked when on. With an icon it stacks icon over label.
Rectangle {
  id: root

  property string icon: ""
  property string label: ""
  property bool on: false
  property color ink: "white"
  property color paper: "black"
  readonly property color tone: on ? paper : ink

  signal clicked()

  implicitHeight: icon ? Style.space(60) : Style.space(32)
  radius: Style.cornerRadius > 0 ? Math.min(height / 2, Style.space(14)) : 0
  color: on ? ink : Qt.alpha(ink, area.containsMouse ? 0.14 : 0.07)
  scale: area.pressed ? 0.97 : 1
  Behavior on color { ColorAnimation { duration: Style.duration(120) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(100); easing.type: Easing.OutCubic } }

  Column {
    anchors.centerIn: parent
    width: parent.width - Style.space(8)
    spacing: Style.space(4)
    Text {
      visible: root.icon !== ""
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: root.icon
      color: root.tone
      font.family: Style.font.family
      font.pixelSize: Style.font.icon
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.WordWrap
      maximumLineCount: 2
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: root.label
      color: root.tone
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
