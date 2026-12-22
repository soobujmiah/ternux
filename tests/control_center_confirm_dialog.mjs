#!/usr/bin/env node
// Regression check for a real bug found while generalizing runLifecycle()
// for guest restart: the confirm-dialog template literal referenced a bare
// `conflict` identifier that was only ever declared inside a *different*
// function (renderGuest()), throwing `ReferenceError: conflict is not
// defined` the instant any user clicked Start or Stop -- before the
// confirm dialog could even render. No test caught this because there is
// no JS-execution harness for this file (only `node --check`, a syntax-only
// check that cannot see a ReferenceError). This extracts and evaluates just
// the confirm-string-building expression (paren-balance aware, not a
// hand-duplicated copy of the logic) rather than running the whole module,
// since runLifecycle() itself depends on fetch/DOM globals not available
// here.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const source = fs.readFileSync(path.join(__dirname, "..", "lib/control-center/app.js"), "utf8");

function extractBalancedCall(src, marker) {
  const start = src.indexOf(marker);
  if (start === -1) throw new Error(`marker not found: ${JSON.stringify(marker)}`);
  const openParen = start + marker.length - 1;
  if (src[openParen] !== "(") throw new Error("marker must end just before the opening parenthesis");
  let depth = 0;
  for (let i = openParen; i < src.length; i++) {
    if (src[i] === "(") depth++;
    else if (src[i] === ")") {
      depth--;
      if (depth === 0) return src.slice(start, i + 1);
    }
  }
  throw new Error("unbalanced parentheses");
}

const setupStart = source.indexOf("const display = plan.observed?.current_display;");
if (setupStart === -1) throw new Error("confirm-dialog setup statements not found");
const confirmCall = extractBalancedCall(source, "window.confirm(");
const confirmStart = source.indexOf(confirmCall, setupStart);
if (confirmStart === -1) throw new Error("window.confirm( call not found after its setup statements");
const setupStatements = source.slice(setupStart, confirmStart).replace(/const\s+accepted\s*=\s*$/, "");
const confirmBlock = setupStatements + `return (${confirmCall});`;

const verbLine = source.split("\n").find((line) => line.includes("const LIFECYCLE_VERB ="));
if (!verbLine) throw new Error("LIFECYCLE_VERB declaration not found");

function buildConfirmText(action, plan, guest) {
  const fn = new Function("action", "plan", "guest", "window", `${verbLine}\n${confirmBlock}`);
  return fn(action, plan, guest, { confirm: (text) => text });
}

let failures = 0;
function check(label, fn) {
  try {
    const text = fn();
    if (typeof text !== "string" || !text) {
      console.log(`FAIL ${label}: did not produce a confirm string`);
      failures++;
    }
    return text;
  } catch (error) {
    console.log(`FAIL ${label}: threw ${error.message}`);
    failures++;
    return null;
  }
}

check("start with a target conflict", () => {
  const text = buildConfirmText("start", { observed: { target_conflict: true, current_display: 1 } }, "debian");
  if (text && !text.includes("Start")) { console.log("FAIL start wording: missing Start verb"); failures++; }
  return text;
});
check("stop with no conflict", () => buildConfirmText("stop", { observed: { target_conflict: false } }, "debian"));
check("restart (the new third action)", () => {
  const text = buildConfirmText("restart", { observed: {} }, "debian");
  if (text && !text.includes("Restart")) { console.log("FAIL restart wording: missing Restart verb"); failures++; }
  return text;
});

if (failures > 0) {
  console.log(`Control Center confirm-dialog check: FAIL (${failures} failures)`);
  process.exit(1);
}
console.log("Control Center confirm-dialog check: PASS — start/stop/restart all build a confirm string without throwing");
