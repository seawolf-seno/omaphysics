import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Tutor.js" as Tutor

// Omaphysics: an AP Physics 1 tutor that opens from the bar.
//
// Home shows one next step (a review that is due, the next lesson, or
// practice for a topic whose lessons are read), then the eight units. A
// unit lists its topics' lessons and practice sets; a lesson reads block by
// block with live checks; a practice set tutors each question. The formula
// sheet and the mastery map are a keystroke away.
//
// The course is read-only JSON in data/, built from AceAP by
// tools/build-content.mjs. The student's answers are the only thing saved,
// to ~/.local/state/omaphysics/progress.json, and every level is worked out
// from them again by Tutor.js.
Panel {
  id: root
  moduleName: "seawolf.omaphysics"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root

  Commons.Translations { id: tr; directory: Qt.resolvedUrl("i18n") }

  // ---- Course data
  property var course: null
  property bool courseFailed: false
  property var unitCache: ({})
  property var checks: ({})
  property var pendingUnitAction: null
  property int loadingUnit: 0

  // ---- Saved progress and what it means
  property alias progress: store.progress
  property alias progressNotice: store.notice
  property double now: Date.now()
  readonly property var mastery: Tutor.masteryBySkill(progress.evidence, now)
  readonly property int dueCount: Object.keys(mastery).filter(function(s) { return mastery[s].review !== "" }).length
  readonly property var next: course ? Tutor.nextStep(course, progress, mastery) : null
  property int sitting: 0
  property double lastAnswerAt: 0

  // ---- Navigation: a stack of places; Escape pops it
  property var stack: [{ view: "home" }]
  readonly property var place: stack[stack.length - 1]
  property int cursor: 0
  // The latest lesson and practice places in the stack: their views stay
  // alive under the formula sheet or the map, so a set in progress survives.
  readonly property var lessonEntry: lastEntry("lesson")
  readonly property var practiceEntry: lastEntry("practice")
  function lastEntry(view) {
    for (var i = stack.length - 1; i >= 0; i--) if (stack[i].view === view) return stack[i]
    return null
  }

  // The panel's content lives in its own component, so its parts are reached
  // through the loaded item (preview/Preview.qml sets this by hand).
  property var ui: panel.loadedContent
  readonly property real scrollY: ui ? ui.scroller.contentY : 0
  function setScroll(y) { if (root.ui) root.ui.scroller.contentY = y }

  readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omaphysics"
  readonly property color fg: Commons.Color.popups.text

  function localPath(rel) {
    var s = Qt.resolvedUrl(rel).toString()
    if (s.indexOf("file://") === 0) s = decodeURIComponent(s.substring(7))
    return s
  }

  // ───────────────────────────── Panel contract ─────────────────────────────

  function open() {
    root.now = Date.now()
    root.controller.show()
    Qt.callLater(root.focusContent)
  }
  function close() { root.controller.hide() }
  function toggle() { if (root.opened) root.close(); else root.open() }
  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function") return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  // ─────────────────────────────── Navigation ───────────────────────────────

  function go(entry) {
    root.stack = root.stack.concat([entry])
    root.cursor = 0
    root.setScroll(0)
    Qt.callLater(root.focusContent)
  }
  function replaceTop(entry) {
    root.stack = root.stack.slice(0, -1).concat([entry])
    root.cursor = 0
    root.setScroll(0)
    Qt.callLater(root.focusContent)
  }
  function back() {
    if (root.stack.length <= 1) { root.close(); return }
    var leaving = root.place
    root.stack = root.stack.slice(0, -1)
    root.cursor = leaving.returnCursor || 0
    var y = leaving.returnScroll || 0
    Qt.callLater(function() { root.setScroll(y) })
    Qt.callLater(root.focusContent)
  }
  function home() { root.stack = [{ view: "home" }]; root.cursor = 0; root.setScroll(0) }

  function focusContent() {
    if (!root.ui) return
    root.ui.forceActiveFocus()
    var practice = root.ui.practiceLoader.item
    if (root.place.view === "practice" && practice) practice.focusInput()
  }

  function withUnit(n, action) {
    if (root.unitCache[n]) { action(root.unitCache[n]); return }
    root.pendingUnitAction = action
    root.loadingUnit = n
    unitFile.path = root.localPath("data/unit-" + n + ".json")
  }

  function unitOf(n) { return root.course ? root.course.units[n - 1] : null }
  function topicById(n, id) {
    var u = root.unitOf(n)
    if (!u) return null
    for (var i = 0; i < u.topics.length; i++) if (u.topics[i].id === id) return u.topics[i]
    return null
  }

  function openUnit(n) { root.go({ view: "unit", unit: n, returnCursor: root.cursor, returnScroll: root.scrollY }) }

  function openLesson(n, lessonId) {
    var from = { returnCursor: root.cursor, returnScroll: root.scrollY }
    root.withUnit(n, function(data) {
      if (!data.lessons[lessonId]) return
      root.go({ view: "lesson", unit: n, lesson: lessonId, returnCursor: from.returnCursor, returnScroll: from.returnScroll })
    })
  }

  function openSet(n, setId, replace) {
    var from = { returnCursor: root.cursor, returnScroll: root.scrollY }
    root.withUnit(n, function(data) {
      var set = data.sets[setId]
      if (!set) return
      var seed = setId + ":" + Date.now()
      var entry = { view: "practice", unit: n, set: setId, seed: seed,
        ids: Tutor.drawQuestions(set, data.questions, root.progress.evidence, seed),
        returnCursor: from.returnCursor, returnScroll: from.returnScroll }
      if (replace) root.replaceTop(entry); else root.go(entry)
    })
  }

  function finishLesson() {
    var p = root.lessonEntry
    var lessons = Object.assign({}, root.progress.lessons)
    lessons[p.lesson] = Date.now()
    root.setProgress(Object.assign({}, root.progress, { lessons: lessons }))
    var lesson = root.unitCache[p.unit].lessons[p.lesson]
    var topic = root.topicById(p.unit, lesson.topic)
    if (topic && topic.sets.length) root.openSet(p.unit, topic.sets[0].id, true)
    else root.back()
  }

  function followNext() {
    var n = root.next
    if (!n) return
    if (n.kind === "lesson") root.openLesson(n.unit, n.lesson.id)
    else if (n.kind === "practice" || n.kind === "review") root.openSet(n.unit, n.set.id)
    else root.go({ view: "progress" })
  }

  // ───────────────────────────── Saved progress ─────────────────────────────

  function setProgress(p) {
    store.update(p)
  }

  function recordEvidence(e) {
    var at = Date.now()
    // A new sitting after half an hour away: "correct in two sittings" is
    // one of the requirements for Mastered.
    if (root.sitting === 0 || at - root.lastAnswerAt > 30 * 60 * 1000) {
      root.sitting = root.progress.sittings + 1
    }
    root.lastAnswerAt = at
    e.at = at
    e.sitting = root.sitting
    root.now = at
    root.setProgress(Object.assign({}, root.progress, { evidence: root.progress.evidence.concat([e]).slice(-Tutor.MAX_EVIDENCE), sittings: root.sitting }))
  }

  ProgressStore {
    id: store
    directory: root.statePath
  }

  // One timer, armed for the moment the next skill falls due, so the count
  // in the bar appears on time without polling.
  Timer {
    readonly property double dueAt: Tutor.nextDueAt(root.mastery, root.now)
    interval: Math.max(60 * 1000, Math.min(24 * 60 * 60 * 1000, dueAt - root.now + 1000))
    running: dueAt > 0
    onTriggered: root.now = Date.now()
  }

  // "Save my practice record for my teacher": the answers as
  // pacos.practice-evidence/1 lines (Tutor.exportText), written to
  // ~/Documents/omaphysics/ for the student to hand in. See docs/mastery-sync.md.
  readonly property string exportDir: Quickshell.env("HOME") + "/Documents/omaphysics"
  property string exportedTo: ""
  property bool exportFailed: false

  function exportRecord() {
    var user = Quickshell.env("USER") || "student"
    var d = new Date()
    var day = d.getFullYear() + "-" + ("0" + (d.getMonth() + 1)).slice(-2) + "-" + ("0" + d.getDate()).slice(-2)
    root.exportFailed = false
    exportFile.pending = Tutor.exportText(root.progress, user, root.course ? root.course.id : "physics-1")
    exportFile.target = root.exportDir + "/practice-" + user.replace(/[^A-Za-z0-9._-]/g, "") + "-" + day + ".jsonl"
    makeExportDir.running = true
  }

  Process {
    id: makeExportDir
    command: ["mkdir", "-p", "--", root.exportDir]
    onExited: function(code) {
      if (code !== 0) { root.exportFailed = true; return }
      exportFile.path = exportFile.target
      exportFile.setText(exportFile.pending)
      root.exportedTo = exportFile.target.replace(Quickshell.env("HOME"), "~")
    }
  }

  FileView {
    id: exportFile
    property string pending: ""
    property string target: ""
    atomicWrites: true
    printErrors: false
  }

  FileView {
    id: courseFile
    path: root.localPath("data/course.json")
    printErrors: false
    onLoaded: { try { root.course = JSON.parse(text()) } catch (e) { root.courseFailed = true } }
    onLoadFailed: root.courseFailed = true
  }

  // Which answers have been checked with Lean or by teachers. Without the file, nothing is claimed.
  FileView {
    path: root.localPath("data/checks.json")
    printErrors: false
    onLoaded: { try { root.checks = JSON.parse(text()).checks || ({}) } catch (e) { root.checks = ({}) } }
  }

  FileView {
    id: unitFile
    printErrors: false
    onLoaded: {
      var data = null
      try { data = JSON.parse(text()) } catch (e) { data = null }
      if (!data) return
      var cache = Object.assign({}, root.unitCache)
      cache[root.loadingUnit] = data
      root.unitCache = cache
      var action = root.pendingUnitAction
      root.pendingUnitAction = null
      if (action) action(data)
    }
  }

  // ─────────────────────────── Rows for each list ───────────────────────────
  //
  // Home, unit, formula and map views are lists of rows; the keyboard cursor
  // walks the rows that can be opened and skips headings.

  function levelLabel(level) { return tr.t("level." + level) }

  readonly property var rows: {
    if (!root.course) return []
    var out = []
    var v = root.place.view
    if (v === "home") {
      out.push({ kind: "next" })
      root.course.units.forEach(function(u) { out.push({ kind: "unit", unit: u }) })
      out.push({ kind: "formulas" })
      out.push({ kind: "progress" })
    } else if (v === "unit") {
      var unit = root.unitOf(root.place.unit)
      unit.topics.forEach(function(t) {
        out.push({ kind: "heading", text: t.title, detail: t.description })
        t.lessons.forEach(function(l) { out.push({ kind: "lesson", lesson: l }) })
        t.sets.forEach(function(s) { out.push({ kind: "set", set: s, topic: t }) })
      })
      if (unit.tests.length) {
        out.push({ kind: "heading", text: tr.t("unit.tests"), detail: "" })
        unit.tests.forEach(function(s) { out.push({ kind: "set", set: s, topic: null }) })
      }
    } else if (v === "formulas") {
      var lastUnit = 0
      root.course.formulas.forEach(function(f) {
        if (f.unit !== lastUnit) { lastUnit = f.unit; out.push({ kind: "heading", text: tr.t("home.unitLine").arg(f.unit) + " · " + root.unitOf(f.unit).title, detail: "" }) }
        out.push({ kind: "formula", formula: f })
      })
    } else if (v === "progress") {
      if (root.progress.evidence.length) out.push({ kind: "export" })
      root.course.units.forEach(function(u) {
        out.push({ kind: "heading", text: tr.t("home.unitLine").arg(u.n) + " · " + u.title, detail: "" })
        Object.keys(root.course.skills).forEach(function(id) {
          if (root.course.skills[id].unit === u.n) out.push({ kind: "skill", id: id, skill: root.course.skills[id], unit: u.n })
        })
      })
    }
    return out
  }

  function selectable(row) { return row && row.kind !== "heading" }

  function moveCursor(dy) {
    if (!root.ui) return
    var scroller = root.ui.scroller
    if (root.place.view === "lesson" || root.place.view === "practice") {
      scroller.contentY = Math.max(0, Math.min(scroller.contentHeight - scroller.height, scroller.contentY + dy * Style.space(60)))
      return
    }
    var i = root.cursor
    do { i += dy } while (i >= 0 && i < root.rows.length && !root.selectable(root.rows[i]))
    if (i < 0 || i >= root.rows.length) return
    root.cursor = i
    root.ensureVisible(i)
  }

  function ensureVisible(i) {
    var item = root.ui.rowRepeater.itemAt(i)
    var scroller = root.ui.scroller
    if (!item) return
    var top = item.y + root.ui.listColumn.y
    var bottom = top + item.height
    if (top < scroller.contentY) scroller.contentY = Math.max(0, top - Style.space(30))
    else if (bottom > scroller.contentY + scroller.height) scroller.contentY = bottom - scroller.height + Style.space(8)
  }

  function activate(row) {
    if (!row) return
    switch (row.kind) {
    case "next": root.followNext(); break
    case "unit": root.openUnit(row.unit.n); break
    case "formulas": root.go({ view: "formulas", returnCursor: root.cursor, returnScroll: root.scrollY }); break
    case "progress": root.go({ view: "progress", returnCursor: root.cursor, returnScroll: root.scrollY }); break
    case "lesson": root.openLesson(root.place.unit, row.lesson.id); break
    case "set": root.openSet(root.place.unit, row.set.id); break
    case "formula": root.openLesson(row.formula.unit, row.formula.lesson); break
    case "skill": root.openUnit(row.unit); break
    case "export": root.exportRecord(); break
    }
  }

  function rowLevel(skills) {
    // The lowest level among a set's skills, for the trailing label.
    var worst = 4
    skills.forEach(function(s) { worst = Math.min(worst, Tutor.levelRank(Tutor.levelOf(root.mastery, s))) })
    return Tutor.LEVELS[worst]
  }

  function setSkills(n, setId) {
    var data = root.unitCache[n]
    if (!data || !data.sets[setId]) return []
    var out = []
    data.sets[setId].questions.forEach(function(q) { var qq = data.questions[q]; if (qq) qq.skills.forEach(function(s) { if (out.indexOf(s) < 0) out.push(s) }) })
    return out
  }

  // ─────────────────────────────── The panel ───────────────────────────────

  readonly property Component body: panel.content

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    centerOnBar: false
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(760))
    contentHeight: panel.fittedContentHeight(Style.space(680))

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias scroller: scroller
      property alias rowRepeater: rowRepeater
      property alias listColumn: listColumn
      property alias practiceLoader: practiceLoader
      anchors.fill: parent
      implicitHeight: Style.space(680)
      // A text box with focus gets every key; Escape in it hands focus back.
      blocked: {
        var item = Window.activeFocusItem
        return !!(item && item.cursorPosition !== undefined && item.selectByMouse !== undefined)
      }

      onMoveRequested: function(dx, dy) {
        if (dy !== 0) root.moveCursor(dy)
        else if (dx < 0 && root.place.view !== "practice") root.back()
        else if (dx > 0 && root.place.view !== "practice" && root.place.view !== "lesson") root.activate(root.rows[root.cursor])
      }
      onActivateRequested: {
        if (root.place.view === "practice" && practiceLoader.item) practiceLoader.item.activate()
        else if (root.place.view !== "lesson") root.activate(root.rows[root.cursor])
      }
      onCloseRequested: root.back()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (root.place.view === "practice" && practiceLoader.item && practiceLoader.item.key(t)) return
        if (t === "f" || t === "F") root.go({ view: "formulas", returnCursor: root.cursor, returnScroll: root.scrollY })
        else if (t === "m" || t === "M") root.go({ view: "progress", returnCursor: root.cursor, returnScroll: root.scrollY })
        else if (t === "g" || t === "G") root.home()
        else if (t === "n" || t === "N") { if (root.place.view === "home") root.followNext() }
      }

      Column {
        anchors.fill: parent
        spacing: Style.space(10)

        // ---- Header: where you are, and the way back
        Item {
          id: header
          width: parent.width
          height: Style.space(30)

          Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)

            PanelActionButton {
              visible: root.stack.length > 1
              anchors.verticalCenter: parent.verticalCenter
              iconText: Commons.I18n.rightToLeft ? "\u{F0142}" : "\u{F0141}"
              tooltipText: tr.t("nav.back")
              foreground: root.fg
              onClicked: root.back()
            }
            Plain {
              anchors.verticalCenter: parent.verticalCenter
              text: "\u{F0768}"
              font.pixelSize: Style.font.iconLarge
              color: Style.selectedStateColor(root.fg, Commons.Color.accent)
              wrapMode: Text.NoWrap
            }
            Plain {
              anchors.verticalCenter: parent.verticalCenter
              text: {
                var p = root.place
                if (!root.course) return tr.t("home.title")
                if (p.view === "home") return tr.t("home.title")
                if (p.view === "formulas") return tr.t("formulas.title")
                if (p.view === "progress") return tr.t("progress.title")
                var u = root.unitOf(p.unit)
                return u ? tr.t("home.unitLine").arg(u.n) + " · " + u.title : ""
              }
              font.bold: true
              font.pixelSize: Style.font.title
              wrapMode: Text.NoWrap
              elide: Text.ElideRight
              width: Math.min(implicitWidth, header.width - Style.space(200))
            }
          }

          Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(4)
            PanelActionButton {
              iconText: "\u{F04A0}"
              tooltipText: tr.t("home.formulas") + "  (F)"
              foreground: root.fg
              onClicked: root.go({ view: "formulas", returnCursor: root.cursor, returnScroll: root.scrollY })
            }
            PanelActionButton {
              iconText: "\u{F0D20}"
              tooltipText: tr.t("home.progress") + "  (M)"
              foreground: root.fg
              onClicked: root.go({ view: "progress", returnCursor: root.cursor, returnScroll: root.scrollY })
            }
            PanelActionButton {
              visible: root.stack.length > 1
              iconText: "\u{F06A1}"
              tooltipText: tr.t("nav.home") + "  (G)"
              foreground: root.fg
              onClicked: root.home()
            }
          }
        }

        PanelSeparator { width: parent.width; foreground: root.fg }

        Flickable {
          id: scroller
          width: parent.width
          height: parent.height - header.height - footer.height - Style.space(10) * 3 - Style.space(2)
          contentWidth: width
          contentHeight: body.implicitHeight + Style.space(12)
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          WheelScroll { flickable: scroller }

          Column {
            id: body
            width: scroller.width - Style.space(12)
            spacing: Style.space(12)

            // ---- Loading and failure
            Plain {
              visible: !root.course
              width: parent.width
              text: root.courseFailed ? tr.t("home.loadFailed") : tr.t("home.loading")
              dim: true
            }

            // ---- Trouble with the saved progress, said on every view
            Plain {
              visible: root.progressNotice !== ""
              width: parent.width
              text: {
                if (root.progressNotice === "") return ""
                var file = root.progressNotice === "damaged" || root.progressNotice === "version" ? store.backupPath : store.filePath
                return tr.t("saved." + root.progressNotice).arg(file.replace(Quickshell.env("HOME"), "~"))
              }
              font.bold: true
            }

            // ---- Home hero
            Column {
              visible: !!root.course && root.place.view === "home"
              width: parent.width
              spacing: Style.space(4)
              Plain {
                text: tr.t("home.title")
                font.pixelSize: Style.font.displayLarge
                font.bold: true
              }
              Plain {
                text: root.course ? tr.t("home.meta").arg(Commons.I18n.formatNumber(root.course.counts.lessons)).arg(Commons.I18n.formatNumber(root.course.counts.questions)) : ""
                dim: true
              }
              Item { width: 1; height: Style.space(6) }
            }

            // ---- Unit, formula and map leads
            Plain {
              visible: !!root.course && root.place.view === "unit" && text !== ""
              width: parent.width
              text: root.course && root.place.view === "unit" ? root.unitOf(root.place.unit).description : ""
              dim: true
            }
            Plain {
              visible: !!root.course && (root.place.view === "formulas" || root.place.view === "progress")
              width: parent.width
              text: root.place.view === "formulas" ? tr.t("formulas.lead") : tr.t("progress.lead")
              dim: true
            }
            Plain {
              visible: !!root.course && root.place.view === "progress" && root.progress.evidence.length === 0
              width: parent.width
              text: tr.t("progress.none")
            }

            // ---- Lists
            Column {
              id: listColumn
              visible: root.place.view === "home" || root.place.view === "unit" || root.place.view === "formulas" || root.place.view === "progress"
              width: parent.width
              spacing: Style.space(2)

              Repeater {
                id: rowRepeater
                model: listColumn.visible ? root.rows : []

                Loader {
                  id: rowLoader
                  required property var modelData
                  required property int index
                  width: listColumn.width
                  property var row: modelData
                  property bool isCurrent: root.cursor === index
                  sourceComponent: {
                    switch (modelData.kind) {
                    case "heading": return headingRow
                    case "next": return nextRow
                    case "formula": return formulaRow
                    case "skill": return skillRow
                    }
                    return navRow
                  }
                }
              }
            }

            // ---- Lesson
            Loader {
              id: lessonLoader
              width: parent.width
              active: !!root.lessonEntry && !!root.unitCache[root.lessonEntry.unit]
              visible: active && root.place === root.lessonEntry
              sourceComponent: LessonView {
                width: body.width
                strings: tr
                unitData: root.unitCache[root.lessonEntry.unit]
                checks: root.checks
                lesson: root.unitCache[root.lessonEntry.unit].lessons[root.lessonEntry.lesson]
                hasPractice: {
                  var t = root.topicById(root.lessonEntry.unit, lesson.topic)
                  return !!(t && t.sets.length)
                }
                seed: root.lessonEntry.lesson
                onGraded: function(e) { root.recordEvidence(e) }
                onFinished: root.finishLesson()
              }
            }

            // ---- Practice
            Loader {
              id: practiceLoader
              width: parent.width
              active: !!root.practiceEntry && !!root.unitCache[root.practiceEntry.unit]
              visible: active && root.place === root.practiceEntry
              sourceComponent: PracticeView {
                width: body.width
                strings: tr
                entry: root.practiceEntry
                unitData: root.unitCache[root.practiceEntry.unit]
                checks: root.checks
                practiceSet: root.unitCache[root.practiceEntry.unit].sets[root.practiceEntry.set]
                mastery: root.mastery
                skills: root.course ? root.course.skills : ({})
                onGraded: function(e) { root.recordEvidence(e) }
                onAgain: root.openSet(root.practiceEntry.unit, root.practiceEntry.set, true)
                onBack: root.back()
              }
            }
          }
        }

        // ---- Footer: keys, and where the content came from
        Item {
          id: footer
          width: parent.width
          height: Style.space(16)
          Plain {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: tr.t("nav.keys")
            dim: true
            font.pixelSize: Style.font.caption
            wrapMode: Text.NoWrap
          }
          Plain {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: tr.t("home.credit")
            dim: true
            font.pixelSize: Style.font.caption
            wrapMode: Text.NoWrap
          }
        }
      }
    }
  }

  // ───────────────────────────── Row components ─────────────────────────────

  Component {
    id: headingRow
    Column {
      readonly property var row: parent.row
      width: parent.width
      topPadding: Style.space(12)
      bottomPadding: Style.space(4)
      spacing: Style.space(2)
      Plain { text: parent.row.text.toUpperCase(); font.pixelSize: Style.font.caption; font.letterSpacing: 1; font.bold: true; dim: true; width: parent.width }
      Plain { visible: parent.row.detail !== ""; text: parent.row.detail; font.pixelSize: Style.font.bodySmall; dim: true; width: parent.width }
    }
  }

  Component {
    id: nextRow
    NavRow {
      readonly property var n: root.next
      emphasis: true
      current: parent.isCurrent
      glyph: !n ? "" : n.kind === "lesson" ? "\u{F05DA}" : n.kind === "review" ? "\u{F0450}" : n.kind === "practice" ? "\u{F04FE}" : "\u{F053A}"
      title: !n ? "" : n.kind === "lesson" ? tr.t("next.lesson").arg(n.lesson.title)
        : n.kind === "practice" ? tr.t("next.practice").arg(n.topic.title)
        : n.kind === "review" ? tr.t("next.review").arg(n.topic.title)
        : tr.t("next.done")
      detail: !n ? "" : n.kind === "lesson" ? tr.t("next.lessonMeta").arg(n.unit).arg(n.topic.title).arg(n.lesson.minutes)
        : n.kind === "practice" ? tr.t("next.practiceMeta").arg(n.unit)
        : n.kind === "review" ? tr.tn("next.reviewMeta", n.skills.length).arg(n.skills.length)
        : tr.t("next.doneMeta")
      trailing: tr.t("home.upNext")
      trailingColor: Style.selectedStateColor(root.fg, Commons.Color.accent)
      onActivated: root.followNext()
      onHoveredRow: root.cursor = parent.index
    }
  }

  Component {
    id: navRow
    NavRow {
      readonly property var r: parent.row
      current: parent.isCurrent
      onActivated: root.activate(r)
      onHoveredRow: root.cursor = parent.index
      glyph: r.kind === "unit" ? Commons.I18n.formatNumber(r.unit.n) : r.kind === "lesson" ? "\u{F05DA}" : r.kind === "set" ? (r.set.kind === "exercise" ? "\u{F04FE}" : "\u{F053A}") : r.kind === "formulas" ? "\u{F04A0}" : r.kind === "export" ? "\u{F021D}" : "\u{F0D20}"
      done: r.kind === "lesson" && !!root.progress.lessons[r.lesson.id]
      title: r.kind === "unit" ? r.unit.title
        : r.kind === "lesson" ? r.lesson.title
        : r.kind === "set" ? r.set.title
        : r.kind === "formulas" ? tr.t("home.formulas")
        : r.kind === "export" ? tr.t("progress.export")
        : tr.t("home.progress")
      detail: {
        if (r.kind === "unit") {
          var lessons = 0, read = 0
          r.unit.topics.forEach(function(t) { t.lessons.forEach(function(l) { lessons++; if (root.progress.lessons[l.id]) read++ }) })
          return tr.t("home.lessonsRead").arg(Commons.I18n.formatNumber(read)).arg(Commons.I18n.formatNumber(lessons)).arg(Commons.I18n.formatNumber(r.unit.n))
        }
        if (r.kind === "lesson") return r.lesson.summary
        if (r.kind === "set") return tr.tn("unit.questions", r.set.count).arg(Commons.I18n.formatNumber(r.set.count))
        if (r.kind === "export") return root.exportFailed ? tr.t("progress.exportFailed") : root.exportedTo !== "" ? tr.t("progress.exported").arg(root.exportedTo) : tr.t("progress.exportDetail")
        return ""
      }
      progress: {
        if (r.kind !== "unit") return -1
        var skills = Object.keys(root.course.skills).filter(function(s) { return root.course.skills[s].unit === r.unit.n })
        return Tutor.shareProficient(skills, root.mastery)
      }
      trailing: {
        if (r.kind === "lesson") return root.progress.lessons[r.lesson.id] ? tr.t("unit.read") : tr.t("unit.minutes").arg(Commons.I18n.formatNumber(r.lesson.minutes))
        if (r.kind === "set" && r.topic) {
          var skills = []
          r.topic.lessons.forEach(function(l) { l.skills.forEach(function(s) { if (skills.indexOf(s) < 0) skills.push(s) }) })
          return skills.length ? root.levelLabel(root.rowLevel(skills)) : ""
        }
        if (r.kind === "unit") {
          var due = Object.keys(root.mastery).filter(function(s) { return root.mastery[s].review !== "" && root.course.skills[s] && root.course.skills[s].unit === r.unit.n }).length
          return due ? "\u{F0450} " + Commons.I18n.formatNumber(due) : ""
        }
        return ""
      }
      trailingColor: r.kind === "unit" ? Commons.Color.warning : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.62)
    }
  }

  Component {
    id: formulaRow
    Item {
      readonly property var f: parent.row.formula
      readonly property bool current: parent.isCurrent
      width: parent.width
      height: formulaColumn.implicitHeight + Style.space(14)
      Rectangle {
        anchors.fill: parent
        radius: Style.cornerRadius
        color: parent.current || formulaMouse.containsMouse ? Style.hoverFillFor(root.fg, Commons.Color.accent) : "transparent"
      }
      Column {
        id: formulaColumn
        x: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - Style.space(24)
        spacing: Style.space(2)
        Rich { width: parent.width; html: parent.parent.f.html; font.pixelSize: Style.font.heading }
        Rich { width: parent.width; visible: html !== ""; html: parent.parent.f.caption; dim: true; font.pixelSize: Style.font.bodySmall }
        Plain { width: parent.width; text: parent.parent.f.lessonTitle; dim: true; font.pixelSize: Style.font.caption }
      }
      MouseArea {
        id: formulaMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate(parent.parent.row)
        onContainsMouseChanged: if (containsMouse) root.cursor = parent.parent.index
      }
    }
  }

  Component {
    id: skillRow
    Item {
      readonly property var r: parent.row
      readonly property var m: root.mastery[r.id] || null
      readonly property bool current: parent.isCurrent
      width: parent.width
      height: Style.space(30)
      Rectangle {
        anchors.fill: parent
        radius: Style.cornerRadius
        color: parent.current || skillMouse.containsMouse ? Style.hoverFillFor(root.fg, Commons.Color.accent) : "transparent"
      }
      LevelMeter {
        id: meter
        x: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        level: parent.m ? parent.m.level : "not_started"
        review: !!(parent.m && parent.m.review)
      }
      Plain {
        anchors.left: meter.right
        anchors.leftMargin: Style.space(12)
        anchors.right: levelText.left
        anchors.rightMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        text: parent.r.skill.name
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
      }
      Plain {
        id: levelText
        anchors.right: parent.right
        anchors.rightMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        text: (parent.m && parent.m.review ? tr.t("level.review") + " · " : "") + root.levelLabel(parent.m ? parent.m.level : "not_started")
        color: parent.m && parent.m.review ? Commons.Color.warning : root.fg
        dim: !(parent.m && parent.m.review)
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.NoWrap
      }
      MouseArea {
        id: skillMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate(parent.r)
        onContainsMouseChanged: if (containsMouse) root.cursor = parent.parent.index
      }
    }
  }
}
