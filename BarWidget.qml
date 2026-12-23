import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.vnalbalwar.cmf-buds"

  property var service: null
  property bool popupOpen: false
  property bool ringArmed: false

  readonly property var buds: service ? service.buds : ({})
  readonly property bool linked: service !== null && service.address !== ""
  readonly property bool ready: linked && service.ready
  readonly property var battery: buds.battery || ({})
  readonly property bool noiseCancelling: ["low", "mid", "high", "adaptive"].indexOf(buds.anc) >= 0
  readonly property color ink: Commons.Color.popups.text

  // Ids are the earbuds' own; the order is the one the phone app uses.
  readonly property var eqPresets: [
    { id: 0, key: "eq.dirac" }, { id: 3, key: "eq.pop" }, { id: 1, key: "eq.rock" },
    { id: 5, key: "eq.classical" }, { id: 2, key: "eq.electronic" }, { id: 4, key: "eq.vocals" },
    { id: 6, key: "eq.custom" }
  ]

  function findService() {
    var shell = bar ? bar.shell : null
    service = shell && typeof shell.serviceFor === "function" ? shell.serviceFor(moduleName) : null
  }
  function set(name, value) { if (service) service.send(name, value) }
  function close() { popupOpen = false; ringArmed = false }

  // The device name is chosen by the device; keep markup out of the tooltip.
  function plain(value) { return String(value).replace(/[<>&]/g, "") }

  function batterySummary() {
    var parts = []
    var names = ["left", "right", "single"]
    for (var i = 0; i < names.length; i++)
      if (battery[names[i]]) parts.push(strings.t("battery." + names[i]) + " " + percent(battery[names[i]].level))
    return parts.join(" · ")
  }
  function percent(level) { return strings.t("percent").arg(Commons.I18n.formatNumber(level)) }

  onBarChanged: findService()
  Component.onCompleted: findService()
  Timer { interval: 500; repeat: true; running: root.service === null; onTriggered: root.findService() }
  Timer { id: disarm; interval: 4000; onTriggered: root.ringArmed = false }

  visible: linked
  implicitWidth: !linked ? 0 : vertical ? barSize : button.implicitWidth
  implicitHeight: !linked ? 0 : vertical ? button.implicitHeight : barSize
  onLinkedChanged: if (!linked) close()

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F184F}"
    opacity: root.ready ? 1 : 0.5
    tooltipText: root.linked
      ? root.plain(root.service.deviceName) + (root.ready ? " · " + root.batterySummary() : "")
      : ""
    // Right click flips between noise cancellation and transparency.
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.set("anc", root.buds.anc === "transparency" ? "high" : "transparency")
      else root.popupOpen = !root.popupOpen
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.ink
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }
  component Heading: Label {
    font.pixelSize: Style.font.caption
    opacity: 0.6
    topPadding: Style.space(6)
  }
  component Choice: Button {
    foreground: root.ink
    bordered: true
    fontSize: Style.font.caption
    horizontalPadding: Style.space(8)
  }
  component Switch: Toggle {
    width: column.width
    foreground: root.ink
    titleSize: Style.font.body
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Flickable {
      anchors.fill: parent
      contentHeight: column.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: column
        width: parent.width
        spacing: Style.space(6)

        Label {
          width: parent.width
          elide: Text.ElideRight
          text: root.linked ? root.service.deviceName : ""
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        Label {
          visible: !root.ready
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.service && root.service.failed ? strings.t("status.failed") : strings.t("status.connecting")
        }
        Choice {
          visible: root.service !== null && root.service.failed
          text: strings.t("status.retry")
          onClicked: root.service.retry()
        }

        Column {
          visible: root.ready
          width: parent.width
          spacing: Style.space(6)

          Row {
            spacing: Style.space(20)
            Repeater {
              model: ["left", "right", "single", "case"].filter(function(k) { return root.battery[k] !== undefined })
              Column {
                required property string modelData
                readonly property var cell: root.battery[modelData] || ({ level: 0, charging: false })
                Heading { text: strings.t("battery." + modelData) + (cell.charging ? " \u{F0E7}" : ""); topPadding: 0 }
                Label {
                  text: root.percent(cell.level)
                  font.pixelSize: Style.font.subtitle
                  color: cell.level <= 20 && !cell.charging ? Commons.Color.urgent : root.ink
                }
              }
            }
          }

          Heading { visible: root.buds.anc !== undefined; text: strings.t("anc.title") }
          Flow {
            visible: root.buds.anc !== undefined
            width: parent.width
            spacing: Style.space(4)
            Choice { text: strings.t("anc.off"); selected: root.buds.anc === "off"; onClicked: root.set("anc", "off") }
            Choice { text: strings.t("anc.transparency"); selected: root.buds.anc === "transparency"; onClicked: root.set("anc", "transparency") }
            Choice { text: strings.t("anc.cancel"); selected: root.noiseCancelling; onClicked: if (!root.noiseCancelling) root.set("anc", "high") }
          }
          Flow {
            visible: root.noiseCancelling
            width: parent.width
            spacing: Style.space(4)
            Repeater {
              model: ["low", "mid", "high", "adaptive"]
              Choice {
                required property string modelData
                text: strings.t("anc." + modelData)
                selected: root.buds.anc === modelData
                onClicked: root.set("anc", modelData)
              }
            }
          }

          Heading { visible: root.buds.eq !== undefined; text: strings.t("eq.title") }
          Flow {
            visible: root.buds.eq !== undefined
            width: parent.width
            spacing: Style.space(4)
            Repeater {
              model: root.eqPresets
              Choice {
                required property var modelData
                text: strings.t(modelData.key)
                selected: root.buds.eq === modelData.id
                onClicked: root.set("eq", modelData.id)
              }
            }
          }

          Heading { visible: root.buds.bass !== undefined; text: strings.t("bass.title") }
          Flow {
            visible: root.buds.bass !== undefined
            width: parent.width
            spacing: Style.space(4)
            Repeater {
              model: 6
              Choice {
                required property int index
                text: index === 0 ? strings.t("anc.off") : Commons.I18n.formatNumber(index)
                selected: root.buds.bass !== undefined && (root.buds.bass.on ? root.buds.bass.level === index : index === 0)
                onClicked: root.set("bass", index)
              }
            }
          }

          Item { width: 1; height: Style.space(4) }
          Switch {
            visible: root.buds.spatial !== undefined
            label: strings.t("spatial")
            checked: root.buds.spatial === true
            onClicked: root.set("spatial", !checked)
          }
          Switch {
            visible: root.buds.latency !== undefined
            label: strings.t("latency")
            checked: root.buds.latency === true
            onClicked: root.set("latency", !checked)
          }
          Switch {
            visible: root.buds.inear !== undefined
            label: strings.t("inear")
            checked: root.buds.inear === true
            onClicked: root.set("inear", !checked)
          }

          // The tone is loud enough to hurt an ear, so it takes two clicks.
          Choice {
            text: root.buds.ringing ? strings.t("ring.stop") : root.ringArmed ? strings.t("ring.confirm") : strings.t("ring.find")
            selected: root.ringArmed || root.buds.ringing === true
            onClicked: {
              if (root.buds.ringing) root.set("ring", false)
              else if (root.ringArmed) { root.set("ring", true); root.ringArmed = false }
              else { root.ringArmed = true; disarm.restart() }
            }
          }

          Label {
            visible: root.buds.firmware !== undefined
            text: strings.t("firmware").arg(root.buds.firmware || "")
            font.pixelSize: Style.font.caption
            opacity: 0.5
          }
        }
      }
    }
  }
}
