// JARVIS — I FILE (11 dic 2026, MARK XV, pezzo 1; il signore: «leggere e creare PDF e ZIP», 13:16 «sì»). Legge i PDF, i documenti
// Word (.docx), i fogli Excel (.xlsx) e gli ZIP, e ne restituisce il testo.
// Nessun modello: gratis. Separata dal cervello, così le librerie dei PDF e dei fogli non pesano sull'avvio del cervello.
// POST, header x-jarvis-token (cervello, app) o x-chiave-interna (le prove dal database).
//   { leggi: "contratti/affitto.pdf" }           → un file dell'Archivio (bucket «archivio»)
//   { dati: "<base64>", nome: "prova.docx" }     → un file mandato direttamente (le prove; fino a 8 MB)
// Risposta: { nome, formato, caratteri, contenuto, pagine? fogli? file?, tagliato? } oppure { errore } (una frase da dire al signore).
// Limiti di Supabase: 2 s di processore e 256 MB per richiesta: si legge al massimo 60.000 caratteri (come i testi nel cervello)
// e per al massimo 1,2 s di lavoro; quello che resta fuori si dice in «tagliato».
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { decodeBase64 } from "jsr:@std/encoding@1/base64";
import { getDocumentProxy } from "npm:unpdf@1";
import { unzipSync } from "npm:fflate@0.8.2";

const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });
function uguali(a: string, b: string) {
  if (!a || a.length !== b.length) return false;
  let x = 0; for (let k = 0; k < a.length; k++) x |= a.charCodeAt(k) ^ b.charCodeAt(k);
  return x === 0;
}
const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

const MASSIMO = 60_000;            // caratteri restituiti al massimo
const LAVORO_MS = 1200;            // lavoro massimo per richiesta (il limite è 2 s di processore)
const MB = 1_048_576;

/// Quanto si è già letto: si ferma a 60.000 caratteri o a 1,2 s di lavoro.
class Misura {
  private inizio = performance.now();
  caratteri = 0;
  finito() { return this.caratteri >= MASSIMO || performance.now() - this.inizio > LAVORO_MS; }
  aggiungi(parti: string[], t: string) {
    const resto = MASSIMO - this.caratteri;
    if (resto <= 0 || !t) return;
    const pezzo = t.length > resto ? t.slice(0, resto) : t;
    parti.push(pezzo);
    this.caratteri += pezzo.length + 2;
  }
}

type Esito = Record<string, unknown>;
const pulisci = (t: string) => t.replace(/\u0000/g, "").replace(/\r\n?/g, "\n").replace(/[ \t]+\n/g, "\n").replace(/\n{3,}/g, "\n\n").trim();
const estensione = (nome: string) => (nome.match(/\.([a-z0-9]+)$/i)?.[1] ?? "").toLowerCase();
const TESTI = new Set(["txt", "md", "csv", "tsv", "json", "xml", "html", "htm", "rtf", "log", "ini", "yaml", "yml", "vcf", "ics", "srt"]);
const FOGLI = new Set(["xlsx", "xlsm"]);
const ALTRI_FOGLI = new Set(["xls", "ods", "numbers"]);

/// Un testo da byte: UTF-8 (o UTF-16 col suo segno), e se ha troppi caratteri rotti la codifica di Windows (i vecchi CSV di Excel).
function testoDa(b: Uint8Array) {
  if (b[0] === 0xff && b[1] === 0xfe) return new TextDecoder("utf-16le").decode(b.subarray(2));
  if (b[0] === 0xfe && b[1] === 0xff) return new TextDecoder("utf-16be").decode(b.subarray(2));
  let t = new TextDecoder("utf-8").decode(b);
  if ((t.match(/\uFFFD/g)?.length ?? 0) > t.length / 200) t = new TextDecoder("windows-1252").decode(b);
  return t.replace(/^\uFEFF/, "");
}

/// Che file è: prima dai byte (un PDF comincia con «%PDF», uno ZIP con «PK»), poi dal nome.
function formato(nome: string, d: Uint8Array): string {
  const est = estensione(nome);
  const inizio = new TextDecoder("latin1").decode(d.subarray(0, 1024));
  if (inizio.includes("%PDF-")) return "pdf";
  const zip = d[0] === 0x50 && d[1] === 0x4b;
  const ole = d[0] === 0xd0 && d[1] === 0xcf && d[2] === 0x11 && d[3] === 0xe0;   // i vecchi file di Office (.doc, .xls)
  if (FOGLI.has(est)) return "foglio";
  if (ALTRI_FOGLI.has(est)) return "foglio-altro";
  if (est === "docx" || est === "docm") return "word";
  if (est === "doc" || ole) return "word-vecchio";
  if (est === "pages" || est === "key" || est === "keynote") return "apple";
  if (zip) {
    try {
      let tipo = "zip";
      unzipSync(d, { filter: (f) => { if (f.name === "word/document.xml") tipo = "word"; else if (f.name === "xl/workbook.xml") tipo = "foglio"; return false; } });
      return tipo;
    } catch { return "zip"; }
  }
  if (TESTI.has(est)) return "testo";
  return "sconosciuto";
}

// ───────── PDF ─────────
async function leggiPdf(dati: Uint8Array, m: Misura): Promise<Esito> {
  let pdf: any;
  try { pdf = await getDocumentProxy(dati); }
  catch (e) {
    const motivo = `${(e as Error)?.name ?? ""} ${(e as Error)?.message ?? ""}`;
    if (/password/i.test(motivo)) return { errore: "il PDF è protetto da password" };
    return { errore: "il PDF non si apre: il file è rovinato o non è un vero PDF" };
  }
  const pagine: number = pdf.numPages;
  const parti: string[] = [];
  let lette = 0, conTesto = 0;
  try {
    for (let n = 1; n <= pagine && !m.finito(); n++) {
      const pagina = await pdf.getPage(n);
      const contenuto = await pagina.getTextContent();
      let t = "";
      for (const it of contenuto.items as any[]) {
        if (typeof it.str !== "string") continue;
        t += it.str;
        if (it.hasEOL) t += "\n";
      }
      pagina.cleanup();
      lette = n;
      t = pulisci(t);
      if (t) { conTesto++; m.aggiungi(parti, pagine > 1 ? `— pagina ${n} —\n${t}` : t); }
    }
  } finally { try { await (pdf.destroy?.() ?? pdf.loadingTask?.destroy?.()); } catch { /* il testo c'è già */ } }
  if (!conTesto) {
    return lette === pagine
      ? { errore: `il PDF è una scansione (${pagine === 1 ? "1 pagina" : `${pagine} pagine`} di sole immagini): non c'è testo da leggere` }
      : { errore: "il PDF è troppo pesante da leggere qui" };
  }
  const esito: Esito = { formato: "pdf", pagine, contenuto: parti.join("\n\n") };
  if (lette < pagine || m.caratteri >= MASSIMO) esito.tagliato = `letto fino a pagina ${lette} di ${pagine}`;
  if (conTesto < lette) esito.senza_testo = `${lette - conTesto} pagine sono immagini (scansioni o foto): quelle non si leggono`;
  return esito;
}

// ───────── Word (.docx) ─────────
const ENTITA: Record<string, string> = { lt: "<", gt: ">", amp: "&", quot: "\"", apos: "'" };
const entita = (s: string) => s.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (_, e: string) =>
  e[0] === "#" ? String.fromCodePoint(e[1] === "x" || e[1] === "X" ? parseInt(e.slice(2), 16) : parseInt(e.slice(1), 10)) : ENTITA[e] ?? `&${e};`);

/// Il testo di word/document.xml: i paragrafi a capo, le celle di una tabella separate da un tab e le righe a capo.
/// Le caselle di testo Word le scrive due volte (versione nuova e vecchia): la vecchia («Fallback») si salta.
/// Il testo cancellato con le revisioni (w:delText) e i codici dei campi (w:instrText) non si leggono.
function testoWord(xml: string) {
  xml = xml.replace(/<mc:Fallback>[\s\S]*?<\/mc:Fallback>/g, "");
  let out = "", celle = 0;
  const segni = /<w:t(?:\s[^>]*)?>([^<]*)<\/w:t>|<w:tab\/>|<w:br(?:\s[^>]*)?\/>|<w:cr\/>|<w:noBreakHyphen\/>|<w:tc(?=[\s>])[^>]*>|<\/w:tc>|<\/w:tr>|<\/w:p>/g;
  for (const s of xml.matchAll(segni)) {
    const x = s[0];
    if (s[1] !== undefined) out += entita(s[1]);
    else if (x === "<w:tab/>") out += "\t";
    else if (x.startsWith("<w:br") || x === "<w:cr/>") out += "\n";
    else if (x === "<w:noBreakHyphen/>") out += "-";
    else if (x.startsWith("<w:tc")) celle++;
    else if (x === "</w:tc>") { celle = Math.max(0, celle - 1); out = out.replace(/\s+$/, "") + "\t"; }
    else if (x === "</w:tr>") out = out.replace(/\t$/, "") + "\n";
    else if (x === "</w:p>") out += celle > 0 ? " " : "\n";
  }
  return pulisci(out);
}
function leggiWord(dati: Uint8Array, m: Misura): Esito {
  let voci: Record<string, Uint8Array>;
  try { voci = unzipSync(dati, { filter: (f) => f.name === "word/document.xml" && f.originalSize <= 40 * MB }); }
  catch { return { errore: "il documento Word non si apre: il file è rovinato o protetto da password" }; }
  const xml = voci["word/document.xml"];
  if (!xml) return { errore: "il documento Word non si apre: manca il testo (file rovinato o protetto da password)" };
  const testo = testoWord(new TextDecoder().decode(xml));
  if (!testo) return { errore: "il documento Word è vuoto (o contiene solo immagini)" };
  const parti: string[] = [];
  m.aggiungi(parti, testo);
  const esito: Esito = { formato: "word", contenuto: parti[0] };
  if (testo.length > MASSIMO) esito.tagliato = `letti ${MASSIMO.toLocaleString("it-IT")} caratteri di ${testo.length.toLocaleString("it-IT")}`;
  return esito;
}

// ───────── Fogli Excel (.xlsx) ─────────
// Letti qui, senza librerie: la libreria più nota (SheetJS) su npm è ferma a una versione con falle di sicurezza note, e quella
// corretta si scarica solo dal suo sito, che Supabase non raggiunge. Un .xlsx è uno ZIP di XML: i testi in comune, i fogli e i
// formati (per scrivere le date come date e le percentuali come percentuali).
const attributo = (tag: string, nome: string) => { const x = tag.match(new RegExp(`\\s${nome}="([^"]*)"`)); return x ? entita(x[1]) : undefined; };
const DATE_FISSE = new Set([14, 15, 16, 17, 18, 19, 20, 21, 22, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 45, 46, 47, 50, 51, 52, 53, 54, 55, 56, 57, 58]);
/// Il tipo di un formato di numero: «data», «ora», «percento» o «numero».
function tipoFormato(id: number, codice?: string): string {
  if (id === 9 || id === 10) return "percento";
  if (codice === undefined) return DATE_FISSE.has(id) ? (id >= 18 && id <= 21 || id >= 45 && id <= 47 ? "ora" : "data") : "numero";
  const c = codice.replace(/"[^"]*"/g, "").replace(/\\./g, "").replace(/\[(?!h\]|m\]|s\])[^\]]*\]/gi, "");
  if (c.includes("%")) return "percento";
  if (/general/i.test(c)) return "numero";
  if (/[dy]/i.test(c)) return "data";
  if (/[hs]/i.test(c) || /\[m\]/i.test(c)) return "ora";
  return "numero";
}
const due = (n: number) => String(n).padStart(2, "0");
/// Un numero di Excel scritto come lo vede il signore: le date come 11/12/2026, le ore come 14:30, le percentuali col %.
function valoreExcel(v: string, tipo: string, dal1904: boolean): string {
  const n = Number(v);
  if (!Number.isFinite(n)) return v;
  if (tipo === "percento") return `${Number((n * 100).toPrecision(12))}%`;
  if (tipo === "data" || tipo === "ora") {
    const giorni = Math.floor(n), frazione = n - giorni;
    const d = new Date(Date.UTC(dal1904 ? 1904 : 1899, dal1904 ? 0 : 11, dal1904 ? 1 : 30) + Math.round(n * 86400) * 1000);
    const data = `${due(d.getUTCDate())}/${due(d.getUTCMonth() + 1)}/${d.getUTCFullYear()}`;
    const ora = `${due(d.getUTCHours())}:${due(d.getUTCMinutes())}`;
    if (tipo === "ora" && giorni === 0) return ora;
    return frazione > 1e-9 ? `${data} ${ora}` : data;
  }
  return String(Number(n.toPrecision(12)));
}
const colonna = (rif: string) => { let c = 0; for (const ch of rif.toUpperCase()) { const k = ch.charCodeAt(0); if (k < 65 || k > 90) break; c = c * 26 + (k - 64); } return c - 1; };
const testiIn = (xml: string) => { let t = ""; for (const x of xml.replace(/<rPh\b[\s\S]*?<\/rPh>/g, "").matchAll(/<t(?:\s[^>]*)?>([^<]*)<\/t>/g)) t += entita(x[1]); return t; };

function leggiFoglio(dati: Uint8Array, m: Misura): Esito {
  if (dati.length > 25 * MB) return { errore: `il foglio pesa ${Math.round(dati.length / MB)} MB: qui si leggono fogli fino a 25 MB` };
  let voci: Record<string, Uint8Array>;
  try { voci = unzipSync(dati, { filter: (f) => f.name.startsWith("xl/") && f.name.endsWith(".xml") || f.name.endsWith(".rels") }); }
  catch { return { errore: "il foglio non si apre: il file è rovinato o protetto da password" }; }
  const dec = (n: string) => voci[n] ? new TextDecoder().decode(voci[n]) : "";
  const libro = dec("xl/workbook.xml");
  if (!libro) return { errore: "il foglio non si apre: il file è rovinato o protetto da password" };
  const dal1904 = /<workbookPr\b[^>]*date1904="(1|true)"/.test(libro);
  const indirizzi: Record<string, string> = {};
  for (const r of dec("xl/_rels/workbook.xml.rels").matchAll(/<Relationship\b[^>]*>/g)) {
    const id = attributo(r[0], "Id"), t = attributo(r[0], "Target");
    if (id && t) indirizzi[id] = t.startsWith("/") ? t.slice(1) : `xl/${t.replace(/^\.\//, "")}`;
  }
  const comuni: string[] = [];
  for (const si of dec("xl/sharedStrings.xml").matchAll(/<si>([\s\S]*?)<\/si>/g)) comuni.push(testiIn(si[1]));
  const stili = dec("xl/styles.xml"), formati: Record<number, string> = {};
  for (const f of stili.matchAll(/<numFmt\b[^>]*\/?>/g)) { const id = Number(attributo(f[0], "numFmtId")); const c = attributo(f[0], "formatCode"); if (c !== undefined) formati[id] = c; }
  const tipiStile: string[] = [];
  const xfs = stili.match(/<cellXfs\b[^>]*>([\s\S]*?)<\/cellXfs>/)?.[1] ?? "";
  for (const x of xfs.matchAll(/<xf\b[^>]*\/?>/g)) { const id = Number(attributo(x[0], "numFmtId") ?? 0); tipiStile.push(tipoFormato(id, formati[id])); }

  const fogli = [...libro.matchAll(/<sheet\b[^>]*\/?>/g)].map((s) => ({ nome: attributo(s[0], "name") ?? "Foglio", file: indirizzi[attributo(s[0], "r:id") ?? ""] ?? "", nascosto: /hidden/i.test(attributo(s[0], "state") ?? "") }));
  const parti: string[] = [], tagli: string[] = [];
  let letti = 0;
  for (const f of fogli) {
    if (m.finito()) break;
    letti++;
    const xml = dec(f.file);
    if (!xml) continue;
    const righe: string[] = [];
    let totale = 0;
    for (const r of xml.matchAll(/<row\b[^>]*>([\s\S]*?)<\/row>|<row\b[^>]*\/>/g)) {
      if (!r[1]) continue;
      const celle: string[] = [];
      let prossima = 0;
      for (const c of r[1].matchAll(/<c\b([^>]*?)(?:\/>|>([\s\S]*?)<\/c>)/g)) {
        const rif = attributo(c[1], "r"), col = rif ? colonna(rif) : prossima;
        prossima = col + 1;
        const dentro = c[2] ?? "", t = attributo(c[1], "t") ?? "n", v = dentro.match(/<v>([^<]*)<\/v>/)?.[1];
        let valore = "";
        if (t === "s") valore = comuni[Number(v)] ?? "";
        else if (t === "inlineStr") valore = testiIn(dentro);
        else if (t === "b") valore = v === "1" ? "VERO" : v === "0" ? "FALSO" : "";
        else if (v) valore = t === "n" ? valoreExcel(entita(v), tipiStile[Number(attributo(c[1], "s") ?? 0)] ?? "numero", dal1904) : entita(v);
        else { const f = dentro.match(/<f\b[^>]*>([^<]+)<\/f>/)?.[1]; if (f) valore = `=${entita(f)}`; }   // una formula senza risultato salvato
        valore = valore.replace(/[\t\r\n]+/g, " ").trim();
        if (valore && col >= 0 && col < 16384) celle[col] = valore;
      }
      if (!celle.some(Boolean)) continue;
      totale++;
      if (righe.length < 2000) righe.push(Array.from(celle, (x) => x ?? "").join("\t").replace(/\t+$/, ""));
      if (totale % 200 === 0 && m.finito()) break;
    }
    if (!righe.length) continue;
    if (totale > righe.length) tagli.push(`foglio «${f.nome}»: lette ${righe.length.toLocaleString("it-IT")} righe di ${totale.toLocaleString("it-IT")}`);
    m.aggiungi(parti, `— foglio «${f.nome}»${f.nascosto ? " (nascosto)" : ""} —\n${righe.join("\n")}`);
  }
  if (!parti.length) return { errore: "il foglio è vuoto" };
  if (letti < fogli.length) tagli.push(`letti ${letti} fogli di ${fogli.length}`);
  if (m.caratteri >= MASSIMO) tagli.push(`fermato a ${MASSIMO.toLocaleString("it-IT")} caratteri`);
  const esito: Esito = { formato: "foglio", fogli: fogli.length, contenuto: parti.join("\n\n") };
  if (tagli.length) esito.tagliato = tagli.join("; ");
  return esito;
}

// ───────── ZIP ─────────
/// L'elenco dei file e il contenuto di quelli che si leggono (testi, PDF, Word, fogli), uno dopo l'altro, finché c'è spazio.
/// Uno zip dentro lo zip si elenca soltanto. Prima si guarda l'elenco senza aprire niente: niente sorprese da file enormi.
async function leggiZip(dati: Uint8Array, m: Misura): Promise<Esito> {
  const elenco: { nome: string; byte: number }[] = [];
  try {
    unzipSync(dati, { filter: (f) => {
      const nome = f.name;
      if (!nome.endsWith("/") && !nome.startsWith("__MACOSX/") && !nome.split("/").pop()!.startsWith(".")) elenco.push({ nome, byte: f.originalSize });
      return false;
    } });
  } catch { return { errore: "lo ZIP non si apre: il file è rovinato" }; }
  if (!elenco.length) return { errore: "lo ZIP è vuoto" };
  const leggibile = (n: string) => { const e = estensione(n); return TESTI.has(e) || FOGLI.has(e) || e === "pdf" || e === "docx"; };
  const scelti = new Set<string>();
  let totale = 0;
  for (const f of elenco) {
    if (!leggibile(f.nome) || f.byte > 20 * MB || totale + f.byte > 60 * MB) continue;
    scelti.add(f.nome); totale += f.byte;
  }
  let voci: Record<string, Uint8Array> = {};
  if (scelti.size) {
    try { voci = unzipSync(dati, { filter: (f) => scelti.has(f.name) }); }
    catch { return { errore: "lo ZIP è protetto da password o compresso in un modo che qui non si apre" }; }
  }
  const kb = (b: number) => b >= MB ? `${(b / MB).toFixed(1).replace(".", ",")} MB` : `${Math.max(1, Math.round(b / 1024))} KB`;
  const righe = elenco.slice(0, 200).map((f) => `${f.nome} (${kb(f.byte)})`);
  if (elenco.length > 200) righe.push(`… e altri ${elenco.length - 200} file`);
  const parti: string[] = [];
  m.aggiungi(parti, `Contiene ${elenco.length === 1 ? "1 file" : `${elenco.length} file`}:\n${righe.join("\n")}`);
  let letti = 0, saltati = 0;
  for (const f of elenco) {
    const b = voci[f.nome];
    if (!b) continue;
    if (m.finito()) { saltati++; continue; }
    const e = estensione(f.nome);
    let r: Esito;
    if (e === "pdf") r = await leggiPdf(b, m);
    else if (e === "docx") r = leggiWord(b, m);
    else if (FOGLI.has(e)) r = leggiFoglio(b, m);
    else { const t = pulisci(testoDa(b)); r = t ? { contenuto: t } : { errore: "vuoto" }; }
    letti++;
    const testo = r.contenuto ? String(r.contenuto) : `(${r.errore})`;
    m.aggiungi(parti, `— file «${f.nome}» —\n${testo}`);
  }
  const esito: Esito = { formato: "zip", file: elenco.length, letti, contenuto: parti.join("\n\n") };
  const altri = elenco.length - scelti.size;
  const tagli: string[] = [];
  if (saltati || m.caratteri >= MASSIMO) tagli.push(`letti ${letti} file su ${scelti.size} leggibili`);
  if (altri) tagli.push(`${altri === 1 ? "1 file" : `${altri} file`} solo in elenco (foto, audio, video, zip dentro lo zip o file troppo grandi)`);
  if (tagli.length) esito.tagliato = tagli.join("; ");
  return esito;
}

async function leggi(nome: string, dati: Uint8Array): Promise<Esito> {
  const m = new Misura();
  switch (formato(nome, dati)) {
    case "pdf": return await leggiPdf(dati, m);
    case "word": return leggiWord(dati, m);
    case "foglio": return leggiFoglio(dati, m);
    case "zip": return await leggiZip(dati, m);
    case "testo": {
      const t = pulisci(testoDa(dati));
      return t ? { formato: "testo", contenuto: t.slice(0, MASSIMO), ...(t.length > MASSIMO ? { tagliato: `letti ${MASSIMO.toLocaleString("it-IT")} caratteri di ${t.length.toLocaleString("it-IT")}` } : {}) } : { errore: "il file è vuoto" };
    }
    case "foglio-altro": return { errore: "è un foglio .xls, .ods o Numbers: per ora si leggono i fogli Excel .xlsx (da Numbers: Esporta in › Excel)" };
    case "word-vecchio": return { errore: "è un documento Word del vecchio formato (.doc): va salvato come .docx o PDF" };
    case "apple": return { errore: "è un file di Pages o Keynote: va esportato in PDF o Word" };
    default: return { errore: "questo tipo di file non si legge: si leggono PDF, Word, fogli Excel, ZIP e testi" };
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ errore: "solo POST" }, 405);
  const segreto = Deno.env.get("JARVIS_TOKEN") ?? "";
  let ammesso = !!segreto && uguali(req.headers.get("x-jarvis-token") ?? "", segreto);
  if (!ammesso) {
    const interna = req.headers.get("x-chiave-interna") ?? "";
    const { data } = interna ? await db.rpc("verifica_chiave_interna", { p: interna }) : { data: false };
    ammesso = data === true;
  }
  if (!ammesso) return json({ errore: "parola d'ordine errata" }, 401);
  const corpo = await req.json().catch(() => null);

  let nome = "", dati: Uint8Array;
  if (typeof corpo?.leggi === "string") {
    nome = corpo.leggi.trim().replace(/^\/+/, "");
    if (!nome || nome.includes("..")) return json({ errore: "percorso non valido" }, 400);
    const { data, error } = await db.storage.from("archivio").download(nome);
    if (error || !data) return json({ errore: "file non trovato nell'archivio" });
    dati = new Uint8Array(await data.arrayBuffer());
  } else if (typeof corpo?.dati === "string" && typeof corpo?.nome === "string") {
    nome = corpo.nome;
    try { dati = decodeBase64(corpo.dati.replace(/^data:[^,]+,/, "")); } catch { return json({ errore: "dati non validi" }, 400); }
    if (dati.length > 8 * MB) return json({ errore: "file troppo grande da mandare così (massimo 8 MB)" }, 413);
  } else return json({ errore: "richiesta non valida" }, 400);
  if (!dati.length) return json({ errore: "il file è vuoto" });

  const t0 = performance.now();
  try {
    const r = await leggi(nome, dati);
    const contenuto = typeof r.contenuto === "string" ? r.contenuto : undefined;
    console.log(JSON.stringify({ nome: nome.split("/").pop(), kb: Math.round(dati.length / 1024), formato: r.formato ?? null, caratteri: contenuto?.length ?? 0, ms: Math.round(performance.now() - t0), errore: r.errore ?? null }));
    return json({ nome: nome.split("/").pop(), ...r, ...(contenuto !== undefined ? { caratteri: contenuto.length } : {}) });
  } catch (e) {
    console.error(e);
    return json({ errore: `il file non si legge (${String((e as Error)?.message ?? e).slice(0, 120)})` });
  }
});
