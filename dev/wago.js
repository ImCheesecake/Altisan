// Reads Forever's client tables from wago.tools for the scripts that write data files from them.

// Text columns hold commas, quotes and line breaks, so tables are read as real CSV.
function parseCsv(text) {
  const rows = [];
  let row = [], field = '', quoted = false;
  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    if (quoted) {
      if (ch === '"' && text[i + 1] === '"') { field += '"'; i++; }
      else if (ch === '"') quoted = false;
      else field += ch;
    } else if (ch === '"') quoted = true;
    else if (ch === ',') { row.push(field); field = ''; }
    else if (ch === '\n' || ch === '\r') {
      if (ch === '\r' && text[i + 1] === '\n') i++;
      row.push(field); rows.push(row); row = []; field = '';
    } else field += ch;
  }
  if (field !== '' || row.length) { row.push(field); rows.push(row); }
  return rows;
}

function buildArg(script, before = []) {
  const build = process.argv[2 + before.length];
  if (!/^1\.60\.1\.\d+$/.test(build || '')) {
    console.log(`Usage: node ${[script, ...before].join(' ')} <Forever build, 1.60.1.N>`);
    process.exit(1);
  }
  return build;
}

async function table(name, build, columns) {
  const response = await fetch(`https://wago.tools/db2/${name}/csv?build=${build}`);
  if (!response.ok) throw new Error(`wago.tools ${name}: HTTP ${response.status}`);
  const rows = parseCsv(await response.text());
  const at = columns.map((c) => rows[0].indexOf(c));
  at.forEach((i, n) => { if (i < 0) throw new Error(`${name} has no ${columns[n]} column`); });
  return rows.slice(1).filter((r) => r.length >= rows[0].length)
    .map((r) => Object.fromEntries(columns.map((c, n) => [c, r[at[n]]])));
}

module.exports = { buildArg, table };
