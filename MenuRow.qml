import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

// One line of the panel: an optional glyph, a label with an optional second
// line, and a trailing mark (chosen, submenu) or a spinner. The popup owns
// dismissal; a row only reports that it was activated.
Rectangle {
  id: root

  property string icon: ""
  property string label: ""
  property string detail: ""
  property bool checked: false
  property bool submenu: false
  property bool enabled: true
  property bool busy: false

  signal activated()
  signal hovered()
  signal unhovered()

  width: parent ? parent.width : 0
  implicitHeight: Math.max(Style.spacing.popupRowHeight + Style.space(6),
                           body.implicitHeight + Style.space(8))
  height: implicitHeight
  radius: Style.cornerRadius
  color: hover.hovered && root.enabled ? Style.hoverFill : "transparent"
  opacity: root.enabled ? 1 : 0.45

  readonly property color textColor: Commons.Color.popups.text
  readonly property color mutedColor: Qt.rgba(textColor.r, textColor.g, textColor.b, 0.62)
  readonly property bool arrow: root.submenu
  readonly property string arrowGlyph: Commons.I18n.rightToLeft ? "‹" : "›"

  RowLayout {
    id: body
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.leftMargin: Style.spacing.controlPaddingX
    anchors.rightMargin: Style.spacing.controlPaddingX
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.spacing.controlGap

    Text {
      id: glyph
      visible: root.icon !== ""
      Layout.alignment: Qt.AlignVCenter
      textFormat: Text.PlainText
      text: root.icon
      color: root.textColor
      font.family: Style.font.family
      font.pixelSize: Style.font.icon
      transformOrigin: Item.Center

      RotationAnimator on rotation {
        running: root.busy
        loops: Animation.Infinite
        duration: Style.duration(900)
        from: 0
        to: 360
      }
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0

      Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        text: root.label
        color: root.textColor
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        elide: Text.ElideRight
      }

      Text {
        Layout.fillWidth: true
        visible: root.detail !== ""
        textFormat: Text.PlainText
        text: root.detail
        color: root.mutedColor
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }

    Text {
      visible: root.checked || root.arrow
      Layout.alignment: Qt.AlignVCenter
      textFormat: Text.PlainText
      text: root.checked ? "✓" : root.arrowGlyph
      color: root.checked ? Commons.Color.accent : root.mutedColor
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
  }

  MouseArea {
    id: hover
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onEntered: if (root.enabled) root.hovered()
    onExited: root.unhovered()
    onClicked: if (root.enabled && !root.busy) root.activated()
  }
}
