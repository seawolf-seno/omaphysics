import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { ALLOWED_TAGS, inline, latexToHtml, markdownToHtml, tagsIn } from "../tools/render.mjs";

test("markup in the source is escaped, never passed through", () => {
  const html = markdownToHtml('<img src="https://example.invalid/t"> and <a href="x">link</a> & $x<y$');
  assert.ok(!/<img|<a /.test(html));
  assert.match(html, /&lt;img/);
  assert.match(html, /&amp;/);
  assert.match(html, /&lt;/);
});

test("LaTeX commands become readable math", () => {
  assert.equal(latexToHtml(String.raw`\Delta x = x_f - x_i`), "Δ<i>x</i> = <i>x</i><sub>f</sub> − <i>x</i><sub>i</sub>");
  assert.equal(latexToHtml(String.raw`v^2 = v_0^2`), "<i>v</i>² = <i>v</i>₀²");
  assert.equal(latexToHtml(String.raw`90^\circ`), "90°");
  assert.equal(latexToHtml(String.raw`3.0 \times 10^{8}\,\text{m/s}`), "3.0 × 10⁸\u2009m/s");
  assert.match(latexToHtml(String.raw`\sqrt{v_0^2 + 2a\Delta x}`), /^√\(/);
  assert.equal(latexToHtml(String.raw`\text{<b>}`), "&lt;b&gt;");
});

test("Markdown blocks: headings, lists, tables, emphasis", () => {
  const html = markdownToHtml("## Head\n\n- one **bold**\n- two *it*\n\n| a | b |\n|---|---|\n| 1 | 2 |");
  assert.match(html, /<h3>Head<\/h3>/);
  assert.match(html, /<ul><li>one <b>bold<\/b><\/li><li>two <i>it<\/i><\/li><\/ul>/);
  assert.match(html, /<table border="0" cellpadding="4"><tr><th>a<\/th><th>b<\/th><\/tr><tr><td>1<\/td><td>2<\/td><\/tr><\/table>/);
  assert.equal(inline("x_f and $x_f$").includes("<sub>f</sub>"), true);
});

test("every string in the built course uses only the allowed tags", () => {
  const bad = [];
  const walk = (v, where) => {
    if (typeof v === "string") {
      for (const t of tagsIn(v)) {
        const okAttrs = !t.attrs || (t.name === "table" && t.attrs === 'border="0" cellpadding="4"') || (t.name === "p" && t.attrs === 'align="center"');
        if (!ALLOWED_TAGS.has(t.name) || !okAttrs) bad.push(`${where}: <${t.name} ${t.attrs}>`);
      }
      if (/javascript:|<script|<img|<a\s|<style|<iframe/i.test(v)) bad.push(`${where}: ${v.slice(0, 80)}`);
    } else if (Array.isArray(v)) v.forEach((x, i) => walk(x, `${where}[${i}]`));
    else if (v && typeof v === "object") for (const [k, x] of Object.entries(v)) walk(x, `${where}.${k}`);
  };
  for (const f of ["course.json", ...[1, 2, 3, 4, 5, 6, 7, 8].map((n) => `unit-${n}.json`)])
    walk(JSON.parse(readFileSync(new URL(`../data/${f}`, import.meta.url))), f);
  assert.deepEqual(bad.slice(0, 10), []);
});
