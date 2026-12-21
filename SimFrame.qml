import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The frame every simulation sits in: title, a "predict first" question,
// the scene (the simulation's own children), a readout, play / reset /
// slow motion / time controls, sliders, the answer to the prediction once
// the run has been watched to the end, and things to try.
//
// A simulation is a SimFrame with its own properties and Canvas children;
// `sliders` names those properties ({ key, label, min, max, step, unit,
// scale }) and the frame writes them. Time only moves while playing, and the
// timer runs only then. Nothing plays on its own.
Column {
  id: frame

  property var strings: null
  property var params: ({})
  property string title: ""
  property string lead: ""
  property string icon: "\u{F1591}"
  property var explore: []
  property var predict: null
  property var sliders: []
  property string readout: ""

  property real duration: 1
  property real t: 0
  property bool playing: false
  property bool slow: false
  property bool watched: false
  property int choice: -1

  default property alias scene: sceneColumn.data
  readonly property alias sceneWidth: sceneColumn.width

  readonly property color fg: Commons.Color.popups.text
  readonly property color accent: Style.selectedStateColor(fg, Commons.Color.accent)
  readonly property bool revealed: predict !== null && watched
  // A fixed set of colors for physical quantities, so they never collapse
  // into one another when a theme's accent matches its text. Each differs
  // in lightness as well as hue; every series also carries a label.
  readonly property color bg: Commons.Color.popups.background
  readonly property bool darkBackground: (0.299 * bg.r + 0.587 * bg.g + 0.114 * bg.b) < 0.5
  readonly property color blue: darkBackground ? "#6fb1ff" : "#1f5fbf"
  readonly property color amber: darkBackground ? "#f2b441" : "#9a6a00"
  readonly property color red: darkBackground ? "#ff7a6b" : "#c03a2b"
  // Colors for Plot.js
  readonly property var plotColors: ({ fg: fg, dim: Qt.rgba(fg.r, fg.g, fg.b, 0.62), faint: Qt.rgba(fg.r, fg.g, fg.b, 0.22), grid: Qt.rgba(fg.r, fg.g, fg.b, 0.3) })
  readonly property int fontPx: Style.font.caption
  readonly property string canvasFont: Style.font.caption + "px \"" + Style.font.resolvedFamily + "\""

  function tr(key) { return strings ? strings.t(key) : key }
  function num(v, fallback) { var n = Number(v); return v === undefined || v === null || isNaN(n) ? fallback : n }
  function fmt(v, decimals) { var d = decimals === undefined ? 2 : decimals; var p = Math.pow(10, d); return I18n.formatNumber(Math.round(v * p) / p, d) }
  function reset() { playing = false; t = 0 }
  function togglePlay() {
    if (t >= duration) t = 0
    playing = !playing
  }

  onTChanged: if (t >= duration - 1e-6 && t > 0) watched = true
  onDurationChanged: if (t > duration) t = duration

  spacing: Style.space(8)
  width: parent ? parent.width : 0

  Timer {
    interval: 33
    repeat: true
    running: frame.playing && frame.visible
    onTriggered: {
      var next = frame.t + interval / 1000 * (frame.slow ? 0.25 : 1)
      if (next >= frame.duration) { frame.t = frame.duration; frame.playing = false } else frame.t = next
    }
  }

  Rectangle {
    width: parent.width
    height: inner.implicitHeight + Style.space(24)
    radius: Style.cornerRadius
    color: Qt.rgba(frame.fg.r, frame.fg.g, frame.fg.b, 0.04)
    border.width: Math.max(1, Style.space(1))
    border.color: Qt.rgba(frame.fg.r, frame.fg.g, frame.fg.b, 0.14)

    Column {
      id: inner
      x: Style.space(12)
      y: Style.space(12)
      width: parent.width - Style.space(24)
      spacing: Style.space(10)

      Row {
        spacing: Style.space(8)
        Plain { text: frame.icon; font.pixelSize: Style.font.icon; wrapMode: Text.NoWrap }
        Plain { text: frame.title; font.bold: true; wrapMode: Text.NoWrap }
      }
      Rich { visible: frame.lead !== ""; width: parent.width; html: frame.lead; dim: true; font.pixelSize: Style.font.bodySmall }

      // ---- Predict first
      Rectangle {
        visible: frame.predict !== null
        width: parent.width
        height: predictColumn.implicitHeight + Style.space(20)
        radius: Style.cornerRadius
        color: Qt.rgba(frame.accent.r, frame.accent.g, frame.accent.b, 0.07)

        Column {
          id: predictColumn
          x: Style.space(12)
          y: Style.space(10)
          width: parent.width - Style.space(24)
          spacing: Style.space(8)

          Plain { text: "\u{F1344}  " + frame.tr("sim.predict"); font.bold: true; color: frame.accent }
          Rich { width: parent.width; html: frame.predict ? frame.predict.question : "" }

          Flow {
            width: parent.width
            spacing: Style.space(8)
            Repeater {
              model: frame.predict ? frame.predict.choices : []
              Rectangle {
                id: tile
                required property var modelData
                required property int index
                readonly property bool picked: frame.choice === index
                readonly property bool isAnswer: frame.revealed && index === frame.predict.answer
                width: Math.min(Style.space(190), (predictColumn.width - Style.space(16)) / Math.max(1, frame.predict.choices.length))
                height: tileColumn.implicitHeight + Style.space(14)
                radius: Style.cornerRadius
                color: picked ? Qt.rgba(frame.accent.r, frame.accent.g, frame.accent.b, 0.14) : Qt.rgba(frame.fg.r, frame.fg.g, frame.fg.b, 0.04)
                border.width: picked || isAnswer ? Math.max(2, Style.space(2)) : Math.max(1, Style.space(1))
                border.color: isAnswer ? frame.accent : (picked ? frame.accent : Qt.rgba(frame.fg.r, frame.fg.g, frame.fg.b, 0.2))

                Column {
                  id: tileColumn
                  x: Style.space(8)
                  y: Style.space(7)
                  width: parent.width - Style.space(16)
                  spacing: Style.space(4)
                  MiniGraph {
                    visible: tile.modelData.shape !== undefined && tile.modelData.shape !== ""
                    width: parent.width
                    height: visible ? Style.space(48) : 0
                    shape: tile.modelData.shape || ""
                    color: tile.picked || tile.isAnswer ? frame.accent : frame.fg
                  }
                  Rich {
                    width: parent.width
                    html: (tile.isAnswer ? "\u2713 " : "") + tile.modelData.label
                    font.pixelSize: Style.font.bodySmall
                  }
                }
                MouseArea {
                  anchors.fill: parent
                  enabled: !frame.revealed
                  cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                  onClicked: frame.choice = tile.index
                }
              }
            }
          }

          Plain {
            width: parent.width
            font.pixelSize: Style.font.bodySmall
            dim: !frame.revealed
            text: !frame.revealed
              ? (frame.choice < 0 ? frame.tr("sim.predictLead") : frame.tr("sim.picked"))
              : (frame.choice < 0 ? frame.tr("sim.watched") : (frame.choice === frame.predict.answer ? frame.tr("sim.match") : frame.tr("sim.noMatch")))
          }
          Rich {
            visible: frame.revealed
            width: parent.width
            html: frame.predict ? frame.predict.reveal : ""
          }
        }
      }

      // ---- The simulation's own drawing
      Column {
        id: sceneColumn
        width: parent.width
        spacing: Style.space(8)
      }

      Plain { visible: frame.readout !== ""; width: parent.width; font.pixelSize: Style.font.bodySmall; text: frame.readout }

      Flow {
        width: parent.width
        spacing: Style.space(8)
        Button {
          text: frame.playing ? "\u{F03E4}  " + frame.tr("lab.pause") : "\u{F040A}  " + frame.tr("lab.play")
          bordered: true
          foreground: frame.fg
          onClicked: frame.togglePlay()
        }
        Button {
          text: "\u{F0709}  " + frame.tr("lab.reset")
          foreground: frame.fg
          onClicked: frame.reset()
        }
        Button {
          text: "\u{F0F86}  " + frame.tr("sim.slow")
          selected: frame.slow
          foreground: frame.fg
          onClicked: frame.slow = !frame.slow
        }
        PanelSlider {
          width: Style.space(200)
          height: Style.space(32)
          minimum: 0
          maximum: frame.duration
          step: frame.duration / 200
          value: frame.t
          trackColor: Qt.rgba(frame.fg.r, frame.fg.g, frame.fg.b, 0.15)
          fillColor: frame.accent
          knobColor: frame.fg
          onMoved: function(v) { frame.playing = false; frame.t = v }
        }
      }

      Repeater {
        model: frame.sliders
        Row {
          required property var modelData
          readonly property real scale: modelData.scale || 1
          spacing: Style.space(10)
          Plain { width: Style.space(170); anchors.verticalCenter: parent.verticalCenter; text: frame.tr(parent.modelData.label); font.pixelSize: Style.font.bodySmall; wrapMode: Text.NoWrap; elide: Text.ElideRight }
          PanelSlider {
            width: Style.space(220)
            anchors.verticalCenter: parent.verticalCenter
            minimum: parent.modelData.min
            maximum: parent.modelData.max
            step: parent.modelData.step
            value: frame[parent.modelData.key]
            trackColor: Qt.rgba(frame.fg.r, frame.fg.g, frame.fg.b, 0.15)
            fillColor: frame.accent
            knobColor: frame.fg
            onMoved: function(v) {
              var s = parent.modelData.step
              frame[parent.modelData.key] = Math.round(v / s) * s
            }
          }
          Plain {
            anchors.verticalCenter: parent.verticalCenter
            text: frame.fmt(frame[parent.modelData.key] * parent.scale, parent.modelData.decimals !== undefined ? parent.modelData.decimals : 2) + " " + parent.modelData.unit
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.NoWrap
          }
        }
      }

      Column {
        visible: frame.explore.length > 0
        width: parent.width
        spacing: Style.space(4)
        Plain { text: frame.tr("lab.try"); font.bold: true; font.pixelSize: Style.font.bodySmall }
        Repeater {
          model: frame.explore
          Rich { required property var modelData; width: inner.width; html: "• " + modelData; font.pixelSize: Style.font.bodySmall }
        }
      }
    }
  }
}
