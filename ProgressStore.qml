import QtQuick
import Quickshell
import Quickshell.Io
import "Tutor.js" as Tutor

// The student's saved progress, and the rules that keep it from being lost.
//
//   No file yet          start fresh and save normally.
//   Damaged, or from     show what can be read; copy the original beside it
//   another version      before the first save, and don't save if that fails.
//   There but unreadable leave it alone: nothing is saved over it.
//
// `notice` says which of these the student should hear about. Tested with
// real files in test/store.test.mjs.
Scope {
  id: store

  required property string directory
  readonly property string filePath: directory + "/progress.json"

  property var progress: Tutor.emptyProgress()
  property bool loaded: false
  // "loading", "ready", "backup" (copy the original first) or "blocked"
  property string saving: "loading"
  // "", "damaged", "version", "blocked" or "failed"
  property string notice: ""
  property string backupPath: ""

  function update(p) {
    store.progress = p
    saveTimer.restart()
  }

  function save() {
    if (!store.loaded || copy.running) return
    if (store.saving === "ready") file.setText(JSON.stringify(store.progress) + "\n")
    else if (store.saving === "backup") copy.running = true
  }

  Process {
    command: ["mkdir", "-p", "--", store.directory]
    running: true
    onExited: file.path = store.filePath
  }

  FileView {
    id: file
    atomicWrites: true
    printErrors: false
    onLoaded: {
      if (store.loaded) return
      var read = Tutor.readProgress(text())
      store.progress = read.progress
      if (read.status === "ok") {
        store.saving = "ready"
      } else {
        store.backupPath = store.filePath + "." + read.status + "-" + Date.now()
        store.saving = "backup"
        store.notice = read.status
      }
      store.loaded = true
    }
    onLoadFailed: function(error) {
      if (store.loaded) return
      var fresh = error === FileViewError.FileNotFound
      store.saving = fresh ? "ready" : "blocked"
      if (!fresh) store.notice = "blocked"
      store.loaded = true
    }
    onSaved: if (store.notice === "failed") store.notice = ""
    onSaveFailed: store.notice = "failed"
  }

  Process {
    id: copy
    command: ["cp", "-p", "--", store.filePath, store.backupPath]
    onExited: function(code) {
      if (code !== 0) { store.saving = "blocked"; store.notice = "blocked"; return }
      store.saving = "ready"
      store.save()
    }
  }

  Timer {
    id: saveTimer
    interval: 600
    onTriggered: store.save()
  }
}
