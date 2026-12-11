// JARVIS — I FILE (11 dic 2026, MARK XV, pezzi 1 e 2; il signore: «leggere e creare PDF e ZIP», 13:16 «sì», 13:37 «e poi fai pezzo 2»).
// Legge i PDF, i documenti Word (.docx), i fogli Excel (.xlsx) e gli ZIP, e ne restituisce il testo; crea PDF e ZIP nell'Archivio.
// Nessun modello: gratis. Separata dal cervello, così le librerie dei PDF e dei fogli non pesano sull'avvio del cervello.
// POST, header x-jarvis-token (cervello, app) o x-chiave-interna (le prove dal database).
//   { leggi: "contratti/affitto.pdf" }           → un file dell'Archivio (bucket «archivio»)
//   { dati: "<base64>", nome: "prova.docx" }     → un file mandato direttamente (le prove; fino a 8 MB)
// Risposta: { nome, formato, caratteri, contenuto, pagine? fogli? file?, tagliato? } oppure { errore } (una frase da dire al signore).
//   { crea_pdf: { nome, cartella?, titolo?, testo | da_file, descrizione?, salva? } } → un PDF nell'Archivio (stile dei documenti dell'app)
//   { crea_zip: { nome, cartella?, file?: [percorsi], da_cartella?, descrizione? } } → uno ZIP di file dell'Archivio, nell'Archivio
//   Risposta: { ok, percorso, nome, cartella, kb, pagine? file? } oppure { errore }. Un nome già usato non si sovrascrive mai: «-2», «-3»…
//   salva:false (le prove) restituisce il PDF in base64 invece di salvarlo.
// Limiti di Supabase: 2 s di processore e 256 MB per richiesta: si legge al massimo 60.000 caratteri (come i testi nel cervello)
// e per al massimo 1,2 s di lavoro; quello che resta fuori si dice in «tagliato».
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { decodeBase64, encodeBase64 } from "jsr:@std/encoding@1/base64";
import { getDocumentProxy } from "npm:unpdf@1";
import { unzipSync, zipSync, type Zippable } from "npm:fflate@0.8.2";
import { PDFDocument, StandardFonts, rgb, type PDFFont, type PDFPage } from "npm:pdf-lib@1.17.1";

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
  // prima lo ZIP: uno ZIP con dentro un PDF salvato così com'è ha «%PDF» già nei primi byte (si confondeva con un PDF)
  const zip = d[0] === 0x50 && d[1] === 0x4b && (d[2] === 0x03 || d[2] === 0x05 || d[2] === 0x07);
  if (!zip && new TextDecoder("latin1").decode(d.subarray(0, 1024)).includes("%PDF-")) return "pdf";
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

// ───────── Creare: PDF ─────────
// Lo stesso foglio dei documenti che l'app fa già (Documenti.swift, approvato): A4, margini 7% della larghezza, titolo in neretto,
// la data in grigio, una riga sottile, poi il testo; stessi colori (inchiostro, grigi, righe). Il carattere è l'Helvetica, il più
// vicino a quello di sistema dell'app tra quelli che un PDF ha già dentro (quello di Apple non si può incorporare).
// Il testo può avere titoletti («# », «## »), elenchi («- », «1. »), righe divisorie («---») e tabelle («| a | b |»).
const FOGLIO = { w: 595.2, h: 841.8 };
const cqw = (x: number) => FOGLIO.w * x / 100;
const INCHIOSTRO = rgb(17 / 255, 20 / 255, 23 / 255), GRIGIO = rgb(75 / 255, 85 / 255, 92 / 255);
const LINEA = rgb(217 / 255, 222 / 255, 225 / 255), LINEA_RIGA = rgb(230 / 255, 233 / 255, 235 / 255);
const WINANSI = new Set([..."€‚ƒ„…†‡ˆ‰Š‹ŒŽ‘’“”•–—˜™š›œžŸ"]);
const SOSTITUTI: Record<string, string> = { "\u00a0": " ", "\u2009": " ", "\u202f": " ", "\u2007": " ", "→": "->", "←": "<-", "⇒": "=>",
  "≥": ">=", "≤": "<=", "≠": "!=", "≈": "~", "✓": "v", "✔": "v", "✗": "x", "✘": "x", "★": "*", "☆": "*", "‐": "-", "‑": "-", "−": "-", "′": "'", "″": "\"" };
/// Solo i caratteri che l'Helvetica del PDF sa scrivere: gli altri con il più vicino (→ diventa ->, «è» resta), le emoji via.
function scrivibile(t: string) {
  let out = "", tolta = false;
  for (const ch of t.normalize("NFC")) {
    const c = ch.codePointAt(0)!;
    if (ch === "\t") { out += "    "; continue; }
    if (SOSTITUTI[ch] !== undefined) { out += SOSTITUTI[ch]; continue; }
    if ((c >= 0x20 && c <= 0x7e) || (c >= 0xa1 && c <= 0xff) || WINANSI.has(ch)) { out += ch; continue; }
    if (/\p{Extended_Pictographic}|[\ufe0e\ufe0f\u200b-\u200d]/u.test(ch)) { tolta = true; continue; }
    const base = ch.normalize("NFD").replace(/\p{M}/gu, "");
    out += base && [...base].every((x) => x.charCodeAt(0) < 0x7f) ? base : "?";
  }
  return tolta ? out.replace(/ +([.,;:!)])/g, "$1").replace(/ {2,}/g, " ").trim() : out;   // dove c'era una faccina non resta un buco
}
/// Le righe di un testo dentro una larghezza (le parole più lunghe della riga si spezzano).
function aCapo(testo: string, f: PDFFont, size: number, largo: number): string[] {
  const righe: string[] = [];
  for (const pezzo of testo.split("\n")) {
    let riga = "";
    const parole = pezzo.split(/ +/).reduce((a: string[], p) => {   // «1.850 €» e «22 %» non si spezzano
      if (a.length && /^(€|%|EUR)[.,;:)]*$/i.test(p)) a[a.length - 1] += ` ${p}`; else a.push(p);
      return a;
    }, []);
    for (let p of parole) {
      const prova = riga ? `${riga} ${p}` : p;
      if (f.widthOfTextAtSize(prova, size) <= largo) { riga = prova; continue; }
      if (riga) righe.push(riga);
      while (p.length > 1 && f.widthOfTextAtSize(p, size) > largo) {
        let k = p.length - 1;
        while (k > 1 && f.widthOfTextAtSize(p.slice(0, k), size) > largo) k--;
        righe.push(p.slice(0, k)); p = p.slice(k);
      }
      riga = p;
    }
    righe.push(riga);
  }
  return righe;
}
const numero = (t: string) => /^[\s€$£+\-]*[\d.,']+\s*(€|%|\$|£|EUR)?\s*$/i.test(t) && /\d/.test(t);

class Foglio {
  private doc: PDFDocument; private r: PDFFont; private b: PDFFont;
  private pagina!: PDFPage; y = 0;
  readonly m = cqw(7); readonly largo = FOGLIO.w - 2 * cqw(7); private readonly fondo = FOGLIO.h - cqw(7) - cqw(1.2);   // il testo scende fino a sopra «pagina 1 di N»
  constructor(doc: PDFDocument, r: PDFFont, b: PDFFont) { this.doc = doc; this.r = r; this.b = b; this.nuova(); }
  nuova() { this.pagina = this.doc.addPage([FOGLIO.w, FOGLIO.h]); this.y = this.m; }
  spazio(h: number) { this.y += h; }
  /// Tiene insieme un blocco alto h (un titoletto col suo primo rigo, una riga di tabella): se non ci sta, pagina nuova.
  tieni(h: number) { if (this.y + h > this.fondo && this.y > this.m) this.nuova(); }
  righe(righe: string[], o: { grassetto?: boolean; size: number; colore?: any; interlinea?: number; x?: number; largo?: number; destra?: boolean }) {
    const f = o.grassetto ? this.b : this.r, alto = o.size * 1.2 * (o.interlinea ?? 1.5), x = o.x ?? this.m, largo = o.largo ?? this.largo;
    for (const riga of righe) {
      this.tieni(alto);
      const base = this.y + alto / 2 + o.size * 0.35;
      const dx = o.destra ? largo - f.widthOfTextAtSize(riga, o.size) : 0;
      if (riga) this.pagina.drawText(riga, { x: x + dx, y: FOGLIO.h - base, size: o.size, font: f, color: o.colore ?? INCHIOSTRO });
      this.y += alto;
    }
  }
  testo(t: string, o: { grassetto?: boolean; size: number; colore?: any; interlinea?: number; x?: number; largo?: number }) {
    this.righe(aCapo(t, o.grassetto ? this.b : this.r, o.size, o.largo ?? this.largo), o);
  }
  linea(colore: any, spessore: number, x0 = this.m, x1 = FOGLIO.w - this.m) {
    this.pagina.drawLine({ start: { x: x0, y: FOGLIO.h - this.y }, end: { x: x1, y: FOGLIO.h - this.y }, thickness: spessore, color: colore });
  }
  punto(segno: string, size: number) {   // il segno di un elenco, sulla stessa riga del testo che segue
    const alto = size * 1.2 * 1.5;
    this.tieni(alto);
    this.pagina.drawText(segno, { x: this.m, y: FOGLIO.h - (this.y + alto / 2 + size * 0.35), size, font: this.r, color: INCHIOSTRO });
  }
  tabella(righe: string[][], forti: boolean[] = []) {
    const colonne = Math.max(...righe.map((r) => r.length));
    const size = cqw(colonne <= 3 ? 2.5 : colonne <= 5 ? 2.2 : 1.9), alto = size * 1.2 * 1.3, pad = cqw(1.4), gap = cqw(2);
    const naturali = Array.from({ length: colonne }, (_, c) => Math.max(cqw(8), ...righe.map((r, i) => (i === 0 ? this.b : this.r).widthOfTextAtSize(r[c] ?? "", size))));
    const somma = naturali.reduce((a, b) => a + b, 0) + gap * (colonne - 1);
    const larghe = naturali.map((n) => somma <= this.largo ? n : Math.max(cqw(8), n * (this.largo - gap * (colonne - 1)) / (somma - gap * (colonne - 1))));
    if (somma <= this.largo) larghe[0] += this.largo - somma;   // la prima colonna prende lo spazio che avanza
    const destra = Array.from({ length: colonne }, (_, c) => righe.slice(1).some((r) => r[c]) && righe.slice(1).every((r) => !r[c] || numero(r[c])));
    righe.forEach((r, i) => {
      const forte = i === 0 || !!forti[i], f = forte ? this.b : this.r;
      const celle = larghe.map((l, c) => aCapo(r[c] ?? "", f, size, l));
      const h = Math.max(...celle.map((x) => x.length)) * alto + 2 * pad;
      this.tieni(h);
      const y0 = this.y;
      let x = this.m;
      celle.forEach((righeCella, c) => {
        this.y = y0 + pad;
        this.righe(righeCella, { grassetto: forte, size, interlinea: 1.3, x, largo: larghe[c], destra: destra[c] });
        x += larghe[c] + gap;
      });
      if (i > 0 && forte) { this.y = y0; this.linea(INCHIOSTRO, cqw(0.35)); }   // il totale: la riga d'inchiostro sopra, come nei documenti
      this.y = y0 + h;
      this.linea(i === 0 ? INCHIOSTRO : LINEA_RIGA, cqw(i === 0 ? 0.25 : 0.2));
    });
  }
}

/// Il PDF da un testo: titolo, data, poi il testo con titoletti, elenchi, righe e tabelle.
async function pdfDaTesto(titolo: string, testo: string, data: string): Promise<{ dati: Uint8Array; pagine: number }> {
  const doc = await PDFDocument.create();
  const r = await doc.embedFont(StandardFonts.Helvetica), b = await doc.embedFont(StandardFonts.HelveticaBold);
  doc.setTitle(titolo || "Documento"); doc.setAuthor("JARVIS"); doc.setCreator("JARVIS"); doc.setProducer("JARVIS"); doc.setLanguage("it-IT");
  doc.setCreationDate(new Date()); doc.setModificationDate(new Date());
  const f = new Foglio(doc, r, b), corpo = cqw(2.5);
  if (titolo) {
    f.testo(scrivibile(titolo), { grassetto: true, size: cqw(4.2), interlinea: 1.15 });
    f.spazio(cqw(1));
  }
  f.testo(data, { size: corpo, colore: GRIGIO, interlinea: 1.3 });
  f.spazio(cqw(3.2)); f.linea(LINEA, cqw(0.2)); f.spazio(cqw(2.6));
  const righe = testo.replace(/\r\n?/g, "\n").split("\n");
  let vuota = false;
  for (let k = 0; k < righe.length; k++) {
    const grezza = righe[k], riga = grezza.trim();
    if (!riga) { if (!vuota) f.spazio(cqw(1.6)); vuota = true; continue; }
    vuota = false;
    if (riga.startsWith("|")) {   // una tabella: tutte le righe che cominciano con «|»
      const tab: string[][] = [], forti: boolean[] = [];
      while (k < righe.length && righe[k].trim().startsWith("|")) {
        const grezze = righe[k].trim().replace(/^\||\|$/g, "").split("|");
        const celle = grezze.map((c) => scrivibile(c.trim().replace(/\*\*|__/g, "")));
        if (!celle.every((c) => /^:?-{2,}:?$/.test(c))) { tab.push(celle); forti.push(grezze.some((c) => /\*\*[^*]+\*\*/.test(c))); }
        k++;
      }
      k--;
      if (tab.length) { f.spazio(cqw(0.6)); f.tabella(tab, forti); f.spazio(cqw(1.6)); }
      continue;
    }
    if (/^(-{3,}|\*{3,}|_{3,})$/.test(riga)) { f.spazio(cqw(1)); f.linea(LINEA, cqw(0.2)); f.spazio(cqw(2)); continue; }
    const pulita = (t: string) => scrivibile(t.replace(/\*\*|__/g, ""));
    const titoletto = riga.match(/^(#{1,3})\s+(.*)$/);
    if (titoletto) {
      const size = titoletto[1].length === 1 ? cqw(2.9) : corpo;
      f.spazio(cqw(1.6)); f.tieni(size * 1.2 * 1.3 + corpo * 1.2 * 1.5);
      f.testo(pulita(titoletto[2]), { grassetto: true, size, interlinea: 1.3 });
      f.spazio(cqw(0.6));
      continue;
    }
    const elenco = riga.match(/^([-*•]|\d{1,3}[.)])\s+(.*)$/);
    if (elenco) {
      const segno = /\d/.test(elenco[1]) ? elenco[1] : "•", rientro = cqw(/\d/.test(elenco[1]) ? 4.5 : 3.5);
      f.punto(segno, corpo);
      f.testo(pulita(elenco[2]), { size: corpo, x: f.m + rientro, largo: f.largo - rientro });
      continue;
    }
    const tuttoGrassetto = /^\*\*[^*]+\*\*:?$/.test(riga);
    f.testo(pulita(grezza.replace(/^\s+/, "")), { size: corpo, grassetto: tuttoGrassetto });
  }
  const pagine = doc.getPages();
  if (pagine.length > 1) pagine.forEach((p, i) => {   // in fondo, «pagina 1 di 3» (solo se le pagine sono più di una)
    const t = `pagina ${i + 1} di ${pagine.length}`, size = cqw(2.05);
    p.drawText(t, { x: FOGLIO.w - cqw(7) - r.widthOfTextAtSize(t, size), y: cqw(7) - size, size, font: r, color: GRIGIO });
  });
  return { dati: await doc.save(), pagine: pagine.length };
}
const oggi = () => new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", day: "2-digit", month: "2-digit", year: "numeric" }).format(new Date());

// ───────── Salvare nell'Archivio (come il cervello: Storage più la riga dell'indice) ─────────
const nomePulito = (s: string) => s.normalize("NFKD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-zA-Z0-9._ \-]/g, "").trim().replace(/\s+/g, "-").slice(0, 80);
async function salvaNellArchivio(cartella: string, base: string, est: string, tipo: string, dati: Uint8Array, descrizione?: string): Promise<Esito> {
  const c = nomePulito(cartella || "varie").toLowerCase() || "varie";
  const b = (nomePulito(base).replace(new RegExp(`\\.${est}$`, "i"), "") || `file-${Date.now()}`).slice(0, 70);
  for (let n = 1; n <= 30; n++) {   // un nome già usato non si sovrascrive: «nome-2», «nome-3»…
    const nome = `${n === 1 ? b : `${b}-${n}`}.${est}`, percorso = `${c}/${nome}`;
    const { error } = await db.storage.from("archivio").upload(percorso, dati, { contentType: tipo, upsert: false });
    if (error) {
      if (/exist|duplicate|409/i.test(`${error.message} ${(error as any).statusCode ?? ""}`)) continue;
      if (/maximum allowed size|too large|413/i.test(error.message)) return { errore: "file troppo grande per l'archivio (massimo 50 MB)" };
      return { errore: `l'archivio non salva il file: ${error.message}` };
    }
    const riga = { percorso, nome, cartella: c, tipo, dimensione: dati.length, descrizione: descrizione ? String(descrizione).slice(0, 500) : null };
    const { error: e2 } = await db.from("jarvis_archivio").upsert(riga, { onConflict: "percorso" });
    if (e2) return { errore: `il file è salvato ma non è nell'elenco dell'archivio: ${e2.message}` };
    return { ok: true, percorso, nome, cartella: c, kb: Math.max(1, Math.round(dati.length / 1024)) };
  }
  return { errore: "ci sono già 30 file con questo nome: me ne dica un altro" };
}

async function creaPdf(i: Record<string, any>): Promise<Esito> {
  let testo = typeof i.testo === "string" ? i.testo : "";
  const titolo = String(i.titolo || i.nome || "").replace(/\.pdf$/i, "").trim().slice(0, 200);   // senza titolo a parte, il nome del documento
  if (!testo.trim() && typeof i.da_file === "string" && i.da_file.trim()) {   // dal testo di un file dell'Archivio: il modello non lo riscrive
    const p = i.da_file.trim().replace(/^\/+/, "");
    if (p.includes("..")) return { errore: "percorso non valido" };
    const { data, error } = await db.storage.from("archivio").download(p);
    if (error || !data) return { errore: "il file da cui fare il PDF non c'è nell'archivio" };
    const letto = await leggi(p, new Uint8Array(await data.arrayBuffer()));
    if (letto.errore) return { errore: String(letto.errore) };
    testo = String(letto.contenuto ?? "");
  }
  if (!testo.trim()) return { errore: "manca il testo del PDF" };
  if (testo.length > 200_000) return { errore: "testo troppo lungo per un PDF solo (massimo 200.000 caratteri)" };
  const { dati, pagine } = await pdfDaTesto(titolo, testo, oggi());
  if (i.salva === false) return { ok: true, pagine, kb: Math.round(dati.length / 1024), base64: encodeBase64(dati) };
  const esito = await salvaNellArchivio(String(i.cartella ?? ""), String(i.nome || titolo || "documento"), "pdf", "application/pdf", dati, i.descrizione);
  return esito.ok ? { ...esito, pagine } : esito;
}

// ───────── Creare: ZIP ─────────
const GIA_COMPRESSI = /\.(jpe?g|png|heic|heif|gif|webp|mp4|mov|m4a|mp3|aac|zip|usdz|glb|pdf|docx|xlsx|pptx|numbers|pages|key)$/i;
async function creaZip(i: Record<string, any>): Promise<Esito> {
  const percorsi = new Set<string>();
  for (const p of Array.isArray(i.file) ? i.file : []) if (typeof p === "string" && p.trim()) percorsi.add(p.trim().replace(/^\/+/, ""));
  if (typeof i.da_cartella === "string" && i.da_cartella.trim()) {
    const { data, error } = await db.from("jarvis_archivio").select("percorso").eq("cartella", nomePulito(i.da_cartella).toLowerCase()).limit(500);
    if (error) return { errore: `l'archivio non risponde: ${error.message}` };
    for (const r of data ?? []) percorsi.add(r.percorso);
  }
  if ([...percorsi].some((p) => p.includes(".."))) return { errore: "percorso non valido" };
  if (!percorsi.size) return { errore: "non c'è nessun file da mettere nello ZIP" };
  const { data: righe } = await db.from("jarvis_archivio").select("percorso, dimensione").in("percorso", [...percorsi]);
  const peso = (righe ?? []).reduce((a, r) => a + Number(r.dimensione ?? 0), 0);
  if (peso > 50 * MB) return { errore: `i file pesano ${Math.round(peso / MB)} MB: uno ZIP nell'archivio può pesare al massimo 50 MB` };
  const voci: Zippable = {}, mancanti: string[] = [];
  for (const p of percorsi) {
    const { data, error } = await db.storage.from("archivio").download(p);
    if (error || !data) { mancanti.push(p); continue; }
    voci[p] = [new Uint8Array(await data.arrayBuffer()), { level: GIA_COMPRESSI.test(p) ? 0 : 6, mtime: new Date() }];
  }
  const quanti = Object.keys(voci).length;
  if (!quanti) return { errore: "nessuno di quei file si trova nell'archivio" };
  const zip = zipSync(voci);
  if (zip.length > 50 * MB) return { errore: `lo ZIP pesa ${Math.round(zip.length / MB)} MB: l'archivio accetta file fino a 50 MB` };
  const nome = String(i.nome || (typeof i.da_cartella === "string" ? i.da_cartella : "") || "archivio");
  const esito = await salvaNellArchivio(String(i.cartella ?? ""), nome, "zip", "application/zip", zip, i.descrizione);
  return esito.ok ? { ...esito, file: quanti, ...(mancanti.length ? { mancanti } : {}) } : esito;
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
  for (const [chiave, fai] of [["crea_pdf", creaPdf], ["crea_zip", creaZip]] as const) {
    if (!corpo?.[chiave] || typeof corpo[chiave] !== "object") continue;
    const t0 = performance.now();
    try {
      const r = await fai(corpo[chiave]);
      console.log(JSON.stringify({ [chiave]: r.percorso ?? null, kb: r.kb ?? null, ms: Math.round(performance.now() - t0), errore: r.errore ?? null }));
      return json(r);
    } catch (e) {
      console.error(e);
      return json({ errore: `il file non si crea (${String((e as Error)?.message ?? e).slice(0, 120)})` });
    }
  }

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
