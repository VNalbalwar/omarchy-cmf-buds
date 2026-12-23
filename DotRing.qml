import QtQuick
import qs.Commons

// A battery level as a ring of dots, filled clockwise from the top.
Item {
  id: root

  property int level: 0
  property color ink: "white"
  property color lit: ink
  readonly property int dots: 28
  readonly property real dot: Math.max(2, Style.space(4))

  implicitWidth: Style.space(72)
  implicitHeight: implicitWidth

  Repeater {
    model: root.dots
    Rectangle {
      required property int index
      readonly property real angle: index / root.dots * 2 * Math.PI - Math.PI / 2
      readonly property bool on: index < Math.round(root.level / 100 * root.dots)
      width: root.dot
      height: root.dot
      radius: root.dot / 2
      x: root.width / 2 + Math.cos(angle) * (root.width - root.dot) / 2 - width / 2
      y: root.height / 2 + Math.sin(angle) * (root.height - root.dot) / 2 - height / 2
      color: on ? root.lit : Qt.alpha(root.ink, 0.16)
      Behavior on color { ColorAnimation { duration: Style.duration(180) } }
    }
  }
}
