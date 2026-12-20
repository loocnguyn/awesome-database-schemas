// Builds the website in dist/ from README.md and schemas/. No dependencies. Fails when a schema is incomplete.
import { cpSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { diagram, parse } from "./diagram.mjs";
import { blocks, escape, inline } from "./markdown.mjs";

const REPO = "https://github.com/loocnguyn/awesome-database-schemas";
const RAW = "https://raw.githubusercontent.com/loocnguyn/awesome-database-schemas/main";
const BASE = "/awesome-database-schemas";
const SITE = `https://loocnguyn.github.io${BASE}`;
const root = new URL("../", import.meta.url);
const read = (path) => readFileSync(new URL(path, root), "utf8").replaceAll("\r\n", "\n");

function sections(markdown) {
  const [top, ...rest] = markdown.split(/^## /m);
  const body = new Map(rest.map((part) => [part.slice(0, part.indexOf("\n")), part.slice(part.indexOf("\n") + 1).trim()]));
  return { title: top.match(/^# (.+)/)[1], intro: top.replace(/^# .+/, "").trim(), body };
}
const need = (map, key, where) => {
  if (!map.has(key)) throw new Error(`${where}: section "${key}" is missing`);
  return map.get(key);
};
const link = (href) => {
  const schema = href.match(/^(?:\.\.\/|schemas\/)([\w-]+)\/(?:README\.md)?$/);
  if (schema) return `${BASE}/${schema[1]}/`;
  return /^(https?:|#)/.test(href) ? href : `${REPO}/blob/main/${href}`;
};

const readme = sections(read("README.md"));
const rows = [...need(readme.body, "Schemas", "README.md").matchAll(/^\| \[(.+?)\]\(schemas\/([\w-]+)\/\) \| (\d+) \| (.+?) \|$/gm)];
const folders = readdirSync(new URL("schemas/", root));
const missing = folders.filter((slug) => !rows.some((row) => row[2] === slug));
if (missing.length || rows.length !== folders.length) throw new Error(`README.md table and schemas/ differ: ${missing}`);

const schemas = rows.map(([, name, slug, count, line]) => {
  const where = `schemas/${slug}`;
  const guide = sections(read(`${where}/README.md`));
  const mermaid = need(guide.body, "Diagram", where).match(/```mermaid\n([\s\S]+?)```/);
  if (!mermaid) throw new Error(`${where}: the diagram is missing`);
  const sql = Object.fromEntries(["schema", "seed", "queries", "checks"].map((file) => [file, read(`${where}/${file}.sql`).trim()]));
  const tables = [...sql.schema.matchAll(/^CREATE TABLE (\w+)/gm)].map((m) => m[1]);
  const graph = parse(mermaid[1]);
  const unknown = [...graph.tables.keys()].filter((table) => !tables.includes(table));
  if (unknown.length) throw new Error(`${where}: the diagram has tables that schema.sql does not: ${unknown}`);
  if (tables.length !== Number(count)) throw new Error(`${where}: README.md says ${count} tables, schema.sql has ${tables.length}`);
  return { name, slug, line, tables, graph, sql, ...guide };
});

// Comments, text values and keywords get a color. Everything else stays plain.
const KEYWORDS = /^(?:ADD|AFTER|ALL|ALTER|ALWAYS|AND|AS|ASC|BEFORE|BEGIN|BETWEEN|BY|CASCADE|CASE|CHECK|COMMIT|CONFLICT|CONSTRAINT|CREATE|CROSS|DEFAULT|DEFERRABLE|DEFERRED|DELETE|DESC|DISTINCT|DO|EACH|ELSE|END|EXCLUDE|EXECUTE|EXISTS|EXTENSION|FILTER|FOR|FOREIGN|FROM|FULL|FUNCTION|GENERATED|GROUP|HAVING|IDENTITY|IF|ILIKE|IN|INDEX|INITIALLY|INNER|INSERT|INTO|IS|JOIN|KEY|LANGUAGE|LATERAL|LEFT|LIKE|LIMIT|LOCKED|NOT|NULL|NULLS|OF|OFFSET|ON|OR|ORDER|OVER|PARTITION|POLICY|PRIMARY|RAISE|RECURSIVE|REFERENCES|RESTRICT|RETURN|RETURNING|RETURNS|ROW|SECURITY|SELECT|SET|SKIP|STORED|TABLE|THEN|TRIGGER|UNION|UNIQUE|UPDATE|USING|VALUES|VIEW|WHEN|WHERE|WITH)$/;
const paint = (sql) =>
  sql.replaceAll(/(--.*)|('(?:[^']|'')*')|([A-Z]+\b)|([^-'A-Z]+|.)/g, (all, comment, text, word) => {
    if (comment) return `<i>${escape(comment)}</i>`;
    if (text) return `<s>${escape(text)}</s>`;
    return word && KEYWORDS.test(word) ? `<b>${word}</b>` : escape(all);
  });
const code = (sql) => `<pre tabindex="0"><code>${sql}</code></pre>`;
const copy = `<button type="button" class="copy" data-copy>Copy</button>`;

function page({ title, description, path, body }) {
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escape(title)}</title>
<meta name="description" content="${escape(description)}">
<link rel="canonical" href="${SITE}${path}">
<meta property="og:title" content="${escape(title)}">
<meta property="og:description" content="${escape(description)}">
<meta property="og:url" content="${SITE}${path}">
<link rel="icon" href="${BASE}/favicon.svg" type="image/svg+xml">
<link rel="stylesheet" href="${BASE}/style.css">
</head>
<body>
<header class="top"><div class="wrap">
<a class="brand" href="${BASE}/">Database Schemas</a>
<nav><a href="${BASE}/#choices-they-all-share">Shared choices</a><a href="${REPO}">GitHub</a></nav>
</div></header>
<main class="wrap">
${body}
</main>
<footer class="wrap">
<p>Free to use in any project, CC0. <a href="${REPO}/blob/main/CONTRIBUTING.md">Add a schema or fix one</a>.</p>
</footer>
<script src="${BASE}/app.js" defer></script>
</body>
</html>
`;
}

// Each query starts with a comment that says which screen needs it.
const queries = (sql) =>
  sql.split(/\n\s*\n(?=--)/).map((part) => {
    const lines = part.split("\n");
    const start = lines.findIndex((line) => !line.startsWith("--"));
    const title = lines.slice(0, start).map((line) => line.replace(/^--\s?/, "")).join(" ");
    return `<div class="query"><div class="bar"><p>${escape(title)}</p>${copy}</div>${code(paint(lines.slice(start).join("\n")))}</div>`;
  }).join("\n");

function schemaPage(schema, index) {
  const { name, slug, line, tables, graph, sql, body } = schema;
  const extra = [...body].filter(([title]) => title !== "Diagram");
  const ddl = paint(sql.schema).replaceAll(/<b>CREATE<\/b> <b>TABLE<\/b> (\w+)/g, (all, table) => `<span id="table-${table}">${all}</span>`);
  const file = (key, title, text) =>
    `<details><summary>${title}</summary><p>${text}</p><div class="query"><div class="bar"><p><a href="${REPO}/blob/main/schemas/${slug}/${key}.sql">${key}.sql</a></p>${copy}</div>${code(paint(sql[key]))}</div></details>`;
  const previous = schemas.at(index - 1);
  const next = schemas[(index + 1) % schemas.length];
  const load = `createdb ${slug.replaceAll("-", "_")}\ncurl -fsSL ${RAW}/schemas/${slug}/{schema,seed}.sql | psql -d ${slug.replaceAll("-", "_")} -v ON_ERROR_STOP=1`;
  return page({
    title: `${name}: PostgreSQL database schema`,
    description: `${line}. ${tables.length} tables with a diagram, sample data and queries.`,
    path: `/${slug}/`,
    body: `<p class="crumb"><a href="${BASE}/">All schemas</a></p>
<h1>${escape(name)}</h1>
<div class="lede">${blocks(schema.intro, link)}</div>
<section><div class="canvas" tabindex="0">${diagram(graph, { label: `Tables of ${name} and how they connect` })}</div>
<p class="note">Select a table to read its SQL. Three toes on a line mean many, a bar means one.</p></section>
${extra.map(([title, text]) => `<section class="prose"><h2>${escape(title)}</h2>${blocks(text, link)}</section>`).join("\n")}
<section id="sql"><h2>Tables</h2><div class="query"><div class="bar"><p><a href="${REPO}/blob/main/schemas/${slug}/schema.sql">schema.sql</a></p>${copy}</div>${code(ddl)}</div></section>
<section id="queries"><h2>Queries the app needs</h2>${queries(sql.queries)}</section>
<section><h2>Try it</h2>
<div class="query"><div class="bar"><p>Create the database and load the sample data</p>${copy}</div>${code(escape(load))}</div>
${file("seed", "Sample data", "A few rows, enough for every query above to return something.")}
${file("checks", "Data it must refuse", "Each of these tries to break a rule. The tests fail if the database accepts one.")}</section>
<nav class="pager"><a href="${BASE}/${previous.slug}/">Previous: ${escape(previous.name)}</a><a href="${BASE}/${next.slug}/">Next: ${escape(next.name)}</a></nav>`,
  });
}

const anchor = (title) => title.toLowerCase().replaceAll(/[^\w ]/g, "").replaceAll(" ", "-");
const home = page({
  title: "Database Schemas: tested PostgreSQL designs for common apps",
  description: `${schemas.length} PostgreSQL database designs with diagrams, sample data and queries: online shop, booking, hotel, chat, wallet, SaaS and more.`,
  path: "/",
  body: `<h1>Start from a database that already works</h1>
<div class="lede">${blocks(readme.intro.split(/\n\s*\n/)[0], link)}</div>
<div class="search" hidden><label for="find">Find an app or a table</label><input id="find" type="search" placeholder="orders, rooms, messages" autocomplete="off"><p id="found" role="status"></p></div>
<div class="grid">${schemas.map((s) => `<a class="card" href="${BASE}/${s.slug}/" data-tables="${s.tables.join(" ")}"><span class="thumb">${diagram(s.graph, { small: true })}</span><h2>${escape(s.name)}</h2><p>${inline(s.line, link)}</p><p class="hits"></p></a>`).join("")}</div>
${["Choices they all share"].map((title) => `<section class="prose" id="${anchor(title)}"><h2>${title}</h2>${blocks(need(readme.body, title, "README.md"), link)}</section>`).join("\n")}`,
});

// Every internal link must lead to a page, and every #anchor to an element.
const pages = new Map([["/", home], ...schemas.map((s, i) => [`/${s.slug}/`, schemaPage(s, i)])]);
for (const [from, html] of pages) {
  for (const [, href] of html.matchAll(/href="([^"]+)"/g)) {
    if (/^https?:/.test(href) || /\.(svg|css)$/.test(href)) continue;
    const [path, hash] = href.split("#");
    const target = pages.get(path ? path.replace(BASE, "") : from);
    if (!target || (hash && !target.includes(`id="${hash}"`))) throw new Error(`${from}: dead link ${href}`);
  }
}

const dist = new URL("dist/", root);
rmSync(dist, { recursive: true, force: true });
cpSync(new URL("site/", root), dist, { recursive: true });
for (const [path, html] of pages) {
  mkdirSync(new URL(`.${path}`, dist), { recursive: true });
  writeFileSync(new URL(`.${path}index.html`, dist), html);
}
console.log(`Built ${pages.size} pages.`);
