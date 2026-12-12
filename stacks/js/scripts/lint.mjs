import { existsSync, readFileSync, readdirSync } from "node:fs";
import { join, sep } from "node:path";
import ts from "typescript";

const SOURCE = /\.(ts|tsx|mts|cts|js|jsx|mjs|cjs)$/;
const DIRECTIVE = /^\/\/\/\s*<reference\s[^>]*\/>\s*$/;
const BLANK = /\n[ \t]*\r?\n/;
const LICENSE = /SPDX-License-Identifier:|Copyright\s+(\(c\)|©|\d{4})/i;
const STRICT_FLAGS = (ts.optionDeclarations ?? []).filter((o) => o.strictFlag).map((o) => o.name);
const K = ts.SyntaxKind;

function files(dir) {
  if (!existsSync(dir)) return [];
  return readdirSync(dir, { recursive: true, withFileTypes: true })
    .filter((e) => e.isFile() && SOURCE.test(e.name))
    .map((e) => join(e.parentPath, e.name))
    .filter((p) => !p.split(sep).some((s) => s === "node_modules" || s.startsWith(".")));
}

function hatchOf(node, sf) {
  if (node.kind === K.AnyKeyword) return "any";
  if (node.kind === K.AsExpression && node.type.getText(sf) !== "const") return "as";
  if (node.kind === K.TypeAssertionExpression) return "<T> assertion";
  if (node.kind === K.NonNullExpression) return "! non-null assertion";
  if ((node.kind === K.PropertyDeclaration || node.kind === K.VariableDeclaration) && node.exclamationToken) {
    return "! definite assignment";
  }
  return null;
}

function scan(sf) {
  const seen = new Map();
  const jsxText = [];
  const hatches = [];
  const visit = (node) => {
    if (node.kind >= K.FirstJSDocNode && node.kind <= K.LastJSDocNode) return;
    if (node.kind === K.JsxText) jsxText.push(node);
    const hatch = hatchOf(node, sf);
    if (hatch) hatches.push({ pos: node.getStart(sf), what: hatch, text: node.getText(sf) });
    for (const r of ts.getLeadingCommentRanges(sf.text, node.pos) ?? []) seen.set(r.pos, r);
    for (const r of ts.getTrailingCommentRanges(sf.text, node.end) ?? []) seen.set(r.pos, r);
    for (const child of node.getChildren(sf)) visit(child);
  };
  visit(sf);
  let comments = [...seen.values()]
    .filter((r) => !jsxText.some((t) => r.pos >= t.pos && r.pos < t.end))
    .map((r) => ({ ...r, text: sf.text.slice(r.pos, r.end) }))
    .filter((c) => !DIRECTIVE.test(c.text.trim()));
  const codeStart = sf.statements.length > 0 ? sf.statements[0].getStart(sf) : sf.end;
  const header = comments.filter((c) => c.end <= codeStart).sort((a, b) => a.pos - b.pos);
  const groups = [];
  for (const c of header) {
    const last = groups.at(-1);
    if (last && !BLANK.test(sf.text.slice(last.at(-1).end, c.pos))) last.push(c);
    else groups.push([c]);
  }
  const exempt = new Set();
  groups.forEach((g, i) => {
    const next = i + 1 < groups.length ? groups[i + 1][0].pos : codeStart;
    if (g.some((c) => LICENSE.test(c.text)) && BLANK.test(sf.text.slice(g.at(-1).end, next))) {
      for (const c of g) exempt.add(c.pos);
    }
  });
  return { comments: comments.filter((c) => !exempt.has(c.pos)), hatches };
}

const line = (sf, pos) => sf.getLineAndCharacterOfPosition(pos).line + 1;
const short = (s) => s.split("\n")[0].trim().slice(0, 80);
let found = 0;
let hatched = 0;

const config = ts.readConfigFile("tsconfig.json", ts.sys.readFile);
if (STRICT_FLAGS.length === 0) {
  console.log("STACK: typescript exposes no strict flags (ts.optionDeclarations); cannot check tsconfig");
  process.exit(1);
}
const options = ts.parseJsonConfigFileContent(config.config ?? {}, ts.sys, ".").options;
if (!options.strict) {
  console.log("HATCH: tsconfig.json: compilerOptions.strict is not true");
  hatched++;
}
for (const flag of STRICT_FLAGS.filter((f) => options[f] === false)) {
  console.log(`HATCH: tsconfig.json: ${flag} is false`);
  hatched++;
}

for (const path of [...files(join("src", "features")), ...files(join("src", "internal"))]) {
  const sf = ts.createSourceFile(path, readFileSync(path, "utf8"), ts.ScriptTarget.Latest, true);
  const shown = path.split(sep).join("/");
  const { comments, hatches } = scan(sf);
  for (const c of comments.sort((a, b) => a.pos - b.pos)) {
    console.log(`COMMENT: ${shown}:${line(sf, c.pos)}: ${short(c.text)}`);
    found++;
  }
  for (const h of hatches) {
    console.log(`HATCH: ${shown}:${line(sf, h.pos)}: ${h.what}: ${short(h.text)}`);
    hatched++;
  }
}
if (found > 0) {
  console.log("Fix: delete it. Only a license header, a shebang and /// <reference> may stay. A name, a type or a test says why; a check enforces a rule; an exception goes in the task file (AGENTS.md Trust).");
}
if (hatched > 0) console.log("Fix: remove the escape hatch. Model the type so the compiler accepts the code; parse untyped data once at the boundary (AGENTS.md Trust).");
if (found + hatched > 0) process.exit(1);
