QMLLINT := $(shell command -v qmllint 2>/dev/null || ls /usr/lib/qt6/bin/qmllint 2>/dev/null || echo qmllint)
OMARCHY_SHELL_DIR ?= $(if $(OMARCHY_PATH),$(OMARCHY_PATH)/shell,/usr/share/omarchy/shell)
export OMARCHY_SHELL_DIR
QML_FILES := CommandProcess.qml Panel.qml WifiSection.qml EthernetSection.qml StatsGrid.qml ProfileList.qml WifiScanList.qml MutationQueue.qml OutcomeLine.qml

.PHONY: test shell-check qml-check wifi-test qml-test native-test install-test validate

test:
	node tests/test_model.js

# Runs shellcheck on every script Model.js builds.
shell-check:
	node tests/check_scripts.js

# Needs the Omarchy shell's qs.Ui / qs.Commons on the import path (local
# Omarchy install). Warnings about unresolved qs.* types are expected; the
# exit code is the result.
qml-check:
	"$(QMLLINT)" -I "$(OMARCHY_SHELL_DIR)" $(QML_FILES)

wifi-test:
	node tests/test_qml.js WifiPassword

qml-test: wifi-test
	node tests/test_qml.js NetworkState

native-test:
	node tests/test_qml.js NativePopup

install-test:
	node tests/test_install.js $(UPGRADE_FROM)

# Needs the `omarchy` CLI.
validate: test shell-check qml-check qml-test
	omarchy plugin validate .
