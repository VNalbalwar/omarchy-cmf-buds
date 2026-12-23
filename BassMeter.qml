import QtQuick
import qs.Commons
import qs.Commons as Commons

// Ultra bass as five rising columns of dots. Click a column to pick its level.
Row {
  id: root

  property int level: 0 // 0 is off
  property color ink: "white"
  readonly property real dot: Style.space(5)
  readonly property real gap: Style.space(3)

  signal picked(int level)

  height: dot * 5 + gap * 4

  Repeater {
    model: 5
    Item {
      id: step
      required property int index
      width: root.width / 5
      height: root.height

      Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        spacing: root.gap
        Repeater {
          model: step.index + 1
          Row {
            spacing: root.gap
            Repeater {
              model: 4
              Rectangle {
                width: root.dot
                height: root.dot
                radius: root.dot / 2
                color: step.index < root.level ? Commons.Color.accent
                  : Qt.alpha(root.ink, area.containsMouse ? 0.34 : 0.16)
                Behavior on color { ColorAnimation { duration: Style.duration(120) } }
              }
            }
          }
        }
      }
      MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked(step.index + 1)
      }
    }
  }
}
