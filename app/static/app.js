const STATUSES = { todo: "To do", in_progress: "In progress", done: "Done" };

const form = document.getElementById("add-form");
const titleInput = document.getElementById("title");
const filters = document.getElementById("filters");
const summary = document.getElementById("summary");
const progressBar = document.getElementById("progress-bar");
const message = document.getElementById("message");
const list = document.getElementById("tasks");

let tasks = []; // every task, as the server last sent them
let shown = ""; // the status being shown, or "" for all

async function api(method, path, body) {
  const response = await fetch(path, {
    method,
    headers: { "Content-Type": "application/json" },
    body: body && JSON.stringify(body),
  });
  if (!response.ok) throw new Error(`Request failed (${response.status})`);
  return response.status === 204 ? null : response.json();
}

// Load every task, so the counts and progress bar cover all of them.
// Filtering happens here in the browser.
async function loadTasks() {
  tasks = await api("GET", "/tasks");
  render();
}

function render() {
  const count = (status) => tasks.filter((t) => t.status === status).length;
  const done = count("done");

  summary.textContent = `${tasks.length} ${tasks.length === 1 ? "task" : "tasks"} · ${done} done`;
  progressBar.style.width = tasks.length ? `${(done / tasks.length) * 100}%` : "0";

  for (const button of filters.querySelectorAll("button")) {
    const status = button.dataset.status;
    button.querySelector("span").textContent = status ? count(status) : tasks.length;
    button.setAttribute("aria-pressed", status === shown);
  }

  const visible = shown ? tasks.filter((t) => t.status === shown) : tasks;
  list.replaceChildren(...visible.map(taskRow));
  message.textContent = visible.length ? "" : "No tasks to show.";
}

function taskRow(task) {
  const row = document.createElement("li");
  row.className = task.status;

  // Ticking marks the task done; unticking puts it back to "To do".
  const check = document.createElement("input");
  check.type = "checkbox";
  check.checked = task.status === "done";
  check.setAttribute("aria-label", `Mark ${task.title} as done`);
  check.onchange = () =>
    run(() =>
      api("PATCH", `/tasks/${task.id}`, { status: check.checked ? "done" : "todo" })
    );

  // textContent shows a title as plain text, so HTML typed into it can't run.
  const title = document.createElement("span");
  title.className = "title";
  title.textContent = task.title;

  const added = document.createElement("span");
  added.className = "added";
  added.textContent = `Added ${timeAgo(task.created_at)}`;

  const text = document.createElement("span");
  text.className = "text";
  text.append(title, added);

  const status = document.createElement("select");
  status.setAttribute("aria-label", `Status of ${task.title}`);
  for (const [value, label] of Object.entries(STATUSES)) {
    status.add(new Option(label, value, false, value === task.status));
  }
  status.onchange = () =>
    run(() => api("PATCH", `/tasks/${task.id}`, { status: status.value }));

  const remove = document.createElement("button");
  remove.className = "delete";
  remove.textContent = "✕";
  remove.setAttribute("aria-label", `Delete ${task.title}`);
  remove.onclick = () => run(() => api("DELETE", `/tasks/${task.id}`));

  row.append(check, text, status, remove);
  return row;
}

// "just now", "10 minutes ago", "yesterday", "3 days ago"...
const relative = new Intl.RelativeTimeFormat("en", { numeric: "auto" });
const UNITS = [
  ["year", 365 * 24 * 3600],
  ["month", 30 * 24 * 3600],
  ["week", 7 * 24 * 3600],
  ["day", 24 * 3600],
  ["hour", 3600],
  ["minute", 60],
];

function timeAgo(isoTime) {
  // A time without a time zone is UTC, so mark it as such.
  const hasZone = /(Z|[+-]\d\d:?\d\d)$/.test(isoTime);
  const then = new Date(hasZone ? isoTime : `${isoTime}Z`);
  const seconds = (then - Date.now()) / 1000;
  for (const [unit, size] of UNITS) {
    if (Math.abs(seconds) >= size) return relative.format(Math.round(seconds / size), unit);
  }
  return "just now";
}

// Do something, then refresh the list. Show a message if it fails.
async function run(action) {
  try {
    if (action) await action();
    await loadTasks();
  } catch (error) {
    message.textContent = `Something went wrong: ${error.message}`;
  }
}

form.onsubmit = (event) => {
  event.preventDefault();
  run(async () => {
    await api("POST", "/tasks", { title: titleInput.value });
    form.reset();
  });
};

filters.onclick = (event) => {
  const button = event.target.closest("button");
  if (!button) return;
  shown = button.dataset.status;
  render();
};

run();
