(() => {
  // The operation list, its forms and its results all come from the server,
  // which builds them from lib/manager_actions.py. Nothing here knows what an
  // individual operation does.
  const control = window.ternuxControl;
  const byId = (id) => document.querySelector(`#${id}`);
  const notice = byId("operation-notice");
  const list = byId("operation-list");
  const filter = byId("operation-filter");
  const dialog = byId("operation-dialog");
  const fields = byId("operation-fields");
  const warning = byId("operation-warning");
  const output = byId("operation-result");
  const runButton = byId("operation-run");
  const stopButton = byId("operation-stop");
  let actions = [];
  let current = null;
  let choices = {};
  // Changes whenever the dialog moves on, so a late reply cannot write into it.
  let session = 0;
  // Operation ID to run ID. A run goes on when its dialog or the page closes;
  // opening the operation again shows it.
  const running = new Map();

  function node(tag, className, text) {
    const element = document.createElement(tag);
    if (className) element.className = className;
    if (text) element.textContent = text;
    return element;
  }

  async function read(path) {
    const response = await fetch(path, {
      headers: { Authorization: `Bearer ${control.token}` },
      cache: "no-store",
      credentials: "omit",
      redirect: "error",
    });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(payload.message || payload.error || `Request failed (${response.status}).`);
    return payload;
  }

  function show(text, state) {
    notice.textContent = text;
    notice.className = `notice ${state || ""}`.trim();
    notice.hidden = !text;
  }

  function draw() {
    const words = filter.value.trim().toLowerCase();
    const shown = actions.filter((item) => `${item.group} ${item.label} ${item.id} ${item.command}`.toLowerCase().includes(words));
    const groups = new Map();
    shown.forEach((item) => groups.set(item.group, [...(groups.get(item.group) || []), item]));
    list.replaceChildren(...[...groups].map(([name, items]) => {
      const group = node("details", "panel operation-group");
      group.open = Boolean(words);
      const title = node("summary", "", name);
      title.append(node("span", "operation-count", String(items.length)));
      group.append(title, ...items.map((item) => {
        const button = node("button", `operation-row risk-${item.risk}`);
        button.type = "button";
        button.append(node("strong", "", item.label), node("code", "", item.command));
        button.addEventListener("click", () => open(item));
        return button;
      }));
      return group;
    }));
    if (!actions.length) show("The installed Ternux offers no operations to the browser. Run tx update, then open tx web again.");
    else show(shown.length ? "" : "No operation matches the filter.");
  }

  // A choice that depends on an earlier one: extra software on the distribution.
  function fits(item) {
    const family = current.params.map((param) => selected(param)?.family).find(Boolean);
    return !item.families || !family || item.families.includes(family);
  }

  function checkboxes(param) {
    const group = node("fieldset", "operation-field operation-many");
    group.append(node("legend", "", param.optional ? `${param.label} (optional)` : param.label));
    choices[param.name].forEach((item) => {
      const label = node("label", "", item.label);
      const input = node("input");
      input.type = "checkbox";
      input.name = param.name;
      input.value = item.value;
      label.prepend(input);
      group.append(label);
    });
    return group;
  }

  // Typed twice: a mistake in the startup password would lock every shell.
  function secretField(param) {
    const group = node("div");
    group.append(...["", "Repeat: "].map((prefix, index) => {
      const label = node("label", "operation-field", prefix + param.label);
      const input = node("input");
      input.type = "password";
      input.autocomplete = "new-password";
      input.placeholder = index ? "" : param.hint;
      input.name = param.name + (index ? "-repeat" : "");
      label.append(input);
      return label;
    }));
    return group;
  }

  function field(param) {
    if (param.source === "secret") return secretField(param);
    if (param.many) return checkboxes(param);
    const label = node("label", "operation-field", param.optional ? `${param.label} (optional)` : param.label);
    const options = choices[param.name];
    let input;
    if (options) {
      input = node("select");
      options.forEach((item) => {
        const option = node("option", "", item.label);
        option.value = item.value;
        input.append(option);
      });
      input.addEventListener("change", fillFromChoice);
    } else {
      input = node("input");
      input.type = "text";
      input.autocomplete = "off";
      input.placeholder = param.hint;
    }
    input.name = param.name;
    label.append(input);
    return label;
  }

  function selected(param) {
    const input = fields.querySelector(`[name="${param.name}"]`);
    return (choices[param.name] || []).find((item) => item.value === input?.value);
  }

  function fillFromChoice() {
    current.params.filter((param) => param.many).forEach((param) => {
      choices[param.name].forEach((item) => {
        const input = fields.querySelector(`[name="${param.name}"][value="${CSS.escape(item.value)}"]`);
        if (!input) return;
        input.parentElement.hidden = !fits(item);
        if (!fits(item)) input.checked = false;
      });
    });
    current.params.forEach((param) => {
      Object.entries(selected(param)?.fill || {}).forEach(([name, value]) => {
        const input = fields.querySelector(`[name="${name}"]`);
        if (input) input.value = value;
      });
    });
  }

  function values() {
    const result = {};
    current.params.forEach((param) => {
      if (param.source === "plan") return;
      if (param.many) {
        result[param.name] = [...fields.querySelectorAll(`[name="${param.name}"]:checked`)].map((input) => input.value).join(",");
        return;
      }
      if (param.source === "secret" && fields.querySelector(`[name="${param.name}"]`)?.value
        !== fields.querySelector(`[name="${param.name}-repeat"]`)?.value) {
        throw new Error(`The two entries for “${param.label}” are not the same.`);
      }
      result[param.name] = fields.querySelector(`[name="${param.name}"]`)?.value ?? "";
      const plan = selected(param)?.plan;
      if (plan) result.plan = plan;
    });
    return result;
  }

  async function open(item) {
    const mine = ++session;
    current = item;
    choices = {};
    byId("operation-title").textContent = item.label;
    byId("operation-text").textContent = item.description;
    fields.replaceChildren();
    output.hidden = true;
    stopButton.hidden = true;
    warning.hidden = item.risk === "read";
    warning.textContent = `${item.warning} Runs ${item.command}.`.trim();
    runButton.textContent = item.risk === "read" ? "Run" : item.risk === "danger" ? "Yes, do it" : "Confirm";
    runButton.disabled = true;
    if (!dialog.open) dialog.showModal();
    if (running.has(item.id)) {
      follow(item, running.get(item.id));
      return;
    }
    const inputs = item.params.filter((param) => param.source !== "plan");
    if (!inputs.length) {
      runButton.disabled = false;
      if (item.risk === "read") run();
      return;
    }
    if (inputs.some((param) => !["text", "secret"].includes(param.source))) {
      fields.textContent = "Reading the current choices…";
      try {
        choices = (await read(`/api/v1/action-choices?id=${encodeURIComponent(item.id)}`)).choices;
      } catch (error) {
        if (mine === session) fields.textContent = error.message;
        return;
      }
      if (mine !== session) return;
    }
    const empty = inputs.find((param) => !param.optional && choices[param.name] && !choices[param.name].length);
    if (empty) {
      fields.textContent = `Nothing to choose for “${empty.label}” right now.`;
      return;
    }
    fields.replaceChildren(...inputs.map(field));
    fillFromChoice();
    runButton.disabled = false;
    fields.querySelector("input,select")?.focus();
  }

  async function run() {
    const mine = session;
    const item = current;
    // A run picked up after a page reload has no form yet.
    if (!fields.children.length && item.params.some((param) => param.source !== "plan")) {
      open(item);
      return;
    }
    runButton.disabled = true;
    output.hidden = false;
    output.textContent = "Running…";
    let submitted;
    try {
      submitted = await control.mutation("/api/v1/actions", {
        id: item.id,
        params: values(),
        confirm: item.risk !== "read",
        idempotency_key: control.newIdempotencyKey(),
      });
    } catch (error) {
      if (mine !== session) return;
      output.textContent = error.message;
      runButton.disabled = false;
      return;
    }
    fields.querySelectorAll('[type="password"]').forEach((input) => { input.value = ""; });
    follow(item, submitted.run.id);
  }

  async function follow(item, runId) {
    const mine = session;
    running.set(item.id, runId);
    runButton.disabled = true;
    output.hidden = false;
    output.textContent = "Running…";
    stopButton.hidden = !item.stoppable;
    stopButton.disabled = false;
    try {
      let result = { state: "RUNNING" };
      while (result.state === "RUNNING") {
        result = (await read(`/api/v1/action-runs/${runId}`)).run;
        if (mine === session && result.state === "RUNNING") {
          const word = result.cancel_requested ? "Stopping" : "Running";
          stopButton.disabled = result.cancel_requested;
          output.textContent = result.phase ? `${word}: ${result.phase}…` : `${word}…`;
        }
        if (result.state === "RUNNING") await new Promise((resolve) => setTimeout(resolve, 1000));
      }
      running.delete(item.id);
      const outcome = { SUCCEEDED: "done", CANCELLED: "stopped" }[result.state] || "failed";
      const failed = outcome === "failed";
      if (item.risk !== "read") {
        show(`${item.label}: ${outcome}.`, outcome === "done" ? "success" : "error");
        control.reload();
      }
      if (mine !== session) return;
      output.textContent = `${failed ? "Failed\n\n" : ""}${result.lines.join("\n") || "Done."}`;
    } catch (error) {
      running.delete(item.id);
      if (mine === session) output.textContent = error.message;
    }
    if (mine === session) {
      stopButton.hidden = true;
      runButton.disabled = false;
      runButton.textContent = "Run again";
    }
  }

  async function stop() {
    const runId = running.get(current?.id);
    stopButton.disabled = true;
    try {
      if (runId) await control.mutation(`/api/v1/action-runs/${runId}`, null, "DELETE");
    } catch (error) {
      show(error.message, "error");
      stopButton.disabled = false;
    }
  }

  runButton.addEventListener("click", run);
  stopButton.addEventListener("click", stop);
  byId("operation-close").addEventListener("click", () => dialog.close());
  dialog.addEventListener("close", () => { session += 1; });
  filter.addEventListener("input", draw);
  read("/api/v1/actions").then((payload) => {
    actions = payload.actions;
    payload.running.forEach((item) => running.set(item.action, item.id));
    draw();
  }).catch((error) => show(error.message, "error"));
})();
