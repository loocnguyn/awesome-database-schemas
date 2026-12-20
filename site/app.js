for (const button of document.querySelectorAll("[data-copy]")) {
  const code = button.closest(".query").querySelector("code");
  button.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.textContent = "Copied";
    } catch {
      // The browser refused: select the code, so Ctrl+C is all that is left to do.
      getSelection().selectAllChildren(code);
      button.textContent = "Press Ctrl+C";
    }
    setTimeout(() => (button.textContent = "Copy"), 2500);
  });
}

// Pointing at a table shows only the lines that touch it.
for (const svg of document.querySelectorAll(".canvas svg")) {
  const pick = (name) => {
    svg.classList.toggle("picked", Boolean(name));
    for (const line of svg.querySelectorAll(".line")) line.classList.toggle("on", line.dataset.ends.split(" ").includes(name));
  };
  for (const table of svg.querySelectorAll("[data-table]")) {
    for (const event of ["mouseenter", "focus"]) table.addEventListener(event, () => pick(table.dataset.table));
    for (const event of ["mouseleave", "blur"]) table.addEventListener(event, () => pick(null));
  }
}

const find = document.querySelector("#find");
if (find) {
  find.closest(".search").hidden = false;
  const cards = [...document.querySelectorAll(".card")];
  const update = () => {
    const word = find.value.trim().toLowerCase().replaceAll(" ", "_");
    let shown = 0;
    for (const card of cards) {
      const tables = word ? card.dataset.tables.split(" ").filter((name) => name.includes(word)) : [];
      const text = [...card.querySelectorAll("h2, p:not(.hits)")].map((el) => el.textContent).join(" ").toLowerCase().replaceAll(" ", "_");
      card.hidden = Boolean(word) && !tables.length && !text.includes(word);
      card.querySelector(".hits").textContent = tables.length ? `Tables: ${tables.join(", ")}` : "";
      if (!card.hidden) shown++;
    }
    document.querySelector("#found").textContent = word ? (shown ? `${shown} of ${cards.length} schemas` : "No schema has that. Try a shorter word.") : "";
  };
  find.addEventListener("input", update);
  update();
}
