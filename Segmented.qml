import QtQuick
import qs.Commons

// One track, one choice. The highlight slides to the current value.
Rectangle {
  id: root

  // [{ value, label, icon (optional) }]
  property var options: []
  property var value
  property color ink: "white"
  property color paper: "black"
  readonly property bool tall: options.length > 0 && options[0].icon !== undefined
  readonly property real inset: Style.space(3)
  readonly property real cell: options.length ? (width - inset * 2) / options.length : 0
  readonly property int current: {
    for (var i = 0; i < options.length; i++) if (options[i].value === value) return i
    return -1
  }

  signal picked(var value)

  implicitHeight: tall ? Style.space(58) : Style.space(32)
  radius: Style.cornerRadius > 0 ? Math.min(height / 2, Style.space(16)) : 0
  color: Qt.alpha(ink, 0.07)

  Rectangle {
    visible: root.current >= 0
    x: root.inset + root.cell * (root.mirrored ? root.options.length - 1 - root.current : root.current)
    y: root.inset
    width: root.cell
    height: root.height - root.inset * 2
    radius: Math.max(0, root.radius - root.inset)
    color: root.ink
    Behavior on x { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
  }

  readonly property bool mirrored: LayoutMirroring.enabled

  Row {
    x: root.inset
    y: root.inset
    Repeater {
      model: root.options
      Item {
        id: segment
        required property var modelData
        required property int index
        readonly property color tone: root.current === index ? root.paper : root.ink
        width: root.cell
        height: root.height - root.inset * 2

        Rectangle {
          anchors.fill: parent
          radius: Math.max(0, root.radius - root.inset)
          color: Qt.alpha(root.ink, area.containsMouse && root.current !== segment.index ? 0.08 : 0)
        }
        Column {
          anchors.centerIn: parent
          width: parent.width
          spacing: Style.space(3)
          Text {
            visible: root.tall
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: segment.modelData.icon || ""
            color: segment.tone
            font.family: Style.font.family
            font.pixelSize: Style.font.icon
          }
          Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: segment.modelData.label
            color: segment.tone
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }
        MouseArea {
          id: area
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.picked(segment.modelData.value)
        }
      }
    }
  }
}
