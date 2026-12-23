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
  let actions = [];
  let current = null;
  let choices = {};
  // Changes whenever the dialog moves on, so a late reply cannot write into it.
  let session = 0;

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

  function field(param) {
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
    warning.hidden = item.risk === "read";
    warning.textContent = `${item.warning} Runs ${item.command}.`.trim();
    runButton.textContent = item.risk === "read" ? "Run" : item.risk === "danger" ? "Yes, do it" : "Confirm";
    runButton.disabled = true;
    if (!dialog.open) dialog.showModal();
    const inputs = item.params.filter((param) => param.source !== "plan");
    if (!inputs.length) {
      runButton.disabled = false;
      if (item.risk === "read") run();
      return;
    }
    if (inputs.some((param) => param.source !== "text")) {
      fields.textContent = "Reading the current choices…";
      try {
        choices = (await read(`/api/v1/action-choices?id=${encodeURIComponent(item.id)}`)).choices;
      } catch (error) {
        if (mine === session) fields.textContent = error.message;
        return;
      }
      if (mine !== session) return;
    }
    const empty = inputs.find((param) => choices[param.name] && !choices[param.name].length);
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
    runButton.disabled = true;
    output.hidden = false;
    output.textContent = "Running…";
    try {
      const submitted = await control.mutation("/api/v1/actions", {
        id: item.id,
        params: values(),
        confirm: item.risk !== "read",
        idempotency_key: control.newIdempotencyKey(),
      });
      let result = { state: "RUNNING" };
      while (result.state === "RUNNING") {
        result = (await read(`/api/v1/action-runs/${submitted.run.id}`)).run;
        if (mine === session && result.state === "RUNNING") output.textContent = result.phase ? `Running: ${result.phase}…` : "Running…";
        if (result.state === "RUNNING") await new Promise((resolve) => setTimeout(resolve, 1000));
      }
      const failed = result.state !== "SUCCEEDED";
      if (item.risk !== "read") {
        show(`${item.label}: ${failed ? "failed" : "done"}.`, failed ? "error" : "success");
        control.reload();
      }
      if (mine !== session) return;
      output.textContent = `${failed ? "Failed\n\n" : ""}${result.lines.join("\n") || "Done."}`;
    } catch (error) {
      if (mine === session) output.textContent = error.message;
    }
    if (mine === session) {
      runButton.disabled = false;
      runButton.textContent = "Run again";
    }
  }

  runButton.addEventListener("click", run);
  byId("operation-close").addEventListener("click", () => dialog.close());
  dialog.addEventListener("close", () => { session += 1; });
  filter.addEventListener("input", draw);
  read("/api/v1/actions").then((payload) => {
    actions = payload.actions;
    draw();
  }).catch((error) => show(error.message, "error"));
})();
