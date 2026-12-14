import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import "Model.js" as Model

// Saved static-IP profiles. Stored at ~/.config/simulnetdevice/profiles.json,
// read and written through Model.STATE_IO_SCRIPT.
Item {
  id: root

  required property QtObject bar
  // Current static-IP form values, read when saving a new profile.
  property string currentAddress: ""
  property string currentGateway: ""
  property string currentDns: ""
  // Fired when the user picks a profile to apply.
  signal applyRequested(var profile)
  // True while the owning section has a network change in flight.
  property bool busy: false

  readonly property bool canSaveCurrent: root.stateLoaded && root.profiles.length < Model.MAX_PROFILES
    && Model.canApplyStatic({ address: root.currentAddress, gateway: root.currentGateway, dns: root.currentDns })

  property var profiles: []
  property bool addingProfile: false
  // Used by Panel.qml's PanelKeyCatcher to block navigation while the
  // profile-name field is focused.
  readonly property bool anyFieldFocused: addingProfile && nameInput.activeFocus

  // Row/item under the keyboard cursor (item 0 = Apply, 1 = Delete), or -1
  // (set by EthernetSection from Panel.qml's central cursor controller).
  property int cursorRowIndex: -1
  property int cursorRowItem: -1
  property bool addToggleHasCursor: false

  function applyByIndex(i) {
    var profile = profiles[i]
    if (profile && !root.busy && root.canApplyProfile(profile)) applyRequested(profile)
  }
  function deleteByIndex(i) { requestDelete(i) }
  function indexForName(name) {
    for (var i = 0; i < profiles.length; i++) if (profiles[i] && profiles[i].name === name) return i
    return -1
  }
  function startAdding() {
    if (!root.canSaveCurrent) return
    root.addingProfile = true
    Qt.callLater(function() { if (root.addingProfile) nameInput.forceActiveFocus() })
  }

  function cancelAdding() {
    addingProfile = false
    nameInput.text = ""
    nameInput.focus = false
  }

  function canApplyProfile(profile) { return Model.canApplyStatic(profile) }

  // Delete asks for a second press (click or "x") on the same row within
  // 4s.
  property int deleteArmedIndex: -1
  Timer {
    id: deleteArmTimer
    interval: 4000
    onTriggered: root.deleteArmedIndex = -1
  }
  function requestDelete(index) {
    if (!root.stateLoaded || index < 0 || index >= root.profiles.length) return
    if (root.deleteArmedIndex !== index) {
      root.deleteArmedIndex = index
      deleteArmTimer.restart()
      return
    }
    root.deleteArmedIndex = -1
    deleteArmTimer.stop()
    deleteProfileAt(index)
  }

  implicitWidth: column.implicitWidth
  implicitHeight: column.implicitHeight

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property bool homeValid: Model.isValidHome(root.home)
  // Writes stay disabled until a load succeeds and decodes.
  property bool stateLoaded: false
  property bool savePending: false
  property string stateError: root.homeValid ? "" : Model.stateErrorText(3, "profiles", "profiles.json")
  // Bumped on every edit; a read started before an edit is discarded.
  property int editGeneration: 0
  // True from an edit until a save of it succeeds.
  property bool dirty: false

  // Called on startup and each time the Ethernet section opens. With
  // unsaved edits (a failed save), retries the save instead of reading.
  function load() {
    if (!root.homeValid || loadProc.running || saveProc.running || root.savePending) return
    if (root.dirty && root.stateLoaded) { persist(); return }
    loadProc.generation = root.editGeneration
    loadProc.command = Model.stateIoCommand("read", root.home, "profiles.json")
    loadProc.launch()
  }

  CommandProcess {
    id: loadProc
    property int generation: 0
    stdout: StdioCollector { id: loadStdout; waitForEnd: true }
    onSettled: function(exitCode) {
      if (generation !== root.editGeneration || saveProc.running || root.savePending) return
      if (exitCode !== 0) {
        root.stateError = Model.stateErrorText(exitCode, "profiles", "profiles.json")
        root.stateLoaded = false
        return
      }
      var decoded = Model.decodeProfiles(loadStdout.text)
      root.stateLoaded = decoded.ok
      root.stateError = decoded.ok ? "" : Model.stateDecodeErrorText("profiles", "profiles.json", decoded.error)
      if (decoded.ok) root.profiles = decoded.profiles
    }
  }

  Component.onCompleted: root.load()

  function edited(next) {
    root.profiles = next
    root.editGeneration += 1
    root.dirty = true
    persist()
  }

  function persist() {
    if (!root.stateLoaded) return
    if (saveProc.running) {
      root.savePending = true
      return
    }
    var payload = Model.serializeProfiles(root.profiles)
    if (!Model.statePayloadFits(payload)) {
      root.stateError = Model.stateErrorText(6, "profiles", "profiles.json")
      return
    }
    saveProc.generation = root.editGeneration
    saveProc.environment = ({ SIMULNETDEVICE_STATE: payload })
    saveProc.command = Model.stateIoCommand("write", root.home, "profiles.json")
    saveProc.launch()
  }

  CommandProcess {
    id: saveProc
    property int generation: 0
    onSettled: function(exitCode) {
      root.stateError = Model.stateErrorText(exitCode, "profiles", "profiles.json")
      if (exitCode === 0 && generation === root.editGeneration) root.dirty = false
      if (root.savePending) {
        root.savePending = false
        root.persist()
      }
    }
  }

  readonly property string nameError: nameInput.text.trim() === "" ? ""
    : !Model.validateProfileName(nameInput.text) ? "Names are 1-40 characters."
    : Model.profileNameTaken(root.profiles, nameInput.text, -1) ? "A profile with that name already exists."
    : ""

  function saveCurrentAs(name) {
    if (!root.stateLoaded || !Model.validateProfileName(name) || Model.profileNameTaken(root.profiles, name, -1)) return
    if (root.profiles.length >= Model.MAX_PROFILES) return
    var check = Model.validateStaticFields({ address: root.currentAddress, gateway: root.currentGateway, dns: root.currentDns })
    if (!check.valid) return
    var next = root.profiles.slice()
    next.push({ name: name.trim(), address: check.canonical.address, gateway: check.canonical.gateway, dns: check.canonical.dns })
    edited(next)
    addingProfile = false
    nameInput.text = ""
  }

  function deleteProfileAt(index) {
    if (!root.stateLoaded || index < 0 || index >= root.profiles.length) return
    var next = root.profiles.slice()
    next.splice(index, 1)
    edited(next)
  }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(8)

    PanelSectionHeader {
      text: "SAVED ETHERNET PROFILES"
      foreground: root.bar.foreground
      fontFamily: root.bar.fontFamily
    }

    Text {
      textFormat: Text.PlainText
      visible: root.stateError !== ""
      text: root.stateError
      color: root.bar.urgent
      wrapMode: Text.WordWrap
      width: parent.width
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.bodySmall
    }

    Text {
      textFormat: Text.PlainText
      visible: root.profiles.length === 0 && !root.addingProfile && root.stateError === ""
      text: "No saved profiles yet."
      color: Qt.darker(root.bar.foreground, 1.4)
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.bodySmall
    }

    Repeater {
      model: root.profiles

      delegate: Item {
        required property var modelData
        required property int index
        width: column.width
        height: row.implicitHeight

        Item {
          id: row
          anchors.left: parent.left
          anchors.right: parent.right
          implicitHeight: Math.max(labels.implicitHeight, applyBtn.implicitHeight)

          Column {
            id: labels
            anchors.left: parent.left
            anchors.right: rowActions.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(1)

            Text {
              textFormat: Text.PlainText
              text: modelData.name || ""
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
              width: parent.width
            }
            Text {
              textFormat: Text.PlainText
              text: root.deleteArmedIndex === index ? "Press again to delete" : Model.profileSummary(modelData)
              color: Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              width: parent.width
            }
          }

          Row {
            id: rowActions
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(4)

            Button {
              id: applyBtn
              text: "Apply"
              fontSize: Style.font.caption
              foreground: root.bar.foreground
              fontFamily: root.bar.fontFamily
              horizontalPadding: Style.spacing.controlPaddingX
              verticalPadding: Style.spacing.controlPaddingY
              bordered: true
              enabled: !root.busy && root.canApplyProfile(modelData)
              tooltipText: root.canApplyProfile(modelData) ? "Apply this profile now" : "This profile's address, gateway, or DNS isn't valid"
              hasCursor: root.cursorRowIndex === index && root.cursorRowItem === 0
              Accessible.role: Accessible.Button
              Accessible.name: "Apply profile " + (modelData.name || "")
              Accessible.description: tooltipText
              Accessible.onPressAction: if (enabled) clicked()
              onClicked: root.applyByIndex(index)
            }

            PanelActionButton {
              iconText: root.deleteArmedIndex === index ? "󰆴" : "󰅙"
              tooltipText: root.deleteArmedIndex === index ? "Click again to delete" : "Delete profile"
              foreground: root.deleteArmedIndex === index ? root.bar.urgent : root.bar.foreground
              hoverColor: root.bar.urgent
              fontFamily: root.bar.fontFamily
              enabled: root.stateLoaded
              hasCursor: root.cursorRowIndex === index && root.cursorRowItem === 1
              Accessible.role: Accessible.Button
              Accessible.name: (root.deleteArmedIndex === index ? "Confirm delete profile " : "Delete profile ") + (modelData.name || "")
              Accessible.onPressAction: if (enabled) clicked()
              onClicked: root.requestDelete(index)
            }
          }
        }
      }
    }

    Item {
      id: addClip
      width: parent.width
      clip: true
      height: root.addingProfile ? addForm.implicitHeight : addToggle.implicitHeight

      Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

      Button {
        id: addToggle
        visible: !root.addingProfile
        text: "Save current as…"
        fontSize: Style.font.bodySmall
        foreground: root.bar.foreground
        fontFamily: root.bar.fontFamily
        horizontalPadding: Style.spacing.controlPaddingX
        verticalPadding: Style.spacing.controlPaddingY
        bordered: true
        width: parent.width
        enabled: root.canSaveCurrent
        hasCursor: root.addToggleHasCursor
        Accessible.role: Accessible.Button
        Accessible.name: "Save current settings as a new profile"
        Accessible.onPressAction: if (enabled) clicked()
        onClicked: root.startAdding()
      }

      Row {
        id: addForm
        visible: root.addingProfile
        width: parent.width
        spacing: Style.space(6)

        TextField {
          id: nameInput
          width: parent.width - saveBtn.width - cancelBtn.width - parent.spacing * 2
          placeholderText: "Profile name (e.g. Office LAN)"
          font.pixelSize: Style.font.bodySmall
          foreground: root.bar.foreground
          horizontalPadding: Style.spacing.controlGap
          verticalPadding: Style.spacing.controlPaddingY
          Accessible.name: "New profile name"
          Accessible.description: root.nameError
          onAccepted: if (root.nameError === "") root.saveCurrentAs(text)
          Keys.onEscapePressed: { root.addingProfile = false; text = "" }
        }

        PanelActionButton {
          id: saveBtn
          iconText: "󰄬"
          tooltipText: "Save"
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          enabled: Model.validateProfileName(nameInput.text) && root.nameError === ""
          Accessible.role: Accessible.Button
          Accessible.name: "Save profile"
          Accessible.onPressAction: if (enabled) clicked()
          onClicked: root.saveCurrentAs(nameInput.text)
        }

        PanelActionButton {
          id: cancelBtn
          iconText: "󰅙"
          tooltipText: "Cancel"
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          Accessible.role: Accessible.Button
          Accessible.name: "Cancel new profile"
          Accessible.onPressAction: if (enabled) clicked()
          onClicked: { root.addingProfile = false; nameInput.text = "" }
        }
      }
    }

    Text {
      textFormat: Text.PlainText
      visible: root.addingProfile && root.nameError !== ""
      text: root.nameError
      color: root.bar.urgent
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.caption
      width: parent.width
      wrapMode: Text.WordWrap
    }
  }
}
