// ── Catppuccin Mocha — SDDM greeter ──────────────────────────────────────────
// Single-file theme. Colours and layout mirror the hyprlock screen so the login
// and the lock are the same visual identity (the point the original request made).
//
// Dependency note: this file imports QtQuick and SddmComponents ONLY. Do not add
// `import QtQuick.Controls` — Arch ships sddm-greeter for Qt5 as well, and
// qt5-quickcontrols2 is not installed here, so that import makes the whole theme
// fail with "module ... is not installed, failed to load the theme". Everything
// below is built from primitives (Rectangle/Text/MouseArea) for exactly that reason.
//
// Verify (from a working session):
//   sddm-greeter --test-mode --theme <this dir>        # then grim + look at it
import QtQuick 2.15
import SddmComponents 2.0

Rectangle {
    id: root
    width: parent ? parent.width : 1920
    height: parent ? parent.height : 1080

    // ── Catppuccin Mocha ────────────────────────────────────────────────────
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

    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex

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
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.mauve
            font.family: root.fontFamily
            font.pixelSize: Math.round(root.height * 0.045)
            font.bold: true
            text: Qt.formatTime(new Date(), "h:mm")
        }
        Text {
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
            clock.text = Qt.formatTime(new Date(), "h:mm")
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
        border.color: root.surface0

        Column {
            id: cardColumn
            anchors.centerIn: parent
            width: parent.width - 48
            spacing: 14

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: root.text
                font.family: root.fontFamily
                font.pixelSize: 15
                text: "\u{f023}  " + (userModel.count > 0
                      ? userModel.data(userModel.index(userIndex, 0), Qt.UserRole + 1)
                      : qsTr("Sign in"))
            }

            // user switcher (only shown when there is more than one account)
            Row {
                width: parent.width
                spacing: 8
                visible: userModel.count > 1
                Repeater {
                    model: userModel
                    delegate: Rectangle {
                        width: (cardColumn.width - (userModel.count - 1) * 8) / Math.max(1, userModel.count)
                        height: 28
                        radius: 8
                        color: index === userIndex ? root.lavender : root.surface0
                        Text {
                            anchors.centerIn: parent
                            color: index === userIndex ? root.crust : root.subtext
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            width: parent.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            text: model.name
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                userIndex = index
                                password.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 44
                radius: 12
                color: root.mantle
                border.width: 1
                border.color: password.activeFocus ? root.lavender : root.surface0

                TextInput {
                    id: password
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.text
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    selectionColor: root.lavender
                    focus: true

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: password.text.length === 0 && !errorText.text
                        color: root.subtext
                        opacity: 0.7
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        text: qsTr("Password…")
                    }

                    Keys.onReturnPressed: root.attemptLogin()
                    Keys.onEnterPressed: root.attemptLogin()
                }
            }

            Text {
                id: errorText
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: root.red
                font.family: root.fontFamily
                font.pixelSize: 12
                text: ""
                visible: text.length > 0
                wrapMode: Text.WordWrap
            }

            Rectangle {
                width: parent.width
                height: 40
                radius: 12
                color: loginArea.containsMouse ? root.lavender : root.mauve

                Text {
                    anchors.centerIn: parent
                    color: root.crust
                    font.family: root.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    text: qsTr("Log in")
                }

                MouseArea {
                    id: loginArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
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
        spacing: 26

        Text {
            color: root.subtext
            font.family: root.fontFamily
            font.pixelSize: 12
            text: "\u{f17c} " + (sessionModel.count > 0
                  ? sessionModel.data(sessionModel.index(sessionIndex, 0), Qt.DisplayRole)
                  : "session")
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sessionIndex = (sessionIndex + 1) % Math.max(1, sessionModel.count)
            }
        }

        Text {
            color: root.subtext
            font.family: root.fontFamily
            font.pixelSize: 12
            text: "\u{f186}  suspend"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.suspend()
            }
        }

        Text {
            color: root.subtext
            font.family: root.fontFamily
            font.pixelSize: 12
            text: "\u{f021}  reboot"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.reboot()
            }
        }

        Text {
            color: root.red
            font.family: root.fontFamily
            font.pixelSize: 12
            text: "\u{f011}  shutdown"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.powerOff()
            }
        }
    }

    // ── Auth ─────────────────────────────────────────────────────────────────
    function attemptLogin() {
        if (password.text.length === 0) {
            errorText.text = qsTr("Enter your password")
            return
        }
        errorText.text = ""
        sddm.login(
            userModel.count > 0 ? userModel.data(userModel.index(userIndex, 0), Qt.UserRole + 1) : "",
            password.text,
            sessionIndex
        )
    }

    Connections {
        target: sddm
        function onLoginSucceeded() {
            errorText.text = ""
        }
        function onLoginFailed() {
            errorText.text = qsTr("Wrong password — try again")
            password.text = ""
            password.forceActiveFocus()
        }
        function onInformationMessage(message) {
            errorText.text = message
        }
    }
}
