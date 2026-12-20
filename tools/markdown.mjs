// The small part of Markdown that the guides use: paragraphs, lists, tables, code, headings, bold, italics and links.
const ENTITIES = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" };
export const escape = (text) => text.replaceAll(/[&<>"]/g, (character) => ENTITIES[character]);

export function inline(text, link) {
  return text
    .split(/(`[^`]+`)/)
    .map((part) =>
      part.startsWith("`") && part.length > 1
        ? `<code>${escape(part.slice(1, -1))}</code>`
        : escape(part)
            .replaceAll(/\[([^\]]+)\]\(([^)]+)\)/g, (_, label, href) => `<a href="${link(href)}">${label}</a>`)
            .replaceAll(/\*\*(.+?)\*\*/g, "<strong>$1</strong>")
            .replaceAll(/\*(.+?)\*/g, "<em>$1</em>"),
    )
    .join("")
    // A link around code, such as [`name`](url), is split above, so put it back together here.
    .replaceAll(/\[(<code>.*?<\/code>)\]\(([^)]+)\)/g, (_, label, href) => `<a href="${link(href)}">${label}</a>`);
}

export function blocks(markdown, link) {
  const code = [];
  const text = markdown.replaceAll(/^```.*\n([\s\S]*?)^```$/gm, (_, body) => `\u0000${code.push(body) - 1}`);
  return text
    .split(/\n\s*\n/)
    .filter((block) => block.trim())
    .map((block) => {
      const lines = block.trim().split("\n");
      if (block.trim().startsWith("\u0000")) return `<pre><code>${escape(code[Number(block.trim().slice(1))])}</code></pre>`;
      if (lines[0].startsWith("### ")) return `<h3>${inline(lines[0].slice(4), link)}</h3>`;
      if (lines[0].startsWith("|")) return table(lines, link);
      if (/^- /.test(lines[0])) return `<ul>${items(block, /^- /m, link)}</ul>`;
      if (/^\d+\. /.test(lines[0])) return `<ol>${items(block, /^\d+\. /m, link)}</ol>`;
      return `<p>${inline(lines.join(" "), link)}</p>`;
    })
    .join("\n");
}

const items = (block, marker, link) =>
  block.trim().split(marker).slice(1).map((item) => `<li>${inline(item.trim().replaceAll(/\s*\n\s*/g, " "), link)}</li>`).join("");

function table(lines, link) {
  const cells = (line) => line.replace(/^\||\|$/g, "").split("|").map((cell) => cell.trim());
  const head = cells(lines[0]);
  const rows = lines.slice(2).map(cells);
  return `<table><thead><tr>${head.map((h) => `<th scope="col">${inline(h, link)}</th>`).join("")}</tr></thead><tbody>${rows
    .map((row) => `<tr>${row.map((cell, i) => `<td data-label="${escape(head[i])}">${inline(cell, link)}</td>`).join("")}</tr>`)
    .join("")}</tbody></table>`;
}
