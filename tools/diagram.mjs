// Draws a Mermaid erDiagram as SVG: tables in columns from parent to child, with lines that go around other tables.
import { escape } from "./markdown.mjs";

export function parse(mermaid) {
  const tables = new Map();
  const relations = [];
  const table = (name) => tables.get(name) ?? tables.set(name, []).get(name);
  let open = null;
  for (const line of mermaid.split("\n").map((l) => l.trim()).filter(Boolean)) {
    const relation = line.match(/^(\w+) ([|}o]{2})--([|{o]{2}) (\w+) : "?(.+?)"?$/);
    const start = line.match(/^(\w+) \{$/);
    if (line === "erDiagram") continue;
    else if (relation) {
      const [, from, left, right, to, label] = relation;
      table(from);
      table(to);
      relations.push({ from, to, label, fromMany: left.includes("}"), toMany: right.includes("{") });
    } else if (start) open = table(start[1]);
    else if (line === "}") open = null;
    else if (open) {
      const [type, name, ...keys] = line.split(/\s+/);
      open.push({ type, name, key: keys.join(" ").replaceAll(",", "") });
    } else throw new Error(`diagram: cannot read "${line}"`);
  }
  return { tables, relations };
}

const average = (list) => list.reduce((sum, n) => sum + n, 0) / list.length;

function layout(tables, relations, size) {
  // 1. Give every table a column. A line that would close a circle is turned around.
  const links = relations.filter((r) => r.from !== r.to);
  const out = new Map([...tables.keys()].map((name) => [name, []]));
  for (const r of links) out.get(r.from).push(r);
  const state = new Map();
  const visit = (name) => {
    state.set(name, 1);
    for (const r of out.get(name)) {
      if (state.get(r.to) === 1) r.turned = true;
      else if (!state.has(r.to)) visit(r.to);
    }
    state.set(name, 2);
  };
  for (const name of tables.keys()) if (!state.has(name)) visit(name);
  for (const r of links) [r.a, r.b] = r.turned ? [r.to, r.from] : [r.from, r.to];
  const rank = new Map([...tables.keys()].map((name) => [name, 0]));
  for (let i = 0; i < tables.size; i++) for (const r of links) rank.set(r.b, Math.max(rank.get(r.b), rank.get(r.a) + 1));
  for (const name of tables.keys()) {
    const next = links.filter((r) => r.a === name).map((r) => rank.get(r.b));
    if (next.length && !links.some((r) => r.b === name)) rank.set(name, Math.min(...next) - 1);
  }

  // 2. A line that passes a column gets an empty slot in it, so it does not cross a table.
  const columns = [];
  const add = (node) => ((columns[node.rank] ??= []).push(node), node);
  const nodes = new Map([...tables.keys()].map((name) => [name, add({ name, rank: rank.get(name), h: size(name), near: [] })]));
  for (const r of links) {
    r.path = [nodes.get(r.a)];
    for (let i = rank.get(r.a) + 1; i < rank.get(r.b); i++) r.path.push(add({ rank: i, h: 14, near: [] }));
    r.path.push(nodes.get(r.b));
    for (let i = 1; i < r.path.length; i++) {
      r.path[i].near.push(r.path[i - 1]);
      r.path[i - 1].near.push(r.path[i]);
    }
  }

  // 3. Put tables next to the tables they are linked to, and keep the order with the fewest crossings.
  const crossings = () => {
    const at = new Map(columns.flatMap((column) => column.map((node, i) => [node, i])));
    let total = 0;
    columns.slice(1).forEach((column, c) => {
      const pairs = column.flatMap((node) => node.near.filter((n) => n.rank === c).map((n) => [at.get(n), at.get(node)]));
      for (const [i, p] of pairs.entries()) for (const q of pairs.slice(i + 1)) if ((p[0] - q[0]) * (p[1] - q[1]) < 0) total++;
    });
    return total;
  };
  let best = { count: Infinity };
  for (let round = 0; round < 24; round++) {
    const forward = round % 2 === 0;
    for (const c of forward ? columns.keys() : [...columns.keys()].reverse()) {
      const other = columns[forward ? c - 1 : c + 1];
      if (!other) continue;
      const weight = new Map(columns[c].map((node, i) => {
        const near = node.near.filter((n) => other.includes(n)).map((n) => other.indexOf(n));
        return [node, near.length ? average(near) : i];
      }));
      columns[c].sort((p, q) => weight.get(p) - weight.get(q));
    }
    const count = crossings();
    if (count < best.count) best = { count, order: columns.map((column) => [...column]) };
  }
  best.order.forEach((column, c) => (columns[c] = column));

  // 4. Move every table as close to its neighbours as the order and the gaps allow.
  const gap = 26;
  const place = (column, wanted) => {
    const groups = [];
    let offset = 0;
    column.forEach((node, i) => {
      node.offset = offset;
      offset += node.h + gap;
      groups.push({ nodes: [node], want: [wanted[i] - node.h / 2 - node.offset] });
      while (groups.length > 1 && average(groups.at(-2).want) > average(groups.at(-1).want)) {
        const last = groups.pop();
        groups.at(-1).nodes.push(...last.nodes);
        groups.at(-1).want.push(...last.want);
      }
    });
    for (const group of groups) for (const node of group.nodes) node.y = average(group.want) + node.offset;
  };
  const middle = (node) => node.y + node.h / 2;
  for (const column of columns) place(column, column.map(() => 0));
  for (let round = 0; round < 30; round++) {
    for (const column of round % 2 ? [...columns].reverse() : columns) {
      place(column, column.map((node) => (node.near.length ? average(node.near.map(middle)) : middle(node))));
    }
  }
  const top = Math.min(...columns.flat().map((node) => node.y));
  for (const node of columns.flat()) node.y -= top;
  return { columns, nodes, links, height: Math.max(...columns.flat().map((node) => node.y + node.h)) };
}

export function diagram({ tables, relations }, { label, small = false }) {
  const longest = Math.max(...[...tables.values()].flat().map((c) => c.name.length * 7.2 + (c.key || c.type).length * 6.4 + 42));
  const [width, head, row, space] = small ? [150, 34, 0, 70] : [Math.ceil(Math.max(190, longest)), 34, 21, 70];
  const size = (name) => head + (small ? 0 : tables.get(name).length * row + (tables.get(name).length ? 10 : 0));
  const { columns, nodes, links, height } = layout(tables, relations.map((r) => ({ ...r })), size);
  const x = (node) => node.rank * (width + space);
  const right = (node) => x(node) + width;

  // Lines that share a side of a table get their own point on it, in the order of where they go.
  const ports = new Map();
  for (const [name, node] of nodes) {
    for (const side of ["out", "in"]) {
      const list = links.filter((l) => (side === "out" ? l.a : l.b) === name);
      const far = (l) => { const n = side === "out" ? l.path[1] : l.path.at(-2); return n.y + n.h / 2; };
      list.sort((p, q) => far(p) - far(q));
      list.forEach((l, i) => ports.set(`${side}${links.indexOf(l)}`, node.y + (node.h * (i + 1)) / (list.length + 1)));
    }
  }
  // One: a short bar. Many: three toes.
  const end = (px, py, many, dir) =>
    many ? `M${px} ${py - 6}L${px + 11 * dir} ${py}L${px} ${py + 6}` : `M${px + 7 * dir} ${py - 5}v10`;
  const lines = links.map((l, i) => {
    const points = [[right(l.path[0]), ports.get(`out${i}`)]];
    for (const node of l.path.slice(1, -1)) points.push([x(node), node.y + 7], [right(node), node.y + 7]);
    points.push([x(l.path.at(-1)), ports.get(`in${i}`)]);
    let d = `M${points[0][0]} ${points[0][1].toFixed(1)}`;
    for (let p = 1; p < points.length; p++) {
      const [[x1, y1], [x2, y2]] = [points[p - 1], points[p]];
      d += p % 2 ? `C${(x1 + x2) / 2} ${y1.toFixed(1)} ${(x1 + x2) / 2} ${y2.toFixed(1)} ${x2} ${y2.toFixed(1)}` : `L${x2} ${y2.toFixed(1)}`;
    }
    const [aMany, bMany] = l.turned ? [l.toMany, l.fromMany] : [l.fromMany, l.toMany];
    const ends = small ? "" : end(points[0][0], points[0][1], aMany, 1) + end(points.at(-1)[0], points.at(-1)[1], bMany, -1);
    return `<path class="line" data-ends="${l.from} ${l.to}" d="${d}${ends}">${small ? "" : `<title>${escape(`${l.from} ${l.label} ${l.to}`)}</title>`}</path>`;
  });
  for (const r of small ? [] : relations.filter((r) => r.from === r.to)) {
    const node = nodes.get(r.from);
    const y = node.y + 8;
    lines.push(`<path class="line" data-ends="${r.from}" d="M${right(node)} ${y}h22v18h-22${end(right(node), y, r.fromMany, 1)}${end(right(node), y + 18, r.toMany, 1)}"><title>${escape(`${r.from} ${r.label} ${r.to}`)}</title></path>`);
  }
  const boxes = [...nodes].map(([name, node]) => {
    const rows = small ? "" : tables.get(name).map((column, i) => {
      const y = (node.y + head + 5 + i * row + 15).toFixed(1);
      return `<text x="${x(node) + 12}" y="${y}">${escape(column.name)}</text><text class="type" x="${right(node) - 12}" y="${y}">${escape(column.key || column.type)}</text>`;
    }).join("");
    const box = `<rect x="${x(node)}" y="${node.y.toFixed(1)}" width="${width}" height="${node.h}" rx="6"/><text class="name" x="${x(node) + 12}" y="${(node.y + 22).toFixed(1)}">${escape(name)}</text>${rows}`;
    return small ? `<g class="table">${box}</g>` : `<a class="table" href="#table-${name}" data-table="${name}">${box}</a>`;
  });
  const total = columns.length * (width + space) - space;
  return `<svg class="diagram" viewBox="-2 -2 ${total + 28} ${Math.ceil(height) + 4}"${small ? ' aria-hidden="true"' : ` style="width:${total + 28}px;min-width:${Math.round(total * 0.8)}px" role="group" aria-label="${escape(label)}"`}>${lines.join("")}${boxes.join("")}</svg>`;
}
