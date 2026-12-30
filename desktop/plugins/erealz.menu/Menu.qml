import QtQuick
import Quickshell
import Quickshell.Io
import "file:///usr/share/omarchy/shell/plugins/menu" as Stock

// Omarchy's own menu, unchanged, that also tells neon-sounds when the
// highlight moves or something is picked. Updates to the menu still apply.
Stock.Menu {
  id: menu

  property double soundsFrom: 0

  function sound(name) {
    if (opened && Date.now() < soundsFrom) return
    if (feed.connected) { feed.write(name + "\n"); feed.flush() }
  }

  onOpenedChanged: if (opened) soundsFrom = Date.now() + 180
  onSelectedIndexChanged: if (opened) sound("select")
  onActiveMenuChanged: if (opened) { sound("confirm"); soundsFrom = Date.now() + 60 }
  onApplySerialChanged: sound("confirm")

  property Socket feed: Socket {
    path: Quickshell.env("XDG_RUNTIME_DIR") + "/neon-sounds.sock"
    connected: true
  }
  property Timer retry: Timer {
    interval: 5000
    running: !menu.feed.connected
    repeat: true
    onTriggered: menu.feed.connected = true
  }
}
