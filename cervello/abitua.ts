// ═══════════════ ORGANO 9 · L'ABITUAZIONE (quello che gli ho già detto, e quante volte) ═══════════════
// La correzione che il signore fa più spesso è «questo me l'hai già detto». JARVIS tiene il registro dei consigli dati (jarvis_battute), ma davanti a Claude mette solo quelli di OGGI:
// lo stesso consiglio, il giorno dopo, sembra nuovo. Una persona si abitua: uno stimolo ripetuto risponde sempre meno, e dopo un po' di silenzio torna fresco (Rankin e altri 2009);
// ricordarsi a CHI si è già detto una cosa è invece la memoria che nell'uomo funziona peggio (Gopie e MacLeod 2009), e un registro non sbaglia. Qui le due cose insieme: i consigli
// si raggruppano per quello che dicono, ognuno con quante volte e quando, e il gruppo pesa meno man mano che passa il tempo. Nessun modello, nessun vettore: solo le parole.
type AbDato = { testo: string; s: number; r: Set<string> };
const AB = { giorni: 14, soglia: .3, tau: 5, insistiti: 6, oggi: 6, caratteri: 950, massimo: 500 };
/// Agli stimoli forti non ci si abitua (Rankin e altri 2009), e qui conta di più: un consiglio che protegge la salute o la vita non finisce MAI fra quelli «da non ridare».
const AB_PROTEGGE = /(?<!\p{L})(?:dolor\p{L}*|petto|mandibol\p{L}*|mascell\p{L}*|medic[oi]|dottor\p{L}*|psicolog\p{L}*|pronto soccorso|ambulanza|11[28]|respir\p{L}*|fiato|sveni\p{L}*|testa gira|gira la testa|giramento|vertigin\p{L}*|sangue|ferit[ae]|febbre|farmac\p{L}*|medicin\p{L}*|dos[ei]|battito|cuore|guida(?:re|ndo)?|trabattello|ponteggio|scala|gas|incendio|scossa|allergi\p{L}*)(?!\p{L})/iu;
const abRadici = (t: string) => new Set(t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").split(/[^a-z0-9]+/).filter((w) => w.length > 3).map((w) => w.slice(0, 5)));
/// Quanto due consigli dicono la stessa cosa: le parole in comune, pesate per quanto sono rare fra i consigli.
function abSimili(a: AbDato, b: AbDato, p: Map<string, number>, n: Map<AbDato, number>): number {
  let i = 0; const [x, y] = a.r.size <= b.r.size ? [a.r, b.r] : [b.r, a.r];
  for (const w of x) if (y.has(w)) i += (p.get(w) ?? 0) ** 2;
  return i ? i / ((n.get(a) || 1) * (n.get(b) || 1)) : 0;
}
type AbFamiglia = { righe: AbDato[]; forza: number; oggi: boolean; tipica: AbDato };
function abFamiglie(dati: AbDato[], adesso: number, mezzanotte: number): AbFamiglia[] {
  const df = new Map<string, number>(); for (const d of dati) for (const w of d.r) df.set(w, (df.get(w) ?? 0) + 1);
  const p = new Map([...df].map(([w, c]): [string, number] => [w, Math.log((dati.length + 1) / c)])), n = new Map(dati.map((d): [AbDato, number] => [d, Math.sqrt([...d.r].reduce((a, w) => a + (p.get(w) ?? 0) ** 2, 0))]));
  const F: AbDato[][] = [];
  for (const d of [...dati].sort((a, b) => a.s - b.s)) {   // in ordine di tempo: ognuno va col gruppo che gli somiglia di più, se gli somiglia abbastanza
    let m = 0, dove: AbDato[] | null = null; for (const f of F) for (const z of f) { const v = abSimili(d, z, p, n); if (v > m) { m = v; dove = f; } }
    if (dove && m >= AB.soglia) dove.push(d); else F.push([d]);
  }
  return F.map((righe) => ({ righe, forza: righe.reduce((a, z) => a + Math.exp(-(adesso - z.s) / (AB.tau * 86400_000)), 0), oggi: righe.some((z) => z.s >= mezzanotte),
    tipica: righe.length < 3 ? righe[righe.length - 1] : righe.map((z) => ({ z, v: righe.reduce((a, y) => a + (y === z ? 0 : abSimili(z, y, p, n)), 0) })).sort((a, b) => b.v - a.v || b.z.s - a.z.s)[0].z }));
}
/// I consigli da non ridare: quelli ripetuti anche nei giorni scorsi, i più insistiti prima, e poi quelli di oggi. In vetrina (c'è gente) niente: vale la riga di JARVIS.
/// `anche`: col talamo (organo 18) qui non si taglia niente, sceglie lui quelli che c'entrano con la frase; e nella stessa lettura prende anche le battute dei 14 giorni
async function abituaConsigli(anche?: string[]): Promise<string[] | null> {
  const { data: m } = await db.from("jarvis_cache").select("valore").eq("chiave", "modalita").maybeSingle();
  if (/vetrina/i.test(JSON.stringify(m?.valore ?? ""))) return null;
  const adesso = Date.now(), mezzanotte = mezzanotteRoma().getTime();
  const tabella = db.from("jarvis_battute"), { data: lette, error } = await (anche ? tabella.select("tipo, testo, creato") : tabella.select("testo, creato").eq("tipo", "consiglio")).gte("creato", new Date(adesso - AB.giorni * 86400_000).toISOString()).order("creato", { ascending: false }).limit(anche ? AB.massimo * 2 : AB.massimo);
  if (error) throw error;
  if (anche) anche.push(...(lette ?? []).filter((r: any) => r.tipo === "battuta" && Date.parse(r.creato) <= adesso).map((r: any) => String(r.testo).replace(/\s+/g, " ").trim()));
  const data = anche ? (lette ?? []).filter((r: any) => r.tipo === "consiglio") : lette;
  const dati: AbDato[] = (data ?? []).map((r: any) => ({ testo: String(r.testo).replace(/\s+/g, " ").trim(), s: Date.parse(r.creato), r: abRadici(String(r.testo)) })).filter((d: AbDato) => d.s <= adesso && d.r.size && !AB_PROTEGGE.test(d.testo));
  const quando = (s: number) => s >= mezzanotte ? "oggi" : s >= mezzanotte - 86400_000 ? "ieri" : `${Math.max(2, Math.ceil((mezzanotte - s) / 86400_000))} giorni fa`;
  const F = abFamiglie(dati, adesso, mezzanotte), ultimo = (f: AbFamiglia) => f.righe[f.righe.length - 1].s;
  const insistiti = F.filter((f) => f.righe.length >= 2).sort((a, b) => b.forza - a.forza).slice(0, anche ? 200 : AB.insistiti);
  const oggi = F.filter((f) => f.oggi && !insistiti.includes(f)).sort((a, b) => ultimo(b) - ultimo(a)).slice(0, anche ? 200 : AB.oggi);   // come JARVIS: quello detto una volta sola, ma oggi
  const out: string[] = []; let car = 0;
  for (const f of [...insistiti, ...oggi]) {
    const t = f.tipica.testo.slice(0, 90) + (f.righe.length > 1 ? ` (già ${f.righe.length} volte, l'ultima ${quando(ultimo(f))})` : "");
    if (!anche && car + t.length > AB.caratteri) break;
    out.push(t); car += t.length + 3;
  }
  return out;
}
