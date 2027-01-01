.pragma library

// The tutor's logic, with no QML in it: grading, a safe expression reader,
// the mastery estimator, review scheduling, practice draws and "what next".
// Ported from AceAP (levihgibbons/aceAP): src/modules/assessments/grading.ts,
// src/modules/assessments/math.ts and src/modules/mastery/ (see
// docs/MASTERY_ENGINE.md there). test/tutor.test.mjs runs this file in Node.

// ───────────────────────────── Small helpers ─────────────────────────────

function hashString(s) {
  var h = 2166136261
  s = String(s)
  for (var i = 0; i < s.length; i++) {
    h ^= s.charCodeAt(i)
    h = Math.imul(h, 16777619)
  }
  return h >>> 0
}

function mulberry32(seed) {
  var a = seed >>> 0
  return function() {
    a = (a + 0x6d2b79f5) >>> 0
    var t = a
    t = Math.imul(t ^ (t >>> 15), t | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

function shuffled(items, seed) {
  var rand = mulberry32(hashString(seed))
  var out = items.slice()
  for (var i = out.length - 1; i > 0; i--) {
    var j = Math.floor(rand() * (i + 1))
    var tmp = out[i]; out[i] = out[j]; out[j] = tmp
  }
  return out
}

var DAY = 24 * 60 * 60 * 1000

// ─────────────────────────── Expression reader ───────────────────────────
//
// A recursive-descent parser over a whitelist: numbers, the question's own
// variables, pi and e, + − × ÷ ^, parentheses and a short list of functions.
// Nothing typed is ever evaluated as code.

var FUNCTIONS = {
  sin: Math.sin, cos: Math.cos, tan: Math.tan,
  sec: function(x) { return 1 / Math.cos(x) }, csc: function(x) { return 1 / Math.sin(x) }, cot: function(x) { return 1 / Math.tan(x) },
  asin: Math.asin, acos: Math.acos, atan: Math.atan, arcsin: Math.asin, arccos: Math.acos, arctan: Math.atan,
  sinh: Math.sinh, cosh: Math.cosh, tanh: Math.tanh,
  sqrt: Math.sqrt, cbrt: Math.cbrt, exp: Math.exp, ln: Math.log, log10: Math.log10, log2: Math.log2, abs: Math.abs
}
var CONSTANTS = { pi: Math.PI, e: Math.E }

function ExpressionError(message) { this.userMessage = message; this.message = message }

function normalizeInput(raw) {
  return String(raw)
    .trim()
    .replace(/[−–—]/g, "-")
    .replace(/[×·⋅]/g, "*")
    .replace(/÷/g, "/")
    .replace(/π/g, "pi")
    .replace(/θ/g, "theta")
    .replace(/ω/g, "omega")
    .replace(/μ/g, "mu")
    .replace(/√/g, "sqrt")
    .replace(/\*\*/g, "^")
    .replace(/²/g, "^2")
    .replace(/³/g, "^3")
    .replace(/^\s*(?:[a-zA-Z]+(?:_[a-zA-Z0-9]+)?|f\s*\(\s*[a-z]\s*\))\s*=\s*/, "")
}

// Letters split into the longest names the question knows: with variables
// v and t, "vt" is v·t; with theta, "theta" stays one name.
function tokenize(input, variables) {
  var names = variables.concat(Object.keys(FUNCTIONS), Object.keys(CONSTANTS))
  names.sort(function(a, b) { return b.length - a.length })
  var tokens = []
  var i = 0
  while (i < input.length) {
    var c = input[i]
    if (/\s/.test(c)) { i++; continue }
    var num = /^(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?/.exec(input.slice(i))
    if (num && !(num[0].indexOf("e") > 0 && /[a-zA-Z]/.test(input[i + num[0].length] || ""))) {
      tokens.push({ k: "num", v: Number(num[0]) })
      i += num[0].length
      continue
    }
    if (/[a-zA-Z_]/.test(c)) {
      var word = /^[a-zA-Z_][a-zA-Z_0-9]*/.exec(input.slice(i))[0]
      var at = 0
      while (at < word.length) {
        var found = null
        for (var n = 0; n < names.length; n++) {
          if (word.substr(at, names[n].length) === names[n]) { found = names[n]; break }
        }
        if (!found) {
          if (word === "log") throw new ExpressionError("Write ln(x) for the natural logarithm, or log10(x) for base 10.")
          var allowed = variables.length ? variables.join(", ") : "none"
          throw new ExpressionError("\"" + word.slice(at) + "\" isn't recognised here. Allowed variables: " + allowed + ".")
        }
        if (FUNCTIONS.hasOwnProperty(found)) tokens.push({ k: "fn", v: found })
        else if (CONSTANTS.hasOwnProperty(found)) tokens.push({ k: "num", v: CONSTANTS[found] })
        else tokens.push({ k: "var", v: found })
        at += found.length
      }
      i += word.length
      continue
    }
    if ("+-*/^()".indexOf(c) >= 0) { tokens.push({ k: c }); i++; continue }
    if (c === ",") throw new ExpressionError("Leave out commas: write 1500, not 1,500.")
    throw new ExpressionError("The character \"" + c + "\" isn't supported.")
  }
  return tokens
}

// Grammar: sum := product (('+'|'-') product)*
//          product := unary (('*'|'/'| implicit) unary)*
//          unary := ('-'|'+') unary | power
//          power := atom ('^' unary)?
//          atom := num | var | fn atom | '(' sum ')'
function parseTokens(tokens) {
  var p = 0
  function peek() { return tokens[p] }
  function take(k) { if (tokens[p] && tokens[p].k === k) return tokens[p++]; return null }
  function startsAtom(t) { return t && (t.k === "num" || t.k === "var" || t.k === "fn" || t.k === "(") }

  function sum() {
    var node = product()
    for (;;) {
      if (take("+")) node = ["+", node, product()]
      else if (take("-")) node = ["-", node, product()]
      else return node
    }
  }
  function product() {
    var node = unary()
    for (;;) {
      if (take("*")) node = ["*", node, unary()]
      else if (take("/")) node = ["/", node, unary()]
      else if (startsAtom(peek())) node = ["*", node, power()]
      else return node
    }
  }
  function unary() {
    if (take("-")) return ["neg", unary()]
    if (take("+")) return unary()
    return power()
  }
  function power() {
    var base = atom()
    if (take("^")) return ["^", base, unary()]
    return base
  }
  function atom() {
    var t = tokens[p++]
    if (!t) throw new ExpressionError("The expression ends too soon.")
    if (t.k === "num") return ["num", t.v]
    if (t.k === "var") return ["var", t.v]
    if (t.k === "fn") {
      var next = peek()
      if (!next || (next.k !== "(" && next.k !== "var" && next.k !== "num"))
        throw new ExpressionError("Put the input of " + t.v + " in parentheses, like " + t.v + "(x).")
      return ["fn", t.v, power()]
    }
    if (t.k === "(") {
      var inner = sum()
      if (!take(")")) throw new ExpressionError("A parenthesis is missing.")
      return inner
    }
    throw new ExpressionError("We couldn't read that. Check your parentheses and use ^ for powers.")
  }

  var tree = sum()
  if (p < tokens.length) throw new ExpressionError("We couldn't read that. Check your parentheses and use ^ for powers.")
  return tree
}

function evaluateTree(node, scope) {
  switch (node[0]) {
  case "num": return node[1]
  case "var": return scope[node[1]]
  case "neg": return -evaluateTree(node[1], scope)
  case "fn": return FUNCTIONS[node[1]](evaluateTree(node[2], scope))
  case "+": return evaluateTree(node[1], scope) + evaluateTree(node[2], scope)
  case "-": return evaluateTree(node[1], scope) - evaluateTree(node[2], scope)
  case "*": return evaluateTree(node[1], scope) * evaluateTree(node[2], scope)
  case "/": return evaluateTree(node[1], scope) / evaluateTree(node[2], scope)
  case "^": return Math.pow(evaluateTree(node[1], scope), evaluateTree(node[2], scope))
  }
  return NaN
}

function compileExpression(raw, variables) {
  var input = normalizeInput(raw)
  if (!input) throw new ExpressionError("Enter an answer first.")
  if (input.length > 200) throw new ExpressionError("That answer is too long.")
  var tree = parseTokens(tokenize(input, variables || []))
  return { evaluate: function(scope) { return evaluateTree(tree, scope || {}) } }
}

function parseNumber(raw) {
  var cleaned = normalizeInput(raw).replace(/,(?=\d{3}\b)/g, "")
  var value = compileExpression(cleaned, []).evaluate({})
  if (!isFinite(value)) throw new ExpressionError("That isn't a finite number.")
  return value
}

function expressionsEquivalent(reference, candidate, variables, domain, seed) {
  var lo = domain ? domain[0] : -3
  var hi = domain ? domain[1] : 3
  var rand = mulberry32(hashString(seed))
  var wanted = 12
  var compared = 0
  for (var tries = 0; tries < wanted * 6 && compared < wanted; tries++) {
    var scope = {}
    for (var i = 0; i < variables.length; i++) scope[variables[i]] = lo + (hi - lo) * (0.03 + 0.94 * rand())
    var ref = reference.evaluate(scope)
    if (!isFinite(ref) || Math.abs(ref) > 1e9) continue
    var got = candidate.evaluate(scope)
    if (!isFinite(got)) return false
    if (Math.abs(got - ref) > 1e-6 * Math.max(1, Math.abs(ref))) return false
    compared++
  }
  return compared >= Math.min(4, wanted)
}

// ──────────────────────────────── Grading ────────────────────────────────
//
// grade(question, response) →
//   { status: "invalid", message }                         nothing recorded; fix and resubmit
//   { status: "graded", score, correct, misconception, note }

function graded(score, misconception, note) {
  return { status: "graded", score: score, correct: score >= 0.999, misconception: misconception || "", note: note || "" }
}

function grade(q, response) {
  var i
  switch (q.type) {
  case "multiple_choice": {
    var choice = null
    for (i = 0; i < q.choices.length; i++) if (q.choices[i].id === response.choiceId) choice = q.choices[i]
    if (!choice) return { status: "invalid", message: "Choose one of the options." }
    if (choice.id === q.correct) return graded(1, "", choice.rationale)
    return graded(0, choice.misconception, choice.rationale)
  }
  case "multi_select": {
    var picked = (response.choiceIds || []).filter(function(id) { return q.choices.some(function(c) { return c.id === id }) })
    if (picked.length === 0) return { status: "invalid", message: "Select at least one option." }
    var exact = picked.length === q.correctIds.length && picked.every(function(id) { return q.correctIds.indexOf(id) >= 0 })
    if (exact) return graded(1)
    var wrong = q.choices.filter(function(c) { return picked.indexOf(c.id) >= 0 && q.correctIds.indexOf(c.id) < 0 })[0]
    if (!wrong) return graded(0, "", "Every option you picked is right, but at least one right option is missing.")
    return graded(0, wrong.misconception, wrong.rationale)
  }
  case "numeric": {
    var value
    try {
      value = parseNumber(response.value)
    } catch (e) {
      var letters = /[a-z]/i.test(String(response.value).replace(/sqrt|pi/gi, ""))
      return { status: "invalid", message: e.userMessage && !letters ? e.userMessage : "Enter a number, like 12.5 or 25/2." }
    }
    function within(target) {
      var diff = Math.abs(value - target)
      var abs = q.tolerance.abs || 0
      var rel = (q.tolerance.rel || 0) * Math.abs(target)
      return diff <= Math.max(abs, rel, 1e-9)
    }
    if (within(q.answer)) return graded(1)
    var known = (q.commonErrors || []).filter(function(c) { return within(c.value) })[0]
    if (!known && within(-q.answer)) return graded(0, "", "Right size, wrong sign: check which direction you called positive.")
    return graded(0, known ? known.misconception : "", known ? known.note : "")
  }
  case "expression": {
    var candidate
    try {
      candidate = compileExpression(response.value, q.variables)
    } catch (e) {
      return { status: "invalid", message: e.userMessage || "We couldn't read that expression." }
    }
    var reference = compileExpression(q.answer, q.variables)
    if (expressionsEquivalent(reference, candidate, q.variables, q.domain, q.id)) return graded(1)
    var errors = q.commonErrors || []
    for (i = 0; i < errors.length; i++) {
      if (expressionsEquivalent(compileExpression(errors[i].expr, q.variables), candidate, q.variables, q.domain, q.id))
        return graded(0, errors[i].misconception, errors[i].note)
    }
    return graded(0)
  }
  case "ordering": {
    var order = response.order || []
    if (order.length !== q.correctOrder.length) return { status: "invalid", message: "Place every item in the order." }
    return graded(order.every(function(id, k) { return id === q.correctOrder[k] }) ? 1 : 0)
  }
  case "matching": {
    var pairs = response.pairs || {}
    var lefts = q.left.map(function(l) { return l.id })
    if (lefts.some(function(l) { return !pairs[l] })) return { status: "invalid", message: "Match every item." }
    var right = lefts.filter(function(l) { return pairs[l] === q.pairs[l] }).length
    return graded(right === lefts.length ? 1 : right / lefts.length)
  }
  }
  return { status: "invalid", message: "This kind of question isn't supported yet." }
}

// How an answer was checked (data/checks.json), in words. Says only what was done: a proof
// shows the answer follows from the equations; teachers judge whether they fit the question.
function checkNote(check, t) {
  if (!check) return ""
  if (check.state === "proved") return "\u2713  " + t("check.proved")
  if (check.state === "confirmed") return "\u2713  " + t("check.confirmed").arg(check.teachers)
  if (check.state === "reviewed") return "\u2713  " + t("check.reviewed").arg(check.teachers)
  return ""
}

// The answer, ready to show (RichText built at content-build time, or plain).
function correctAnswerHtml(q) {
  switch (q.type) {
  case "multiple_choice": return q.choices.filter(function(c) { return c.id === q.correct }).map(function(c) { return choiceLabel(c, q.choices.indexOf(c)) + ". " + c.html })[0] || ""
  case "multi_select": return q.choices.filter(function(c) { return q.correctIds.indexOf(c.id) >= 0 }).map(function(c) { return choiceLabel(c, q.choices.indexOf(c)) + ". " + c.html }).join("<br>")
  case "numeric": return formatNumber(q.answer) + (q.unit ? " " + q.unit : "")
  case "expression": return "<code>" + escapeHtml(q.answer) + "</code>"
  case "ordering": return q.correctOrder.map(function(id) { return q.items.filter(function(it) { return it.id === id })[0].html }).join(" → ")
  case "matching": return q.left.map(function(l) {
    var r = q.right.filter(function(x) { return x.id === q.pairs[l.id] })[0]
    return l.html + " ↔ " + (r ? r.html : "?")
  }).join("; ")
  }
  return ""
}

// A, B, C… from the authored id when it is a single letter, else by position.
function choiceLabel(c, index) {
  return /^[a-z]$/i.test(c.id) ? c.id.toUpperCase() : String.fromCharCode(65 + index)
}

// The choice a key picks: 1–9 by position, or a–f by label.
function choiceIndexForKey(choices, key) {
  if (/^[1-9]$/.test(key)) return Number(key) - 1
  for (var i = 0; i < choices.length; i++) if (choiceLabel(choices[i], i) === String(key).toUpperCase()) return i
  return -1
}

function formatNumber(v) {
  if (Math.abs(v) >= 1e5 || (Math.abs(v) < 1e-3 && v !== 0)) return v.toExponential(2).replace("e", " × 10^")
  return String(Math.round(v * 1000) / 1000).replace("-", "−")
}

function escapeHtml(s) {
  return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
}

// Choices stay in the author's order, labelled A, B, C: AceAP's solutions
// and rationales refer to them by letter ("the lap (b)"), so shuffling would
// make those wrong. Ordering and matching items are shuffled (stable per
// attempt), since their order is the question.
function presentChoices(q, seed) {
  if (q.type === "multiple_choice" || q.type === "multi_select") return q.choices.slice()
  if (q.type === "ordering") {
    var items = shuffled(q.items, seed + ":" + q.id)
    if (items.every(function(it, k) { return it.id === q.correctOrder[k] })) items.reverse()
    return items
  }
  if (q.type === "matching") return shuffled(q.right, seed + ":" + q.id)
  return []
}

// ──────────────────────────── Mastery engine ─────────────────────────────
//
// The AceAP default policy, unchanged. Evidence is one record per graded
// answer: { q, skills, score, difficulty, pattern, mode, try, hints, solution, at, sitting }.
// Only graded answers are evidence; reading a lesson or moving a slider is not.

var POLICY = {
  prior: { alpha: 1, beta: 1 },
  modeWeights: { lesson_check: 0.5, guided_practice: 0.6, skill_quiz: 1.0, lesson_quiz: 1.0, unit_test: 1.2, course_review: 1.0, exam_practice: 1.1, custom: 1.0 },
  difficultyWeights: [0.7, 0.85, 1.0, 1.1, 1.2],
  assistance: { oneHint: 0.5, multipleHints: 0.25, solutionViewed: 0.1 },
  repeatExposure: [1, 0.5, 0.25, 0.1],
  retryAfterFeedback: 0.25,
  minNegativeFactor: 0.5,
  recencyDecayPerLaterItem: 0.97,
  recencyFloor: 0.5,
  maxItemWeight: 1.5,
  correctThreshold: 0.8,
  levels: {
    approaching: { minEstimate: 0.6, minEffectiveEvidence: 1.5 },
    proficient: { minEstimate: 0.75, minEffectiveEvidence: 3, minUniqueQuestionsCorrect: 3, minDistinctPatternsCorrect: 1, minIndependentCorrect: 3, minSummativeIndependentCorrect: 0, minDistinctSittings: 1 },
    mastered: { minEstimate: 0.85, minEffectiveEvidence: 5, minUniqueQuestionsCorrect: 4, minDistinctPatternsCorrect: 2, minIndependentCorrect: 5, minSummativeIndependentCorrect: 1, minDistinctSittings: 2 }
  },
  retention: { intervalsDays: [3, 7, 16, 35, 75], relearnDays: 1, recentWindow: 3, recentMissesForReview: 2 }
}

var LEVELS = ["not_started", "developing", "approaching", "proficient", "mastered"]
var SUMMATIVE = { skill_quiz: true, lesson_quiz: true, unit_test: true, course_review: true, exam_practice: true }

function modeForSet(kind) {
  if (kind === "exercise") return "guided_practice"
  if (kind === "check") return "lesson_check"
  return POLICY.modeWeights.hasOwnProperty(kind) ? kind : "custom"
}

function isIndependent(e) { return e.try === 1 && !e.hints && !e.solution }

function meets(req, s) {
  return s.estimate >= req.minEstimate &&
    s.effectiveEvidence >= req.minEffectiveEvidence &&
    s.uniqueCorrect >= req.minUniqueQuestionsCorrect &&
    s.patternsCorrect >= req.minDistinctPatternsCorrect &&
    s.independentCorrect >= req.minIndependentCorrect &&
    s.summativeIndependentCorrect >= req.minSummativeIndependentCorrect &&
    s.sittings >= req.minDistinctSittings
}

function levelFor(s) {
  if (s.evidenceCount === 0) return "not_started"
  if (meets(POLICY.levels.mastered, s)) return "mastered"
  if (meets(POLICY.levels.proficient, s)) return "proficient"
  if (s.estimate >= POLICY.levels.approaching.minEstimate && s.effectiveEvidence >= POLICY.levels.approaching.minEffectiveEvidence) return "approaching"
  return "developing"
}

// items: this skill's evidence, oldest first.
function skillState(items) {
  var alpha = POLICY.prior.alpha
  var beta = POLICY.prior.beta
  var effective = 0
  var seen = {}
  var correctQs = {}
  var correctPatterns = {}
  var sittings = {}
  var independentCorrect = 0
  var summativeIndependentCorrect = 0
  var reachedProficient = false
  var history = []

  for (var i = 0; i < items.length; i++) {
    var e = items[i]
    var y = Math.max(0, Math.min(1, e.score))
    var base = (POLICY.modeWeights[e.mode] || 1) * POLICY.difficultyWeights[Math.max(1, Math.min(5, e.difficulty)) - 1]
    var exposure = POLICY.repeatExposure[Math.min(seen[e.q] || 0, POLICY.repeatExposure.length - 1)]
    seen[e.q] = (seen[e.q] || 0) + 1
    var retry = e.try > 1 ? POLICY.retryAfterFeedback : 1
    var assist = 1
    if (e.hints === 1) assist = Math.min(assist, POLICY.assistance.oneHint)
    if (e.hints > 1) assist = Math.min(assist, POLICY.assistance.multipleHints)
    if (e.solution) assist = Math.min(assist, POLICY.assistance.solutionViewed)
    var recency = Math.max(POLICY.recencyFloor, Math.pow(POLICY.recencyDecayPerLaterItem, items.length - 1 - i))
    var wPlus = Math.min(POLICY.maxItemWeight, base * exposure * retry * assist * recency)
    var wMinus = Math.min(POLICY.maxItemWeight, base * Math.max(exposure * retry, POLICY.minNegativeFactor) * recency)
    alpha += wPlus * y
    beta += wMinus * (1 - y)
    effective += wPlus * y + wMinus * (1 - y)

    var correct = y >= POLICY.correctThreshold
    if (correct) {
      correctQs[e.q] = true
      correctPatterns[e.pattern] = true
      sittings[e.sitting] = true
      if (isIndependent(e)) {
        independentCorrect++
        if (SUMMATIVE[e.mode]) summativeIndependentCorrect++
      }
    }
    var snapshot = {
      estimate: alpha / (alpha + beta), effectiveEvidence: effective, evidenceCount: i + 1,
      uniqueCorrect: Object.keys(correctQs).length, patternsCorrect: Object.keys(correctPatterns).length,
      independentCorrect: independentCorrect, summativeIndependentCorrect: summativeIndependentCorrect,
      sittings: Object.keys(sittings).length
    }
    snapshot.level = levelFor(snapshot)
    if (LEVELS.indexOf(snapshot.level) >= 3) reachedProficient = true
    history.push(snapshot.level)
    if (i === items.length - 1) {
      snapshot.reachedProficient = reachedProficient
      snapshot.lastAt = e.at
      return snapshot
    }
  }
  return { estimate: 0.5, effectiveEvidence: 0, evidenceCount: 0, uniqueCorrect: 0, patternsCorrect: 0, independentCorrect: 0,
    summativeIndependentCorrect: 0, sittings: 0, level: "not_started", reachedProficient: false, lastAt: 0 }
}

// The spaced-review schedule, replayed from the evidence so nothing else
// needs saving: it starts when a skill first reaches Proficient (due in 3
// days, then 7, 16, 35, 75). An independent correct answer on or after the
// due date moves one stage on; an independent miss sends it back to the
// start, due again the next day.
function reviewSchedule(items) {
  var stage = -1
  var due = 0
  var proficientSoFar = []
  for (var i = 0; i < items.length; i++) {
    var e = items[i]
    proficientSoFar.push(e)
    if (stage < 0) {
      var s = skillState(proficientSoFar)
      if (LEVELS.indexOf(s.level) >= 3) { stage = 0; due = e.at + POLICY.retention.intervalsDays[0] * DAY }
      continue
    }
    if (!isIndependent(e)) continue
    if (e.score >= POLICY.correctThreshold) {
      if (e.at >= due) {
        stage = Math.min(stage + 1, POLICY.retention.intervalsDays.length - 1)
        due = e.at + POLICY.retention.intervalsDays[stage] * DAY
      }
    } else {
      stage = 0
      due = e.at + POLICY.retention.relearnDays * DAY
    }
  }
  return { stage: stage, due: due }
}

// "Needs review" sits beside the level and never lowers it.
function needsReview(items, state, now) {
  if (!state.reachedProficient) return ""
  if (LEVELS.indexOf(state.level) < 3) return "dropped"
  var independent = items.filter(isIndependent).slice(-POLICY.retention.recentWindow)
  var misses = independent.filter(function(e) { return e.score < POLICY.correctThreshold }).length
  if (misses >= POLICY.retention.recentMissesForReview) return "recent_misses"
  var sched = reviewSchedule(items)
  if (sched.stage >= 0 && now >= sched.due) return "due"
  return ""
}

// Every skill's state from the saved evidence list.
function masteryBySkill(evidence, now) {
  var bySkill = {}
  for (var i = 0; i < evidence.length; i++) {
    var e = evidence[i]
    for (var k = 0; k < e.skills.length; k++) {
      var id = e.skills[k]
      if (!bySkill[id]) bySkill[id] = []
      bySkill[id].push(e)
    }
  }
  var out = {}
  for (var skill in bySkill) {
    var items = bySkill[skill]
    var state = skillState(items)
    state.review = needsReview(items, state, now)
    var sched = state.reachedProficient ? reviewSchedule(items) : { stage: -1, due: 0 }
    state.dueAt = sched.stage >= 0 ? sched.due : 0
    out[skill] = state
  }
  return out
}

function levelOf(mastery, skillId) { return mastery[skillId] ? mastery[skillId].level : "not_started" }
function levelRank(level) { return LEVELS.indexOf(level) }

// ─────────────────────────────── Practice ────────────────────────────────

// A fresh draw from a set's pool: questions never answered first, then ones
// answered wrong, then the rest; within each, spread across patterns.
function drawQuestions(set, questions, evidence, seed) {
  var history = {}
  for (var i = 0; i < evidence.length; i++) {
    var e = evidence[i]
    var h = history[e.q] || (history[e.q] = { seen: 0, lastCorrect: false })
    h.seen++
    h.lastCorrect = e.score >= POLICY.correctThreshold
  }
  var pool = shuffled(set.questions.filter(function(id) { return !!questions[id] }), seed)
  function bucket(id) {
    var h = history[id]
    if (!h) return 0
    return h.lastCorrect ? 2 : 1
  }
  if (set.perAttempt >= pool.length) {
    // A fixed set (a quiz or test) keeps its authored order.
    return set.questions.filter(function(id) { return !!questions[id] })
  }
  // Buckets in order (unseen, missed, the rest); inside each, one question
  // per pattern before any pattern repeats.
  var picked = []
  var patterns = {}
  for (var b = 0; b <= 2 && picked.length < set.perAttempt; b++) {
    var inBucket = pool.filter(function(id) { return bucket(id) === b })
    for (var pass = 0; pass < 2 && picked.length < set.perAttempt; pass++) {
      for (var j = 0; j < inBucket.length && picked.length < set.perAttempt; j++) {
        var id = inBucket[j]
        if (picked.indexOf(id) >= 0) continue
        var pat = questions[id].pattern
        if (pass === 0 && patterns[pat]) continue
        patterns[pat] = true
        picked.push(id)
      }
    }
  }
  return picked
}

// ─────────────────────────────── What next ───────────────────────────────
//
// One suggestion, in this order: a skill due for review (practice the topic
// that teaches it), then the first lesson not yet read, then the first topic
// whose lessons are read but whose skills are not yet Proficient.

function topicSkills(topic) {
  var out = []
  topic.lessons.forEach(function(l) { l.skills.forEach(function(s) { if (out.indexOf(s) < 0) out.push(s) }) })
  return out
}

function nextStep(course, progress, mastery) {
  var lessonsDone = progress.lessons || {}
  var units = course.units
  var u, t, l

  var dueSkills = Object.keys(mastery).filter(function(s) { return mastery[s].review !== "" })
  if (dueSkills.length) {
    for (u = 0; u < units.length; u++) for (t = 0; t < units[u].topics.length; t++) {
      var topic = units[u].topics[t]
      var skills = topicSkills(topic)
      var due = dueSkills.filter(function(s) { return skills.indexOf(s) >= 0 })
      if (due.length && topic.sets.length)
        return { kind: "review", unit: units[u].n, topic: topic, set: topic.sets[0], skills: due }
    }
  }

  for (u = 0; u < units.length; u++) for (t = 0; t < units[u].topics.length; t++) {
    var tp = units[u].topics[t]
    for (l = 0; l < tp.lessons.length; l++) {
      if (!lessonsDone[tp.lessons[l].id]) return { kind: "lesson", unit: units[u].n, topic: tp, lesson: tp.lessons[l] }
    }
    var sk = topicSkills(tp)
    var weak = sk.filter(function(s) { return levelRank(levelOf(mastery, s)) < 3 })
    if (weak.length && tp.sets.length) return { kind: "practice", unit: units[u].n, topic: tp, set: tp.sets[0], skills: weak }
  }
  return { kind: "done" }
}

// The soonest future moment a skill falls due, or 0: the bar arms one timer
// for it instead of polling.
function nextDueAt(mastery, now) {
  var soonest = 0
  for (var s in mastery) {
    var d = mastery[s].dueAt
    if (d > now && mastery[s].review === "" && (soonest === 0 || d < soonest)) soonest = d
  }
  return soonest
}

// Share of a list of skills at Proficient or better, 0..1.
function shareProficient(skills, mastery) {
  if (!skills.length) return 0
  return skills.filter(function(s) { return levelRank(levelOf(mastery, s)) >= 3 }).length / skills.length
}

// ───────────────────────────── Saved progress ────────────────────────────

var PROGRESS_VERSION = 1
var MAX_EVIDENCE = 20000

function emptyProgress() {
  return { version: PROGRESS_VERSION, evidence: [], lessons: {}, sittings: 0 }
}

// Saved progress is read back defensively: anything malformed is dropped
// rather than trusted, and the list is capped. The status says whether the
// file held more than we could use, so ProgressStore.qml keeps the original:
//   "ok"       everything was read
//   "damaged"  not JSON, or some of it was dropped
//   "version"  written by a different version; nothing was read
function readProgress(text) {
  var data
  try { data = JSON.parse(text) } catch (e) { return { progress: emptyProgress(), status: "damaged" } }
  if (!data || typeof data !== "object" || Array.isArray(data) || data.version === undefined) return { progress: emptyProgress(), status: "damaged" }
  if (data.version !== PROGRESS_VERSION) return { progress: emptyProgress(), status: "version" }
  var out = emptyProgress()
  out.sittings = Math.max(0, Math.floor(Number(data.sittings) || 0))
  var lessons = data.lessons && typeof data.lessons === "object" ? data.lessons : {}
  for (var id in lessons) if (/^[a-z0-9.-]{1,120}$/.test(id) && isFinite(Number(lessons[id]))) out.lessons[id] = Number(lessons[id])
  var whole = !!data.lessons && typeof data.lessons === "object" && !Array.isArray(data.lessons) && Array.isArray(data.evidence)
    && Object.keys(out.lessons).length === Object.keys(lessons).length
  var list = Array.isArray(data.evidence) ? data.evidence.slice(-MAX_EVIDENCE) : []
  for (var i = 0; i < list.length; i++) {
    var e = list[i]
    if (!e || typeof e.q !== "string" || !/^[a-z0-9.-]{1,120}$/.test(e.q) || !Array.isArray(e.skills)) continue
    var skills = e.skills.filter(function(s) { return typeof s === "string" && /^[a-z0-9.-]{1,120}$/.test(s) }).slice(0, 8)
    if (!skills.length) continue
    out.evidence.push({
      q: e.q, skills: skills,
      score: Math.max(0, Math.min(1, Number(e.score) || 0)),
      difficulty: Math.max(1, Math.min(5, Math.floor(Number(e.difficulty) || 3))),
      pattern: typeof e.pattern === "string" ? e.pattern.slice(0, 80) : "",
      mode: POLICY.modeWeights.hasOwnProperty(e.mode) ? e.mode : "custom",
      try: Math.max(1, Math.min(9, Math.floor(Number(e.try) || 1))),
      hints: Math.max(0, Math.min(9, Math.floor(Number(e.hints) || 0))),
      solution: e.solution === true,
      at: Number(e.at) || 0,
      sitting: Math.max(0, Math.floor(Number(e.sitting) || 0))
    })
  }
  if (out.evidence.length !== list.length) whole = false
  return { progress: out, status: whole ? "ok" : "damaged" }
}

function parseProgress(text) { return readProgress(text).progress }

function evidenceFor(q, result, mode, tryNumber, hints, solution, now, sitting) {
  return { q: q.id, skills: q.skills.slice(0, 8), score: result.score, difficulty: q.difficulty, pattern: q.pattern,
    mode: mode, try: tryNumber, hints: hints, solution: !!solution, at: now, sitting: sitting }
}

// ---- Practice record for the teacher (pacos.practice-evidence/1)
//
// One JSON object per line, the same shape AceAP's export will use, so a
// teacher can merge answers from both and see suggested levels
// (tools/mastery-sync.mjs, docs/mastery-sync.md). Holds no question text and
// no answers typed, only which question, how it went and how much help was
// used. The student label is whatever the student's account is called.

var EVIDENCE_SCHEMA = "pacos.practice-evidence/1"

function exportRecords(progress, student, courseId) {
  var who = String(student || "").replace(/[^A-Za-z0-9._@-]/g, "").slice(0, 80)
  return progress.evidence.map(function(e) {
    return {
      schema: EVIDENCE_SCHEMA,
      source: "omaphysics",
      id: e.at + "-" + e.q + "-" + e["try"],
      student: who,
      course: courseId,
      question: e.q,
      skills: e.skills.slice(),
      pattern: e.pattern,
      score: e.score,
      difficulty: e.difficulty,
      mode: e.mode,
      "try": e["try"],
      hints: e.hints,
      solution: e.solution,
      tutor: false,
      at: new Date(e.at).toISOString(),
      sitting: "omaphysics-" + e.sitting
    }
  })
}

function exportText(progress, student, courseId) {
  return exportRecords(progress, student, courseId).map(function(r) { return JSON.stringify(r) }).join("\n") + "\n"
}
