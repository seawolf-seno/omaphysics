import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A lesson, block by block, in the order its author wrote it. Worked
// examples open one step at a time, so a student can try the next step
// before reading it. Checks are live questions, graded and recorded like
// any other answer. The button at the end marks the lesson read and goes
// on to the topic's practice set.
Column {
  id: view

  property var lesson: null
  property var unitData: null
  property var checks: ({})
  property var strings: null
  property bool hasPractice: false
  property string seed: "lesson"

  signal graded(var evidence)
  signal finished()

  readonly property color fg: Commons.Color.popups.text
  spacing: Style.space(14)
  width: parent ? parent.width : 0

  function t(key) { return strings ? strings.t(key) : key }

  Column {
    width: parent.width
    spacing: Style.space(4)
    Plain {
      width: parent.width
      text: view.lesson ? view.lesson.title : ""
      font.pixelSize: Style.font.display
      font.bold: true
    }
    Plain {
      width: parent.width
      text: view.lesson ? view.lesson.summary + "  ·  " + view.strings.t("unit.minutes").arg(I18n.formatNumber(view.lesson.minutes)) : ""
      dim: true
    }
  }

  PanelSeparator { width: parent.width; foreground: view.fg }

  Repeater {
    model: view.lesson ? view.lesson.blocks : []

    Loader {
      id: blockLoader
      required property var modelData
      required property int index
      width: view.width
      sourceComponent: {
        switch (modelData.t) {
        case "text": return textBlock
        case "callout": return calloutBlock
        case "definition": return definitionBlock
        case "formula": return formulaBlock
        case "example": return exampleBlock
        case "check": return checkBlock
        case "sim": return simBlock
        case "note": return noteBlock
        case "think": return thinkBlock
        case "summary": return summaryBlock
        }
        return null
      }
      property var block: modelData
    }
  }

  Button {
    text: view.hasPractice ? "\u{F04FE}  " + view.t("lesson.done") : "\u{F05E0}  " + view.t("lesson.doneNoPractice")
    bordered: true
    selected: true
    foreground: view.fg
    onClicked: view.finished()
  }

  Item { width: 1; height: Style.space(8) }

  // ───────────────────────────── Block kinds ─────────────────────────────

  Component {
    id: textBlock
    Rich { width: view.width; html: parent.block.html; font.pixelSize: Style.font.subtitle }
  }

  Component {
    id: calloutBlock
    Rectangle {
      readonly property var b: parent.block
      readonly property color tone: b.tone === "warning" ? Commons.Color.warning : (b.tone === "key" ? Commons.Color.accent : view.fg)
      width: view.width
      height: calloutColumn.implicitHeight + Style.space(20)
      radius: Style.cornerRadius
      color: Qt.rgba(tone.r, tone.g, tone.b, 0.07)
      Rectangle { width: Style.space(3); height: parent.height; color: parent.tone; radius: width / 2 }
      Column {
        id: calloutColumn
        x: Style.space(16)
        y: Style.space(10)
        width: parent.width - Style.space(28)
        spacing: Style.space(4)
        Plain {
          visible: text !== ""
          text: (parent.parent.b.tone === "warning" ? "\u{F05D6}  " : parent.parent.b.tone === "tip" ? "\u{F06E9}  " : "") + parent.parent.b.title
          font.bold: true
          color: parent.parent.tone
        }
        Rich { width: parent.width; html: parent.parent.b.html }
      }
    }
  }

  Component {
    id: definitionBlock
    Column {
      width: view.width
      spacing: Style.space(2)
      Rich { width: parent.width; html: "<b>" + parent.parent.block.term + "</b>"; font.pixelSize: Style.font.subtitle }
      Rich { width: parent.width; html: parent.parent.block.html; dim: true }
    }
  }

  Component {
    id: formulaBlock
    Column {
      width: view.width
      spacing: Style.space(4)
      Rectangle {
        width: parent.width
        height: formulaText.implicitHeight + Style.space(20)
        radius: Style.cornerRadius
        color: Qt.rgba(view.fg.r, view.fg.g, view.fg.b, 0.05)
        Rich {
          id: formulaText
          anchors.centerIn: parent
          width: Math.min(implicitWidth, parent.width - Style.space(20))
          horizontalAlignment: Text.AlignHCenter
          html: parent.parent.parent.block.html
          font.pixelSize: Style.font.heading
        }
      }
      Rich { width: parent.width; visible: html !== ""; html: parent.parent.block.caption; dim: true; font.pixelSize: Style.font.bodySmall; horizontalAlignment: Text.AlignHCenter }
    }
  }

  Component {
    id: exampleBlock
    Rectangle {
      id: ex
      readonly property var b: parent.block
      property int revealed: 0
      width: view.width
      height: exColumn.implicitHeight + Style.space(24)
      radius: Style.cornerRadius
      color: "transparent"
      border.width: Math.max(1, Style.space(1))
      border.color: Qt.rgba(view.fg.r, view.fg.g, view.fg.b, 0.18)

      Column {
        id: exColumn
        x: Style.space(14)
        y: Style.space(12)
        width: parent.width - Style.space(28)
        spacing: Style.space(8)

        Plain { text: view.t("lesson.example").toUpperCase(); dim: true; font.pixelSize: Style.font.caption; font.letterSpacing: 1 }
        Rich { width: parent.width; html: "<b>" + ex.b.title + "</b>"; font.pixelSize: Style.font.subtitle }
        Rich { width: parent.width; html: ex.b.problem }

        Repeater {
          model: ex.revealed
          Row {
            required property int index
            width: exColumn.width
            spacing: Style.space(10)
            Plain { text: I18n.formatNumber(parent.index + 1); font.bold: true; color: Style.selectedStateColor(view.fg, Commons.Color.accent); wrapMode: Text.NoWrap }
            Column {
              width: parent.width - Style.space(24)
              spacing: Style.space(2)
              Rich { width: parent.width; visible: html !== ""; html: ex.b.steps[parent.parent.index].title ? "<b>" + ex.b.steps[parent.parent.index].title + "</b>" : "" }
              Rich { width: parent.width; html: ex.b.steps[parent.parent.index].html }
            }
          }
        }

        Rich {
          visible: ex.revealed >= ex.b.steps.length && ex.b.answer !== ""
          width: parent.width
          html: "<b>" + view.t("lesson.answer") + ":</b> " + ex.b.answer
        }

        Row {
          visible: ex.revealed < ex.b.steps.length
          spacing: Style.space(8)
          Button { text: view.t("lesson.showStep"); bordered: true; foreground: view.fg; onClicked: ex.revealed++ }
          Button { text: view.t("lesson.showAll"); foreground: view.fg; onClicked: ex.revealed = ex.b.steps.length }
        }
      }
    }
  }

  Component {
    id: checkBlock
    Rectangle {
      readonly property var b: parent.block
      readonly property var q: view.unitData && view.unitData.questions[b.q] ? view.unitData.questions[b.q] : null
      visible: q !== null
      width: view.width
      height: q ? checkColumn.implicitHeight + Style.space(24) : 0
      radius: Style.cornerRadius
      color: Qt.rgba(view.fg.r, view.fg.g, view.fg.b, 0.04)
      border.width: Math.max(1, Style.space(1))
      border.color: Qt.rgba(view.fg.r, view.fg.g, view.fg.b, 0.14)
      Column {
        id: checkColumn
        x: Style.space(14)
        y: Style.space(12)
        width: parent.width - Style.space(28)
        spacing: Style.space(8)
        Plain { text: "\u{F1739}  " + view.t("lesson.check").toUpperCase(); dim: true; font.pixelSize: Style.font.caption; font.letterSpacing: 1 }
        Rich { width: parent.width; visible: html !== ""; html: parent.parent.b.lead; dim: true }
        QuestionCard {
          width: parent.width
          question: parent.parent.q
          misconceptions: view.unitData ? view.unitData.misconceptions : ({})
          checks: view.checks
          strings: view.strings
          seed: view.seed
          mode: "lesson_check"
          immediate: true
          hintsAllowed: true
          compact: true
          onGraded: function(e) { view.graded(e) }
        }
      }
    }
  }

  // AceAP's own Motion Lab, or one of Omaphysics' simulations placed from
  // content/sims.json. Each gets its settings before it first draws.
  Component {
    id: simBlock
    Loader {
      readonly property var b: parent.block
      readonly property var files: ({ "motion-lab": "MotionLab.qml", "projectile": "ProjectileLab.qml", "energy-bars": "EnergyLab.qml", "mass-spring": "SpringLab.qml", "push": "PushLab.qml", "collision": "CollisionLab.qml", "rotors": "RotorLab.qml", "ramp-race": "RampLab.qml", "buoyancy": "BuoyancyLab.qml" })
      width: view.width
      Component.onCompleted: {
        var file = files[b.sim]
        if (!file) return
        var props = { strings: view.strings, params: b.params || {}, title: b.title || "", explore: b.explore || [] }
        if (b.sim === "motion-lab") props.adjustable = true
        else { props.lead = b.lead || ""; props.predict = b.predict || null }
        setSource(Qt.resolvedUrl(file), props)
      }
    }
  }

  Component {
    id: noteBlock
    Rectangle {
      width: view.width
      height: noteColumn.implicitHeight + Style.space(20)
      radius: Style.cornerRadius
      color: Qt.rgba(view.fg.r, view.fg.g, view.fg.b, 0.04)
      Column {
        id: noteColumn
        x: Style.space(14)
        y: Style.space(10)
        width: parent.width - Style.space(28)
        spacing: Style.space(4)
        Plain { text: "\u{F0CB6}  " + view.t("lesson.note").toUpperCase(); dim: true; font.pixelSize: Style.font.caption; font.letterSpacing: 1 }
        Rich { width: parent.width; html: "<b>" + parent.parent.parent.block.title + "</b>" }
        Rich { width: parent.width; html: parent.parent.parent.block.html }
      }
    }
  }

  // AceAP's "ask the tutor" prompts. Students have no AI tutor in StudentOS
  // until the school approves one, so these become questions to talk over.
  Component {
    id: thinkBlock
    Column {
      width: view.width
      spacing: Style.space(4)
      Plain { text: "\u{F1739}  " + view.t("lesson.think").toUpperCase(); dim: true; font.pixelSize: Style.font.caption; font.letterSpacing: 1 }
      Plain { width: parent.width; text: view.t("lesson.thinkLead"); dim: true; font.pixelSize: Style.font.bodySmall }
      Repeater {
        model: parent.parent.block.prompts
        Rich { required property var modelData; width: view.width; html: "• " + modelData }
      }
    }
  }

  Component {
    id: summaryBlock
    Column {
      width: view.width
      spacing: Style.space(6)
      PanelSeparator { width: parent.width; foreground: view.fg }
      Plain { text: view.t("lesson.summary").toUpperCase(); dim: true; font.pixelSize: Style.font.caption; font.letterSpacing: 1 }
      Repeater {
        model: parent.parent.block.points
        Row {
          required property var modelData
          width: view.width
          spacing: Style.space(8)
          Plain { text: "\u{F05E0}"; color: Style.selectedStateColor(view.fg, Commons.Color.accent); wrapMode: Text.NoWrap }
          Rich { width: parent.width - Style.space(24); html: parent.modelData }
        }
      }
    }
  }
}
