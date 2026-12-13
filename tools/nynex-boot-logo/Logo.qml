import QtQuick

// 2026-12-12, Claude Code session, asked by kingof9x: the NYNEX.OS logo (from the
// Hack the Planet theme) in place of the Omarchy wordmark on the boot splash and
// the login screen. It keeps the interface of Omarchy's Logo.qml (a "color"
// property and an 810x190 default size), so Splash.qml uses it with no change.
// The boot splash gets it from the mkinitcpio hook nynex-splash; the login screen
// gets it from the bind mount usr-share-omarchy-default-splash-ui-Logo.qml.mount.
// To undo: see ~/.agents/system-changes.md, task 2026-12-12-nynex-boot-logo.
// If the image cannot load, the screen shows no logo and works as before.
Item {
  id: logo

  // Not used: the image has its own colours. Kept so Splash.qml can set it.
  property color color

  width: 810
  height: 190

  Image {
    anchors.fill: parent
    source: "file:///usr/local/share/nynex-splash/logo.png"
    fillMode: Image.PreserveAspectFit
    smooth: true
    asynchronous: false
  }
}
