// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Parse once per edit. A leaf asks the dialog to match one literal term.
function compile(text) {
  const source = text.trim().toLowerCase().replace(/（/g, "(").replace(/）/g, ")")
    .replace(/＆/g, "&").replace(/｜/g, "|");
  if (!source) return () => true;
  const tokens = source.match(/[&|()]|[^&|()]+/g).map(s => s.trim()).filter(Boolean);
  let pos = 0;

  function atom() {
    const token = tokens[pos++];
    if (token === "(") {
      const group = union();
      return tokens[pos++] === ")" ? group : null;
    }
    if (!token || token === ")" || token === "|" || token === "&") return null;
    return match => match(token);
  }

  function intersection() {
    const terms = [atom()];
    while (tokens[pos] === "&") {
      ++pos;
      terms.push(atom());
    }
    if (terms.includes(null)) return null;
    return match => terms.every(term => term(match));
  }

  function union() {
    const groups = [intersection()];
    while (tokens[pos] === "|") {
      ++pos;
      groups.push(intersection());
    }
    if (groups.includes(null)) return null;
    return match => groups.some(group => group(match));
  }

  const result = union();
  return pos === tokens.length ? result : null;
}

function matchesGeneral(entry, term) {
  const field = term.match(/^(武将名?|姓名|势力|分包|阴阳鱼数?|鱼)\s*[:：=]\s*(.*)$/);
  const value = field ? field[2] : term;
  if (!value) return false;
  const fish = value.match(/^(\d+)\s*(?:阴阳鱼|鱼)?$/);
  if (field) {
    if (field[1] === "势力") return entry.factions.includes(value);
    if (field[1] === "分包") return entry.pack.includes(value);
    if (field[1].includes("鱼")) return !!fish && entry.fish === Number(fish[1]);
    return entry.name.includes(value);
  }
  if (fish) return entry.fish === Number(fish[1]);
  if (/^(汉|魏|蜀|吴|群|晋|野|野心家)$/.test(value)) return entry.factions.includes(value);
  return entry.name.includes(value) || entry.id.includes(value) ||
    entry.factions.includes(value) || entry.pack.includes(value);
}
