// Builds flutter/assets/data/madani-pages.json: the page (1–604) and juz of every ayah in the 604-page Madani
// Mushaf, from quran-meta 6.0.17 — the same pinned library the web app loads. Run in CI after
// `npm install quran-meta@6.0.17`. Metadata only, never Quran text.
import { writeFileSync } from "node:fs";
const qm = await import("quran-meta");
const COUNTS=[7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6];
// try the shapes the library has been published in (see layoutCandidates in app.js)
const cands = [];
const roots = [qm, qm.default].filter(Boolean);
for (const r of roots) {
  if (typeof r.getListsOfRiwaya === "function") { try { const l = r.getListsOfRiwaya("Hafs"); cands.push((s,a,id)=>({ m: r.getAyahMeta?.(id, l), p: r.findPage?.(s,a,l) })); } catch {} }
  for (const k of Object.keys(r)) if (/^create(Hafs)?$/i.test(k) && typeof r[k] === "function") { try { const i = k === "create" ? r[k]("Hafs") : r[k](); cands.push((s,a,id)=>({ m: i.getAyahMeta?.(id), p: i.findPage?.(s,a) })); } catch {} }
  if (r.quran) cands.push((s,a,id)=>({ m: r.quran.getAyahMeta?.(id), p: r.quran.findPage?.(s,a) }));
  cands.push((s,a,id)=>({ m: r.getAyahMeta?.(id), p: r.findPage?.(s,a) }));
}
const pageOf = (c,s,a,id) => { try { const { m, p } = c(s,a,id); if (m && m.surah===s && m.ayah===a && m.page) return m.page; return p; } catch { return undefined; } };
const known = [[1,1,1,1],[2,1,8,2],[2,255,262,42],[114,1,6231,604]];
const c = cands.find(c => known.every(([s,a,id,p]) => pageOf(c,s,a,id) === p));
if (!c) throw new Error("no layout shape gave the known Madani pages");
const pages = [];
let id = 0;
for (let s=1;s<=114;s++) for (let a=1;a<=COUNTS[s-1];a++) { id++; const p = pageOf(c,s,a,id); if (!(p>=1&&p<=604)) throw new Error("no page for "+s+":"+a); pages.push(p); }
for (let i=1;i<pages.length;i++) if (pages[i] < pages[i-1]) throw new Error("pages out of order at "+i);
writeFileSync(process.argv[2], JSON.stringify({ source: "quran-meta@6.0.17 (Hafs, 604-page Madani Mushaf)", pages }));
console.log("ayat:", pages.length, "last page:", pages.at(-1));
