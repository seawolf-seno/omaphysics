// Build-time renderer: AceAP lesson Markdown and LaTeX math → the small HTML
// subset Qt's RichText draws (p, h3, ul/ol/li, table, b, i, sub, sup, code, br).
//
// Every character from the source is HTML-escaped before any tag is added, and
// the only tags in the output are the ones this file writes, so the panel can
// show the result as RichText without trusting the content. No <img>, no
// links, no attributes except a table's border and cellpadding.

const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

// ───────────────────────────── LaTeX → HTML ─────────────────────────────

const SYMBOLS = {
  alpha: "α", beta: "β", gamma: "γ", delta: "δ", epsilon: "ε", varepsilon: "ε", zeta: "ζ", eta: "η",
  theta: "θ", vartheta: "ϑ", iota: "ι", kappa: "κ", lambda: "λ", mu: "μ", nu: "ν", xi: "ξ", pi: "π",
  rho: "ρ", sigma: "σ", tau: "τ", upsilon: "υ", phi: "φ", varphi: "φ", chi: "χ", psi: "ψ", omega: "ω",
  Gamma: "Γ", Delta: "Δ", Theta: "Θ", Lambda: "Λ", Xi: "Ξ", Pi: "Π", Sigma: "Σ", Phi: "Φ", Psi: "Ψ", Omega: "Ω",
  times: "×", cdot: "·", div: "÷", pm: "±", mp: "∓", approx: "≈", propto: "∝", sim: "∼", equiv: "≡",
  le: "≤", leq: "≤", ge: "≥", geq: "≥", ne: "≠", neq: "≠", ll: "≪", gg: "≫",
  to: "→", rightarrow: "→", leftarrow: "←", Rightarrow: "⇒", Leftarrow: "⇐", Leftrightarrow: "⇔",
  Longrightarrow: "⟹", Longleftrightarrow: "⟺", implies: "⟹", iff: "⟺",
  perp: "⊥", parallel: "∥", circ: "∘", degree: "°", infty: "∞", sum: "Σ", partial: "∂", nabla: "∇",
  dots: "…", ldots: "…", cdots: "⋯", prime: "′", angle: "∠", cdotp: "·", ast: "∗",
  "%": "%", "$": "$", "#": "#", "&": "&", "{": "{", "}": "}", "_": "_",
};
const BINARY = new Set(["times", "div", "pm", "mp", "approx", "propto", "sim", "equiv", "le", "leq", "ge", "geq", "ne", "neq", "ll", "gg", "to", "rightarrow", "leftarrow", "Rightarrow", "Leftarrow", "Leftrightarrow", "Longrightarrow", "Longleftrightarrow", "implies", "iff"]);
const UPRIGHT_FUNCS = new Set(["sin", "cos", "tan", "sec", "csc", "cot", "arcsin", "arccos", "arctan", "ln", "log", "exp", "max", "min", "lim", "det"]);
const SPACES = { ",": "\u2009", ":": "\u2005", ";": "\u2005", "!": "", " ": " ", quad: "\u2003", qquad: "\u2003\u2003" };
const IGNORED = new Set(["left", "right", "big", "Big", "bigg", "Bigg", "bigl", "bigr", "Bigl", "Bigr", "displaystyle", "textstyle", "limits", "nolimits"]);
const TEXT_CMDS = new Set(["text", "mathrm", "textrm", "operatorname", "mbox", "textit", "textbf", "mathbf", "boldsymbol", "mathit"]);

class MathParser {
  constructor(src, display = false) { this.s = src; this.i = 0; this.display = display; }
  peek() { return this.s[this.i]; }
  eof() { return this.i >= this.s.length; }

  skipSpaces() { while (!this.eof() && /\s/.test(this.peek())) this.i++; }

  // One argument: {group} or a single token.
  arg() {
    this.skipSpaces();
    if (this.peek() === "{") return this.group();
    return this.atom();
  }

  rawGroup() {
    this.skipSpaces();
    if (this.peek() !== "{") return "";
    let depth = 0, start = ++this.i;
    for (; !this.eof(); this.i++) {
      const c = this.peek();
      if (c === "\\") { this.i++; continue; }
      if (c === "{") depth++;
      else if (c === "}") { if (depth === 0) break; depth--; }
    }
    const out = this.s.slice(start, this.i);
    this.i++;
    return out;
  }

  group() {
    const inner = this.rawGroup();
    return new MathParser(inner, this.display).parse();
  }

  command() {
    this.i++; // backslash
    let name = "";
    if (/[a-zA-Z]/.test(this.peek() || "")) { while (/[a-zA-Z]/.test(this.peek() || "")) name += this.s[this.i++]; }
    else name = this.s[this.i++] || "";
    // As in TeX, spaces after a named command are not part of the output.
    if (/^[a-zA-Z]+$/.test(name)) this.skipSpaces();

    // Between equations set side by side (\\qquad, or a \\\\ line break): a new
    // line in a display formula, a wide gap inline.
    if (name === "\\" || name === "qquad") return this.display ? "<br>" : "\u2003\u2003";
    if (name in SPACES) return SPACES[name];
    if (IGNORED.has(name)) return "";
    if (TEXT_CMDS.has(name)) {
      const raw = this.rawGroup().replace(/\\([%$#&_{}])/g, "$1").replace(/\\,/g, "\u2009");
      const t = esc(raw);
      if (name === "textbf" || name === "mathbf" || name === "boldsymbol") return `<b>${t}</b>`;
      if (name === "textit" || name === "mathit") return `<i>${t}</i>`;
      return t;
    }
    if (name === "frac" || name === "dfrac" || name === "tfrac") {
      const num = this.arg(), den = this.arg();
      return fraction(num, den);
    }
    if (name === "sqrt") {
      this.skipSpaces();
      let index = "";
      if (this.peek() === "[") { const end = this.s.indexOf("]", this.i); index = new MathParser(this.s.slice(this.i + 1, end)).parse(); this.i = end + 1; }
      const body = this.arg();
      const root = index ? `<sup>${index}</sup>√` : "√";
      return isSimple(body) ? root + body : `${root}(${body})`;
    }
    if (name === "vec") return `<b>${this.arg()}</b>`;
    if (name === "hat" || name === "bar" || name === "overline") return this.arg() + (name === "hat" ? "\u0302" : "\u0304");
    if (name === "underbrace") {
      const body = this.arg();
      this.skipSpaces();
      if (this.peek() === "_") { this.i++; const label = this.arg(); return `${body} (${label})`; }
      return body;
    }
    if (UPRIGHT_FUNCS.has(name)) return name + " ";
    if (BINARY.has(name)) return ` ${esc(SYMBOLS[name])} `;
    if (name in SYMBOLS) return esc(SYMBOLS[name]);
    return esc(name); // unknown command: show its name rather than drop meaning
  }

  atom() {
    const c = this.peek();
    if (c === "\\") return this.command();
    if (c === "{") return this.group();
    this.i++;
    if (/[a-zA-Z]/.test(c)) return `<i>${c}</i>`;
    if (c === "-") return "−";
    if (c === "*") return "∗";
    if (c === "'") return "′";
    if (c === "~") return "\u00a0";
    if (c === "=" || c === "<" || c === ">") return ` ${esc(c)} `;
    return esc(c);
  }

  script(kind) {
    this.i++;
    let body = this.arg();
    if (kind === "sup" && (body === "∘" || body === "<i>o</i>")) return "°";
    if (kind === "sub") body = body.replace(/<\/?i>/g, ""); // subscripts read as labels: x_f, v_0
    // Single digits (and a minus) have their own characters, which sit
    // better in a monospace line than a nested tag: v₀², 10⁻³.
    const map = kind === "sup" ? SUPERS : SUBS;
    if (/^[0-9−]{1,3}$/.test(body) && [...body].every((ch) => map[ch])) return [...body].map((ch) => map[ch]).join("");
    return `<${kind}>${body}</${kind}>`;
  }

  parse() {
    let out = "";
    while (!this.eof()) {
      const c = this.peek();
      if (c === "^") out += this.script("sup");
      else if (c === "_") out += this.script("sub");
      else if (c === "}") this.i++;
      else if (/\s/.test(c)) { this.i++; if (!out.endsWith(" ")) out += " "; }
      else if (c === "&") { this.i++; out += " "; }
      else out += this.atom();
    }
    // Binary operators get breathing room, but never doubled spaces.
    return out.replace(/ {2,}/g, " ");
  }
}

const SUPERS = { 0: "⁰", 1: "¹", 2: "²", 3: "³", 4: "⁴", 5: "⁵", 6: "⁶", 7: "⁷", 8: "⁸", 9: "⁹", "−": "⁻" };
const SUBS = { 0: "₀", 1: "₁", 2: "₂", 3: "₃", 4: "₄", 5: "₅", 6: "₆", 7: "₇", 8: "₈", 9: "₉", "−": "₋" };

function visibleLength(html) { return html.replace(/<[^>]+>/g, "").replace(/&[a-z]+;/g, "x").trim().length; }
function isSimple(html) { return !/[ +−=×·/]/.test(html.replace(/<[^>]+>/g, "")); }
function fraction(num, den) {
  num = num.trim(); den = den.trim();
  if (visibleLength(num) <= 6 && visibleLength(den) <= 6 && !/<su[bp]>/.test(num + den))
    return `<sup>${num}</sup>⁄<sub>${den}</sub>`;
  const wrap = (h) => (isSimple(h) ? h : `(${h})`);
  return `${wrap(num)}/${wrap(den)}`;
}

export function latexToHtml(src, display = false) {
  return new MathParser(src, display).parse().trim().replace(/ ([,.;:)])/g, "$1");
}

// ──────────────────────────── Markdown → HTML ────────────────────────────

// Math first (so * and _ inside it are left alone), then escape, then emphasis.
export function inline(md) {
  const math = [];
  let s = md.replace(/\$\$([\s\S]+?)\$\$|\$([^$\n]+?)\$/g, (_, display, inl) => {
    math.push(latexToHtml(display ?? inl));
    return `\u0000${math.length - 1}\u0000`;
  });
  s = esc(s)
    .replace(/`([^`]+)`/g, (_, c) => `<code>${c}</code>`)
    .replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>")
    .replace(/(^|[^\w*])\*([^*\s][^*]*?)\*(?=[^\w*]|$)/g, "$1<i>$2</i>")
    .replace(/(^|\W)_([^_\s][^_]*?)_(?=\W|$)/g, "$1<i>$2</i>")
    .replace(/\n/g, " ");
  return s.replace(/\u0000(\d+)\u0000/g, (_, n) => math[Number(n)]);
}

const isTableRow = (l) => /^\s*\|.*\|\s*$/.test(l);
const isRule = (l) => /^\s*\|?\s*:?-{2,}/.test(l) && /^[\s|:-]+$/.test(l);

export function markdownToHtml(md) {
  const lines = md.replace(/\r/g, "").split("\n");
  const out = [];
  let i = 0;
  while (i < lines.length) {
    const line = lines[i];
    if (!line.trim()) { i++; continue; }

    // Display math on its own line(s).
    if (line.trim().startsWith("$$")) {
      let buf = line.trim();
      while (!(buf.length > 2 && buf.endsWith("$$")) && i + 1 < lines.length) buf += " " + lines[++i].trim();
      i++;
      out.push(`<p align="center">${latexToHtml(buf.replace(/^\$\$|\$\$$/g, ""), true)}</p>`);
      continue;
    }
    const h = /^(#{1,6})\s+(.*)$/.exec(line);
    if (h) { out.push(`<h3>${inline(h[2])}</h3>`); i++; continue; }

    if (isTableRow(line)) {
      const rows = [];
      while (i < lines.length && isTableRow(lines[i])) rows.push(lines[i++]);
      const cells = (r) => r.trim().replace(/^\||\|$/g, "").split(/(?<!\\)\|/).map((c) => inline(c.trim()));
      const body = rows.filter((r) => !isRule(r));
      const hasHead = rows.length > 1 && isRule(rows[1]);
      const html = body.map((r, idx) => {
        const tag = hasHead && idx === 0 ? "th" : "td";
        return "<tr>" + cells(r).map((c) => `<${tag}>${c}</${tag}>`).join("") + "</tr>";
      }).join("");
      out.push(`<table border="0" cellpadding="4">${html}</table>`);
      continue;
    }

    const bullet = /^\s*[-*]\s+/, numbered = /^\s*\d+[.)]\s+/;
    if (bullet.test(line) || numbered.test(line)) {
      const ordered = numbered.test(line);
      const marker = ordered ? numbered : bullet;
      const items = [];
      while (i < lines.length && lines[i].trim()) {
        if (marker.test(lines[i])) items.push(lines[i].replace(marker, ""));
        else if (items.length) items[items.length - 1] += " " + lines[i].trim();
        i++;
      }
      const tag = ordered ? "ol" : "ul";
      out.push(`<${tag}>` + items.map((it) => `<li>${inline(it)}</li>`).join("") + `</${tag}>`);
      continue;
    }

    const para = [];
    while (i < lines.length && lines[i].trim() && !isTableRow(lines[i]) && !/^#{1,6}\s/.test(lines[i]) && !bullet.test(lines[i]) && !numbered.test(lines[i]) && !lines[i].trim().startsWith("$$"))
      para.push(lines[i++]);
    out.push(`<p>${inline(para.join("\n"))}</p>`);
  }
  return out.join("");
}

// The only tags render.mjs ever writes; test/render.test.mjs checks every
// generated string against this list.
export const ALLOWED_TAGS = new Set(["p", "h3", "ul", "ol", "li", "table", "tr", "td", "th", "b", "i", "sub", "sup", "code", "br"]);
export function tagsIn(html) {
  return [...html.matchAll(/<\/?([a-zA-Z0-9]+)([^>]*)>/g)].map((m) => ({ name: m[1].toLowerCase(), attrs: m[2].trim() }));
}
