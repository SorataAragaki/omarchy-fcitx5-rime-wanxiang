import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "fcitx5-rime-wanxiang"

  readonly property var imState: InputMethodState.state
  readonly property string helperPath: decodeURIComponent(String(Qt.resolvedUrl("bin/fcitx5-panel")).replace("file://", ""))
  readonly property string setupPath: decodeURIComponent(String(Qt.resolvedUrl("setup.sh")).replace("file://", ""))

  property var status: ({
    running: false,
    current: "",
    group: "",
    groups: [],
    methods: [],
    themes: [],
    theme: "",
    rime: false,
    schema: "",
    pinyin: "",
    pinyinSchemes: [],
    updater: false,
    configtool: false,
    deps: {}
  })
  property bool popupOpen: false
  property string page: "main"
  property string busyAction: ""
  property string notice: ""
  property string lastError: ""

  // Clicking a theme selects it and opens a side preview rendered with the
  // palette read from that theme's theme.conf. Hover never changes Fcitx5.
  property string selectedTheme: ""
  property var previewColors: ({})

  readonly property bool running: status.running === true
  readonly property var methods: Array.isArray(status.methods) ? status.methods : []
  readonly property var groups: Array.isArray(status.groups) ? status.groups : []
  readonly property var themes: Array.isArray(status.themes) ? status.themes : []
  readonly property string groupName: String(status.group || "")
  readonly property string currentTheme: String(status.theme || "")
  readonly property string schema: String(status.schema || "")
  readonly property bool rime: status.rime === true
  readonly property string pinyin: String(status.pinyin || "")
  readonly property var pinyinSchemes: Array.isArray(status.pinyinSchemes) ? status.pinyinSchemes : []
  readonly property string currentId: String((imState && imState.current) || status.current || "")
  readonly property bool depsIncomplete: {
    var deps = status.deps || {}
    return deps.fcitx5 !== true || deps.fcitx5Rime !== true
      || deps.wanxiang !== true || deps.updater !== true
  }

  readonly property string currentLabel: labelFor(currentId,
    imState && imState.current ? imState.label : "",
    imState && imState.current ? imState.name : "")
  readonly property string currentName: {
    var state = imState || {}
    if (state.current && state.current === root.currentId && state.name)
      return String(state.name)
    for (var i = 0; i < root.methods.length; i++) {
      if (String(root.methods[i].id) === root.currentId) return String(root.methods[i].name || "")
    }
    return root.currentId
  }
  readonly property string barLabel: currentLabel !== "" ? "󰌌 " + currentLabel : "󰌌"
  readonly property string tooltipText: running
    ? strings.t("widget.tooltip").arg(currentName || root.currentId)
    : strings.t("widget.stopped")

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function close() {
    selectedTheme = ""
    previewColors = ({})
    popupOpen = false
    page = "main"
  }

  function labelFor(id, label, name) {
    var method = String(id || "")
    if (method === "") return ""
    if (method.indexOf("keyboard-") === 0) {
      var letters = String(label || "").replace(/[^A-Za-z]/g, "")
      return letters !== "" ? letters.substring(0, 2).toUpperCase() : "EN"
    }
    var abbr = String(label || "").substring(0, 3)
    if (abbr !== "") return abbr
    return String(name || method).substring(0, 2)
  }

  function methodDetail(method) {
    if (String(method.id) === "rime") return "Rime" + (root.schema ? " · " + root.schema : "")
    var label = String(method.label || "")
    var language = String(method.language || "")
    var parts = []
    if (label !== "" && label !== language) parts.push(label)
    if (language !== "") parts.push(language)
    return parts.join(" · ")
  }

  function pinyinName(code) {
    for (var i = 0; i < root.pinyinSchemes.length; i++) {
      if (String(root.pinyinSchemes[i].code) === String(code))
        return String(root.pinyinSchemes[i].name || code)
    }
    return String(code || "")
  }

  function applyStatus(raw) {
    var doc
    try {
      doc = JSON.parse(String(raw || ""))
    } catch (error) {
      return
    }
    if (!doc || typeof doc !== "object" || !Array.isArray(doc.methods)) return
    status = doc
  }

  function refreshStatus() {
    if (statusProc.running) return
    statusProc.running = true
  }

  function runAction(name, argument) {
    if (actionProc.running) return
    lastError = ""
    busyAction = name
    actionProc.action = name
    actionProc.argument = String(argument || "")
    actionProc.command = [helperPath, name]
    if (argument !== undefined && argument !== "") actionProc.command = [helperPath, name, String(argument)]
    actionProc.running = true
  }

  function openPanel() {
    page = "main"
    lastError = ""
    selectedTheme = ""
    previewColors = ({})
    popupOpen = true
    refreshStatus()
  }

  function selectTheme(name) {
    if (root.page !== "themes" || name === "") return
    selectedTheme = name
    previewColors = ({})
    previewProc.command = [helperPath, "theme-info", name]
    previewProc.running = true
  }

  function colour(value, fallback) {
    var text = String(value || "")
    return /^#[0-9a-fA-F]{6}$/.test(text) ? text : fallback
  }

  function applySelectedTheme() {
    if (selectedTheme === "") return
    runAction("theme", selectedTheme)
  }

  function launchUpdater() {
    Quickshell.execDetached(["omarchy-launch-terminal", "rime-wanxiang-updater"])
    close()
  }

  function launchConfigtool() {
    Quickshell.execDetached(["fcitx5-configtool"])
    close()
  }

  function startFcitx() {
    busyAction = "start"
    Quickshell.execDetached(["fcitx5", "-d"])
    startTimer.restart()
  }

  function launchSetup() {
    Quickshell.execDetached(["omarchy-launch-terminal", setupPath])
    close()
  }

  onPopupOpenChanged: {
    if (!popupOpen) {
      page = "main"
      lastError = ""
      selectedTheme = ""
      previewColors = ({})
    }
  }

  Component.onCompleted: refreshStatus()

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.barLabel
    fontSize: Style.font.body
    horizontalMargin: 6
    tooltipText: root.tooltipText
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) {
        if (root.popupOpen) root.close()
        else root.openPanel()
      }
    }
    onWheelMoved: function(delta) {
      if (delta !== 0) InputMethodState.cycle(delta > 0)
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(root.page === "themes" ? Style.space(700) : Style.space(340))
    contentHeight: popup.fittedContentHeight(content.implicitHeight)

    Column {
      id: content
      width: parent.width
      spacing: Style.space(4)

      // ------------------------------------------------------------- main
      Column {
        id: mainPage
        width: parent.width
        visible: root.page === "main"
        spacing: Style.space(2)

        Row {
          width: parent.width
          spacing: Style.space(10)
          height: Math.max(headerTitle.implicitHeight, headerGlyph.implicitHeight) + Style.space(8)

          Text {
            id: headerGlyph
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: "󰌌"
            color: Commons.Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
          }

          Column {
            id: headerTitle
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(1)

            Text {
              textFormat: Text.PlainText
              text: strings.t("panel.title")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            Text {
              textFormat: Text.PlainText
              text: root.running
                ? strings.t("panel.statusRunning")
                : strings.t("panel.statusStopped")
              color: Qt.rgba(Commons.Color.popups.text.r,
                             Commons.Color.popups.text.g,
                             Commons.Color.popups.text.b, 0.62)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }
        }

        Text {
          visible: root.lastError !== ""
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("panel.error")
          color: Commons.Color.urgent
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
          topPadding: Style.space(2)
          bottomPadding: Style.space(2)
        }

        Text {
          visible: root.notice === "pinyin"
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("panel.pinyinChanged")
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          topPadding: Style.space(2)
          bottomPadding: Style.space(2)
        }

        Text {
          visible: root.notice === "theme"
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("panel.themeApplied")
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          topPadding: Style.space(2)
          bottomPadding: Style.space(2)
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("panel.methods")
          color: Qt.rgba(Commons.Color.popups.text.r,
                         Commons.Color.popups.text.g,
                         Commons.Color.popups.text.b, 0.5)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
          topPadding: Style.space(4)
          bottomPadding: Style.space(2)
        }

        MenuRow {
          width: parent.width
          visible: !root.running
          icon: "󰐥"
          label: strings.t("panel.start")
          detail: strings.t("panel.startHint")
          busy: root.busyAction === "start"
          onActivated: root.startFcitx()
        }

        MenuRow {
          width: parent.width
          visible: root.depsIncomplete
          icon: "󰆺"
          label: strings.t("panel.setup")
          detail: strings.t("panel.setupHint")
          onActivated: root.launchSetup()
        }

        ListView {
          id: methodList
          width: parent.width
          height: Math.min(root.methods.length * Style.space(38), Style.space(228))
          visible: root.methods.length > 0
          clip: true
          model: root.methods
          spacing: Style.space(1)
          boundsBehavior: Flickable.StopAtBounds

          delegate: MenuRow {
            width: ListView.view.width
            label: String(modelData.name || modelData.id)
            detail: root.methodDetail(modelData)
            checked: String(modelData.id) === root.currentId
            onActivated: root.runAction("switch", String(modelData.id))
          }
        }

        Text {
          visible: root.running && root.methods.length === 0
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("panel.noMethods")
          color: Qt.rgba(Commons.Color.popups.text.r,
                         Commons.Color.popups.text.g,
                         Commons.Color.popups.text.b, 0.62)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          topPadding: Style.space(4)
          bottomPadding: Style.space(4)
        }

        MenuRow {
          width: parent.width
          visible: root.groups.length > 1
          icon: "󰒓"
          label: strings.t("panel.groupValue").arg(root.groupName)
          detail: strings.t("panel.groupHint")
          submenu: true
          onActivated: root.page = "groups"
        }

        Rectangle {
          width: parent.width
          height: 1
          color: Qt.rgba(Commons.Color.popups.text.r,
                         Commons.Color.popups.text.g,
                         Commons.Color.popups.text.b, 0.14)
        }

        Row {
          width: parent.width
          spacing: Style.space(4)
          height: Math.max(rimeTitle.implicitHeight, schemaLabel.implicitHeight) + Style.space(6)

          Text {
            id: rimeTitle
            textFormat: Text.PlainText
            text: strings.t("panel.rime")
            color: Qt.rgba(Commons.Color.popups.text.r,
                           Commons.Color.popups.text.g,
                           Commons.Color.popups.text.b, 0.5)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Item {
            width: Math.max(0, parent.width - rimeTitle.implicitWidth
                               - schemaLabel.implicitWidth - parent.spacing * 2)
            height: 1
          }

          Text {
            id: schemaLabel
            textFormat: Text.PlainText
            text: root.schema
            color: Qt.rgba(Commons.Color.popups.text.r,
                           Commons.Color.popups.text.g,
                           Commons.Color.popups.text.b, 0.5)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        MenuRow {
          width: parent.width
          visible: root.rime
          icon: "󰒓"
          label: strings.t("panel.pinyin")
          detail: strings.t("panel.pinyinHint").arg(root.pinyin !== "" ? root.pinyinName(root.pinyin) : "—")
          submenu: true
          onActivated: root.page = "pinyin"
        }

        MenuRow {
          width: parent.width
          visible: root.rime
          icon: "󰑐"
          label: strings.t("panel.deploy")
          detail: root.busyAction === "deploy"
            ? strings.t("panel.deploying")
            : (root.notice === "deploy" ? strings.t("panel.deployTriggered") : strings.t("panel.deployHint"))
          busy: root.busyAction === "deploy"
          enabled: root.busyAction === ""
          onActivated: root.runAction("deploy")
        }

        MenuRow {
          width: parent.width
          visible: root.rime
          icon: "󰓦"
          label: strings.t("panel.sync")
          detail: root.busyAction === "sync"
            ? strings.t("panel.syncing")
            : (root.notice === "sync" ? strings.t("panel.synced") : strings.t("panel.syncHint"))
          busy: root.busyAction === "sync"
          enabled: root.busyAction === ""
          onActivated: root.runAction("sync")
        }

        Rectangle {
          width: parent.width
          height: 1
          color: Qt.rgba(Commons.Color.popups.text.r,
                         Commons.Color.popups.text.g,
                         Commons.Color.popups.text.b, 0.14)
        }

        MenuRow {
          width: parent.width
          icon: "󰏘"
          label: strings.t("panel.theme")
          detail: root.currentTheme !== ""
            ? strings.t("panel.themeHint").arg(root.currentTheme)
            : strings.t("panel.themesEmpty")
          submenu: true
          onActivated: root.page = "themes"
        }

        MenuRow {
          width: parent.width
          visible: root.running && status.updater === true
          icon: "󰇚"
          label: strings.t("panel.updater")
          detail: strings.t("panel.updaterHint")
          onActivated: root.launchUpdater()
        }

        MenuRow {
          width: parent.width
          visible: status.configtool === true
          icon: "󰒓"
          label: strings.t("panel.configtool")
          detail: strings.t("panel.configtoolHint")
          onActivated: root.launchConfigtool()
        }
      }

      // ------------------------------------------------------------ themes
      Column {
        id: themesPage
        width: parent.width
        visible: root.page === "themes"
        spacing: Style.space(2)

        MenuRow {
          width: parent.width
          icon: "󰁍"
          label: strings.t("panel.themes")
          detail: strings.t("panel.back")
          onActivated: root.page = "main"
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: selectedTheme !== ""
            ? strings.t("panel.themePreviewing").arg(selectedTheme)
            : strings.t("panel.themePreviewHint")
          color: Qt.rgba(Commons.Color.popups.text.r,
                         Commons.Color.popups.text.g,
                         Commons.Color.popups.text.b, 0.5)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          topPadding: Style.space(2)
          bottomPadding: Style.space(2)
        }

        Row {
          width: parent.width
          spacing: Style.space(8)

          Column {
            id: themeListColumn
            width: Math.round((parent.width - parent.spacing) * 0.48)
            spacing: Style.space(1)

            ListView {
              width: parent.width
              height: Math.min(root.themes.length * Style.space(38), Style.space(320))
              visible: root.themes.length > 0
              clip: true
              model: root.themes
              spacing: Style.space(1)
              boundsBehavior: Flickable.StopAtBounds

              delegate: MenuRow {
                width: ListView.view.width
                label: String(modelData)
                checked: String(modelData) === root.currentTheme
                onActivated: root.selectTheme(String(modelData))
              }
            }

            Text {
              visible: root.themes.length === 0
              width: parent.width
              textFormat: Text.PlainText
              text: strings.t("panel.themesEmpty")
              color: Qt.rgba(Commons.Color.popups.text.r,
                             Commons.Color.popups.text.g,
                             Commons.Color.popups.text.b, 0.62)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              topPadding: Style.space(6)
              bottomPadding: Style.space(6)
            }
          }

          Rectangle {
            id: themePreviewPane
            width: parent.width - themeListColumn.width - parent.spacing
            height: Math.max(themeListColumn.implicitHeight,
                             previewBody.implicitHeight + Style.space(12))
            radius: Style.cornerRadius
            color: Qt.rgba(Commons.Color.popups.text.r,
                           Commons.Color.popups.text.g,
                           Commons.Color.popups.text.b, 0.06)
            border.width: 1
            border.color: Qt.rgba(Commons.Color.popups.text.r,
                                  Commons.Color.popups.text.g,
                                  Commons.Color.popups.text.b, 0.14)

            Column {
              id: previewBody
              anchors.fill: parent
              anchors.margins: Style.space(8)
              spacing: Style.space(6)

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: selectedTheme !== ""
                  ? strings.t("panel.previewTitle").arg(selectedTheme)
                  : strings.t("panel.previewEmpty")
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.bold: true
                elide: Text.ElideRight
              }

              Rectangle {
                width: parent.width
                height: Style.space(96)
                radius: Style.cornerRadius
                color: root.colour(previewColors.background, "#1a1b26")
                border.width: 1
                border.color: root.colour(previewColors.border, "#292e42")

                Column {
                  anchors.fill: parent
                  anchors.margins: Style.space(8)
                  spacing: Style.space(2)

                  Text {
                    textFormat: Text.PlainText
                    text: "万 象 拼 音"
                    color: root.colour(previewColors.text, "#a9b1d6")
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                  }

                  Row {
                    spacing: Style.space(3)

                    Rectangle {
                      radius: 2
                      color: root.colour(previewColors.highlight, "#7aa2f7")
                      implicitWidth: highlightSample.implicitWidth + Style.space(8)
                      implicitHeight: highlightSample.implicitHeight + Style.space(2)

                      Text {
                        id: highlightSample
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: "1. 你好"
                        color: root.colour(previewColors.highlightText, "#1a1b26")
                        font.family: Style.font.family
                        font.pixelSize: Style.font.body
                      }
                    }

                    Text {
                      textFormat: Text.PlainText
                      text: "2. 世界"
                      color: root.colour(previewColors.text, "#a9b1d6")
                      font.family: Style.font.family
                      font.pixelSize: Style.font.body
                    }

                    Text {
                      textFormat: Text.PlainText
                      text: "3. 中州韵"
                      color: root.colour(previewColors.text, "#a9b1d6")
                      font.family: Style.font.family
                      font.pixelSize: Style.font.body
                    }
                  }
                }
              }

              MenuRow {
                width: parent.width
                visible: root.selectedTheme !== ""
                icon: "󰄲"
                label: strings.t("panel.previewApply")
                detail: root.selectedTheme === root.currentTheme
                  ? strings.t("panel.previewApplied")
                  : strings.t("panel.previewApplyHint")
                busy: root.busyAction === "theme"
                enabled: root.busyAction === ""
                onActivated: root.applySelectedTheme()
              }
            }
          }
        }
      }

      // ------------------------------------------------------------ pinyin
      Column {
        id: pinyinPage
        width: parent.width
        visible: root.page === "pinyin"
        spacing: Style.space(2)

        MenuRow {
          width: parent.width
          icon: "󰁍"
          label: strings.t("panel.pinyinTitle")
          detail: strings.t("panel.back")
          onActivated: root.page = "main"
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("panel.pinyinHintDeploy")
          color: Qt.rgba(Commons.Color.popups.text.r,
                         Commons.Color.popups.text.g,
                         Commons.Color.popups.text.b, 0.5)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
          topPadding: Style.space(2)
          bottomPadding: Style.space(2)
        }

        ListView {
          width: parent.width
          height: Math.min(root.pinyinSchemes.length * Style.space(38), Style.space(320))
          visible: root.pinyinSchemes.length > 0
          clip: true
          model: root.pinyinSchemes
          spacing: Style.space(1)
          boundsBehavior: Flickable.StopAtBounds

          delegate: MenuRow {
            width: ListView.view.width
            label: String(modelData.name || modelData.code)
            detail: String(modelData.code)
            checked: String(modelData.code) === root.pinyin
            enabled: root.busyAction === ""
            onActivated: root.runAction("pinyin", String(modelData.code))
          }
        }
      }

      // ------------------------------------------------------------ groups
      Column {
        id: groupsPage
        width: parent.width
        visible: root.page === "groups"
        spacing: Style.space(2)

        MenuRow {
          width: parent.width
          icon: "󰁍"
          label: strings.t("panel.group")
          detail: strings.t("panel.back")
          onActivated: root.page = "main"
        }

        Column {
          width: parent.width
          spacing: Style.space(1)

          Repeater {
            model: root.groups

            delegate: MenuRow {
              width: parent.width
              label: String(modelData)
              checked: String(modelData) === root.groupName
              onActivated: root.runAction("group", String(modelData))
            }
          }
        }
      }
    }
  }

  Process {
    id: statusProc
    command: [root.helperPath, "status"]
    running: false

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
  }

  Process {
    id: actionProc
    property string action: ""
    property string argument: ""
    command: [root.helperPath, "status"]
    running: false

    stdout: StdioCollector {
      id: actionOutput
      waitForEnd: true
    }

    onExited: function(code) {
      var action = actionProc.action
      busyAction = ""

      if (code !== 0) {
        lastError = strings.t("panel.error")
        return
      }

      var doc = null
      try {
        doc = JSON.parse(String(actionOutput.text || ""))
      } catch (error) {
      }

      if (doc && Array.isArray(doc.methods)) {
        status = doc
      }

      if (action === "switch") {
        root.close()
      } else if (action === "group") {
        root.page = "main"
        root.refreshStatus()
      } else if (action === "pinyin") {
        root.page = "main"
        root.notice = "pinyin"
        noticeTimer.restart()
        root.refreshStatus()
      } else if (action === "deploy" || action === "sync") {
        root.notice = action
        noticeTimer.restart()
      } else if (action === "start") {
        root.refreshStatus()
      } else if (action === "theme") {
        root.notice = "theme"
        noticeTimer.restart()
        root.refreshStatus()
      }
    }
  }

  Process {
    id: previewProc
    command: [root.helperPath, "theme-info", ""]
    running: false

    stdout: StdioCollector {
      id: previewOutput
      waitForEnd: true
    }

    onExited: function(code) {
      if (code !== 0) {
        lastError = strings.t("panel.error")
        previewColors = ({})
        return
      }
      var doc = null
      try {
        doc = JSON.parse(String(previewOutput.text || ""))
      } catch (error) {
      }
      if (doc && doc.ok === true) previewColors = doc
    }
  }

  Timer {
    id: noticeTimer
    interval: 4000
    onTriggered: root.notice = ""
  }

  Timer {
    id: startTimer
    interval: 1400
    onTriggered: {
      root.busyAction = ""
      root.refreshStatus()
    }
  }
}
