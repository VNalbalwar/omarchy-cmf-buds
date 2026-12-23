import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.vnalbalwar.cmf-buds"

  property var service: null
  property bool popupOpen: false

  readonly property var buds: service ? service.buds : ({})
  readonly property bool linked: service !== null && service.address !== ""
  readonly property bool ready: linked && service.ready
  readonly property var battery: buds.battery || ({})

  function findService() {
    var shell = bar ? bar.shell : null
    service = shell && typeof shell.serviceFor === "function" ? shell.serviceFor(moduleName) : null
  }
  function set(name, value, address) { if (service) service.send(name, value, address) }
  function close() { popupOpen = false; content.reset() }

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
      if (mouseButton === Qt.RightButton) root.set("anc", root.buds.anc === "transparency" ? "high" : "transparency", root.service.address)
      else root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(content.implicitHeight)

    Flickable {
      anchors.fill: parent
      contentHeight: content.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      PanelContent {
        id: content
        width: parent.width
        buds: root.buds
        title: root.linked ? root.service.deviceName : ""
        address: root.linked ? root.service.address : ""
        ready: root.ready
        failed: root.service !== null && root.service.failed
        onChange: function(name, value) { root.set(name, value, content.address) }
        onRetry: root.service.retry()
      }
    }
  }
}
