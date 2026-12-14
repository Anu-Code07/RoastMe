// Pre-renders bundled offline voices (Groq Orpheus "hannah") for AppRoasts.swift. Resumable: run again when the quota refills.
// Run from the project root: node tools/render_voices.mjs
import fs from "node:fs"; import crypto from "node:crypto";
const key = fs.readFileSync("Secrets.xcconfig", "utf8").match(/GROQ_API_KEY = (\S+)/)[1];
// Reads roasts straight from AppRoasts.swift so there is one source of truth.
const src = fs.readFileSync("RoastMe/AppRoasts.swift", "utf8"); const out = "RoastMe/Voices";
const bank = {}; let cur;
for (const line of src.split("\n")) { const k = line.match(/^ {8}"(\w+)": \[/); if (k) { cur = bank[k[1]] = []; continue }
  const s = line.match(/^ {12}(".*"),$/); if (s && cur) cur.push(JSON.parse(s[1])) }
const first = process.argv.slice(2);
const lists = [...first.map(k => bank[k]).filter(Boolean), ...Object.entries(bank).filter(([k]) => !first.includes(k)).map(([, v]) => v)]; const order = [];
for (let i = 0; i < Math.max(...lists.map(l => l.length)); i++) for (const l of lists) if (l[i]) order.push(l[i]);
if (process.env.ONLY) order.splice(0, order.length, ...order.filter(t => t.includes(process.env.ONLY))); // ONLY="text" renders just matching lines
function repair(buf) { // fill in Groq's 0xFFFFFFFF placeholder sizes
  buf.writeUInt32LE(buf.length - 8, 4); let o = 12;
  while (o + 8 <= buf.length) { const id = buf.toString("ascii", o, o + 4), size = buf.readUInt32LE(o + 4);
    if (id === "data") { buf.writeUInt32LE(buf.length - o - 8, o + 4); break } o += 8 + size + (size & 1) }
  return buf;
}
let made = 0, skipped = 0;
for (const text of order) {
  const name = crypto.createHash("sha256").update(text, "utf8").digest("hex").slice(0, 16);
  const file = `${out}/${name}.wav`; if (fs.existsSync(file)) { skipped++; continue }
  const r = await fetch("https://api.groq.com/openai/v1/audio/speech", { method: "POST",
    headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: JSON.stringify({ model: "canopylabs/orpheus-v1-english", voice: "hannah", input: text, response_format: "wav" }) });
  if (r.status === 429) {
    const wait = Number(r.headers.get("retry-after") || 30);
    if (wait > 900) { console.log(`daily cap hit after ${made} (retry in ${wait}s)`); break }
    process.stdout.write(`(wait ${wait}s)`); await new Promise(res => setTimeout(res, wait * 1000 + 500)); order.push(text); continue;
  }
  if (!r.ok) { console.log("FAIL", r.status, (await r.text()).slice(0, 200), text); continue }
  fs.writeFileSync(file, repair(Buffer.from(await r.arrayBuffer()))); made++;
  process.stdout.write(`.${made}`);
  await new Promise(res => setTimeout(res, 6000));
}
console.log(`\nrendered ${made}, already had ${skipped}, total files ${fs.readdirSync(out).length}/${order.length}`);
