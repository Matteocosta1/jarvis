// JARVIS — GLI EVENTI DEL CIELO, LA SERA STESSA (29 dic 2026, MARK XVI; il signore, 18:49: «mi piace che Jarvis mi avvisi da solo la sera degli eventi,
// cioè quando c'è un evento celeste»). Nessun modello: conti esatti (Astronomy Engine, la stessa libreria dell'app) e le nuvole di Apple Meteo. 0 $.
// Chi lo sveglia: pg_cron ogni 10 minuti ({ giro: true }), con la chiave interna. Fa due conti e basta finché non è sera dove si trova l'iPhone.
//   Gli eventi sono quelli di CIELO › EVENTI › PROSSIMI: stelle cadenti, Luna e pianeti vicini, un pianeta al massimo, la Luna piena, le eclissi.
//   Un avviso solo a sera, una volta per evento (jarvis_cache «cielo»): dopo il tramonto, poco prima che si veda, al più tardi alle 21:30. L'eclissi di
//   Sole, che è di giorno, la sera prima. Se il cielo è coperto lo dice.
//   La notifica la manda jarvis-briefing ({ titolo, testo }), come tutte le altre: la voce di JARVIS e, toccata, la ripete e ascolta.
// { anteprima: true, da?: "2027-01-03", giorni?: 14, lat?, lon?, nuvole?: true }: gli avvisi dei prossimi giorni (e il cielo di stanotte), senza mandare niente.
// Per spegnerli: in jarvis_cache «cielo» si mette spento: true (o si toglie il giro jarvis-cielo da pg_cron).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import * as A from "npm:astronomy-engine@2.1.19";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });
function uguali(a: string, b: string) {
  if (!a || a.length !== b.length) return false;
  let x = 0; for (let k = 0; k < a.length; k++) x |= a.charCodeAt(k) ^ b.charCodeAt(k);
  return x === 0;
}

// ── inizio dei conti (le prove li prendono da qui: supabase/prove/prova-cielo.ts) ──
const MIN = 60e3, ORA = 3600e3, GIORNO = 24 * ORA;
type Posto = { lat: number; lon: number; metri?: number; fuso: string };
type Notte = { da: number; a: number; mezzo: number };
/// `da`…`a`: quando si vede stanotte. `forza`: chi va detto per primo. `frase(t)`: com'è detta alle `t`.
type Evento = { id: string; forza: number; da: number; a: number; frase: (t: number) => string; corta: (t: number) => string };
const PUNTI = ["nord", "nord-est", "est", "sud-est", "sud", "sud-ovest", "ovest", "nord-ovest"];
const NOME: Record<string, string> = { Moon: "la Luna", Mercury: "Mercurio", Venus: "Venere", Mars: "Marte", Jupiter: "Giove", Saturn: "Saturno" };
/// Da quando si vedono, col Sole sotto di quanto e loro alti almeno quanto (gradi): la Luna e Venere anche nel chiarore, Marte e Saturno no.
const SI_VEDE: Record<string, [number, number]> = { Moon: [-2, 3], Venus: [-2, 3], Jupiter: [-3, 4], Mercury: [-5, 5], Mars: [-6, 6], Saturn: [-6, 6] };
/// Gli stessi sciami dell'app: la longitudine del Sole al massimo (J2000, International Meteor Organization), quante all'ora, e il punto da cui partono.
const SCIAMI: [string, number, number, number, number][] = [["Quadrantidi", 283.15, 80, 15.33, 49.7], ["Liridi", 32.32, 18, 18.07, 33.3], ["Eta Aquaridi", 45.5, 50, 22.53, -1],
  ["Perseidi", 140, 100, 3.2, 58], ["Orionidi", 208, 20, 6.33, 15.6], ["Geminidi", 262.2, 150, 7.47, 32.3]];
const maiu = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);
const svolta = (g: number) => ((g + 180) % 360 + 360) % 360 - 180;
const T = (ms: number) => new A.AstroTime(new Date(ms));
const osservatore = (p: Posto) => new A.Observer(p.lat, p.lon, p.metri ?? 120);
type Osservatore = ReturnType<typeof osservatore>;

/// Le ore come si dicono: «alle 3», «all'1:20», «dalle 22:40», «a mezzanotte».
function ore(p: Posto) {
  const f = new Intl.DateTimeFormat("en-GB", { timeZone: p.fuso, hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  /// Al cinque minuti più vicino: a voce «alle 22:40» si ricorda, «alle 22:38» no.
  const n = (ms: number, passo = 5) => { const q = passo * MIN, [h, m] = f.format(new Date(Math.round(ms / q) * q)).split(":").map(Number); return { h, m }; };
  const dopo = (ms: number, passo: number, mezzanotte: string, una: string, altre: string) => { const { h, m } = n(ms, passo);
    if (h === 0 && m === 0) return mezzanotte; const o = `${h}${m ? ":" + String(m).padStart(2, "0") : ""}`; return h === 1 ? una + o : altre + o; };
  return { alle: (ms: number, passo = 5) => dopo(ms, passo, "a mezzanotte", "all'", "alle "), dalle: (ms: number, passo = 5) => dopo(ms, passo, "da mezzanotte", "dall'", "dalle "),
    ora: (ms: number) => Number(f.format(new Date(ms)).slice(0, 2)) };
}
const giornoLocale = (ms: number, p: Posto) => new Intl.DateTimeFormat("sv-SE", { timeZone: p.fuso }).format(new Date(ms));

/// Dove sta un corpo: azimut e altezza.
function posto(b: string, ms: number, o: Osservatore) {
  const t = T(ms), q = A.Equator(b as any, t, o, true, true), h = A.Horizon(t, o, q.ra, q.dec, "normal");
  return { az: h.azimuth, alt: h.altitude };
}
/// Quanti gradi ci sono fra due punti del cielo, come li si vede da qui.
const distanza = (a: { az: number; alt: number }, b: { az: number; alt: number }) => { const G = Math.PI / 180;
  return Math.acos(Math.max(-1, Math.min(1, Math.sin(a.alt * G) * Math.sin(b.alt * G) + Math.cos(a.alt * G) * Math.cos(b.alt * G) * Math.cos((a.az - b.az) * G)))) / G; };
const verso = (az: number) => PUNTI[Math.round(((az % 360) + 360) % 360 / 45) % 8];

/// La notte in cui si è (o quella che comincia al prossimo tramonto, se è giorno): dal tramonto all'alba. Nil dove il Sole non tramonta o non sorge.
function notteDi(ms: number, o: Osservatore): Notte | null {
  const s = A.Body.Sun, giorno = posto("Sun", ms, o).alt > -.3;
  const t = giorno ? A.SearchRiseSet(s, o, -1, new Date(ms), 1) : A.SearchRiseSet(s, o, -1, new Date(ms), -1);
  if (!t) return null;
  const a = A.SearchRiseSet(s, o, 1, t, 1);
  if (!a) return null;
  const da = +t.date, fine = +a.date;
  return { da, a: fine, mezzo: (da + fine) / 2 };
}

/// Il pezzo più lungo della notte in cui `si` è vero (ogni dieci minuti).
function tratto(n: Notte, si: (ms: number) => boolean) {
  let meglio: { da: number; a: number } | null = null, da = -1, ultimo = -1;
  for (let t = n.da; ; t += 10 * MIN) {
    const dentro = t <= n.a;
    if (dentro && si(t)) { if (da < 0) da = t; ultimo = t; }
    else if (da >= 0) { if (!meglio || ultimo - da > meglio.a - meglio.da) meglio = { da, a: ultimo }; da = -1; }
    if (!dentro) return meglio;
  }
}

/// «già in cielo a est», «dalle 22:40 a est», «dalle 18:10 alle 19:30 a ovest».
function quando(f: { da: number; a: number }, n: Notte, t: number, dove: (ms: number) => number, h: ReturnType<typeof ore>) {
  const su = f.da <= t + 12 * MIN, resta = f.a >= n.a - 75 * MIN, qui = `a ${verso(dove(Math.max(t, f.da)))}`;
  if (su) return resta ? `già in cielo ${qui}` : `già in cielo ${qui}, fino ${h.alle(f.a)}`;
  return resta ? `${h.dalle(f.da)} ${qui}` : `${h.dalle(f.da)} ${h.alle(f.a)}, ${qui}`;
}
/// Stasera, stanotte o domattina: secondo quando si comincia a vedere.
const che = (da: number, h: ReturnType<typeof ore>) => { const x = h.ora(da); return x >= 12 && x < 23 ? "stasera" : x >= 4 && x < 12 ? "domattina" : "stanotte"; };

/// Gli eventi di una notte, dal più forte.
function eventiDi(n: Notte, p: Posto): Evento[] {
  const o = osservatore(p), h = ore(p), E: Evento[] = [];
  const sole = new Map<number, number>(), altSole = (t: number): number => { const c = sole.get(t); if (c !== undefined) return c; const v: number = posto("Sun", t, o).alt; sole.set(t, v); return v; };
  const vicino = (t: number) => Math.abs(t - n.mezzo) <= 12 * ORA;                        // di ogni evento c'è una notte sola: la più vicina

  // le stelle cadenti: la notte del massimo, nelle ore in cui il punto da cui partono è alto e fuori è buio
  for (const [nome, l, zhr, ra, dec] of SCIAMI) {
    const vuole = (l + (n.mezzo - 946728e6) / (365.25 * GIORNO) * .013969) % 360, manca = svolta(vuole - A.SunPosition(new Date(n.mezzo)).elon);
    if (Math.abs(manca) > 2) continue;
    const r = A.SearchSunLongitude(vuole, new Date(n.mezzo - 3 * GIORNO), 6);
    if (!r || !vicino(+r.date)) continue;
    const alta = (t: number) => A.Horizon(T(t), o, ra, dec, "normal").altitude;
    let cima = 0; tratto(n, (t) => { if (altSole(t) < -12) cima = Math.max(cima, alta(t)); return false; });
    if (cima < 12) continue;
    const f = tratto(n, (t) => altSole(t) < -12 && alta(t) > Math.min(cima * .7, 40));
    if (!f || f.a - f.da < 30 * MIN) continue;
    const m = (f.da + f.a) / 2, luna = A.Illumination(A.Body.Moon, T(m)).phase_fraction, disturba = luna > .55 && posto("Moon", m, o).alt > 8;
    const sera = f.da <= n.da + 2.2 * ORA, meglio = f.a >= n.a - 2.6 * ORA ? `il meglio ${h.dalle(f.da, 30)} all'alba` : `il meglio ${h.dalle(f.da, 30)} ${h.alle(f.a, 30)}`;
    const tante = zhr > 40 && cima > 30;                                                  // lo stesso numero che dice l'app
    E.push({ id: `sciame-${nome}`, forza: tante ? 3 : 2, da: f.da, a: f.a,
      frase: () => `stanotte le ${nome}, stelle cadenti: ${sera && f.a >= n.a - 2.6 * ORA ? "tutta la notte" : meglio}${disturba ? ", ma con la Luna in cielo se ne vedono poche" : tante ? `, fino a ${zhr} all'ora lontano dalle luci` : ""}`,
      corta: () => `ci sono anche le ${nome}, stelle cadenti: ${meglio}` });
  }

  // gli incontri: come nell'app, a meno di due gradi e mezzo e lontani dal Sole; la notte è quella in cui, col buio, si vedono più vicini
  const B = ["Moon", "Mercury", "Venus", "Mars", "Jupiter", "Saturn"], passi = 72;
  const v = B.map((b) => Array.from({ length: passi + 1 }, (_, k) => { const g = A.GeoVector(b as any, T(n.mezzo + (k - passi / 2) * ORA), true), q = Math.hypot(g.x, g.y, g.z); return [g.x / q, g.y / q, g.z / q]; }));
  const fra = (x: number[], y: number[]) => Math.acos(Math.max(-1, Math.min(1, x[0] * y[0] + x[1] * y[1] + x[2] * y[2]))) * 180 / Math.PI;
  for (let i = 0; i < B.length; i++) for (let j = i + 1; j < B.length; j++) for (let k = 1; k < passi; k++) {
    const x = fra(v[i][k], v[j][k]);
    if (x > 2.5 || x > fra(v[i][k - 1], v[j][k - 1]) || x >= fra(v[i][k + 1], v[j][k + 1])) continue;
    const t = n.mezzo + (k - passi / 2) * ORA;
    if (A.AngleFromSun(B[j] as any, T(t)) < 18) continue;
    // quanto sono vicini quando si vedono, stanotte e nelle notti accanto: vince la più vicina
    const [s1, a1] = SI_VEDE[B[i]], [s2, a2] = SI_VEDE[B[j]];
    const guarda = (q: Notte) => { let sep = 99; const buio = q === n ? altSole : (s: number) => posto("Sun", s, o).alt;
      const f = tratto(q, (s) => { if (buio(s) > Math.min(s1, s2)) return false; const a = posto(B[i], s, o), b = posto(B[j], s, o); if (a.alt < a1 || b.alt < a2) return false;
        sep = Math.min(sep, distanza(a, b)); return true; });
      return { sep, f }; };
    const qui = guarda(n), accanto = [-1, 1].map((d) => notteDi(n.mezzo + d * GIORNO, o)).filter((q): q is Notte => !!q && Math.abs(q.mezzo - t) < 26 * ORA).map((q) => guarda(q).sep);
    if (!qui.f || qui.f.a - qui.f.da < 20 * MIN || qui.sep > (i === 0 ? 5 : 3) || accanto.some((s) => s < qui.sep - 1e-6)) continue;
    const f = qui.f, d = Math.round(qui.sep), chi = `${NOME[B[i]]} è ${d <= 2 ? "accanto" : i === 0 || B[i] === "Venus" ? "vicina" : "vicino"} a ${NOME[B[j]]}`, lontano = qui.sep < .35 ? "quasi a toccarsi" : qui.sep < .75 ? "a mezzo grado" : d <= 1 ? "a un grado" : `a ${["", "", "due", "tre", "quattro", "cinque"][d]} gradi`;
    const q = (s: number) => quando(f, n, s, (w) => posto(B[j], w, o).az, h);
    E.push({ id: `incontro-${B[i]}-${B[j]}`, forza: 2, da: f.da, a: f.a, frase: (s) => `${che(Math.max(s, f.da), h)} ${chi}, ${lontano}: ${q(s)}`, corta: (s) => `${maiu(chi)}, ${lontano}: ${q(s)}` });
  }

  // un pianeta al massimo (opposizione)
  for (const b of ["Mars", "Jupiter", "Saturn"]) {
    const r = A.SearchRelativeLongitude(b as any, 0, new Date(n.mezzo - 2 * GIORNO));
    if (!vicino(+r.date)) continue;
    const f = tratto(n, (t) => altSole(t) < -4 && posto(b, t, o).alt > 8);
    if (!f) continue;
    const q = (s: number) => quando(f, n, s, (w) => posto(b, w, o).az, h);
    E.push({ id: `massimo-${b}`, forza: 2, da: f.da, a: f.a, frase: (s) => `stanotte ${NOME[b]} è al massimo, il più vicino e luminoso dell'anno: ${q(s)}`, corta: (s) => `${NOME[b]} è al massimo: ${q(s)}` });
  }

  // le eclissi di Luna: con la Luna abbastanza alta, come nell'app
  let eclissi = false;
  const l = A.SearchLunarEclipse(new Date(n.mezzo - 1.2 * GIORNO)), al = +l.peak.date;
  if (al > n.da - ORA && al < n.a + ORA && posto("Moon", al, o).alt > 5) {
    eclissi = true;
    const p1 = al - l.sd_partial * MIN, p2 = al + l.sd_partial * MIN, t1 = al - l.sd_total * MIN, t2 = al + l.sd_total * MIN;
    // il 31 dicembre 2028 la Luna sorge già in ombra: quando l'avviso arriva è cominciata
    const q = (s: number) => l.kind === "total" ? `eclissi totale di Luna: ${p1 < s ? "è già cominciata" : `comincia ${h.alle(p1)}`}, tutta rossa ${t1 < s ? "" : h.dalle(t1) + " "}${t1 < s ? "fino " : ""}${h.alle(t2)}`
      : l.kind === "partial" ? `eclissi parziale di Luna: ${p1 < s ? "fino" : h.dalle(p1)} ${h.alle(p2)}, il massimo ${h.alle(al)}` : `eclissi di Luna in penombra: ${h.alle(al)} la Luna si scurisce appena`;
    E.push({ id: "eclissi-Luna", forza: l.kind === "penumbral" ? 1 : 4, da: l.kind === "penumbral" ? al - 30 * MIN : p1, a: l.kind === "penumbral" ? al + 30 * MIN : p2,
      frase: (s) => `${che(l.kind === "penumbral" ? al : p1, h)} ${q(s)}`, corta: (s) => maiu(q(s)) });
  }

  // la Luna piena
  if (!eclissi) {
    const r = A.SearchMoonPhase(180, new Date(n.mezzo - 2 * GIORNO), 4);
    const f = r && vicino(+r.date) ? tratto(n, (t) => posto("Moon", t, o).alt > 4) : null;
    if (f) { const q = (s: number) => quando(f, n, s, (w) => posto("Moon", w, o).az, h); E.push({ id: "luna-piena", forza: 1, da: f.da, a: f.a, frase: (s) => `stasera è Luna piena: ${q(s)}`, corta: () => "È anche Luna piena" }); }
  }

  // l'eclissi di Sole di domani
  const s = A.SearchLocalSolarEclipse(new Date(n.a - 3 * ORA), o), pi = +s.peak.time.date, p1 = +s.partial_begin.time.date, p2 = +s.partial_end.time.date;
  if (p1 < n.da + GIORNO && p2 > n.a && (s.peak.altitude > 1 || s.partial_begin.altitude > 1 || s.partial_end.altitude > 1)) {
    const c = Math.round(s.obscuration * 100), da = Math.max(p1, n.a);
    E.push({ id: "eclissi-Sole", forza: 5, da, a: Math.min(p2, n.da + GIORNO),
      frase: () => `domani eclissi di Sole: ${s.partial_begin.altitude > 0 ? `comincia ${h.alle(da)}` : "sorge già coperto"}, ${s.peak.altitude > 1 ? `${h.alle(pi)} è coperto al ${c} per cento` : "e tramonta coperto"}. Mai guardarla senza gli occhiali da eclissi`,
      corta: () => `Domani c'è un'eclissi di Sole ${h.alle(pi)}: mai guardarla senza gli occhiali da eclissi` });
  }
  return E.sort((a, b) => b.forza - a.forza || a.da - b.da);
}

/// Quando dirlo: dieci minuti prima che si veda, dopo il tramonto (e non prima delle 18:30, a meno che non finisca presto o sia un'eclissi già
/// cominciata), al più tardi alle 21:30.
function quandoDirlo(e: Evento, n: Notte, p: Posto) {
  const h = (ore24: number, minuti: number) => { const g = giornoLocale(n.da, p); let t = Date.parse(`${g}T${String(ore24).padStart(2, "0")}:${String(minuti).padStart(2, "0")}:00Z`);
    // l'ora del posto: si toglie lo scarto dal tempo universale, com'è quel giorno
    const z = new Intl.DateTimeFormat("en-GB", { timeZone: p.fuso, hour: "2-digit", minute: "2-digit", day: "2-digit", month: "2-digit", year: "numeric", hourCycle: "h23" }).formatToParts(new Date(t));
    const x = Object.fromEntries(z.map((q) => [q.type, q.value])); t -= Date.parse(`${x.year}-${x.month}-${x.day}T${x.hour}:${x.minute}:00Z`) - t; return t; };
  const buio = n.da + 15 * MIN, sera = Math.max(buio, h(18, 30)), tardi = Math.max(h(21, 30), buio);
  if (e.id === "eclissi-Luna" && e.da < sera) return Math.max(n.da + 5 * MIN, e.da - 10 * MIN);
  const presto = e.a < sera + 45 * MIN && e.da < sera;                                     // finisce presto: si avvisa appena il Sole è sotto
  return Math.min(tardi, Math.max(presto ? buio : sera, e.da - 10 * MIN));
}

type OraMeteo = { ms: number; quanto: number };
/// Le nuvole nelle ore in cui si vede (0 sereno, 1 coperto): le stesse soglie dell'app.
function nuvoleDi(v: OraMeteo[], da: number, a: number, p: Posto, domani = false, dopo = false): string {
  const h = ore(p), x = v.filter((q) => q.ms > da - ORA && q.ms < a && Number.isFinite(q.quanto)).sort((q, r) => q.ms - r.ms);
  if (!x.length) return "";
  const media = x.reduce((s, q) => s + q.quanto, 0) / x.length;
  const chi = domani ? "Domani a quell'ora il cielo" : dopo ? "A quell'ora il cielo" : "Il cielo";
  if (domani) return `${chi} ${media < .35 ? "è sereno" : media < .75 ? "però è nuvoloso" : "però è coperto"}`;
  let inizio = 0, lungo = 0;
  for (let i = 0; i < x.length;) { let j = i; while (j < x.length && x[j].quanto < .35) j++; if (j - i > lungo) { inizio = i; lungo = j - i; } i = Math.max(j, i + 1); }
  if (lungo === x.length) return `${chi} è sereno`;
  if (lungo === 0 || (lungo === 1 && x.length > 2)) return `${chi} però è ${media >= .75 ? "coperto" : "nuvoloso"}`;
  if (inizio === 0) return `Sereno fino ${h.alle(x[lungo].ms, 60)}`;
  if (inizio + lungo === x.length) return `Sereno ${h.dalle(x[inizio].ms, 60)}`;
  return `Sereno ${h.dalle(x[inizio].ms, 60)} ${h.alle(x[inizio + lungo].ms, 60)}`;
}

/// La frase intera: il più forte, un secondo se c'è, le nuvole.
function componi(E: Evento[], t: number, nuvole: string) {
  return [`Sir, ${E[0].frase(t)}`, ...(E[1] ? [maiu(E[1].corta(t))] : []), ...(nuvole ? [nuvole] : [])].map((s) => s + ".").join(" ");
}
/// L'avviso di una notte: cosa, quando (uno solo a sera: parte per il primo che si vede, e comincia dal più forte). Nil se non c'è niente.
function avvisoDi(n: Notte, p: Posto, dette: Record<string, unknown> = {}) {
  const E = eventiDi(n, p).filter((e) => !dette[`${e.id}:${giornoLocale(n.da, p)}`]);
  return E.length ? { E, alle: Math.min(...E.map((e) => quandoDirlo(e, n, p))), sera: giornoLocale(n.da, p) } : null;
}
// ── fine dei conti ──

/// Dove si trova: l'ultima posizione dell'iPhone (gli eventi cambiano poco di città in città); senza, Milano. Fuori dall'Italia l'ora è quella del posto.
async function doveSono(): Promise<Posto> {
  const { data } = await db.from("jarvis_posizione").select("lat, lon").eq("dispositivo", "iphone").order("quando", { ascending: false }).limit(1);
  const lat = Number(data?.[0]?.lat ?? 45.4642), lon = Number(data?.[0]?.lon ?? 9.19);
  return { lat, lon, fuso: await fusoDi(lat, lon) };
}
async function fusoDi(lat: number, lon: number) {
  if (lat > 35 && lat < 48 && lon > 6 && lon < 19) return "Europe/Rome";
  try {
    const r = await fetch(`https://api.open-meteo.com/v1/forecast?latitude=${lat.toFixed(2)}&longitude=${lon.toFixed(2)}&timezone=auto&forecast_days=1`, { signal: AbortSignal.timeout(5000) });
    const f = String((await r.json())?.timezone ?? ""); new Intl.DateTimeFormat("it-IT", { timeZone: f }); return f || "Europe/Rome";
  } catch { return "Europe/Rome"; }
}

/// Le nuvole ora per ora da Apple Meteo, con la chiave che usa già il cervello (WEATHERKIT_P8). Se non risponde, l'avviso parte senza.
async function nuvoleVere(p: Posto, da: number, a: number): Promise<OraMeteo[]> {
  try {
    const p8 = (Deno.env.get("WEATHERKIT_P8") ?? "").replace(/-----[A-Z ]+-----/g, "").replace(/\s+/g, "");
    if (!p8) return [];
    const squadra = "CKHH4HMH7R", servizio = "it.discosizer.jarvis.meteo", b64 = (b: Uint8Array | string) => btoa(typeof b === "string" ? b : String.fromCharCode(...b)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
    const chiave = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(p8), (c) => c.charCodeAt(0)), { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
    const ora = Math.floor(Date.now() / 1000), testa = b64(JSON.stringify({ alg: "ES256", kid: "NH8DBGRS2P", id: `${squadra}.${servizio}` })), dati = b64(JSON.stringify({ iss: squadra, iat: ora, exp: ora + 1200, sub: servizio }));
    const firma = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, chiave, new TextEncoder().encode(`${testa}.${dati}`)));
    const u = `https://weatherkit.apple.com/api/v1/weather/it/${p.lat.toFixed(4)}/${p.lon.toFixed(4)}?dataSets=forecastHourly&timezone=${encodeURIComponent(p.fuso)}` +
      `&hourlyStart=${new Date(da - ORA).toISOString().slice(0, 19)}Z&hourlyEnd=${new Date(a + ORA).toISOString().slice(0, 19)}Z`;
    const r = await fetch(u, { headers: { Authorization: `Bearer ${testa}.${dati}.${b64(firma)}` }, signal: AbortSignal.timeout(8000) });
    if (!r.ok) { console.error(`jarvis-cielo, Apple Meteo ${r.status}`); return []; }
    return (((await r.json()) as any)?.forecastHourly?.hours ?? []).map((q: any) => ({ ms: Date.parse(q.forecastStart), quanto: Number(q.cloudCover) }));
  } catch (e) { console.error("jarvis-cielo, nuvole:", (e as Error).message); return []; }
}

/// Il giro di ogni dieci minuti.
async function giro() {
  const p = await doveSono(), ora = Date.now();
  if (posto("Sun", ora, osservatore(p)).alt > -.3) return { manda: false, motivo: "è giorno" };
  const { data: c, error } = await db.from("jarvis_cache").select("valore").eq("chiave", "cielo").maybeSingle();
  if (error) return { manda: false, motivo: "database: " + error.message };              // senza sapere cos'ho già detto non si manda niente
  const stato: { spento?: boolean; sera?: string; dette?: Record<string, string>; ultimo?: unknown } = c?.valore ?? {};
  if (stato.spento) return { manda: false, motivo: "avvisi del cielo spenti" };
  const n = notteDi(ora, osservatore(p));
  if (!n) return { manda: false, motivo: "qui il Sole non tramonta" };
  const sera = giornoLocale(n.da, p);
  if (stato.sera === sera) return { manda: false, motivo: "già detto stasera" };
  if (ora - n.da > 7 * ORA) return { manda: false, motivo: "notte fonda" };
  const a = avvisoDi(n, p, stato.dette);
  if (!a) return { manda: false, motivo: "stasera niente" };
  if (ora < a.alle) return { manda: false, motivo: "più tardi", eventi: a.E.map((e) => e.id), alle: new Date(a.alle).toISOString() };
  // passata da troppo (server fermo, telefono senza posizione): se si vede ancora si dice, se no si lascia
  if (ora > a.alle + 2 * ORA || (ora > a.E[0].a - 10 * MIN)) return { manda: false, motivo: "troppo tardi", eventi: a.E.map((e) => e.id) };
  const da = Math.max(ora, a.E[0].da), fine = Math.min(a.E[0].a, da + 9 * ORA);
  const testo = componi(a.E, ora, nuvoleDi(await nuvoleVere(p, da, fine), da, fine, p, a.E[0].id === "eclissi-Sole", da > ora + 2 * ORA));
  const adesso = new Date().toISOString(), dette = { ...(stato.dette ?? {}) };
  for (const e of a.E) dette[`${e.id}:${sera}`] = adesso;
  for (const k in dette) if (Date.parse(dette[k]) < ora - 40 * GIORNO) delete dette[k];
  const salva = (v: unknown) => db.from("jarvis_cache").upsert({ chiave: "cielo", valore: v, aggiornato: new Date().toISOString() });
  // prima si segna, poi si manda: se la risposta si perde per strada, meglio un avviso solo che due
  const segnato = await salva({ ...stato, sera, dette, ultimo: { quando: adesso, testo, eventi: a.E.map((e) => e.id) } });
  if (segnato.error) return { manda: false, motivo: "database: " + segnato.error.message };
  let esito: any = {};
  try {
    const r = await fetch(`${Deno.env.get("SUPABASE_URL")}/functions/v1/jarvis-briefing`, {
      method: "POST", signal: AbortSignal.timeout(40_000), headers: { "content-type": "application/json", "x-jarvis-token": Deno.env.get("JARVIS_TOKEN") ?? "" },
      body: JSON.stringify({ titolo: "Cielo", testo }),
    });
    esito = await r.json().catch(() => ({ errore: `jarvis-briefing ${r.status}` }));
    if (!(Number(esito.inviate) > 0)) { await salva(stato); return { manda: false, motivo: "la notifica non è partita: si riprova", esito, testo }; }
  } catch (e) { esito = { errore: (e as Error).message }; }                                 // non si sa se è arrivata: resta segnata
  return { manda: true, testo, eventi: a.E.map((e) => e.id), esito };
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
  const corpo: any = await req.json().catch(() => ({}));
  try {
    if (corpo?.anteprima === true) {
      const qui = await doveSono(), lat = Number(corpo.lat ?? qui.lat), lon = Number(corpo.lon ?? qui.lon);
      const p: Posto = { lat, lon, fuso: await fusoDi(lat, lon) }, o = osservatore(p), v: unknown[] = [];
      const da = /^\d{4}-\d\d-\d\d$/.test(String(corpo.da ?? "")) ? Date.parse(`${corpo.da}T12:00:00Z`) - lon * 4 * MIN : Date.now();
      for (let g = 0; g < Math.min(31, Math.max(1, Number(corpo.giorni) || 14)); g++) {
        const n = notteDi(da + g * GIORNO, o), a = n && avvisoDi(n, p);
        if (a) v.push({ sera: a.sera, alle: new Intl.DateTimeFormat("it-IT", { timeZone: p.fuso, hour: "2-digit", minute: "2-digit" }).format(new Date(a.alle)), eventi: a.E.map((e) => e.id), testo: componi(a.E, a.alle, "") });
      }
      const n = corpo.nuvole === true ? notteDi(Date.now(), o) : null, m = n ? await nuvoleVere(p, Math.max(Date.now(), n.da), n.a) : [];
      return json({ fuso: p.fuso, avvisi: v, ...(n ? { nuvole: { ore: m.length, frase: nuvoleDi(m, Math.max(Date.now(), n.da), n.a, p) } } : {}) });
    }
    if (corpo?.giro === true) return json(await giro());
    return json({ errore: "cosa?" }, 400);
  } catch (e) { return json({ errore: (e as Error).message }, 500); }
});
