// ── Catppuccin Mocha — SDDM greeter ──────────────────────────────────────────
// Single-file theme. Colours and layout mirror the hyprlock screen so the login
// and the lock are the same visual identity.
//
// Dependency note: only QtQuick 2.15 + SddmComponents 2.0. No QtQuick.Controls
// (qt5-quickcontrols2 is not installed). Everything below is built from
// primitives (Rectangle / Text / MouseArea / TextInput) for exactly that reason.
//
// Verify: QT_QPA_PLATFORM=offscreen sddm-greeter --test-mode --theme <this dir>
import QtQuick 2.15
import SddmComponents 2.0

Rectangle {
    id: root
    width: parent ? parent.width : 1920
    height: parent ? parent.height : 1080

    // ── Catppuccin Mocha palette ─────────────────────────────────────────────
    readonly property color base:     "#1e1e2e"
    readonly property color mantle:   "#181825"
    readonly property color crust:    "#11111b"
    readonly property color text:     "#cdd6f4"
    readonly property color subtext:  "#a6adc8"
    readonly property color lavender: "#b4befe"
    readonly property color mauve:    "#cba6f7"
    readonly property color green:    "#a6e3a1"
    readonly property color red:      "#f38ba8"
    readonly property color surface0: "#313244"

    readonly property string fontFamily: "JetBrainsMono Nerd Font"

    // ── State ────────────────────────────────────────────────────────────────
    property bool authenticating: false
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIdx: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property bool powerCooldown: false

    // 0 = none, 1 = suspend, 2 = reboot, 3 = poweroff
    property int confirmKind: 0
    readonly property bool showConfirm: confirmKind !== 0
    property bool passwordVisible: false

    Timer {
        id: powerTimer
        interval: 3000
        running: false
        repeat: false
        onTriggered: root.powerCooldown = false
    }

    Timer {
        id: dismissTimer
        interval: 6000
        running: false
        repeat: false
        onTriggered: root.confirmKind = 0
    }

    Timer {
        id: errorClearTimer
        interval: 5000
        running: false
        repeat: false
        onTriggered: clearError()
    }

    function showError(msg) {
        errorText.text = msg
        errorText.visible = true
        errorClearTimer.restart()
    }

    function clearError() {
        errorText.text = ""
        errorText.visible = false
        errorClearTimer.stop()
    }

    // ── Background: same wallpaper as the desktop, dimmed ────────────────────
    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
    }
    Rectangle {
        anchors.fill: parent
        color: root.crust
        opacity: 0.62
    }

    // ── Clock ────────────────────────────────────────────────────────────────
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: parent.height * 0.10
        spacing: 4

        Text {
            id: clockLabel
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.mauve
            font.family: root.fontFamily
            font.pixelSize: Math.round(root.height * 0.045)
            font.bold: true
            text: Qt.formatTime(new Date(), "h:mm")
        }
        Text {
            id: dateLabel
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.subtext
            font.family: root.fontFamily
            font.pixelSize: Math.round(root.height * 0.016)
            text: Qt.formatTime(new Date(), "AP") + "  ·  " + Qt.formatDate(new Date(), "dddd, d MMMM")
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            var d = new Date()
            clockLabel.text = Qt.formatTime(d, "h:mm")
            dateLabel.text = Qt.formatTime(d, "AP") + "  ·  " + Qt.formatDate(d, "dddd, d MMMM")
        }
    }

    // ── Login card ───────────────────────────────────────────────────────────
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(400, root.width * 0.34)
        height: cardColumn.implicitHeight + 48
        radius: 16
        color: root.base
        opacity: 0.94
        border.width: 1
        border.color: password.activeFocus ? root.lavender : root.surface0

        Behavior on border.color { ColorAnimation { duration: 200 } }

        Column {
            id: cardColumn
            anchors.centerIn: parent
            width: parent.width - 48
            spacing: 14

            // Username / welcome line
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: root.text
                font.family: root.fontFamily
                font.pixelSize: 15
                text: "\u{f023}  " + (userModel.count > 0
                      ? userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1)
                      : qsTr("Sign in"))
            }

            // User switcher tiles (only when more than one account exists)
            Row {
                width: parent.width
                spacing: 8
                visible: userModel.count > 1

                Repeater {
                    model: userModel
                    delegate: Rectangle {
                        property bool isSelected: index === root.userIndex

                        width: Math.max((parent.width - (userModel.count - 1) * 8) / userModel.count, 48)
                        height: 28
                        radius: 8
                        color: isSelected ? root.lavender : root.surface0
                        border.width: isSelected ? 2 : 0
                        border.color: root.lavender

                        Text {
                            anchors.centerIn: parent
                            color: isSelected ? root.crust : root.subtext
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            width: parent.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            text: model.name
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                // Set the model's current index directly so the
                                // username read at login time always matches the
                                // tile the user actually clicked.
                                root.userIndex = index
                                clearError()
                                password.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            // Password field with visibility toggle
            Rectangle {
                width: parent.width
                height: 44
                radius: 12
                color: root.mantle
                border.width: password.activeFocus ? 2 : 1
                border.color: password.activeFocus ? root.lavender : root.surface0

                TextInput {
                    id: password
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 14
                    anchors.rightMargin: 40
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.text
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    echoMode: root.passwordVisible ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "\u2022"
                    selectionColor: root.lavender
                    selectByMouse: true
                    focus: true

                    onTextChanged: {
                        if (text.length > 0) clearError()
                    }

                    // Placeholder text
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: password.text.length === 0
                        color: root.subtext
                        opacity: 0.7
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        text: qsTr("Password…")
                    }

                    Keys.onReturnPressed: root.attemptLogin()
                    Keys.onEnterPressed: root.attemptLogin()
                    Keys.onEscapePressed: {
                        password.text = ""
                        clearError()
                    }
                }

                // Visibility toggle (eye icon, Nerd Font glyphs)
                MouseArea {
                    id: passwordEye
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.rightMargin: 8
                    width: 26
                    height: 26
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.passwordVisible = !root.passwordVisible

                    Text {
                        anchors.centerIn: parent
                        text: root.passwordVisible ? "\u{f06f}" : "\u{f06e}"
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        color: root.subtext
                    }
                }
            }

            // Error text
            Text {
                id: errorText
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: root.red
                font.family: root.fontFamily
                font.pixelSize: 12
                text: ""
                visible: false
                wrapMode: Text.WordWrap
            }

            // Login button with loading state
            Rectangle {
                id: loginButton
                width: parent.width
                height: 40
                radius: 12
                color: root.authenticating ? root.surface0 : root.mauve
                opacity: root.authenticating ? 0.7 : 1

                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    id: spinner
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    radius: 9
                    visible: root.authenticating
                    color: "transparent"
                    border.width: 2
                    border.color: root.crust

                    RotationAnimator on rotation {
                        from: 0
                        to: 360
                        duration: 800
                        loops: Animation.Infinite
                        running: spinner.visible
                    }
                }

                Text {
                    anchors.centerIn: parent
                    color: root.crust
                    font.family: root.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    visible: !root.authenticating
                    text: qsTr("Log in")
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !root.authenticating
                    onClicked: root.attemptLogin()
                }
            }
        }
    }

    // ── Bottom bar: session picker + power ───────────────────────────────────
    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 22

        // Session selector: one pill per installed session, selected highlighted
        Row {
            spacing: 8
            visible: sessionModel.count > 0

            Repeater {
                model: sessionModel
                delegate: Rectangle {
                    property bool isSelected: index === root.sessionIdx

                    height: 24
                    width: sessionLabel.implicitWidth + 16
                    radius: 6
                    color: isSelected ? root.lavender : root.surface0
                    border.width: isSelected ? 2 : 0
                    border.color: root.lavender

                    Text {
                        id: sessionLabel
                        anchors.centerIn: parent
                        color: isSelected ? root.crust : root.subtext
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        text: model.name
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.sessionIdx = index
                    }
                }
            }
        }

        Item { width: 4; height: 1 }

        // Suspend
        Item {
            width: suspendRow.implicitWidth
            height: suspendRow.implicitHeight
            visible: sddm.canSuspend

            Row {
                id: suspendRow
                spacing: 4
                Text {
                    color: root.subtext
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    text: "\u{f186}"
                }
                Text {
                    color: root.subtext
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    text: qsTr("Suspend")
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: !root.powerCooldown
                onClicked: { root.confirmKind = 1; dismissTimer.restart() }
            }
        }

        // Reboot
        Item {
            width: rebootRow.implicitWidth
            height: rebootRow.implicitHeight
            visible: sddm.canReboot

            Row {
                id: rebootRow
                spacing: 4
                Text {
                    color: root.subtext
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    text: "\u{f021}"
                }
                Text {
                    color: root.subtext
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    text: qsTr("Reboot")
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: !root.powerCooldown
                onClicked: { root.confirmKind = 2; dismissTimer.restart() }
            }
        }

        // Shutdown
        Item {
            width: powerRow.implicitWidth
            height: powerRow.implicitHeight
            visible: sddm.canPowerOff

            Row {
                id: powerRow
                spacing: 4
                Text {
                    color: root.red
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    text: "\u{f011}"
                }
                Text {
                    color: root.red
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    text: qsTr("Shutdown")
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: !root.powerCooldown
                onClicked: { root.confirmKind = 3; dismissTimer.restart() }
            }
        }
    }

    // ── Confirmation overlay for power actions ───────────────────────────────
    Rectangle {
        anchors.fill: parent
        visible: root.showConfirm
        color: "#e611111b"

        Rectangle {
            anchors.centerIn: parent
            width: 320
            height: 170
            radius: 16
            color: root.base
            border.width: 1
            border.color: root.surface0

            Column {
                anchors.centerIn: parent
                width: parent.width - 40
                spacing: 14

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: root.text
                    font.family: root.fontFamily
                    font.pixelSize: 15
                    font.bold: true
                    text: root.confirmKind === 1 ? qsTr("Suspend?")
                        : root.confirmKind === 2 ? qsTr("Reboot?")
                        : qsTr("Shutdown?")
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: root.subtext
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    text: root.confirmKind === 1 ? qsTr("System will enter low-power mode.")
                        : root.confirmKind === 2 ? qsTr("System will restart now.")
                        : qsTr("System will shut down completely.")
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    Rectangle {
                        width: 88
                        height: 34
                        radius: 8
                        color: root.surface0

                        Text {
                            anchors.centerIn: parent
                            color: root.subtext
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            text: qsTr("Cancel")
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { root.confirmKind = 0; dismissTimer.stop() }
                        }
                    }

                    Rectangle {
                        width: 88
                        height: 34
                        radius: 8
                        color: root.red

                        Text {
                            anchors.centerIn: parent
                            color: root.crust
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            text: root.confirmKind === 1 ? qsTr("Suspend")
                                : root.confirmKind === 2 ? qsTr("Reboot")
                                : qsTr("Shutdown")
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.executePowerAction()
                        }
                    }
                }
            }
        }
    }

    // ── Keyboard shortcuts for user switching ────────────────────────────────
    Keys.onLeftPressed: {
        if (userModel.count > 1) {
            root.userIndex = Math.max(0, root.userIndex - 1)
            password.forceActiveFocus()
        }
    }
    Keys.onRightPressed: {
        if (userModel.count > 1) {
            root.userIndex = Math.min(userModel.count - 1, root.userIndex + 1)
            password.forceActiveFocus()
        }
    }

    // ── Auth logic ───────────────────────────────────────────────────────────
    function attemptLogin() {
        if (root.authenticating) return

        if (password.text.length === 0) {
            showError(qsTr("Enter your password"))
            password.focus = true
            return
        }

        root.authenticating = true
        clearError()

        var username = ""
        if (userModel.count > 0) {
            username = userModel.data(
                userModel.index(root.userIndex, 0),
                Qt.UserRole + 1
            )
        }

        sddm.login(username, password.text, root.sessionIdx)
    }

    function executePowerAction() {
        var kind = root.confirmKind
        root.confirmKind = 0
        dismissTimer.stop()

        root.powerCooldown = true
        powerTimer.restart()

        if (kind === 1) sddm.suspend()
        else if (kind === 2) sddm.reboot()
        else if (kind === 3) sddm.powerOff()
    }

    // ── SDDM signals ─────────────────────────────────────────────────────────
    Connections {
        target: sddm

        function onLoginSucceeded() {
            root.authenticating = false
        }

        function onLoginFailed() {
            root.authenticating = false
            showError(qsTr("Wrong password — try again"))
            password.text = ""
            password.forceActiveFocus()
        }

        function onInformationMessage(message) {
            root.authenticating = false
            showError(message)
        }
    }
}
