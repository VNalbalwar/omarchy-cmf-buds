import QtQuick
import qs.Commons
import qs.Commons as Commons

// Everything inside the popup. It only draws `buds` and asks for changes.
Column {
  id: root

  property var buds: ({})
  property string title: ""
  property bool ready: false
  property bool failed: false
  // Address of the earbuds these controls belong to. The ring confirmation is
  // tied to it, so a second click can never ring a different pair.
  property string address: ""
  property string armedFor: ""
  readonly property bool ringArmed: armedFor !== "" && armedFor === address
  onAddressChanged: armedFor = ""

  readonly property color ink: Commons.Color.popups.text
  readonly property color paper: Commons.Color.popups.background
  readonly property var battery: buds.battery || ({})
  readonly property bool noiseCancelling: ["low", "mid", "high", "adaptive"].indexOf(buds.anc) >= 0
  readonly property int bassLevel: buds.bass && buds.bass.on ? buds.bass.level : 0
  readonly property real gap: Style.space(6)

  signal change(string name, var value)
  signal retry()

  function reset() { armedFor = "" }
  function percent(level) { return strings.t("percent").arg(Commons.I18n.formatNumber(level)) }

  // Ids are the earbuds' own; the order is the one the phone app uses.
  readonly property var eqPresets: [
    { id: 0, key: "eq.dirac" }, { id: 3, key: "eq.pop" }, { id: 1, key: "eq.rock" },
    { id: 5, key: "eq.classical" }, { id: 2, key: "eq.electronic" }, { id: 4, key: "eq.vocals" },
    { id: 6, key: "eq.custom" }
  ]
  readonly property string summary: {
    if (!ready) return strings.t(failed ? "status.offline" : "status.connecting")
    if (buds.anc === undefined) return strings.t("status.connected")
    if (noiseCancelling) return strings.t("anc.cancel") + " · " + strings.t("anc." + buds.anc)
    return buds.anc === "off" ? strings.t("status.noiseOff") : strings.t("anc.transparency")
  }

  spacing: Style.space(14)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  Timer { id: disarm; interval: 4000; onTriggered: root.armedFor = "" }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.ink
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
  }
  component Heading: Label {
    opacity: 0.55
    font.capitalization: Font.AllUppercase
    font.letterSpacing: Style.space(1)
  }

  Column {
    width: parent.width
    spacing: Style.space(3)
    Label {
      width: parent.width
      elide: Text.ElideRight
      text: root.title
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }
    Heading { width: parent.width; elide: Text.ElideRight; text: root.summary }
  }

  Label {
    visible: !root.ready && root.failed
    width: parent.width
    wrapMode: Text.WordWrap
    text: strings.t("status.failed")
  }
  Tile {
    visible: !root.ready && root.failed
    width: parent.width
    ink: root.ink; paper: root.paper
    label: strings.t("status.retry")
    onClicked: root.retry()
  }

  Row {
    id: rings
    visible: root.ready
    readonly property var cells: ["left", "right", "single", "case"].filter(function(k) { return root.battery[k] !== undefined })
    width: parent.width

    Repeater {
      model: rings.cells
      Column {
        id: cellColumn
        required property string modelData
        readonly property var cell: root.battery[modelData] || ({ level: 0, charging: false })
        readonly property bool low: cell.level <= 20 && !cell.charging
        width: rings.width / Math.max(1, rings.cells.length)
        spacing: root.gap

        DotRing {
          anchors.horizontalCenter: parent.horizontalCenter
          level: cellColumn.cell.level
          ink: root.ink
          lit: cellColumn.low ? Commons.Color.urgent : Commons.Color.accent
          Label {
            anchors.centerIn: parent
            text: root.percent(cellColumn.cell.level)
            color: cellColumn.low ? Commons.Color.urgent : root.ink
            font.pixelSize: Style.font.body
            font.bold: true
          }
        }
        Heading {
          anchors.horizontalCenter: parent.horizontalCenter
          text: (cellColumn.low ? strings.t("battery.low").arg(strings.t("battery." + cellColumn.modelData)) : strings.t("battery." + cellColumn.modelData))
            + (cellColumn.cell.charging ? " \u{F140B}" : "")
        }
      }
    }
  }

  Column {
    visible: root.ready && root.buds.anc !== undefined
    width: parent.width
    spacing: root.gap

    Heading { text: strings.t("anc.title") }
    Segmented {
      width: parent.width
      ink: root.ink; paper: root.paper
      value: root.noiseCancelling ? "cancel" : root.buds.anc
      options: [
        { value: "cancel", label: strings.t("anc.cancelShort"), icon: "\u{F0A45}" },
        { value: "transparency", label: strings.t("anc.transparency"), icon: "\u{F07C5}" },
        { value: "off", label: strings.t("off"), icon: "\u{F073A}" }
      ]
      onPicked: function(value) {
        if (value !== "cancel") root.change("anc", value)
        else if (!root.noiseCancelling) root.change("anc", "high")
      }
    }
    Segmented {
      visible: root.noiseCancelling
      width: parent.width
      ink: root.ink; paper: root.paper
      value: root.buds.anc
      options: ["low", "mid", "high", "adaptive"].map(function(k) { return { value: k, label: strings.t("anc." + k) } })
      onPicked: function(value) { root.change("anc", value) }
    }
  }

  Column {
    visible: root.ready && root.buds.eq !== undefined
    width: parent.width
    spacing: root.gap

    Heading { text: strings.t("eq.title") }
    // Four on the first row, three wider ones on the second.
    Repeater {
      model: [root.eqPresets.slice(0, 4), root.eqPresets.slice(4)]
      Row {
        id: eqRow
        required property var modelData
        width: parent.width
        spacing: root.gap
        Repeater {
          model: eqRow.modelData
          Tile {
            required property var modelData
            width: (eqRow.width - root.gap * (eqRow.modelData.length - 1)) / eqRow.modelData.length
            ink: root.ink; paper: root.paper
            label: strings.t(modelData.key)
            on: root.buds.eq === modelData.id
            onClicked: root.change("eq", modelData.id)
          }
        }
      }
    }
  }

  Column {
    visible: root.ready && root.buds.bass !== undefined
    width: parent.width
    spacing: root.gap

    Item {
      width: parent.width
      height: bassSwitch.height
      Heading { anchors.verticalCenter: parent.verticalCenter; text: strings.t("bass.title") }
      Tile {
        id: bassSwitch
        anchors.right: parent.right
        width: Style.space(64)
        implicitHeight: Style.space(24)
        ink: root.ink; paper: root.paper
        label: root.bassLevel ? Commons.I18n.formatNumber(root.bassLevel) + " / " + Commons.I18n.formatNumber(5) : strings.t("off")
        // Turns bass off, or back on at the level it had.
        onClicked: root.change("bass", root.bassLevel ? 0 : root.buds.bass.level)
      }
    }
    BassMeter {
      width: parent.width
      ink: root.ink
      level: root.bassLevel
      onPicked: function(level) { root.change("bass", level) }
    }
  }

  Row {
    id: tiles
    visible: root.ready
    width: parent.width
    spacing: root.gap
    readonly property var items: [
      { name: "spatial", key: "spatial", icon: "\u{F05C5}" },
      { name: "latency", key: "latency", icon: "\u{F04C5}" },
      { name: "inear", key: "inear", icon: "\u{F0D91}" }
    ].filter(function(t) { return root.buds[t.name] !== undefined })

    Repeater {
      model: tiles.items
      Tile {
        required property var modelData
        width: (tiles.width - root.gap * (tiles.items.length - 1)) / tiles.items.length
        ink: root.ink; paper: root.paper
        icon: modelData.icon
        label: strings.t(modelData.key)
        on: root.buds[modelData.name] === true
        onClicked: root.change(modelData.name, !on)
      }
    }
  }

  // The tone is loud enough to hurt an ear, so it takes two clicks.
  Tile {
    visible: root.ready
    width: parent.width
    ink: root.ink; paper: root.paper
    on: root.ringArmed || root.buds.ringing === true
    label: root.buds.ringing ? strings.t("ring.stop") : root.ringArmed ? strings.t("ring.confirm") : strings.t("ring.find")
    onClicked: {
      if (root.buds.ringing) root.change("ring", false)
      else if (root.ringArmed) { root.change("ring", true); root.armedFor = "" }
      else { root.armedFor = root.address; disarm.restart() }
    }
  }

  Label {
    visible: root.ready && root.buds.firmware !== undefined
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    text: strings.t("firmware").arg(root.buds.firmware || "")
    opacity: 0.4
  }
}
