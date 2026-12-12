import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: panel
    objectName: "studyChatPanel"
    required property var chat
    signal moveRequested()
    signal collapseRequested()
    property bool floating: false
    property bool configuring: false
    property bool quoteExpanded: false
    property int draftFontSize: chat.fontSize
    readonly property int quoteFontSize: Math.max(10, chat.fontSize - 2)
    readonly property int sourceFontSize: Math.max(10, chat.fontSize - 3)
    readonly property color ink: "#27362D"
    readonly property color muted: "#627168"
    readonly property color line: Qt.darker(settings.palette.page, 1.09)
    color: settings.palette.surface
    radius: 12
    border.color: line
    clip: true

    function openSettings() {
        endpointField.text = chat.endpoint
        modelField.text = chat.modelName
        keyField.clear()
        draftFontSize = chat.fontSize
        configuring = true
        preferences.ScrollBar.vertical.position = 0
    }

    function sendDraft() {
        if (chat.send(composer.text)) {
            composer.clear()
            composer.forceActiveFocus()
            quoteExpanded = false
            messages.positionViewAtEnd()
        }
    }

    component HeaderIcon: Button {
        id: control
        required property string glyph
        required property string description
        implicitWidth: 32
        implicitHeight: 31
        padding: 0
        hoverEnabled: true
        Accessible.name: description
        ToolTip.text: description
        ToolTip.delay: 420
        ToolTip.visible: enabled && (hovered || visualFocus)
        contentItem: Item {
            NavGlyph {
                anchors.centerIn: parent
                width: 19; height: 19
                kind: control.glyph
                active: control.enabled && (control.hovered || control.visualFocus)
                activeColor: settings.palette.accent
                opacity: control.enabled ? 1 : 0.42
            }
        }
        background: Rectangle {
            radius: 7
            color: !control.enabled ? "transparent" : control.down ? settings.palette.selection
                : control.hovered ? settings.palette.page : "transparent"
            border.color: control.visualFocus ? settings.palette.accent : "transparent"
            Behavior on color { enabled: uiAnimationsEnabled; ColorAnimation { duration: 105 } }
        }
        HoverHandler { cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 3
            HeaderIcon {
                objectName: "studyChatBackSettings"
                visible: panel.configuring
                implicitWidth: 28
                glyph: "chat-back"
                description: "返回对话"
                onClicked: {
                    keyField.clear()
                    panel.configuring = false
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 31
                Text {
                    objectName: "studyChatWordmark"
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.configuring ? "对话设置" : "Cong"
                    color: panel.configuring ? panel.ink : settings.palette.accent
                    font.family: panel.configuring ? "Microsoft YaHei UI" : "Segoe UI"
                    font.pixelSize: panel.configuring ? 16 : 15
                    font.weight: Font.DemiBold
                    font.letterSpacing: panel.configuring ? 0 : 1.25
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: panel.floating
                    onPressed: panel.moveRequested()
                }
            }
            HeaderIcon {
                objectName: "studyChatCollapse"
                glyph: "chat-collapse"
                description: "收起对话栏"
                onClicked: panel.collapseRequested()
            }
            HeaderIcon {
                objectName: "studyChatNewConversation"
                visible: !panel.configuring
                enabled: !panel.chat.busy && messages.count > 0
                glyph: "chat-new"
                description: "新对话"
                onClicked: {
                    panel.chat.newChat()
                    composer.clear()
                    panel.quoteExpanded = false
                }
            }
            HeaderIcon {
                objectName: "studyChatSettings"
                visible: !panel.configuring
                enabled: !panel.chat.busy
                glyph: "chat-options"
                description: "设置"
                onClicked: panel.openSettings()
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: panel.line }

        ColumnLayout {
            visible: panel.configuring
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8
            ScrollView {
                id: preferences
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                ColumnLayout {
                    width: preferences.availableWidth
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "对话字号"
                            color: panel.ink
                            font.family: "Microsoft YaHei UI"
                            font.pixelSize: 12
                        }
                        AppButton {
                            objectName: "studyChatSmallerFont"
                            text: "−"; implicitWidth: 30; implicitHeight: 28
                            autoRepeat: true
                            enabled: panel.draftFontSize > panel.chat.minimumFontSize
                            Accessible.name: "减小对话字号"
                            onClicked: panel.draftFontSize--
                        }
                        Text {
                            Layout.preferredWidth: 42
                            horizontalAlignment: Text.AlignHCenter
                            text: panel.draftFontSize + " px"
                            color: panel.ink; font.pixelSize: 12
                        }
                        AppButton {
                            objectName: "studyChatLargerFont"
                            text: "+"; implicitWidth: 30; implicitHeight: 28
                            autoRepeat: true
                            enabled: panel.draftFontSize < panel.chat.maximumFontSize
                            Accessible.name: "增大对话字号"
                            onClicked: panel.draftFontSize++
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: fontSample.implicitHeight + 16
                        radius: 7
                        color: settings.palette.page
                        Text {
                            id: fontSample
                            objectName: "studyChatFontSample"
                            anchors.centerIn: parent
                            text: "Aa　あ　原文与翻译"
                            color: panel.ink
                            font.family: "Microsoft YaHei UI"
                            font.pixelSize: panel.draftFontSize
                        }
                    }
                    Item { Layout.preferredHeight: 4 }
                    Text { text: "OpenAI 兼容接口"; color: panel.ink; font.pixelSize: 12 }
                    AppField { id: endpointField; Layout.fillWidth: true; placeholderText: "http://127.0.0.1:8080/v1" }
                    Text { text: "模型 ID"; color: panel.ink; font.pixelSize: 12 }
                    AppField { id: modelField; Layout.fillWidth: true; placeholderText: "仅加载一个模型时可留空" }
                    Text { text: "API 密钥"; color: panel.ink; font.pixelSize: 12 }
                    AppField { id: keyField; Layout.fillWidth: true; echoMode: TextInput.Password; placeholderText: "留空保留已保存的密钥" }
                    Text {
                        Layout.fillWidth: true
                        text: "使用 Strata 时，填写它提供的本机接口地址。此设置仅用于学习对话。"
                        color: panel.muted; wrapMode: Text.Wrap; font.pixelSize: 12
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: !!panel.chat.status
                        text: panel.chat.status
                        color: panel.muted; wrapMode: Text.Wrap; font.pixelSize: 12
                    }
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                AppButton {
                    objectName: "studyChatSaveSettings"
                    text: "保存"; primary: true
                    onClicked: {
                        if (panel.chat.saveConnection(endpointField.text, modelField.text, keyField.text, panel.draftFontSize)) {
                            keyField.clear()
                            panel.configuring = false
                        }
                    }
                }
            }
        }

        Item {
            visible: !panel.configuring
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 70

            Text {
                objectName: "studyChatWelcome"
                visible: messages.count === 0
                anchors.centerIn: parent
                text: "随时开始"
                color: panel.ink
                font.family: "Microsoft YaHei UI"
                font.pixelSize: 22
                font.weight: Font.DemiBold
            }

            ListView {
                id: messages
                objectName: "studyChatMessages"
                anchors.fill: parent
                clip: true
                spacing: 18
                model: panel.chat
                boundsBehavior: Flickable.StopAtBounds
                property bool following: true
                onMovementEnded: following = atYEnd || contentHeight - contentY - height < 36
                onHeightChanged: if (following) Qt.callLater(positionViewAtEnd)
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                delegate: Item {
                    id: message
                    required property string speaker
                    required property string body
                    required property string quotedText
                    required property string sourceLabel
                    readonly property bool question: speaker === "user"
                    width: messages.width - 8
                    height: question ? outgoing.height + 2 : answer.visible ? answer.height + 4 : 0

                    Text {
                        id: questionMeasure
                        visible: false
                        text: message.body
                        textFormat: Text.PlainText
                        font: questionText.font
                    }

                    Rectangle {
                        id: outgoing
                        objectName: "studyChatQuestion"
                        visible: message.question
                        anchors.right: parent.right
                        height: questionContents.implicitHeight + 18
                        width: Math.min(parent.width * 0.86, Math.max(46, questionMeasure.implicitWidth + 24,
                                                                    message.quotedText ? 205 : 0))
                        radius: 13
                        color: settings.palette.selection

                        ColumnLayout {
                            id: questionContents
                            x: 12; y: 9
                            width: parent.width - 24
                            spacing: 6

                            RowLayout {
                                visible: !!message.quotedText
                                Layout.fillWidth: true
                                spacing: 7
                                Rectangle {
                                    Layout.fillHeight: true
                                    implicitWidth: 2
                                    radius: 1
                                    color: settings.palette.accent
                                    opacity: 0.58
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        text: message.sourceLabel
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        color: panel.muted
                                        font.pixelSize: panel.sourceFontSize
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: message.quotedText
                                        textFormat: Text.PlainText
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                        color: panel.muted
                                        font.pixelSize: panel.quoteFontSize
                                    }
                                }
                            }
                            TextEdit {
                                id: questionText
                                Layout.fillWidth: true
                                Layout.preferredHeight: contentHeight
                                text: message.body
                                readOnly: true
                                selectByMouse: true
                                textFormat: TextEdit.PlainText
                                wrapMode: TextEdit.Wrap
                                color: panel.ink
                                selectionColor: settings.palette.page
                                font.family: "Microsoft YaHei UI"
                                font.pixelSize: panel.chat.fontSize
                            }
                        }
                    }

                    TextEdit {
                        id: answer
                        objectName: "studyChatAnswer"
                        visible: !message.question && (message.body.length > 0 || panel.chat.busy)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 3
                        height: contentHeight + 5
                        topPadding: 2
                        text: message.body || "正在回复…"
                        readOnly: true
                        selectByMouse: true
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        color: message.body ? panel.ink : panel.muted
                        selectionColor: settings.palette.selection
                        font.family: "Microsoft YaHei UI"
                        font.pixelSize: panel.chat.fontSize
                    }
                }
                Connections {
                    target: panel.chat
                    function onConversationChanged() {
                        if (messages.following)
                            Qt.callLater(messages.positionViewAtEnd)
                    }
                }
            }
        }

        RowLayout {
            visible: !panel.configuring && !!panel.chat.status
            Layout.fillWidth: true
            Text {
                text: panel.chat.status
                color: panel.muted; font.pixelSize: 12; wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            AppButton {
                visible: panel.chat.canRetry
                text: "重试"; flat: true; implicitWidth: 45; implicitHeight: 28
                onClicked: panel.chat.retry()
            }
        }

        Rectangle {
            visible: !panel.configuring
            Layout.fillWidth: true
            implicitHeight: composerLayout.implicitHeight + 16
            color: settings.palette.surface
            border.color: composer.activeFocus ? settings.palette.accent : panel.line
            radius: 10

            ColumnLayout {
                id: composerLayout
                x: 8; y: 8; width: parent.width - 16
                spacing: 5

                Rectangle {
                    objectName: "studyChatQuote"
                    visible: !!panel.chat.quote
                    Layout.fillWidth: true
                    implicitHeight: quoteContents.implicitHeight + 12
                    radius: 7
                    color: settings.palette.selection
                    ColumnLayout {
                        id: quoteContents
                        x: 8; y: 6; width: parent.width - 16
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: "引用 · " + panel.chat.source
                                color: settings.palette.accent; elide: Text.ElideRight; font.pixelSize: panel.sourceFontSize
                            }
                            AppButton {
                                text: panel.quoteExpanded ? "收起" : "展开"
                                flat: true; implicitWidth: 40; implicitHeight: 23
                                onClicked: panel.quoteExpanded = !panel.quoteExpanded
                            }
                            AppButton {
                                objectName: "studyChatClearQuote"
                                text: "×"; flat: true; implicitWidth: 23; implicitHeight: 23
                                Accessible.name: "移除引用"
                                onClicked: { panel.chat.clearQuote(); panel.quoteExpanded = false }
                            }
                        }
                        Text {
                            objectName: "studyChatQuoteText"
                            visible: !panel.quoteExpanded
                            Layout.fillWidth: true
                            text: panel.chat.quote
                            textFormat: Text.PlainText; wrapMode: Text.Wrap
                            maximumLineCount: 2; elide: Text.ElideRight
                            color: panel.ink; font.pixelSize: panel.quoteFontSize
                        }
                        ScrollView {
                            id: quoteScroll
                            visible: panel.quoteExpanded
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(96, quoteText.contentHeight)
                            contentWidth: availableWidth
                            clip: true
                            TextEdit {
                                id: quoteText
                                width: quoteScroll.availableWidth
                                height: contentHeight
                                text: panel.chat.quote
                                readOnly: true; selectByMouse: true; textFormat: TextEdit.PlainText
                                wrapMode: TextEdit.Wrap; color: panel.ink; font.pixelSize: panel.quoteFontSize
                            }
                        }
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(116, Math.max(56, composer.contentHeight + 14))
                    clip: true
                    TextArea {
                        id: composer
                        objectName: "studyChatComposer"
                        placeholderText: "输入你的问题"
                        placeholderTextColor: panel.muted
                        color: panel.ink
                        selectionColor: settings.palette.selection
                        selectByMouse: true
                        wrapMode: TextArea.Wrap
                        font.family: "Microsoft YaHei UI"; font.pixelSize: panel.chat.fontSize
                        background: null
                        ContextMenu.menu: AppTextMenu { editor: composer }
                        Keys.onPressed: function(event) {
                            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                    && !(event.modifiers & Qt.ShiftModifier) && !inputMethodComposing) {
                                panel.sendDraft()
                                event.accepted = true
                            }
                        }
                    }
                }
                AppButton {
                    objectName: "studyChatSend"
                    Layout.alignment: Qt.AlignRight
                    text: panel.chat.busy ? "停止" : "发送"
                    primary: true
                    implicitHeight: 30
                    enabled: panel.chat.busy || !!composer.text.trim()
                    onClicked: panel.chat.busy ? panel.chat.stop() : panel.sendDraft()
                }
            }
        }
    }
}
