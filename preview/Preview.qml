import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons

// Driven by preview/look.sh: builds the real Panel.qml, draws its content in
// a plain window, walks through the views and saves a picture of each.
// Fictional progress only.
ShellRoot {
  id: shell
  property var panel: null
  property var body: null
  property int step: 0
  property var scenes: [
    { name: "01-home", run: function(p) {} },
    { name: "01b-home-damaged", run: function(p) { p.progressNotice = "damaged" } },
    { name: "01c-home-blocked", run: function(p) { p.progressNotice = "blocked" } },
    { name: "02-unit", run: function(p) { p.progressNotice = ""; p.openUnit(1) } },
    { name: "03-lesson", run: function(p) { p.openLesson(1, p.course.units[0].topics[2].lessons[0].id) } },
    { name: "04-lesson-later", run: function(p) { p.setScroll(1400) } },
    { name: "05-practice", run: function(p) { p.home(); p.openSet(1, p.course.units[0].topics[0].sets[0].id) } },
    { name: "06-practice-wrong", run: function(p) {
      var v = p.ui.practiceLoader.item
      var q = v.current
      if (q.type === "numeric") v.fill(String(q.commonErrors.length ? q.commonErrors[0].value : q.answer + 7))
      else v.key("1")
      v.activate()
    } },
    { name: "06b-practice-second-try", run: function(p) { var v = p.ui.practiceLoader.item; v.activate(); v.fill("12"); v.activate() } },
    { name: "06c-results", run: function(p) {
      var v = p.ui.practiceLoader.item
      for (var k = 0; k < 12 && !v.showingResults; k++) { v.key("2"); v.fill("1"); v.activate(); v.activate(); v.activate() }
    } },
    // A question whose answer has been proved: right first time, then the note under it.
    { name: "06d-answer-checked-open", run: function(p) { p.home(); p.openSet(2, "physics-1.ex.u2.universal-gravitation") } },
    { name: "06d-answer-checked", run: function(p) {
      var v = p.ui.practiceLoader.item
      v.start(["physics-1.q.u2.grav-5"])
      v.fill("1.09"); v.activate()
    } },
    { name: "07-practice-hint", run: function(p) { p.home(); p.openSet(2, p.course.units[1].topics[1].sets[0].id) } },
    { name: "08-practice-hint-shown", run: function(p) { var v = p.ui.practiceLoader.item; v.key("?"); v.key("?") } },
    { name: "08b-formulas-over-practice", run: function(p) { p.go({ view: "formulas" }) } },
    { name: "08c-back-to-practice", run: function(p) { p.back() } },
    { name: "09-formulas", run: function(p) { p.home(); p.go({ view: "formulas" }) } },
    { name: "10-progress", run: function(p) { p.home(); p.go({ view: "progress" }) } },
    // Shows the saved message without writing a file.
    { name: "10b-progress-exported", run: function(p) { p.exportedTo = "~/Documents/omaphysics/practice-avery-2027-01-13.jsonl" } },
    { name: "11-motion-lab", run: function(p) { p.home(); p.openLesson(1, "physics-1.l.acceleration") } },
    { name: "12-motion-lab-scrolled", run: function(p) { p.setScroll(2600) } },
    { name: "13-projectile", run: function(p) { p.home(); p.openLesson(1, "physics-1.l.projectiles-angled") } },
    { name: "13b-projectile-predicted", run: function(p) { var s = shell.showSim(p, 0); s.choice = 1; s.t = s.duration * 0.45 } },
    { name: "13c-projectile-revealed", run: function(p) { var s = shell.showSim(p, 0); s.t = s.duration } },
    { name: "13d-projectile-ledge", run: function(p) { var s = shell.showSim(p, 0); s.ledge = 15; s.angle = 20; s.t = s.duration * 0.6 } },
    { name: "14-energy", run: function(p) { p.home(); p.openLesson(3, "physics-1.l.u3.friction-internal-energy") } },
    { name: "14b-energy-revealed", run: function(p) { var s = shell.showSim(p, 0); s.choice = 1; s.t = s.duration } },
    { name: "14c-energy-midway", run: function(p) { var s = shell.showSim(p, 260); s.mu = 0; s.t = 0.7 } },
    { name: "15-spring", run: function(p) { p.home(); p.openLesson(7, "physics-1.l.u7.describing-oscillations") } },
    { name: "15b-spring-quarter", run: function(p) { var s = shell.showSim(p, 0); s.choice = 2; s.t = s.s.period * 0.32 } },
    { name: "15c-spring-revealed", run: function(p) { var s = shell.showSim(p, 300); s.t = s.duration } },
    { name: "16-push-open", run: function(p) { p.home(); p.openLesson(2, "physics-1.l.u2.first-law") } },
    { name: "16-push", run: function(p) { var s = shell.showSim(p, 0); s.choice = 0; s.t = 2 } },
    { name: "16b-push-revealed", run: function(p) { var s = shell.showSim(p, 260); s.push = 12; s.t = s.duration } },
    { name: "16c-static-open", run: function(p) { p.home(); p.openLesson(2, "physics-1.l.u2.friction") } },
    { name: "16c-static", run: function(p) { var s = shell.showSim(p, 0); s.choice = 1; s.t = 2 } },
    { name: "17-collision-open", run: function(p) { p.home(); p.openLesson(4, "physics-1.l.u4.conservation-1d") } },
    { name: "17-collision", run: function(p) { var s = shell.showSim(p, 0); s.choice = 0; s.t = 0.55 } },
    { name: "17b-collision-revealed", run: function(p) { var s = shell.showSim(p, 320); s.t = s.duration } },
    { name: "17c-sticky-open", run: function(p) { p.home(); p.openLesson(4, "physics-1.l.u4.collision-energy") } },
    { name: "17c-sticky", run: function(p) { var s = shell.showSim(p, 320); s.choice = 1; s.t = s.duration } },
    { name: "18-rotors-open", run: function(p) { p.home(); p.openLesson(5, "physics-1.l.u5.inertia-point-masses") } },
    { name: "18-rotors", run: function(p) { var s = shell.showSim(p, 0); s.choice = 2; s.t = 2.2 } },
    { name: "18b-rotors-revealed", run: function(p) { var s = shell.showSim(p, 300); s.t = s.duration } },
    { name: "19-ramp-open", run: function(p) { p.home(); p.openLesson(6, "physics-1.l.u6.rolling-energy") } },
    { name: "19-ramp", run: function(p) { var s = shell.showSim(p, 0); s.choice = 1; s.t = s.duration * 0.6 } },
    { name: "19b-ramp-revealed", run: function(p) { var s = shell.showSim(p, 240); s.t = s.duration } },
    { name: "20-buoyancy-open", run: function(p) { p.home(); p.openLesson(8, "physics-1.l.u8.buoyant-force") } },
    { name: "20-buoyancy", run: function(p) { var s = shell.showSim(p, 0); s.choice = 1; s.t = 2.6 } },
    { name: "20b-buoyancy-revealed", run: function(p) { var s = shell.showSim(p, 300); s.t = s.duration } },
    { name: "20c-floating-open", run: function(p) { p.home(); p.openLesson(8, "physics-1.l.u8.apparent-weight-floating") } },
    { name: "20c-floating", run: function(p) { var s = shell.showSim(p, 120); s.choice = 0; s.t = s.duration } }
  ]

  // The first simulation in the open lesson, scrolled to the top of the view.
  function findSim(item) {
    if (!item) return null
    if (item.sliders !== undefined && item.predict !== undefined) return item
    for (var i = 0; i < item.children.length; i++) { var f = findSim(item.children[i]); if (f) return f }
    return null
  }
  function showSim(p, extra) {
    var s = findSim(p.ui.scroller.contentItem)
    if (!s) throw "no simulation in this lesson"
    p.setScroll(s.mapToItem(p.ui.scroller.contentItem, 0, 0).y - 10 + extra)
    return s
  }

  FloatingWindow {
    id: win
    implicitWidth: 820
    implicitHeight: 760
    color: Commons.Color.popups.background
    Rectangle {
      id: frame
      anchors.fill: parent
      color: Commons.Color.popups.background
      Item { id: host; anchors.fill: parent; anchors.margins: 18 }
    }
  }

  // Fictional evidence for the first unit, so home and the map show levels.
  function sampleProgress(p) {
    var ev = []
    var day = 24 * 3600 * 1000
    var t0 = Date.now() - 6 * day
    var unit = p.unitCache[1]
    var ids = Object.keys(unit.questions).slice(0, 60)
    ids.forEach(function(id, i) {
      var q = unit.questions[id]
      ev.push({ q: id, skills: q.skills, score: i % 5 === 3 ? 0 : 1, difficulty: q.difficulty, pattern: q.pattern,
        mode: i % 7 === 0 ? "skill_quiz" : "guided_practice", try: 1, hints: 0, solution: false, at: t0 + i * 3600 * 1000, sitting: 1 + Math.floor(i / 20) })
    })
    var lessons = {}
    p.course.units[0].topics.slice(0, 3).forEach(function(t) { t.lessons.forEach(function(l) { lessons[l.id] = t0 }) })
    p.progress = { version: 1, evidence: ev, lessons: lessons, sittings: 3 }
  }

  Timer {
    interval: 900
    repeat: true
    running: true
    onTriggered: {
      if (shell.step === 0) {
        var c = Qt.createComponent("@PANEL@")
        if (c.status !== Component.Ready) { console.log("PREVIEW_ERROR " + c.errorString()); Qt.quit(); return }
        shell.panel = c.createObject(shell, { anchorItem: host })
        shell.body = shell.panel.body.createObject(host)
        shell.panel.ui = shell.body
      } else if (shell.step === 1) {
        if (!shell.panel.course) { console.log("waiting for course"); return }
        shell.panel.withUnit(1, function() { shell.sampleProgress(shell.panel) })
      } else {
        var i = Math.floor((shell.step - 2) / 2)
        if (i >= shell.scenes.length) { console.log("PREVIEW_DONE"); Qt.quit(); return }
        if ((shell.step - 2) % 2 === 0) {
          try { shell.scenes[i].run(shell.panel) } catch (e) { console.log("PREVIEW_ERROR scene " + shell.scenes[i].name + ": " + e) }
        } else {
          var name = shell.scenes[i].name
          var ok = frame.grabToImage(function(r) { r.saveToFile("@OUT@/" + name + ".png"); console.log("saved " + name) })
          if (!ok) console.log("PREVIEW_GRAB_FAILED " + name)
        }
      }
      shell.step++
    }
  }
}
