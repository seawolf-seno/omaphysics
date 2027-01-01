import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Tutor.js" as Tutor

// One question, start to finish: the prompt, a way to answer, and the
// tutoring around it. With immediate feedback a wrong first answer gets the
// reason it is wrong (the distractor's rationale, or the misconception it
// points to) and a second try; after that, the answer and the worked
// solution. Hints come one at a time. With feedback after submit (quizzes
// and tests) it records the answer and says nothing until the results.
//
// Every graded answer is sent out through `graded(evidence)`; the card
// never saves anything itself.
Column {
  id: card

  property var question: null
  property var misconceptions: ({})
  property var checks: ({})
  property var strings: null
  property string seed: "seed"
  property string mode: "guided_practice"
  property bool immediate: true
  property bool hintsAllowed: true
  property bool compact: false

  signal graded(var evidence)
  signal advance()

  // ---- Answer state
  property var choiceOrder: []
  property string selected: ""
  property var multi: ({})
  property var order: []
  property var pairs: ({})
  property string pendingLeft: ""
  property int hintsShown: 0
  property bool solutionShown: false
  property int tryNumber: 1
  property var result: null
  property bool finished: false
  property bool awaitingRetry: false
  property string message: ""

  readonly property color fg: Commons.Color.popups.text
  readonly property bool isChoice: question && (question.type === "multiple_choice" || question.type === "multi_select")
  readonly property bool isTyped: question && (question.type === "numeric" || question.type === "expression")
  readonly property var misconception: result && result.misconception && misconceptions[result.misconception] ? misconceptions[result.misconception] : null
  readonly property bool locked: finished || awaitingRetry

  spacing: Style.space(10)
  width: parent ? parent.width : 0

  function t(key) { return strings ? strings.t(key) : key }

  function reset() {
    choiceOrder = question ? Tutor.presentChoices(question, seed) : []
    selected = ""
    multi = ({})
    order = []
    pairs = ({})
    pendingLeft = ""
    hintsShown = 0
    solutionShown = false
    tryNumber = 1
    result = null
    finished = false
    awaitingRetry = false
    message = ""
    if (answerField) answerField.text = ""
  }

  onQuestionChanged: reset()

  function response() {
    switch (question.type) {
    case "multiple_choice": return { choiceId: selected }
    case "multi_select": return { choiceIds: Object.keys(multi).filter(function(k) { return multi[k] }) }
    case "numeric":
    case "expression": return { value: answerField.text }
    case "ordering": return { order: order }
    case "matching": return { pairs: pairs }
    }
    return {}
  }

  function submit() {
    if (!question || finished) return
    if (awaitingRetry) { retry(); return }
    var r = Tutor.grade(question, response())
    if (r.status === "invalid") { message = r.message; return }
    message = ""
    result = r
    graded(Tutor.evidenceFor(question, r, mode, tryNumber, hintsShown, solutionShown, Date.now(), 0))
    if (!immediate || r.correct) { finished = true; return }
    var retryable = tryNumber === 1 && !(question.type === "multiple_choice" && question.choices.length <= 2) && question.type !== "matching"
    if (retryable) awaitingRetry = true
    else { finished = true; solutionShown = true }
  }

  function retry() {
    awaitingRetry = false
    tryNumber = 2
    result = null
    selected = ""
    multi = ({})
    order = []
    pairs = ({})
    if (answerField) { answerField.selectAll(); answerField.forceActiveFocus() }
  }

  function primaryAction() {
    if (finished) advance()
    else submit()
  }

  function showHint() {
    if (!hintsAllowed || locked || !question || hintsShown >= question.hints.length) return
    hintsShown++
  }

  function showSolution() {
    if (!immediate || !question) return
    solutionShown = true
    if (!finished && !awaitingRetry) { finished = true; result = null }
  }

  function pick(index) {
    if (locked || !question) return
    if (isChoice && index < choiceOrder.length) choose(choiceOrder[index].id)
    else if (question.type === "ordering" && index < choiceOrder.length) addToOrder(choiceOrder[index].id)
  }

  function choose(id) {
    if (locked) return
    message = ""
    if (question.type === "multiple_choice") selected = id
    else {
      var next = Object.assign({}, multi)
      next[id] = !next[id]
      multi = next
    }
  }

  function addToOrder(id) {
    if (locked || order.indexOf(id) >= 0) return
    order = order.concat([id])
  }

  function chooseLeft(id) { if (!locked) pendingLeft = id }
  function chooseRight(id) {
    if (locked || pendingLeft === "") return
    var next = Object.assign({}, pairs)
    for (var k in next) if (next[k] === id) delete next[k]
    next[pendingLeft] = id
    pairs = next
    pendingLeft = ""
  }

  // Fill the answer box (the preview harness uses this to show feedback).
  function fill(text) { if (isTyped && !locked) answerField.text = text }

  function focusInput() { if (isTyped && !locked) answerField.forceActiveFocus() }

  function choiceState(id) {
    // "" | "picked" | "right" | "wrong"
    var picked = question.type === "multiple_choice" ? selected === id : !!multi[id]
    if (!finished || !immediate) return picked ? "picked" : ""
    var correct = question.type === "multiple_choice" ? question.correct === id : question.correctIds.indexOf(id) >= 0
    if (correct) return "right"
    return picked ? "wrong" : ""
  }

  // ---- Prompt
  Rich {
    width: parent.width
    html: card.question ? card.question.prompt : ""
    font.pixelSize: card.compact ? Style.font.body : Style.font.subtitle
  }

  Loader {
    width: parent.width
    active: !!(card.question && card.question.stimulus && card.question.stimulus.id === "motion-lab")
    visible: active
    sourceComponent: MotionLab {
      width: parent ? parent.width : 0
      strings: card.strings
      params: card.question.stimulus.params || ({})
      adjustable: false
      lead: card.t("lab.stimulusLead")
    }
  }

  // ---- Choices
  Plain {
    visible: card.question && card.question.type === "multi_select"
    text: card.t("q.selectAll")
    dim: true
    font.pixelSize: Style.font.bodySmall
  }

  Column {
    width: parent.width
    spacing: Style.space(6)
    visible: card.isChoice

    Repeater {
      model: card.isChoice ? card.choiceOrder : []

      Item {
        id: choiceRow
        required property var modelData
        required property int index
        readonly property string st: card.choiceState(modelData.id)
        width: parent.width
        height: Math.max(Style.space(34), choiceText.implicitHeight + Style.space(14))

        Rectangle {
          anchors.fill: parent
          radius: Style.cornerRadius
          color: choiceRow.st === "right" ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.16)
            : choiceRow.st === "wrong" ? Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.18)
            : choiceRow.st === "picked" ? Style.selectedFillFor(card.fg, Commons.Color.accent)
            : choiceMouse.containsMouse && !card.locked ? Style.hoverFillFor(card.fg, Commons.Color.accent) : "transparent"
          border.width: Math.max(1, Style.space(1))
          border.color: choiceRow.st === "right" ? Commons.Color.accent
            : choiceRow.st === "wrong" ? Commons.Color.urgent
            : choiceRow.st === "picked" ? Style.selectedStateColor(card.fg, Commons.Color.accent)
            : Qt.rgba(card.fg.r, card.fg.g, card.fg.b, 0.16)
        }

        Plain {
          id: keyLabel
          x: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(18)
          text: choiceRow.st === "right" ? "\u{F05E0}" : choiceRow.st === "wrong" ? "\u{F0159}" : Tutor.choiceLabel(choiceRow.modelData, choiceRow.index)
          color: choiceRow.st === "right" ? Commons.Color.accent : choiceRow.st === "wrong" ? Commons.Color.urgent : card.fg
          dim: choiceRow.st === ""
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          wrapMode: Text.NoWrap
        }

        Rich {
          id: choiceText
          anchors.left: keyLabel.right
          anchors.right: parent.right
          anchors.leftMargin: Style.space(8)
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          html: choiceRow.modelData.html
        }

        MouseArea {
          id: choiceMouse
          anchors.fill: parent
          hoverEnabled: true
          enabled: !card.locked
          cursorShape: Qt.PointingHandCursor
          onClicked: card.choose(choiceRow.modelData.id)
        }
      }
    }
  }

  // ---- Typed answers
  Row {
    visible: card.isTyped
    width: parent.width
    spacing: Style.space(10)

    TextField {
      id: answerField
      width: Math.min(parent.width - unitLabel.width - parent.spacing, Style.space(card.question && card.question.type === "expression" ? 320 : 200))
      placeholderText: card.question && card.question.type === "expression" ? card.t("q.expressionPlaceholder") : card.t("q.numericPlaceholder")
      foreground: card.fg
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
      readOnly: card.locked
      maximumLength: 200
      onTextEdited: card.message = ""
      Keys.onReturnPressed: function(event) { card.primaryAction(); event.accepted = true }
      Keys.onEnterPressed: function(event) { card.primaryAction(); event.accepted = true }
      // Escape leaves the box, so the panel's keys (hint, solution, back) work again.
      Keys.onEscapePressed: function(event) {
        var p = card.parent
        while (p && !("reorderableSideways" in p)) p = p.parent
        if (p) p.forceActiveFocus()
        event.accepted = true
      }
    }
    Rich {
      id: unitLabel
      anchors.verticalCenter: parent.verticalCenter
      width: implicitWidth
      wrapMode: Text.NoWrap
      html: card.question && card.question.type === "numeric" ? card.question.unit : ""
      font.pixelSize: Style.font.subtitle
    }
  }

  Plain {
    visible: card.question && card.question.type === "expression"
    width: parent.width
    dim: true
    font.pixelSize: Style.font.bodySmall
    text: card.question && card.question.type === "expression"
      ? card.strings.t("q.variables").arg(card.question.variables.join(", ")) + (card.question.inputHint ? "  ·  " + card.question.inputHint : "")
      : ""
  }

  // ---- Ordering
  Column {
    visible: card.question && card.question.type === "ordering"
    width: parent.width
    spacing: Style.space(6)

    Plain { text: card.t("q.orderLead"); dim: true; font.pixelSize: Style.font.bodySmall }

    Flow {
      width: parent.width
      spacing: Style.space(6)
      Repeater {
        model: card.question && card.question.type === "ordering" ? card.choiceOrder : []
        Rectangle {
          required property var modelData
          required property int index
          readonly property int place: card.order.indexOf(modelData.id)
          width: Math.min(parent.width, itemText.implicitWidth + Style.space(44))
          height: itemText.implicitHeight + Style.space(12)
          radius: Style.cornerRadius
          color: place >= 0 ? Style.selectedFillFor(card.fg, Commons.Color.accent) : "transparent"
          border.width: Math.max(1, Style.space(1))
          border.color: Qt.rgba(card.fg.r, card.fg.g, card.fg.b, 0.2)
          Plain {
            id: placeText
            x: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            text: parent.place >= 0 ? String(parent.place + 1) : String(parent.index + 1)
            dim: parent.place < 0
            font.bold: parent.place >= 0
            font.pixelSize: Style.font.bodySmall
          }
          Rich {
            id: itemText
            x: Style.space(28)
            width: Math.min(implicitWidth, parent.parent.width - Style.space(44))
            anchors.verticalCenter: parent.verticalCenter
            html: parent.modelData.html
          }
          MouseArea { anchors.fill: parent; enabled: !card.locked; cursorShape: Qt.PointingHandCursor; onClicked: card.addToOrder(parent.modelData.id) }
        }
      }
    }
    Button {
      visible: card.order.length > 0 && !card.locked
      text: card.t("q.reset")
      foreground: card.fg
      onClicked: card.order = []
    }
  }

  // ---- Matching
  Column {
    visible: card.question && card.question.type === "matching"
    width: parent.width
    spacing: Style.space(6)

    Plain { text: card.t("q.matchLead"); dim: true; font.pixelSize: Style.font.bodySmall }

    Row {
      width: parent.width
      spacing: Style.space(16)

      Column {
        width: (parent.width - parent.spacing) / 2
        spacing: Style.space(6)
        Repeater {
          model: card.question && card.question.type === "matching" ? card.question.left : []
          Rectangle {
            required property var modelData
            readonly property bool active: card.pendingLeft === modelData.id
            readonly property int pairedTo: {
              var id = card.pairs[modelData.id]
              for (var i = 0; i < card.choiceOrder.length; i++) if (card.choiceOrder[i].id === id) return i
              return -1
            }
            width: parent.width
            height: leftText.implicitHeight + Style.space(12)
            radius: Style.cornerRadius
            color: active ? Style.selectedFillFor(card.fg, Commons.Color.accent) : "transparent"
            border.width: Math.max(1, Style.space(1))
            border.color: Qt.rgba(card.fg.r, card.fg.g, card.fg.b, 0.2)
            Rich { id: leftText; x: Style.space(8); width: parent.width - Style.space(40); anchors.verticalCenter: parent.verticalCenter; html: parent.modelData.html }
            Plain {
              anchors.right: parent.right; anchors.rightMargin: Style.space(8); anchors.verticalCenter: parent.verticalCenter
              text: parent.pairedTo >= 0 ? "→ " + String.fromCharCode(65 + parent.pairedTo) : ""
              font.bold: true
            }
            MouseArea { anchors.fill: parent; enabled: !card.locked; cursorShape: Qt.PointingHandCursor; onClicked: card.chooseLeft(parent.modelData.id) }
          }
        }
      }
      Column {
        width: (parent.width - parent.spacing) / 2
        spacing: Style.space(6)
        Repeater {
          model: card.question && card.question.type === "matching" ? card.choiceOrder : []
          Rectangle {
            required property var modelData
            required property int index
            width: parent.width
            height: rightText.implicitHeight + Style.space(12)
            radius: Style.cornerRadius
            color: "transparent"
            border.width: Math.max(1, Style.space(1))
            border.color: Qt.rgba(card.fg.r, card.fg.g, card.fg.b, 0.2)
            Plain { id: letter; x: Style.space(8); anchors.verticalCenter: parent.verticalCenter; text: String.fromCharCode(65 + parent.index); font.bold: true }
            Rich { id: rightText; anchors.left: letter.right; anchors.leftMargin: Style.space(8); anchors.right: parent.right; anchors.rightMargin: Style.space(8); anchors.verticalCenter: parent.verticalCenter; html: parent.modelData.html }
            MouseArea { anchors.fill: parent; enabled: !card.locked && card.pendingLeft !== ""; cursorShape: Qt.PointingHandCursor; onClicked: card.chooseRight(parent.modelData.id) }
          }
        }
      }
    }
  }

  // ---- Validation message
  Plain {
    visible: card.message !== ""
    width: parent.width
    text: card.message
    color: Commons.Color.warning
    font.pixelSize: Style.font.bodySmall
  }

  // ---- Hints
  Repeater {
    model: card.question ? card.hintsShown : 0
    Row {
      required property int index
      width: card.width
      spacing: Style.space(8)
      Plain { text: "\u{F0336}"; color: Commons.Color.warning; font.pixelSize: Style.font.icon; wrapMode: Text.NoWrap }
      Rich { width: parent.width - Style.space(28); html: card.question.hints[parent.index]; dim: true }
    }
  }

  // ---- Feedback
  Rectangle {
    visible: card.immediate && card.result !== null
    width: parent.width
    height: feedbackColumn.implicitHeight + Style.space(20)
    radius: Style.cornerRadius
    readonly property color tone: card.result && card.result.correct ? Commons.Color.accent : (card.result && card.result.score > 0 ? Commons.Color.warning : Commons.Color.urgent)
    color: Qt.rgba(tone.r, tone.g, tone.b, 0.1)
    border.width: Math.max(1, Style.space(1))
    border.color: Qt.rgba(tone.r, tone.g, tone.b, 0.5)

    Column {
      id: feedbackColumn
      x: Style.space(12)
      y: Style.space(10)
      width: parent.width - Style.space(24)
      spacing: Style.space(6)

      Plain {
        text: card.result ? (card.result.correct ? "\u{F05E0}  " + card.t("q.correct") : (card.result.score > 0 ? card.t("q.partly") : "\u{F0159}  " + card.t("q.incorrect"))) : ""
        color: parent.parent.tone
        font.bold: true
      }
      Rich { width: parent.width; visible: html !== ""; html: card.result ? card.result.note : "" }
      Rich {
        visible: card.misconception !== null
        width: parent.width
        html: card.misconception ? "<b>" + Tutor.escapeHtml(card.strings.t("q.misconception")).arg(card.misconception.title) + "</b>" : ""
        font.pixelSize: Style.font.bodySmall
      }
      Rich { width: parent.width; visible: card.misconception !== null; html: card.misconception ? card.misconception.remediation : ""; dim: true }
    }
  }

  // ---- Answer and worked solution
  Column {
    visible: card.immediate && (card.solutionShown || (card.finished && card.result && !card.result.correct))
    width: parent.width
    spacing: Style.space(6)

    Rich {
      width: parent.width
      html: card.question ? "<b>" + Tutor.escapeHtml(card.strings.t("q.answerWas")).arg(Tutor.correctAnswerHtml(card.question)) + "</b>" : ""
    }
    Plain { visible: card.solutionShown; text: card.t("q.solutionTitle"); font.bold: true; font.pixelSize: Style.font.bodySmall; dim: true }
    Rich { visible: card.solutionShown; width: parent.width; html: card.question ? card.question.solution : "" }
  }

  // ---- How the answer was checked: only once there's nothing left to work out
  Plain {
    text: card.question ? Tutor.checkNote(card.checks[card.question.id], card.t) : ""
    visible: text !== "" && card.immediate && (card.finished || card.solutionShown)
    width: parent.width
    wrapMode: Text.WordWrap
    font.pixelSize: Style.font.bodySmall
    dim: true
  }

  Plain {
    visible: !card.immediate && card.finished
    text: "\u{F05E0}  " + card.t("q.saved")
    dim: true
  }

  // ---- Actions
  Row {
    spacing: Style.space(8)

    Button {
      text: card.finished ? card.t("q.next") : (card.awaitingRetry ? card.t("q.tryAgain") : (card.immediate ? card.t("q.check") : card.t("q.submit")))
      visible: !(card.compact && card.finished)
      bordered: true
      selected: true
      foreground: card.fg
      onClicked: card.primaryAction()
    }
    Button {
      visible: card.hintsAllowed && !card.locked && card.question && card.question.hints.length > 0
      text: card.question && card.hintsShown < card.question.hints.length
        ? "\u{F0336}  " + card.strings.t("q.hintN").arg(card.hintsShown + 1).arg(card.question.hints.length)
        : card.t("q.noMoreHints")
      enabled: card.question && card.hintsShown < card.question.hints.length
      foreground: card.fg
      onClicked: card.showHint()
    }
    Button {
      visible: card.immediate && card.hintsAllowed && !card.solutionShown && !(card.finished && card.result && card.result.correct)
      text: card.t("q.solution")
      foreground: card.fg
      onClicked: card.showSolution()
    }
  }
}
