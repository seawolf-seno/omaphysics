import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Tutor.js" as Tutor

// One practice set: a topic exercise (a fresh draw from its pool, feedback
// after every question, hints allowed) or a quiz or unit test (fixed
// questions, no help, results at the end). The results page lists what was
// missed, with the worked solution for each, and the skills it touched.
Column {
  id: view

  property var practiceSet: null
  property var unitData: null
  property var checks: ({})
  property var strings: null
  property var mastery: ({})
  property var skills: ({})
  property var entry: null         // { set, seed, ids } from the panel's stack
  property var questionIds: []
  readonly property string seed: entry ? entry.seed : "set"
  onEntryChanged: if (entry) start(entry.ids)

  signal graded(var evidence)
  signal again()
  signal back()

  property int index: 0
  property var answers: []         // one { id, correct, score } per question, first try
  property bool showingResults: false

  readonly property color fg: Commons.Color.popups.text
  readonly property bool immediate: practiceSet ? practiceSet.feedback === "immediate" : true
  readonly property var current: unitData && index < questionIds.length ? unitData.questions[questionIds[index]] : null
  readonly property int correctCount: answers.filter(function(a) { return a.correct }).length

  spacing: Style.space(14)
  width: parent ? parent.width : 0

  function t(key) { return strings ? strings.t(key) : key }

  function start(ids) {
    questionIds = ids
    index = 0
    answers = []
    showingResults = false
  }

  function next() {
    if (index + 1 < questionIds.length) index++
    else showingResults = true
  }

  function record(e) {
    // The first graded try decides the score on the results page.
    if (!answers.some(function(a) { return a.id === e.q }))
      answers = answers.concat([{ id: e.q, correct: e.score >= 0.999, score: e.score }])
    graded(e)
  }

  // Keyboard, forwarded from the panel.
  function key(text) {
    if (showingResults) return false
    if (/^[1-9a-fA-F]$/.test(text) && card.question && card.choiceOrder.length) {
      var i = Tutor.choiceIndexForKey(card.choiceOrder, text)
      if (i >= 0) { card.pick(i); return true }
    }
    if (text === "?" || text === "H") { card.showHint(); return true }
    if (text === "s" || text === "S") { card.showSolution(); return true }
    return false
  }
  function activate() {
    if (showingResults) { again(); return }
    card.primaryAction()
  }
  function focusInput() { card.focusInput() }
  function fill(text) { card.fill(text) }

  // ---- Header
  Column {
    width: parent.width
    spacing: Style.space(6)

    Plain {
      width: parent.width
      text: view.practiceSet ? view.practiceSet.title : ""
      font.pixelSize: Style.font.heading
      font.bold: true
    }

    Row {
      visible: !view.showingResults
      spacing: Style.space(4)
      Repeater {
        model: view.questionIds.length
        Rectangle {
          required property int index
          readonly property var answer: view.answers.filter(function(a) { return a.id === view.questionIds[index] })[0]
          width: Math.max(Style.space(10), Math.min(Style.space(36), (view.width - Style.space(4) * view.questionIds.length) / Math.max(1, view.questionIds.length)))
          height: Style.space(4)
          radius: height / 2
          color: !answer ? (index === view.index ? view.fg : Qt.rgba(view.fg.r, view.fg.g, view.fg.b, 0.18))
            : (!view.immediate ? Qt.rgba(view.fg.r, view.fg.g, view.fg.b, 0.6)
            : (answer.correct ? Commons.Color.accent : Commons.Color.urgent))
        }
      }
    }

    Plain {
      visible: !view.showingResults
      text: view.strings ? view.strings.t("q.progress").arg(I18n.formatNumber(view.index + 1)).arg(I18n.formatNumber(view.questionIds.length)) + "   ·   " + view.t("q.keys") : ""
      dim: true
      font.pixelSize: Style.font.caption
    }
  }

  QuestionCard {
    id: card
    visible: !view.showingResults
    width: parent.width
    question: view.current
    misconceptions: view.unitData ? view.unitData.misconceptions : ({})
    checks: view.checks
    strings: view.strings
    seed: view.seed
    mode: Tutor.modeForSet(view.practiceSet ? view.practiceSet.kind : "exercise")
    immediate: view.immediate
    hintsAllowed: view.practiceSet ? view.practiceSet.hints : true
    onGraded: function(e) { view.record(e) }
    onAdvance: view.next()
    onFinishedChanged: if (finished && !view.immediate) Qt.callLater(view.next)
  }

  // ---- Results
  Column {
    visible: view.showingResults
    width: parent.width
    spacing: Style.space(12)

    Plain {
      text: view.strings ? view.strings.t("results.title").arg(I18n.formatNumber(view.correctCount)).arg(I18n.formatNumber(view.questionIds.length)) : ""
      font.pixelSize: Style.font.display
      font.bold: true
    }

    Plain { text: view.t("results.skills").toUpperCase(); dim: true; font.pixelSize: Style.font.caption; font.letterSpacing: 1 }
    Repeater {
      model: {
        if (!view.showingResults || !view.unitData) return []
        var out = []
        view.questionIds.forEach(function(id) {
          var q = view.unitData.questions[id]
          if (q) q.skills.forEach(function(s) { if (out.indexOf(s) < 0) out.push(s) })
        })
        return out
      }
      Row {
        required property var modelData
        width: view.width
        spacing: Style.space(10)
        LevelMeter {
          anchors.verticalCenter: parent.verticalCenter
          level: view.mastery[parent.modelData] ? view.mastery[parent.modelData].level : "not_started"
          review: !!(view.mastery[parent.modelData] && view.mastery[parent.modelData].review)
        }
        Plain {
          width: parent.width - Style.space(160)
          anchors.verticalCenter: parent.verticalCenter
          text: view.skills[parent.modelData] ? view.skills[parent.modelData].name : parent.modelData
          wrapMode: Text.NoWrap
          elide: Text.ElideRight
        }
        Plain {
          anchors.verticalCenter: parent.verticalCenter
          text: view.t("level." + (view.mastery[parent.modelData] ? view.mastery[parent.modelData].level : "not_started"))
          dim: true
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.NoWrap
        }
      }
    }

    Plain {
      visible: view.correctCount < view.answers.length
      text: view.t("results.review").toUpperCase()
      dim: true
      font.pixelSize: Style.font.caption
      font.letterSpacing: 1
    }
    Repeater {
      model: view.showingResults ? view.answers.filter(function(a) { return !a.correct }) : []
      Rectangle {
        required property var modelData
        readonly property var q: view.unitData.questions[modelData.id]
        width: view.width
        height: missColumn.implicitHeight + Style.space(20)
        radius: Style.cornerRadius
        color: Qt.rgba(view.fg.r, view.fg.g, view.fg.b, 0.04)
        Column {
          id: missColumn
          x: Style.space(12)
          y: Style.space(10)
          width: parent.width - Style.space(24)
          spacing: Style.space(6)
          Rich { width: parent.width; html: parent.parent.q.prompt }
          Rich { width: parent.width; html: "<b>" + Tutor.escapeHtml(view.t("q.answerWas")).arg(Tutor.correctAnswerHtml(parent.parent.q)) + "</b>" }
          Rich { width: parent.width; html: parent.parent.q.solution; dim: true }
          Plain { width: parent.width; visible: text !== ""; text: Tutor.checkNote(view.checks[parent.parent.q.id], view.t); font.pixelSize: Style.font.bodySmall; wrapMode: Text.WordWrap; dim: true }
        }
      }
    }

    Row {
      spacing: Style.space(8)
      Button { text: "\u{F0450}  " + view.t("results.again"); bordered: true; selected: true; foreground: view.fg; onClicked: view.again() }
      Button { text: view.t("results.back"); foreground: view.fg; onClicked: view.back() }
    }
  }
}
