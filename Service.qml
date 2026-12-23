import QtQuick
import Quickshell.Io
import Quickshell.Bluetooth

// One per shell, however many monitors: the earbuds accept a single control
// connection, so every bar widget shares this one.
Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property var device: {
    var all = Bluetooth.devices ? Bluetooth.devices.values : []
    for (var i = 0; i < all.length; i++) {
      var d = all[i]
      if (d && d.paired && d.connected && /cmf|nothing|^ear(\s*\(|$)/i.test(d.name || "")) return d
    }
    return null
  }
  readonly property string address: device ? device.address : ""
  readonly property string deviceName: device ? String(device.name || "").slice(0, 64) : ""

  // Latest state from buds.py; empty until it has answered.
  property var buds: ({})
  readonly property bool ready: buds.battery !== undefined
  property bool failed: false
  property int attempts: 0

  // `target` is the pair the user was looking at; a command for any other
  // pair than the one the helper is connected to is dropped.
  function send(name, value, target) {
    if (helper.running && target === address && helper.target === address) helper.write(JSON.stringify({ set: name, value: value }) + "\n")
  }

  function retry() {
    attempts = 0
    failed = false
    start()
  }

  function start() {
    restart.stop()
    if (!address || helper.running) return
    helper.command = ["/usr/bin/python3", "-I",
      decodeURIComponent(String(Qt.resolvedUrl("buds.py")).replace(/^file:\/\//, "")), address]
    helper.target = address
    helper.running = true
  }

  onAddressChanged: {
    buds = ({})
    attempts = 0
    failed = false
    if (helper.running) helper.running = false
    // The control channel opens a moment after the audio link does.
    if (address) { restart.interval = 1500; restart.restart() }
  }
  Component.onCompleted: if (address) start()

  Process {
    id: helper
    property string target: ""
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) {
        if (line.length > 4096 || helper.target !== root.address) return
        try {
          root.buds = JSON.parse(line)
          root.attempts = 0
          root.failed = false
        } catch (e) {
          console.warn("cmf-buds: unreadable state line")
        }
      }
    }
    onExited: {
      root.buds = ({})
      if (!root.address) return
      // Stopped on purpose to switch pairs: not a failure.
      if (helper.target !== root.address) {
        restart.interval = 1500
        restart.restart()
        return
      }
      root.attempts += 1
      root.failed = root.attempts >= 3
      restart.interval = Math.min(60000, 2000 * Math.pow(2, root.attempts - 1))
      restart.restart()
    }
  }

  Timer {
    id: restart
    repeat: false
    onTriggered: root.start()
  }
}
