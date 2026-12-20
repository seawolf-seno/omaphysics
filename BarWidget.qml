import QtQuick
import qs.Commons
import qs.Ui

// The atom in the bar. A click opens the tutor; while skills are due for
// review the count sits beside the atom. Panel.qml owns the course, the
// saved progress and every view; this file only hosts it.
BarWidget {
  id: root
  moduleName: "seawolf.omaphysics"

  readonly property var panel: panelLoader.item
  readonly property int dueCount: panel ? panel.dueCount : 0

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property bool opened: panel ? panel.opened === true : false
  readonly property bool popoutSwitchClosing: panel ? panel.popoutSwitchClosing === true : false

  function open() { if (panel) panel.open() }
  function close() { if (panel) panel.close() }
  function togglePanel() { if (panel) panel.toggle() }
  function closeForPopoutSwitch() { if (panel) panel.closeForPopoutSwitch() }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  ShellIpc {
    target: "seawolf.omaphysics"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.togglePanel() }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.dueCount > 0 && !root.vertical ? "\u{F0768} " + I18n.formatNumber(root.dueCount) : "\u{F0768}"
    tooltipText: root.dueCount > 0
      ? strings.tn("bar.tooltipDue", root.dueCount).arg(I18n.formatNumber(root.dueCount))
      : strings.t("bar.tooltip")
    onPressed: function(mouseButton) { root.togglePanel() }
  }
}
