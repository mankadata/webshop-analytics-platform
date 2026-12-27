// Build log navigation: phases are the main tabs, steps are the sub-tabs of a phase.
// To add a step: write content/NN-name.md and add one line to the phase it belongs to.
const PHASES = [
  { id: "overview", label: "Overview", steps: [
    { id: "overview", label: "Overview", file: "content/00-overview.md" },
  ] },
  { id: "plan", label: "Plan", steps: [
    { id: "requirements", n: 1, label: "Requirements", file: "content/01-requirements.md" },
  ] },
  { id: "foundation", label: "Foundation", steps: [
    { id: "setup", n: 2, label: "Setup", file: "content/02-setup.md" },
  ] },
  { id: "analyse", label: "Analyse", steps: [
    { id: "data-sources", n: 3, label: "Data sources", file: "content/03-data-sources.md" },
    { id: "profiling", n: 4, label: "Data profiling", file: "content/04-profiling.md" },
  ] },
  { id: "build", label: "Build", steps: [
    { id: "staging", n: 5, label: "Staging", file: "content/05-staging.md" },
    { id: "intermediate", n: 6, label: "Intermediate", file: "content/06-intermediate.md" },
    { id: "api", n: 7, label: "ECB API", file: "content/07-api-ingestion.md" },
    { id: "marts", n: 8, label: "Marts", file: "content/08-marts.md" },
  ] },
  { id: "quality", label: "Quality", steps: [
    { id: "tests", n: 9, label: "Tests", file: "content/09-tests.md" },
  ] },
  { id: "document", label: "Document & govern", steps: [
    { id: "documentation", n: 10, label: "Docs & governance", file: "content/10-documentation.md" },
  ] },
  { id: "automate", label: "Automate & scale", steps: [
    { id: "automate", label: "Planned", file: "content/11-automate.md" },
  ] },
];

// One flat list of all pages, in reading order (used for lookup and previous / next)
const PAGES = PHASES.flatMap((phase) => phase.steps.map((step) => ({ ...step, phase })));

const phaseList = document.getElementById("tabs");
const stepList = document.getElementById("steps");
const content = document.getElementById("content");
const pager = document.getElementById("pager");
const cache = new Map(); // Markdown already downloaded, by file name
let firstRender = true;

if (window.mermaid) {
  const dark = window.matchMedia("(prefers-color-scheme: dark)").matches;
  mermaid.initialize({ startOnLoad: false, theme: dark ? "dark" : "neutral" });
}

const stepLabel = (step) => (step.n ? `${step.n} ${step.label}` : step.label);

// Main tabs: one per phase, linking to the first page of the phase
for (const phase of PHASES) {
  const link = document.createElement("a");
  link.href = `#${phase.steps[0].id}`;
  link.id = `tab-${phase.id}`;
  link.textContent = phase.label;
  link.setAttribute("role", "tab");
  phaseList.appendChild(link);
}

async function loadMarkdown(file) {
  if (!cache.has(file)) {
    const response = await fetch(file, { cache: "no-cache" });
    if (!response.ok) throw new Error(`${response.status} ${response.statusText}`);
    cache.set(file, await response.text());
  }
  return cache.get(file);
}

async function show(hash) {
  // A hash can name a page (#marts) or a phase (#build = its first page)
  let index = PAGES.findIndex((p) => p.id === hash);
  if (index < 0) index = Math.max(0, PAGES.findIndex((p) => p.phase.id === hash));
  const page = PAGES[index];

  // Highlight the active phase
  for (const link of phaseList.children) {
    const active = link.id === `tab-${page.phase.id}`;
    link.classList.toggle("active", active);
    link.setAttribute("aria-selected", String(active));
  }

  // Sub-tabs: the steps of the active phase (hidden for single-page phases without a number)
  const steps = page.phase.steps;
  stepList.hidden = steps.length === 1 && !steps[0].n;
  stepList.innerHTML = steps
    .map((s) => `<a href="#${s.id}" class="${s.id === page.id ? "active" : ""}">${stepLabel(s)}</a>`)
    .join("");

  // Render the Markdown of the page
  try {
    content.innerHTML = marked.parse(await loadMarkdown(page.file));
  } catch (error) {
    content.innerHTML = `<p class="error">Could not load <code>${page.file}</code> (${error.message}).
      When previewing locally, serve the folder: <code>python -m http.server 8000 --directory site</code></p>`;
  }

  // ```mermaid code blocks become diagrams
  const diagrams = content.querySelectorAll("pre > code.language-mermaid");
  for (const code of diagrams) {
    const box = document.createElement("div");
    box.className = "mermaid";
    box.textContent = code.textContent;
    code.parentElement.replaceWith(box);
  }
  if (diagrams.length && window.mermaid) await mermaid.run({ nodes: content.querySelectorAll(".mermaid") });

  // Wide tables scroll sideways on phones instead of breaking the layout
  for (const table of content.querySelectorAll("table")) {
    const wrapper = document.createElement("div");
    wrapper.className = "table-scroll";
    table.replaceWith(wrapper);
    wrapper.appendChild(table);
  }

  // Previous / next page at the bottom, across phases
  const prev = PAGES[index - 1];
  const next = PAGES[index + 1];
  pager.innerHTML =
    (prev ? `<a class="prev" href="#${prev.id}">← ${stepLabel(prev)}</a>` : "<span></span>") +
    (next ? `<a class="next" href="#${next.id}">${stepLabel(next)} →</a>` : "");

  document.title = `${page.label} | WebShop Pro Analytics`;
  if (!firstRender) {
    window.scrollTo({ top: 0 });
    content.focus({ preventScroll: true });
  }
  firstRender = false;
}

window.addEventListener("hashchange", () => show(location.hash.slice(1)));
show(location.hash.slice(1));