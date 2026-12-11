const STATUSES = { todo: "To do", in_progress: "In progress", done: "Done" };

const form = document.getElementById("add-form");
const titleInput = document.getElementById("title");
const filter = document.getElementById("filter");
const message = document.getElementById("message");
const list = document.getElementById("tasks");

async function api(method, path, body) {
  const response = await fetch(path, {
    method,
    headers: { "Content-Type": "application/json" },
    body: body && JSON.stringify(body),
  });
  if (!response.ok) throw new Error(`Request failed (${response.status})`);
  return response.status === 204 ? null : response.json();
}

async function loadTasks() {
  const query = filter.value ? `?status=${filter.value}` : "";
  const tasks = await api("GET", `/tasks${query}`);
  list.replaceChildren(...tasks.map(taskRow));
  message.textContent = tasks.length ? "" : "No tasks to show.";
}

function taskRow(task) {
  const row = document.createElement("li");
  row.className = task.status;

  // textContent shows a title as plain text, so HTML typed into it can't run.
  const title = document.createElement("span");
  title.textContent = task.title;

  const status = document.createElement("select");
  status.setAttribute("aria-label", `Status of ${task.title}`);
  for (const [value, label] of Object.entries(STATUSES)) {
    status.add(new Option(label, value, false, value === task.status));
  }
  status.onchange = () =>
    run(() => api("PATCH", `/tasks/${task.id}`, { status: status.value }));

  const remove = document.createElement("button");
  remove.textContent = "Delete";
  remove.setAttribute("aria-label", `Delete ${task.title}`);
  remove.onclick = () => run(() => api("DELETE", `/tasks/${task.id}`));

  row.append(title, status, remove);
  return row;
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
filter.onchange = () => run();

run();
