// ═══════════════ ORGANO 11 · LA SCHEDA (chi è, che cos'è) ═══════════════
// Misurato prima di costruirla (26 dic): le persone sono già sempre in testa (il nucleo di JARVIS) e, se la domanda nomina una cosa, il banco ne ritrova quasi tutti i ricordi. Il buco è
// uno solo, ed è curioso: le persone e le cose di cui JARVIS sa DI PIÙ. Il loro nome sta in così tanti ricordi che come parola non distingue niente e viene scartato (effetto ventaglio,
// Anderson 1974). Chi conosce bene qualcosa non ha questo problema, perché i fatti stanno raccolti attorno al nome (Smith, Adams e Schorr 1978: il «paradosso dell'esperto»). Qui uguale,
// ma senza riassunti salvati, che invecchiano e si sbagliano: quando chiede apertamente di qualcuno o di qualcosa, la scheda si compone lì per lì dai ricordi di adesso, tolti quelli che
// ha già davanti. Nessun modello, nessun vettore. In tutte le altre frasi l'organo non fa niente.
const SCHEDA = { righe: 24, caratteri: 3200, appunti: 6, carAppunti: 900, minimo: 2 };
const SCHEDA_DI = "(?:di|su|del|dello|della|dei|degli|delle|dell|sul|sullo|sulla|sui|sugli|sulle|sull)";
const SCHEDA_FORME = [`(?:che|che cosa|cosa|cos altro|quanto) (?:ne )?(?:sai|ricordi|ti ricordi)(?: tu| tutto)? ${SCHEDA_DI} (.+)`, "(?:dimmi |sai |ti ricordi |sai dirmi )?chi (?:è|era|sarebbe) (.+)",
  `(?:parlami|raccontami|dimmi)(?: un po| tutto| tutto quello che sai| quello che sai| qualcosa| quello che ricordi)? ${SCHEDA_DI} (.+)`,
  `(?:fammi|dammi) (?:un|il) (?:quadro|riassunto|riepilogo|punto)(?: completo| veloce)? ${SCHEDA_DI} (.+)`, "(?:dimmi |sai |sai dirmi )?(?:cos è|cosa è|che cos è|cosa sarebbe) (.+)"].map((s) => new RegExp(`(?<!\\p{L})${s}$`, "u"));
const schedaPulita = (t: string) => t.toLowerCase().normalize("NFC").replace(/[’']/g, " ").replace(/[^\p{L}\p{N} ]+/gu, " ").replace(/\s+/g, " ").trim();
/// Il nome chiesto, come l'ha detto («che cosa sai di Marco?» → «marco»). Al massimo tre parole: di più è una domanda precisa, e quella la fa il banco.
function schedaChiede(frase: string): string {
  const f = schedaPulita(frase).replace(/^(?:jarvis|j|ehi jarvis|senti|allora|ok|e) /u, "").replace(/ (?:jarvis|per favore|grazie|adesso|ora)$/u, "");
  for (const r of SCHEDA_FORME) { const m = f.match(r); if (!m) continue; const x = m[1].replace(/^(?:il|lo|la|i|gli|le|l|un|una|quel|quella|questo|questa|mio|mia) /u, "").trim(); return x && x.split(" ").length <= 3 ? x : ""; }
  return "";
}
/// I nomi con cui la memoria chiama quella persona o quella cosa: uguali, o un diminutivo («Fede» per «Federica», «Nando» per «Ferdinando»). Solo parole che la memoria scrive maiuscole.
function schedaNomi(x: string, testi: string[]): string[] {
  const conta = new Map<string, number>(); for (const t of testi) for (const w of new Set([...t.matchAll(/(?<=[\p{Ll}\p{N},;:«(]["«]? ?)\p{Lu}[\p{L}\p{N}]{2,}/gu)].map((m) => m[0]))) conta.set(w, (conta.get(w) ?? 0) + 1);
  const p = x.split(" ").filter((w) => w.length >= 3), nomi = [...conta].filter(([, n]) => n >= SCHEDA.minimo).map(([w]) => w);
  if (!p.length || !p.some((w) => nomi.some((n) => n.toLowerCase() === w))) return [];
  if (p.length > 1) return [p.join(" ")];
  return [p[0], ...new Set(nomi.map((n) => n.toLowerCase()).filter((n) => n !== p[0] && Math.min(n.length, p[0].length) >= 3 && Math.max(n.length, p[0].length) - Math.min(n.length, p[0].length) >= 2 && (n.startsWith(p[0]) || p[0].startsWith(n) || (p[0].length <= 4 && n.endsWith(p[0])) || (n.length <= 4 && p[0].endsWith(n)))))];
}
async function scheda(frase: string, giaDavanti: string, giro: string | null): Promise<string> {
  const x = schedaChiede(frase); if (!x) return "";
  const a = new Date().toISOString(), oggi = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Rome" }).format(new Date());
  const M = !_al ? tecaSql`clone_memoria` : tecaSql`clone_memoria_al(${_al}::timestamptz)`, U = !_al ? tecaSql`clone_memoria_uso` : tecaSql`clone_memoria_uso_al(${_al}::timestamptz)`;
  const [F, N]: any[][] = await Promise.all([
    tecaSql`select m.id, m.fatto, m.categoria, m.creata, coalesce(u.usi_lui, 0) * 2 + coalesce(u.usi_jarvis, 0) as usi from ${M} m left join ${U} u on u.id_fatto = m.id where m.creata < ${a}::timestamptz and (m.scade is null or m.scade >= ${oggi}::date)`,
    tecaSql`select n.id, n.testo, n.quando, n.peso from clone_notte n join clone_episodi e on e.id = n.episodio and e.riservato is null and not coalesce(e.banale, false) and clone_impronta_testo(e.riassunto) = n.impronta
       where n.giro = ${giro ?? ""} and n.stato = 'valido' and n.creata <= ${a}::timestamptz`]).catch((e: Error) => { console.log(`scheda: ${e.message}`); return [[], []]; });
  const nomi = schedaNomi(x, [...F.map((r) => String(r.fatto)), ...N.map((r) => String(r.testo))]); if (!nomi.length) return "";
  const re = new RegExp(`(?<![\\p{L}\\p{N}])(?:${nomi.join("|")})(?![\\p{L}\\p{N}])`, "iu"), davanti = giaDavanti.replace(/\s+/g, " "), manca = (t: string) => !davanti.includes(t.replace(/\s+/g, " ").trim().slice(0, 60));
  const suoi = F.filter((r) => re.test(String(r.fatto))), note = N.filter((r) => re.test(String(r.testo))); if (suoi.length + note.length < SCHEDA.minimo) return "";
  // prima quelli in cui il nome è il soggetto (sta all'inizio), poi i più usati e i più recenti; le opinioni di JARVIS in fondo
  const vale = (r: any) => (re.test(String(r.fatto).slice(0, 45)) ? 2 : 0) + Math.log1p(Number(r.usi) || 0) + Math.exp(-(Date.now() - new Date(r.creata).getTime()) / (14 * 86400_000)) - (r.categoria === "jarvis" ? 3 : 0);
  const righe: string[] = []; let car = 0;
  for (const r of suoi.filter((r) => manca(String(r.fatto))).sort((p, q) => vale(q) - vale(p) || Number(q.id) - Number(p.id))) { const t = bancoTaglia(String(r.fatto), 260); if (righe.length >= SCHEDA.righe || car + t.length > SCHEDA.caratteri) break; righe.push(`- ${t}`); car += t.length; }
  // e quello che è successo, dagli appunti della notte: prima quello che ha pesato, poi il più recente; mai una cosa che un ricordo dice già
  const visti = suoi.map((r) => sonnoRadici(String(r.fatto))), successo: { t: string; q: Date }[] = []; car = 0;
  for (const n of note.filter((n) => manca(String(n.testo))).sort((p, q) => Math.abs(q.peso) - Math.abs(p.peso) || new Date(q.quando).getTime() - new Date(p.quando).getTime())) {
    if (visti.some((v) => sonnoContenuto(String(n.testo), v).quota >= SONNO_DOPPIONE)) continue;
    if (successo.length >= SCHEDA.appunti || car + n.testo.length > SCHEDA.carAppunti) break; successo.push({ t: String(n.testo), q: new Date(n.quando) }); car += n.testo.length;
  }
  const quando = (d: Date) => new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", day: "numeric", month: "short" }).format(d);
  righe.push(...successo.sort((p, q) => q.q.getTime() - p.q.getTime()).map((s) => `- (${quando(s.q)}) ${s.t}`));
  return righe.length ? `\n[Quello che sai di «${x}», oltre a quanto hai già davanti (a voce: le due o tre cose più importanti, poi eventualmente chiedi se vuole altro; mai l'elenco):\n${righe.join("\n")}]` : "";
}
// ═══════════════ fine dell'organo 11 ═══════════════
