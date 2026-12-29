/* CIELO · il motore (29 dic 2026): dove sta ogni astro adesso, quando si vede, cosa succede nelle prossime notti, e cosa ne dice JARVIS.
   Conti: Astronomy Engine di Don Cross (MIT), gli stessi in C per l'app; niente rete. Le posizioni sono state confrontate con
   un'altra libreria (PyEphem): scarto massimo 0,02 gradi. Niente schermo qui dentro: solo numeri e frasi (si prova da solo). */
window.CIELO = (() => {
  "use strict";
  const A = window.Astronomy, D = window.CIELO_DATI, T = window.CIELO_TESTI, SAT = window.CIELO_SAT, G = Math.PI / 180, ORA = 3600e3, GIORNO = 24 * ORA;
  const LUOGO = { nome: "Milano", lat: 45.4642, lon: 9.19, h: 120 };
  const OSS = new A.Observer(LUOGO.lat, LUOGO.lon, LUOGO.h);
  const N = D.s.length / 5, V0 = new Float64Array(N * 3), H = new Float32Array(N * 3), MAG = new Float32Array(N), TINTA = new Float32Array(N), AL = new Float32Array(N);
  for (let i = 0; i < N; i++) { const a = D.s[i * 5] / 1000 * G, d = D.s[i * 5 + 1] / 1000 * G; V0[i * 3] = Math.cos(d) * Math.cos(a); V0[i * 3 + 1] = Math.cos(d) * Math.sin(a); V0[i * 3 + 2] = Math.sin(d);
    MAG[i] = D.s[i * 5 + 2] / 100; TINTA[i] = D.s[i * 5 + 3] / 100; AL[i] = D.s[i * 5 + 4]; }
  const nomeIt = (n) => T.NOMI[n] ?? n, STELLA = {}, NOME = {};
  for (const i in D.n) { const n = nomeIt(D.n[i]); if (!n) continue; NOME[i] = n; STELLA[n] = +i; }
  // la cintura di Orione: il catalogo (Hipparcos) la misura male; qui la distanza dell'associazione, circa 1.200 anni luce
  for (const n of ["Alnilam", "Alnitak", "Mintaka"]) if (STELLA[n] !== undefined) AL[STELLA[n]] = 1200;
  // le figure: segmenti di stelle, le stelle senza doppioni, dalla più luminosa
  const FIG = {}; for (const k in D.l) { const s = [...new Set(D.l[k].flat())].sort((a, b) => MAG[a] - MAG[b]); FIG[k] = { linee: D.l[k], stelle: s }; }
  const CENTRO0 = {}; for (const k in D.c) { const [a, d] = D.c[k]; CENTRO0[k] = [Math.cos(d * G) * Math.cos(a * G), Math.cos(d * G) * Math.sin(a * G), Math.sin(d * G)]; }
  const CORPI = ["Sun", "Mercury", "Venus", "Moon", "Mars", "Jupiter", "Saturn", "Uranus", "Neptune"], INVISIBILI = { Uranus: 1, Neptune: 1 };   // gli ultimi due a occhio nudo non si vedono
  // i satelliti: le orbite di giornata (nella prova quelle del file), e da dove si guarda
  const ORBITE = {}; for (const e of window.CIELO_ORBITE || []) ORBITE[e[0]] = Object.assign(SAT.orbita(e), SAT.chiE(e[0], e[1], e[2])); const QUI = SAT.posto0(LUOGO.lat, LUOGO.lon, LUOGO.h / 1000), CASE = [25544, 48274];

  // ── le parole ──
  const maiu = (s) => s.charAt(0).toUpperCase() + s.slice(1), minu = (s) => s.charAt(0).toLowerCase() + s.slice(1);
  const con = (art, n) => (art ? (art.endsWith("'") ? art + n : art + " " + n) : n);
  const PREP = { il: ["nel", "del", "dal"], lo: ["nello", "dello", "dallo"], la: ["nella", "della", "dalla"], "l'": ["nell'", "dell'", "dall'"], i: ["nei", "dei", "dai"], le: ["nelle", "delle", "dalle"], "": ["in", "di", "da"] };
  const prep = (q, art, n) => { const p = PREP[art][q]; return p.endsWith("'") ? p + n : p + " " + n; };
  const nel = (k) => prep(0, T.COST[k][1], T.COST[k][0]), ilC = (k) => con(T.COST[k][1], T.COST[k][0]), ilP = (b) => con(T.PIAN[b][1], T.PIAN[b][0]);
  const plur = (o) => o.tipo === "costellazione" && /^(i|le)$/.test(T.COST[o.id][1]), sta = (k) => (/^(i|le)$/.test(T.COST[k][1]) ? "stanno" : "sta");
  const PUNTI = ["nord", "nord-est", "est", "sud-est", "sud", "sud-ovest", "ovest", "nord-ovest"], SIGLE = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"];
  const ott = (az) => Math.round(((az % 360) + 360) % 360 / 45) % 8, verso = (az) => PUNTI[ott(az)], aVerso = (az) => { const p = verso(az); return /^[eo]/.test(p) ? "a " + p : "a " + p; };
  const FU = { timeZone: "Europe/Rome" }, ora = (d) => new Date(d).toLocaleTimeString("it-IT", { ...FU, hour: "2-digit", minute: "2-digit" });
  const oraVoce = (d) => { const o = ora(d).replace(/^0/, ""); return /^1:/.test(o) ? "all'" + o : "alle " + o; }, daOra = (d) => { const o = ora(d).replace(/^0/, ""); return /^1:/.test(o) ? "dall'" + o : "dalle " + o; };
  const giornoDi = (d) => new Date(d).toLocaleDateString("it-IT", { ...FU, day: "numeric", month: "long" }).replace(/^1 /, "primo "), elide = (g) => /^(8|11)\b/.test(g), ilG = (d) => { const g = giornoDi(d); return (elide(g) ? "l'" : "il ") + g; }, delG = (d) => { const g = giornoDi(d); return (elide(g) ? "dell'" : "del ") + g; }, sigG = (d) => new Date(d).toLocaleDateString("it-IT", { ...FU, weekday: "short", day: "numeric", month: "short" }).replace(/\./g, "").toUpperCase();
  const oraN = (d) => +new Date(d).toLocaleTimeString("it-IT", { ...FU, hour: "2-digit" }).slice(0, 2), diNotte = (d) => oraN(d) >= 18 || oraN(d) < 7;
  // «la notte fra il 3 e il 4 gennaio»
  const notteDi = (d) => { if (!diNotte(d)) { const g = giornoDi(d); return `attorno al${elide(g) ? "l'" : " "}${g}`; } const a = oraN(d) < 12 ? +d - GIORNO : +d, b = a + GIORNO, x = ilG(a), y = ilG(b), mese = (s) => s.split(" ").pop(); return `la notte fra ${mese(x) === mese(y) ? x.replace(/ [a-z]+$/, "") : x} e ${y}`; };
  const annoDi = (d) => +new Date(d).toLocaleDateString("it-IT", { ...FU, year: "numeric" });
  const mila = (n) => Math.round(n).toLocaleString("it-IT", { useGrouping: "always" }), virg = (n, c = 1) => n.toFixed(c).replace(".", ",").replace(/,0$/, "");
  const lista = (v) => (v.length < 2 ? v.join("") : v.slice(0, -1).join(", ") + " e " + v[v.length - 1]);

  // ── adesso ──
  const S = { t: 0, T: null, M: null, pian: [], sole: 0, cost: {}, sat: [] };
  const ruota = (M, v) => [M[0] * v[0] + M[1] * v[1] + M[2] * v[2], M[3] * v[0] + M[4] * v[1] + M[5] * v[2], M[6] * v[0] + M[7] * v[1] + M[8] * v[2]];
  function matrice(Tm) { const R = A.Rotation_EQJ_HOR(Tm, OSS), b = (x, y, z) => A.RotateVector(R, new A.Vector(x, y, z, Tm)), X = b(1, 0, 0), Y = b(0, 1, 0), Z = b(0, 0, 1); return [X.x, Y.x, Z.x, X.y, Y.y, Z.y, X.z, Y.z, Z.z]; }   // nord, ovest, su
  const daAzAlt = (az, al) => [Math.cos(al * G) * Math.cos(az * G), -Math.cos(al * G) * Math.sin(az * G), Math.sin(al * G)];
  const azAlt = (v) => ({ az: (Math.atan2(-v[1], v[0]) / G + 360) % 360, alt: Math.asin(Math.max(-1, Math.min(1, v[2]))) / G });
  const angolo = (a, b) => Math.acos(Math.max(-1, Math.min(1, a[0] * b[0] + a[1] * b[1] + a[2] * b[2]))) / G;
  function corpo(b, Tm) { const e = A.Equator(b, Tm, OSS, true, true), h = A.Horizon(Tm, OSS, e.ra, e.dec, null); return { az: h.azimuth, alt: h.altitude }; }
  function aggiorna(ms) {
    S.t = ms; S.T = new A.AstroTime(new Date(ms)); S.M = matrice(S.T); const M = S.M;
    for (let i = 0; i < N * 3; i += 3) { const x = V0[i], y = V0[i + 1], z = V0[i + 2]; H[i] = M[0] * x + M[1] * y + M[2] * z; H[i + 1] = M[3] * x + M[4] * y + M[5] * z; H[i + 2] = M[6] * x + M[7] * y + M[8] * z; }
    for (const k in CENTRO0) S.cost[k] = ruota(M, CENTRO0[k]);
    S.pian = CORPI.map((b) => { const h = corpo(b, S.T), i = A.Illumination(b, S.T), g = A.GeoVector(b, S.T, true), q = A.EquatorFromVector(g);
      return { id: b, nome: T.PIAN[b][0], v: daAzAlt(h.az, h.alt), az: h.az, alt: h.alt, mag: i.mag, fase: i.phase_fraction, au: Math.hypot(g.x, g.y, g.z), anelli: i.ring_tilt, in: A.Constellation(q.ra, q.dec).symbol }; });
    pianeta("Moon").cresce = A.MoonPhase(S.T) < 180; S.sole = pianeta("Sun").alt; S.sat = inCielo(ms); return S; }
  // la costellazione (confini ufficiali) in cui cade un punto del cielo
  const J2 = (v) => { const M = S.M; return [M[0] * v[0] + M[3] * v[1] + M[6] * v[2], M[1] * v[0] + M[4] * v[1] + M[7] * v[2], M[2] * v[0] + M[5] * v[1] + M[8] * v[2]]; };
  const costellazioneIn = (v) => { const q = J2(v); return A.Constellation(((Math.atan2(q[1], q[0]) / G + 360) % 360) / 15, Math.asin(Math.max(-1, Math.min(1, q[2]))) / G).symbol; };

  // ── i satelliti: si vedono quando loro sono ancora al Sole e qui è buio ──
  const versoSole = (ms) => { const v = A.GeoVector("Sun", new A.AstroTime(new Date(ms)), true), l = Math.hypot(v.x, v.y, v.z); return [v.x / l, v.y / l, v.z / l]; };
  function satellite(o, ms, sole) { const p = SAT.posto(o, ms); if (!p) return null; const q = SAT.visto(p, QUI, ms); return { v: q.v, km: q.km, alt: Math.asin(q.v[2]) / G, luce: !sole || SAT.alSole(p, sole) }; }
  const BUIO = -6;                                                   // sotto i 6 gradi il cielo è abbastanza scuro
  function inCielo(ms) { if (S.sole > BUIO) return []; const s = versoSole(ms), out = []; for (const n in ORBITE) { const q = satellite(ORBITE[n], ms, s); if (q && q.alt > 5 && q.luce) out.push({ id: +n, nome: ORBITE[n].nome, v: q.v, alt: q.alt, km: q.km }); } return out; }
  // fra un conto e l'altro si muovono solo quelli già in cielo
  function muovi(ms) { for (const s of S.sat) { const q = satellite(ORBITE[s.id], ms); if (q) { s.v = q.v; s.alt = q.alt; s.km = q.km; } } }
  // i passaggi visibili di un satellite fra due momenti: da quando supera i 10 gradi (o esce dall'ombra) a quando ci ricasca, al secondo
  function passaggi(n, da, a, quanti = 99) { const o = ORBITE[n], P = [], passo = 30e3; if (!o) return P; let q = null, sT = -1e12, sole = null, buio = false, prima = 0; const vede = (t) => { const p = satellite(o, t, sole); return p && p.alt >= 10 && p.luce ? p : null; }, bordo = (giu, su) => { while (Math.abs(su - giu) > 1000) { const m = (giu + su) / 2; vede(m) ? (su = m) : (giu = m); } return su; }, chiudi = (t) => { if (q) { q.a = bordo(t, q.a); if (q.a - q.da >= 80e3) { q.punti = []; q.max = -90; const k = Math.max(8, Math.round((q.a - q.da) / 15e3)); for (let i = 0; i <= k; i++) { const u = q.da + (q.a - q.da) * i / k, z = azAlt(satellite(o, u).v); q.punti.push([u, z.alt, z.az]); if (z.alt > q.max) { q.max = z.alt; q.su = u; } } q.az0 = q.punti[0][2]; q.az1 = q.punti[k][2]; if (q.max >= 18) P.push(q); } } q = null; };
    for (let t = Math.ceil(da / passo) * passo; t <= a && P.length < quanti; t += passo) { if (t - sT >= 5 * 60e3) { sT = t; sole = versoSole(t); buio = altezza("Sun", t) < BUIO; if (!buio) { chiudi(t); t += 5 * 60e3 - passo; continue; } }
      const p = vede(t); if (p) { if (!q) q = { da: prima && t - prima <= passo ? bordo(prima, t) : t, id: +n }; q.a = t; prima = t; continue; } chiudi(t); prima = t; const g = satellite(o, t); if (g && g.alt < -25) { t += 4 * 60e3; } } if (q) chiudi(q.a + passo); return P; }
  const prossimo = (n, ms = S.t) => memo(`p${n}${Math.floor(ms / (30 * 60e3))}`, () => passaggi(n, ms - 6 * 60e3, ms + 7 * GIORNO, 3).filter((p) => p.a > ms - 60e3)[0] || null);
  // gli altri di stanotte, un po' alla volta (sono più di cento): finisce da solo mentre si guarda
  const NOTTATA = { chiave: "", voci: [], fatta: false }; function* nottata(ms = S.t) { const n = notte(ms), k = "n" + secchio(ms); if (NOTTATA.chiave === k) return; NOTTATA.chiave = k; NOTTATA.voci = []; NOTTATA.fatta = false; for (const id in ORBITE) { if (CASE.includes(+id)) continue; NOTTATA.voci.push(...passaggi(id, n.da - 60e3, Math.min(n.a, n.da + 15 * ORA), 2).filter((p) => p.max > 35)); yield; if (NOTTATA.chiave !== k) return; } NOTTATA.voci.sort((a, b) => a.da - b.da); NOTTATA.fatta = true; }

  // ── sorgere, tramontare, visibile ──
  const ricorda = {}; const memo = (k, fa) => (k in ricorda ? ricorda[k] : (ricorda[k] = fa()));
  const secchio = (ms) => Math.floor(ms / (10 * 60e3));
  function stellaFissa(i) { A.DefineStar("Star1", ((D.s[i * 5] / 1000 + 360) % 360) / 15, D.s[i * 5 + 1] / 1000, 1000); return "Star1"; }
  const MEZZO = {}; for (const k in FIG) { const v = [0, 0, 0]; for (const i of FIG[k].stelle) for (let j = 0; j < 3; j++) v[j] += V0[i * 3 + j]; const l = Math.hypot(...v) || 1; MEZZO[k] = v.map((q) => q / l); }
  function figuraFissa(k) { const v = MEZZO[k]; A.DefineStar("Star2", ((Math.atan2(v[1], v[0]) / G + 360) % 360) / 15, Math.asin(v[2]) / G, 1000); return "Star2"; }
  function giro(chi, dir, ms = S.t) { return memo(`g${chi}${dir}${secchio(ms)}`, () => { const b = typeof chi === "number" ? stellaFissa(chi) : FIG[chi] ? figuraFissa(chi) : chi, r = A.SearchRiseSet(b, OSS, dir, new Date(ms), 1.05); return r ? +r.date : null; }); }
  const altezza = (b, ms) => corpo(b, new A.AstroTime(new Date(ms))).alt;
  function soleA(gradi, dir, ms) { return memo(`s${gradi}${dir}${secchio(ms)}`, () => { const r = A.SearchAltitude("Sun", OSS, dir, new Date(ms), 2, gradi); return r ? +r.date : null; }); }
  // la notte di cui si parla: quella in corso, o la prossima
  function notte(ms = S.t) { const buio = altezza("Sun", ms) < -5; const da = buio ? ms : soleA(-5, -1, ms), a = soleA(-5, 1, da + 60e3); return { buio, da, a }; }
  // quando si vede un pianeta stanotte (più di 5 gradi sopra l'orizzonte)
  function finestra(b, n) { return memo(`f${b}${secchio(n.da)}`, () => { const P = 5 * 60e3; let q = null, su = -90, quando = 0; for (let t = n.da; t <= n.a; t += P) { const h = altezza(b, t); if (h < 5) { if (q) break; continue; } if (!q) q = { da: t }; q.a = t; if (h > su) { su = h; quando = t; } } if (!q || q.a - q.da < 20 * 60e3) return null; q.su = su; q.quando = quando; q.subito = q.da === n.da; q.finoAlba = n.a - q.a < 2 * P; q.gia = n.buio; return q; }); }

  // ── LA SCHEDA: titolo, sotto, tre righe ──
  const gradi = (x) => Math.round(x) + "°", colore = (bv) => 4600 * (1 / (.92 * bv + 1.7) + 1 / (.92 * bv + .62)), celsius = (k) => Math.round((k - 273) / 100) * 100;
  const nomeFase = (m) => { const f = m.fase; return f < .03 ? "nuova" : f > .97 ? "piena" : Math.abs(f - .5) < .05 ? (m.cresce ? "al primo quarto" : "all'ultimo quarto") : m.cresce ? "crescente" : "calante"; };
  const primaStella = (k) => FIG[k].stelle[0], ospiti = (k) => S.pian.filter((p) => p.in === k && p.id !== "Sun" && !INVISIBILI[p.id] && p.alt > 0);
  function tramonto(chi, al, corto) { if (al <= 0) { const s = giro(chi, 1); return s ? ["SORGE", ora(s)] : ["SORGE", "—"]; } const t = giro(chi, -1); return t ? ["TRAMONTA", ora(t)] : ["TRAMONTA", corto ? "MAI" : "mai"]; }
  const km = (au) => { const m = au * 149597870.7; return m > 1e9 ? virg(m / 1e9) + " miliardi di km" : m > 9e5 ? mila(m / 1e6) + " milioni di km" : mila(Math.round(m / 1000) * 1000) + " km"; };
  const viaggio = (au) => { const m = Math.round(au * 499.004784 / 60), h = Math.floor(m / 60), r = m % 60; return h ? `${h === 1 ? "un'ora" : h + " ore"}${r ? ` e ${r} minut${r === 1 ? "o" : "i"}` : ""}` : `${m} minut${m === 1 ? "o" : "i"}`; };   // il viaggio della luce
  const pianeta = (id) => S.pian.find((p) => p.id === id), dove = (az, al) => `${verso(az)} ${gradi(al)}`, FEMM = { Moon: 1, Venus: 1 };
  function vettore(o) { if (o.tipo === "pianeta") return pianeta(o.id).v; if (o.tipo === "stella") return [H[o.id * 3], H[o.id * 3 + 1], H[o.id * 3 + 2]]; if (o.tipo === "satellite") { const s = S.sat.find((q) => q.id === o.id); return s ? s.v : null; } return centroFigura(o.id); }
  function centroFigura(k) { const v = [0, 0, 0]; for (const i of FIG[k].stelle) { v[0] += H[i * 3]; v[1] += H[i * 3 + 1]; v[2] += H[i * 3 + 2]; } const l = Math.hypot(...v) || 1; return v.map((q) => q / l); }
  function nome(o) { return o.tipo === "pianeta" ? T.PIAN[o.id][0] : o.tipo === "stella" ? NOME[o.id] : o.tipo === "satellite" ? ORBITE[o.id].nome : T.COST[o.id][0]; }
  function scheda(o) {
    const h = azAlt(vettore(o) || [1, 0, 0]);
    if (o.tipo === "pianeta") { const p = pianeta(o.id), luna = o.id === "Moon";
      return { titolo: p.nome.toUpperCase(), sotto: luna ? `${nomeFase(p)} · ${Math.round(p.fase * 100)}%`.toUpperCase() : T.PIAN[o.id][2].toUpperCase(), righe: [["DISTANZA", luna ? mila(p.au * 149597870.7 / 1000) + " mila km" : (p.au > 6.684 ? virg(p.au * .1495978707) + " mld km" : mila(p.au * 149.5978707) + " mln km")], ["DOVE", dove(p.az, p.alt)], tramonto(o.id, p.alt)] }; }
    if (o.tipo === "stella") { const n = NOME[o.id], q = T.STELLE[n], ly = q ? q[0] : AL[o.id], k = q ? q[1] : colore(TINTA[o.id]);
      return { titolo: n.toUpperCase(), sotto: (q ? q[3] : nel(D.k[o.id])).toUpperCase(), righe: [["DISTANZA", ly ? anniLuce(ly) : "—"], ["CALORE", mila(celsius(k)) + " °C"], q ? ["GRANDEZZA", `${q[2] < 10 ? virg(q[2]) : mila(q[2])} Soli`] : ["LUCE", `${mila(D.u[o.id])} Soli`]] }; }
    if (o.tipo === "satellite") { const q = ORBITE[o.id], s = S.sat.find((p) => p.id === o.id), p = SAT.posto(q, S.t), r = p ? Math.hypot(...p) : 6800; return { titolo: q.nome.toUpperCase(), sotto: q.sotto, righe: [["QUOTA", mila(Math.round((r - 6371) / 10) * 10) + " km"], ["VELOCITÀ", mila(Math.round(Math.sqrt(398600.4 / r) * 36) * 100) + " km/h"], ["DOVE", s ? dove(h.az, h.alt) : "—"]] }; }
    const s = FIG[o.id].stelle.slice(0, 3).find((i) => NOME[i]) ?? primaStella(o.id); return { titolo: T.COST[o.id][0].toUpperCase(), sotto: T.COST[o.id][2].toUpperCase(), righe: [["DOVE", dove(h.az, h.alt)], NOME[s] ? ["STELLA", NOME[s]] : ["STELLE", String(FIG[o.id].stelle.length)], tramonto(o.id, h.alt)] }; }

  // ── L'ASTROSOFIA: la tradizione, detta come tradizione ──
  const zodiaco = (k) => T.ZOD[k];
  function senso(o) {
    if (o.tipo === "satellite") return { voce: "SENSO", testo: ORBITE[o.id].senso };
    if (INVISIBILI[o.id]) return { voce: "SENSO", testo: T.PIAN[o.id][6] };
    if (o.tipo === "pianeta") { const q = T.PIAN[o.id], p = pianeta(o.id), z = zodiaco(p.in); return { voce: "ASTROSOFIA", testo: `${maiu(q[4])}, ${q[5]}: ${q[6]}. ` + (z ? `Adesso attraversa ${ilC(p.in)}, che ${sta(p.in)} per ${z[0]}.` : `Adesso passa ${nel(p.in)}, fuori dalle dodici.`) }; }
    const k = o.tipo === "stella" ? D.k[o.id] : o.id, z = zodiaco(k); if (z) return { voce: "ASTROSOFIA", testo: `${maiu(sta(k))} per ${z[0]}. ${maiu(z[1])} che diventa ${z[2]}.` };
    return { voce: "SENSO", testo: T.COST[k][5] }; }
  function dettaSenso(o) {
    if (o.tipo === "satellite") return `Io la leggo così, Sir. ${ORBITE[o.id].senso}`; if (INVISIBILI[o.id]) return `L'astrosofia non lo conta fra i sette, Sir. ${T.PIAN[o.id][6]}`;
    if (o.tipo === "pianeta") { const q = T.PIAN[o.id], p = pianeta(o.id), z = zodiaco(p.in), chi = maiu(ilP(o.id)); let f = `Nell'astrosofia, Sir, ${ilP(o.id)} è ${q[6]}.`; if (z) f += ` Adesso attraversa ${ilC(p.in)}, che ${sta(p.in)} per ${z[0]}.`; if (o.id === "Moon" && z) f += ` Per il calendario di Maria Thun è giorno di ${z[3]}.`; return f; }
    const k = o.tipo === "stella" ? D.k[o.id] : o.id, z = zodiaco(k); if (z) return `Nell'astrosofia, Sir, ${ilC(k)} ${sta(k)} per ${z[0]}: ${z[1]} che diventa ${z[2]}.`;
    return `Io ${T.COST[k][1] === "i" ? "li" : T.COST[k][1] === "le" ? "le" : "la"} leggo così, Sir. ${T.COST[k][5]}`; }
  const MITI = { Sun: "Elio, che ogni giorno attraversa il cielo sul suo carro di fuoco.", Moon: "Selene, sul carro d'argento, innamorata del pastore Endimione.", Mercury: "Il messaggero degli dèi, con le ali ai piedi.", Venus: "La dea dell'amore, nata dalla schiuma del mare.", Mars: "Il dio della guerra; a Roma, prima ancora, dei campi.", Jupiter: "Il padre degli dèi, signore del fulmine.", Saturn: "Il dio del tempo e dei raccolti: sotto di lui l'età dell'oro.", Uranus: "Il Cielo in persona, padre dei Titani e nonno di Giove.", Neptune: "Il dio del mare: col tridente alza le onde e le calma." };
  const mito = (o) => (o.tipo === "pianeta" ? MITI[o.id] : o.tipo === "satellite" ? ORBITE[o.id].cosa : T.COST[o.tipo === "stella" ? D.k[o.id] : o.id][4]);

  // ── quello che dice JARVIS ──
  function detta(o, chiesto = "") {
    if (o.tipo === "pianeta") { const p = pianeta(o.id); if (o.id === "Moon") return `La Luna, Sir: ${nomeFase(p)}, illuminata al ${Math.round(p.fase * 100)} per cento, ${nel(p.in)}.`; if (o.id === "Sun") return "Il Sole, Sir. Non lo guardi senza protezione.";
      return /stella/i.test(chiesto) ? `Non è una stella, Sir: è ${p.nome}, ${nel(p.in)}. ${T.PIAN[o.id][3]}` : `${p.nome}, Sir, ${nel(p.in)}. ${T.PIAN[o.id][3]}`; }
    if (o.tipo === "stella") { const n = NOME[o.id], q = T.STELLE[n]; return `${n === "Polare" ? "La Polare" : n}, Sir, ${nel(D.k[o.id])}. ` + (q ? q[4] : lontana(o)); }
    if (o.tipo === "satellite") return `${maiu(ORBITE[o.id].dice)}, Sir. ${ORBITE[o.id].cosa}`;
    const os = ospiti(o.id).map((p) => ilP(p.id)); return `${maiu(ilC(o.id))}, Sir. ${T.COST[o.id][3]}` + (os.length ? ` Adesso ospita ${lista(os)}.` : ""); }
  const quantiLy = (ly) => (ly < 10 || (ly < 20 && ly % 1) ? virg(ly) : mila(ly >= 1000 ? Math.round(ly / 100) * 100 : ly >= 200 ? Math.round(ly / 10) * 10 : ly)), anniLuce = (ly) => quantiLy(ly) + " anni luce", partita = (ly) => { const a = annoDi(S.t) - ly; return ly < 100 ? `nel ${Math.round(a)}` : a > 0 ? `intorno al ${Math.round(a / 10) * 10}` : `${mila(ly)} anni fa`; };
  function lontana(o) { const n = NOME[o.id], ly = T.STELLE[n]?.[0] ?? AL[o.id]; return ly ? `La luce che vede è partita ${partita(ly)}.` : "La sua distanza non è ancora misurata bene."; }
  const estremi = (k) => { const d = FIG[k].stelle.map((i) => AL[i]).filter((x) => x > 0); return [Math.min(...d), Math.max(...d)]; };
  function dettaQuanto(o) {
    if (o.tipo === "pianeta") { const p = pianeta(o.id); return o.id === "Moon" ? `${mila(p.au * 149597870.7 / 1000)}mila chilometri, Sir: la sua luce ci mette poco più di un secondo.` : `${maiu(km(p.au)).replace("km", "chilometri")}, Sir: la sua luce ci mette ${viaggio(p.au)}.`; }
    if (o.tipo === "stella") { const ly = T.STELLE[NOME[o.id]]?.[0] ?? AL[o.id]; return ly ? `${maiu(anniLuce(ly))}, Sir. ${lontana(o)}` : "La distanza di questa non è misurata bene, Sir."; }
    if (o.tipo === "satellite") { const s = S.sat.find((p) => p.id === o.id), p = SAT.posto(ORBITE[o.id], S.t), h = Math.round((Math.hypot(...p) - 6371) / 10) * 10; return s ? `${maiu(mila(Math.round(s.km / 10) * 10))} chilometri da lei, Sir: vola a ${mila(h)} chilometri di quota.` : `Vola a ${mila(h)} chilometri di quota, Sir.`; } const [a, b] = estremi(o.id); return `Le sue stelle sono vicine solo a vederle, Sir: la prima è a ${anniLuce(a)}, l'ultima a ${quantiLy(b)}.`; }

  // ── POSIZIONE: dov'è, quanto è lontana, e il giro che fa in cielo ──
  // la strada in cielo: da quando sorge a quando tramonta (o un giorno intero, se non tramonta mai). Per un satellite, il passaggio
  function giroInCielo(o) { return memo(`a${o.tipo}${o.id}${secchio(S.t)}`, () => { const ms = S.t; if (o.tipo === "satellite") { const p = prossimo(o.id); return p ? { da: p.da, a: p.a, su: p.su, max: p.max, az0: p.az0, az1: p.az1, punti: p.punti, passa: true } : null; }
      const alt = (t) => (o.tipo === "pianeta" ? corpo(o.id, new A.AstroTime(new Date(t))) : azAlt(ruota(matrice(new A.AstroTime(new Date(t))), o.tipo === "stella" ? [V0[o.id * 3], V0[o.id * 3 + 1], V0[o.id * 3 + 2]] : MEZZO[o.id]))), ora_ = alt(ms), chi = o.id;
      let da, a, sempre = false; if (ora_.alt > 0) { a = giro(chi, -1); const r = A.SearchRiseSet(typeof chi === "number" ? stellaFissa(chi) : FIG[chi] ? figuraFissa(chi) : chi, OSS, 1, new Date(ms), -1.05); da = r ? +r.date : null; } else { da = giro(chi, 1); if (da) a = giro(chi, -1, da + 60e3); }
      if (!da || !a) { if (ora_.alt <= 0) return null; sempre = true; da = ms - 12 * ORA; a = ms + 12 * ORA; }
      const punti = [], n = 48; for (let i = 0; i <= n; i++) { const t = da + (a - da) * i / n, h = alt(t); punti.push([t, i === 0 && !sempre ? 0 : i === n && !sempre ? 0 : h.alt, h.az]); } let m = punti[0]; for (const p of punti) if (p[1] > m[1]) m = p; return { da, a, su: m[0], max: m[1], az0: punti[0][2], az1: punti[n][2], punti, sempre }; }); }
  const domani = (t) => (t - S.t < 12 * ORA || sigG(t) === sigG(S.t) ? "" : sigG(t) === sigG(S.t + GIORNO) ? "domani " : `${ilG(t)} `);
  const dista = (o) => { if (o.tipo === "pianeta") { const p = pianeta(o.id); return o.id === "Moon" ? [mila(p.au * 149597870.7) + " km", "Partita poco più di un secondo fa"] : [km(p.au), `Partita ${viaggio(p.au)} fa`]; } if (o.tipo === "stella") { const ly = T.STELLE[NOME[o.id]]?.[0] ?? AL[o.id]; return ly ? [anniLuce(ly), "Partita " + partita(ly)] : ["Non misurata bene", ""]; } if (o.tipo === "satellite") { const s = S.sat.find((p) => p.id === o.id); return [s ? `${mila(Math.round(s.km / 10) * 10)} km da lei` : "", ""]; } const [a, b] = estremi(o.id); return [`Da ${quantiLy(a)} a ${quantiLy(b)} anni luce`, ""]; };
  function posizione(o) { const v = vettore(o), h = v && azAlt(v), g = giroInCielo(o), [d, l] = dista(o), righe = [["DOVE", h && h.alt > 0 ? `${maiu(verso(h.az))}, ${gradi(h.alt)} sopra l'orizzonte` : "Sotto l'orizzonte"]]; if (o.tipo === "pianeta") righe.push(["ATTRAVERSA", maiu(ilC(pianeta(o.id).in))]); if (d) righe.push(["DISTANZA", d]); if (l) righe.push(["LUCE", l]); return { g, righe }; }
  function dettaPosizione(o) { const v = vettore(o), h = v && azAlt(v); if (!h || h.alt <= 0) return assente(o); const g = giroInCielo(o), chi = o.tipo === "costellazione" ? ilC(o.id) : o.tipo === "pianeta" ? ilP(o.id) : nome(o) === "Polare" ? "la Polare" : o.tipo === "satellite" ? ORBITE[o.id].dice : nome(o), pl = plur(o);
    return `${maiu(chi)} ${pl ? "sono" : "è"} ${aVerso(h.az)}, Sir, ${gradi(h.alt).replace("°", " gradi")} sopra l'orizzonte` + (o.tipo === "satellite" ? "." : !g || g.sempre ? `: non tramonta${pl ? "no" : ""} mai.` : `: tramonta${pl ? "no" : ""} ${domani(g.a)}${oraVoce(g.a)}.`); }

  // ── gli elenchi dei tasti: STELLE, PIANETI, SATELLITI, COSTELLAZIONI ──
  const FAMA = ["Ori", "UMa", "Cas", "Sco", "Leo", "Gem", "Tau", "Cyg", "Lyr", "Aql", "CMa", "UMi", "Sgr", "Vir", "Peg", "And", "Per", "Aur", "Boo", "Aqr", "Ari", "Psc", "Cap", "Lib", "Cnc", "CrB", "Her", "Dra", "Oph", "Cep"], fama = (k) => { const i = FAMA.indexOf(k); return i < 0 ? 99 : i; };
  const qui = (az, al) => `${SIGLE[ott(az)]} ${gradi(al)}`;
  function elenco(q) {
    if (q === "stelle") { const v = []; for (const i in NOME) { const h = H[i * 3 + 2]; if (h < .17 || (MAG[i] > 2 && !T.STELLE[NOME[i]])) continue; v.push(+i); } v.sort((a, b) => MAG[a] - MAG[b]); const p = STELLA.Polare, f = v.filter((i) => i !== p).slice(0, 11); f.push(p); return f.map((i) => { const h = azAlt([H[i * 3], H[i * 3 + 1], H[i * 3 + 2]]); return { o: { tipo: "stella", id: i }, nome: NOME[i], sotto: qui(h.az, h.alt), su: true, lume: Math.max(.35, Math.min(1, 1 - (MAG[i] + 1.4) * .2)) }; }); }
    // prima quelli che ci sono adesso, dal più luminoso; poi gli altri, per ordine di arrivo
    if (q === "pianeti") return S.pian.map((p) => ({ p, su: p.alt > 0, s: p.alt > 0 ? null : giro(p.id, 1) })).sort((a, b) => b.su - a.su || (a.su ? (a.p.id === "Sun" ? -99 : a.p.mag) - (b.p.id === "Sun" ? -99 : b.p.mag) : (a.s || 9e15) - (b.s || 9e15))).map(({ p, su, s }) => { return { o: { tipo: "pianeta", id: p.id }, nome: p.nome, sotto: su ? qui(p.az, p.alt) : s ? "SORGE " + ora(s) : "—", su, lume: Math.max(.35, Math.min(1, 1 - (p.mag + 1.4) * .12)) }; });
    if (q === "costellazioni") return Object.keys(FIG).map((k) => [k, azAlt(centroFigura(k))]).filter(([k, h]) => h.alt > 12 && D.r[k] < 3).sort((a, b) => fama(a[0]) - fama(b[0]) || b[1].alt - a[1].alt).map(([k, h]) => ({ o: { tipo: "costellazione", id: k }, nome: T.COST[k][0], sotto: qui(h.az, h.alt), su: true, lume: 1 - D.r[k] * .25 }));
    // satelliti: prima le due case abitate, poi chi si vede adesso, poi chi passa stanotte
    const voce = (id, p) => { const s = S.sat.find((x) => x.id === id), h = s && azAlt(s.v); return { o: { tipo: "satellite", id }, nome: ORBITE[id].nome, sotto: s ? `ADESSO · ${qui(h.az, h.alt)}` : p ? passa(p) : "NEI PROSSIMI GIORNI NON SI VEDE", su: !!s, p, lume: CASE.includes(id) ? 1 : .6 }; }, v = CASE.filter((n) => ORBITE[n]).map((n) => voce(n, prossimo(n)));
    for (const s of S.sat.filter((x) => !CASE.includes(x.id)).sort((a, b) => b.alt - a.alt).slice(0, 6)) v.push(voce(s.id)); const gia = new Set(v.map((x) => x.o.id)); if (NOTTATA.fatta) for (const p of NOTTATA.voci) { if (v.length >= 8) break; if (p.da <= S.t || gia.has(p.id)) continue; gia.add(p.id); v.push(voce(p.id, p)); } return v; }
  const quantoAlto = (m) => (m > 55 ? "ALTISSIMA" : m > 30 ? "ALTA" : "BASSA"), passa = (p) => `${(sigG(p.da) === sigG(S.t) ? "" : sigG(p.da) + " · ")}${ora(p.da)} · DA ${SIGLE[ott(p.az0)]} A ${SIGLE[ott(p.az1)]} · ${gradi(p.max)}`;
  function dettaElenco(q) { const nomi = (v) => lista(v.slice(0, 3).map((x) => (x.o.tipo === "pianeta" ? ilP(x.o.id) : x.o.tipo === "costellazione" ? ilC(x.o.id) : x.nome === "Polare" ? "la Polare" : x.nome)));
    if (q === "stelle") return `Le più luminose adesso, Sir: ${nomi(elenco(q))}.`; if (q === "costellazioni") return `Adesso in cielo, Sir: ${nomi(elenco(q))}.`;
    if (q === "pianeti") { const v = S.pian.filter((p) => p.id !== "Sun" && !INVISIBILI[p.id] && p.alt > 3).sort((a, b) => a.mag - b.mag).map((p) => ({ o: { tipo: "pianeta", id: p.id } })); if (v.length) return `Adesso in cielo, Sir: ${lista(v.map((x) => ilP(x.o.id)))}.`; const s = ["Venus", "Jupiter", "Mars", "Saturn", "Mercury", "Moon"].map((b) => [b, giro(b, 1)]).filter((x) => x[1]).sort((a, b) => a[1] - b[1])[0]; return s ? `Adesso nessuno, Sir: ${s[0] === "Moon" ? "la prima è" : "il primo è"} ${ilP(s[0])}, sorge ${domani(s[1])}${oraVoce(s[1])}.` : "Adesso nessuno, Sir."; }
    const su = S.sat.slice().sort((a, b) => CASE.includes(b.id) - CASE.includes(a.id) || b.alt - a.alt); if (su.length) return `Adesso ${su.length > 1 ? "passano" : "passa"}, Sir: ${lista(su.slice(0, 2).map((x) => ORBITE[x.id].dice))}.`; return dettaPassaggio(CASE[0]); }
  // «quando passa la Stazione spaziale?»
  function dettaPassaggio(n) { const s = S.sat.find((x) => x.id === n), chi = ORBITE[n].dice, h = s && azAlt(s.v); if (s) return `È in cielo adesso, Sir: ${aVerso(h.az)}, a ${gradi(h.alt).replace("°", " gradi")}.`; const p = prossimo(n); return p ? `${maiu(chi)} passa ${domani(p.da)}${oraVoce(p.da)}, Sir: ${PUNTI[ott(p.az0)] === PUNTI[ott(p.az1)] ? "" : `da ${PUNTI[ott(p.az0)]} a ${PUNTI[ott(p.az1)]}, `}alta ${Math.round(p.max)} gradi.` : `Nei prossimi giorni ${chi} non passa di notte, Sir.`; }

  const quando = (f) => (f.subito && f.finoAlba ? (f.gia ? "fino all'alba" : "tutta la notte") : f.subito ? "fino " + oraVoce(f.a) : f.finoAlba ? daOra(f.da) + " all'alba" : `${daOra(f.da)} ${oraVoce(f.a)}`);

  // ── STANOTTE ──
  function stanotte(ms = S.t) { return memo(`n${secchio(ms)}`, () => { const n = notte(ms), voci = [], vis = []; const P = prossimo(CASE[0], ms), dentro = P && P.da < n.a;
      for (const b of ["Moon", "Venus", "Jupiter", "Mars", "Saturn", "Mercury"]) { const f = finestra(b, n); if (!f) continue; const Tm = new A.AstroTime(new Date(f.subito ? n.da : f.da + 60e3)), q = A.EquatorFromVector(A.GeoVector(b, Tm, true)), k = A.Constellation(q.ra, q.dec).symbol; vis.push({ b, f, k, da: corpo(b, Tm) }); }
      if (dentro) voci.push({ b: `Stazione spaziale · ${ora(P.da).replace(/^0/, "")}`, s: `${quantoAlto(P.max)}, VERSO ${SIGLE_LUNGHE[ott(P.az1)]} · ${Math.max(1, Math.round((P.a - P.da) / 60e3))} MINUT${Math.round((P.a - P.da) / 60e3) > 1 ? "I" : "O"}`, o: { tipo: "satellite", id: CASE[0] }, t: P.da });
      for (const x of vis) { const p = pianeta(x.b), e = x.b === "Moon"; voci.push({ b: `${T.PIAN[x.b][0]} · ${quando(x.f)}`, s: `${nel(x.k)}${e ? ` · ${Math.round(p.fase * 100)}%, ${nomeFase(p)}` : ` · ${x.f.subito ? (n.buio ? "adesso " : "") : "sorge "}${aVerso(x.da.az)}`}`.toUpperCase(), o: { tipo: "pianeta", id: x.b }, t: x.f.da }); }
      const sc = sciami(ms).find((s) => Math.abs(s.t - (n.da + n.a) / 2) < 1.2 * GIORNO); if (sc) voci.unshift({ b: `${sc.nome} · stelle cadenti`, s: `MASSIMO ${oraVoce(sc.t).toUpperCase()} · FINO A ${sc.zhr} ALL'ORA`, t: sc.t });
      const perK = {}; vis.forEach((x) => (perK[x.k] ||= []).push(x.b)); const gruppo = Object.entries(perK).sort((a, b) => b[1].length - a[1].length)[0], frasi = [];
      if (dentro) frasi.push([`${maiu(oraVoce(P.da))}`, `passa la Stazione spaziale${P.max > 55 ? ", altissima" : ""}`]); if (sc) frasi.push(["Stanotte", `ci sono le ${sc.nome}, stelle cadenti`]); if (gruppo && gruppo[1].length > 1) frasi.push([maiu(lista(gruppo[1].map(ilP))), `sono insieme ${nel(gruppo[0])}`]); else if (vis.length) frasi.push([maiu(lista(vis.slice(0, 3).map((x) => ilP(x.b)))), `${vis.length > 1 ? "si vedono" : "si vede"} a occhio nudo`]);
      const una = (f, sir) => `${f[0]}${sir ? ", Sir," : ""} ${f[1]}.`, detto = !frasi.length ? "Stanotte solo stelle, Sir: nessun pianeta in vista." : una(frasi[0], true) + (frasi[1] ? " " + una(frasi[1]) : ""); const scuro = n.buio && altezza("Sun", ms) < -18 ? soleA(-18, 1, ms) : soleA(-18, -1, ms);
      const testo = (frasi.length ? frasi.slice(0, 2).map((f) => una(f)).join(" ") : "Solo stelle: nessun pianeta in vista.") + (scuro ? (n.buio && altezza("Sun", ms) < -18 ? ` Buio pieno fino ${oraVoce(scuro)}.` : ` Buio pieno ${daOra(scuro)}.`) : ""); return { testa: "STANOTTE", detto, testo, voci: voci.slice(0, 7), notte: n }; }); }
  const SIGLE_LUNGHE = PUNTI.map((p) => p.toUpperCase());

  // ── GLI EVENTI che arrivano ──
  // sciami: la longitudine del Sole al massimo (J2000, calendario dell'International Meteor Organization) e quante all'ora
  const SCIAMI = [["Quadrantidi", 283.15, 80], ["Liridi", 32.32, 18], ["Eta Aquaridi", 45.5, 50], ["Perseidi", 140, 100], ["Orionidi", 208, 20], ["Geminidi", 262.2, 150]];
  function sciami(ms) { return memo(`m${Math.floor(ms / GIORNO)}`, () => SCIAMI.map(([nome, l, zhr]) => { const da = ms - 1.2 * GIORNO, cerca = (q) => { const vuole = (l + (q - 946728e6) / (365.25 * GIORNO) * .013969) % 360, qui = A.SunPosition(new Date(da)).elon, g = ((vuole - qui + 360) % 360) / .98565; return +A.SearchSunLongitude(vuole, new Date(da + Math.max(0, g - 4) * GIORNO), 9).date; }, t = cerca(cerca(ms)), m = A.Illumination("Moon", new A.AstroTime(new Date(t))).phase_fraction; return { nome, t, zhr, luna: m }; }).sort((a, b) => a.t - b.t)); }
  function eventi(ms = S.t) { return memo(`e${Math.floor(ms / GIORNO)}`, () => { const E = [], in_ = (t, g) => t > ms - 6 * ORA && t < ms + g * GIORNO, Td = (t) => new A.AstroTime(new Date(t)), anno = (t) => (t > ms + 330 * GIORNO ? " " + annoDi(t) : "");
      for (const s of sciami(ms)) if (in_(s.t, 150)) E.push({ t: s.t, b: `${s.nome} · stelle cadenti`, s: `${sigG(s.t)}${diNotte(s.t) ? " · " + ora(s.t) : ""} · ${s.luna > .55 ? "CON LA LUNA" : "SENZA LUNA"}`, f: `le ${s.nome}, stelle cadenti, ${notteDi(s.t)}`, forza: s.zhr > 40 ? 3 : 2 });
      // gli incontri: Luna e pianeti a meno di 2 gradi, lontani dal Sole
      const B = ["Moon", "Mercury", "Venus", "Mars", "Jupiter", "Saturn"], ore = 24 * 45, pos = B.map(() => []); for (let h = 0; h <= ore; h += 2) { const t = Td(ms + h * ORA); B.forEach((b, i) => { const v = A.GeoVector(b, t, true), l = Math.hypot(v.x, v.y, v.z); pos[i].push([v.x / l, v.y / l, v.z / l]); }); }
      for (let i = 0; i < B.length; i++) for (let j = i + 1; j < B.length; j++) for (let q = 1; q < pos[0].length - 1; q++) { const d = angolo(pos[i][q], pos[j][q]); if (d > 2.5 || d > angolo(pos[i][q - 1], pos[j][q - 1]) || d >= angolo(pos[i][q + 1], pos[j][q + 1])) continue; const t = ms + q * 2 * ORA; if (A.AngleFromSun(B[j], Td(t)) < 18) continue; E.push({ t, b: `${T.PIAN[B[i]][0]} accanto a ${T.PIAN[B[j]][0]}`, s: `${sigG(t)} · ${virg(d)}° DI DISTANZA`, f: `${ilP(B[i])} accanto a ${T.PIAN[B[j]][0]} ${ilG(t)}`, o: { tipo: "pianeta", id: B[j] }, forza: 2 }); }
      for (const b of ["Mars", "Jupiter", "Saturn"]) { const t = +A.SearchRelativeLongitude(b, 0, new Date(ms)).date; if (in_(t, 120)) E.push({ t, b: `${T.PIAN[b][0]} al massimo`, s: `${sigG(t)} · PIÙ VICINO E LUMINOSO`, f: `${T.PIAN[b][0]} al massimo ${ilG(t)}`, o: { tipo: "pianeta", id: b }, forza: 2 }); }
      { const q = A.SearchMoonPhase(180, new Date(ms), 40); if (q) E.push({ t: +q.date, b: "Luna piena", s: `${sigG(+q.date)} · ${ora(+q.date)}`, f: `la Luna piena ${ilG(+q.date)}`, o: { tipo: "pianeta", id: "Moon" }, forza: 1 }); }
      let l = A.SearchLunarEclipse(new Date(ms)); for (let i = 0; i < 8 && l; i++) { const t = +l.peak.date; if (t > ms + 400 * GIORNO) break; if (altezza("Moon", t) > 5) { const c = { penumbral: "IN PENOMBRA", partial: "PARZIALE", total: "TOTALE" }[l.kind]; E.push({ t, b: "Eclissi di Luna", s: `${sigG(t)}${anno(t)} · ${ora(t)} · ${c}`, f: `un'eclissi di Luna ${c.toLowerCase()} ${ilG(t)}${anno(t)}`, forza: l.kind === "penumbral" ? 1 : 4 }); break; } l = A.NextLunarEclipse(l.peak); }
      { const s = A.SearchLocalSolarEclipse(new Date(ms), OSS), t = +s.peak.time.date; if (t < ms + 700 * GIORNO) { const giu = s.peak.altitude < 1, q = giu ? (s.partial_begin.altitude > 0 ? "al tramonto" : "all'alba") : "", p = Math.round(s.obscuration * 100); E.push({ t, b: "Eclissi di Sole", s: `${sigG(t)}${anno(t)} · ${giu ? q.toUpperCase() : `${ora(t)} · COPERTO AL ${p}%`}`, f: `l'eclissi ${delG(t)}${anno(t)}, ${giu ? q : `col Sole coperto al ${p} per cento`}`, forza: 4 }); } }
      E.sort((a, b) => a.t - b.t); let v = E; while (v.length > 7) { const m = Math.min(...v.map((e) => e.forza)), i = v.map((e) => e.forza).lastIndexOf(m); v = v.filter((_, j) => j !== i); }
      const p = v[0], forte = v.filter((e) => e !== p).sort((a, b) => b.forza - a.forza || a.t - b.t)[0]; const detto = p ? `Il primo, Sir: ${p.f}.` + (forte ? ` Il più bello: ${forte.f}.` : "") : "Niente di speciale nei prossimi giorni, Sir."; return { testa: "EVENTI", detto, testo: detto.replace(", Sir:", ":"), voci: v }; }); }

  // ── cercare per nome: «dov'è Giove?», «trovami la Stella Polare» ──
  const piega = (s) => s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9 ]/g, " ").replace(/\s+/g, " ").trim();
  const INDICE = (() => { const m = {}; for (const b of CORPI) m[piega(T.PIAN[b][0])] = { tipo: "pianeta", id: b }; for (const k in T.COST) m[piega(T.COST[k][0])] = { tipo: "costellazione", id: k }; for (const n in STELLA) m[piega(n)] ||= { tipo: "stella", id: STELLA[n] };
    Object.assign(m, { "stella polare": { tipo: "stella", id: STELLA.Polare }, "grande carro": { tipo: "costellazione", id: "UMa" }, "carro": { tipo: "costellazione", id: "UMa" }, "piccolo carro": { tipo: "costellazione", id: "UMi" }, "pleiadi": { tipo: "stella", id: STELLA.Alcione }, "stazione spaziale": { tipo: "satellite", id: 25544 }, "stazione": { tipo: "satellite", id: 25544 }, "iss": { tipo: "satellite", id: 25544 }, "stazione cinese": { tipo: "satellite", id: 48274 }, "stazione spaziale cinese": { tipo: "satellite", id: 48274 } }); for (const n in ORBITE) m[piega(ORBITE[n].nome)] ||= { tipo: "satellite", id: +n }; return m; })();
  function trova(frase) { const f = " " + piega(frase) + " "; return Object.keys(INDICE).filter((n) => f.includes(" " + n + " ")).sort((a, b) => b.length - a.length).map((n) => INDICE[n])[0] || null; }
  // sotto l'orizzonte: quando torna
  function assente(o) { if (o.tipo === "satellite") return dettaPassaggio(o.id);
    const chi = o.id, s = giro(chi, 1); if (!s) return `${maiu(o.tipo === "costellazione" ? ilC(o.id) : nome(o))} da qui non sorge${plur(o) ? "no" : ""} mai, Sir.`; const Tm = new A.AstroTime(new Date(s + 60e3)), az = o.tipo === "pianeta" ? corpo(chi, Tm).az : azAlt(ruota(matrice(Tm), o.tipo === "stella" ? [V0[chi * 3], V0[chi * 3 + 1], V0[chi * 3 + 2]] : MEZZO[chi])).az;
    return `Adesso ${plur(o) ? "sono" : "è"} sotto l'orizzonte, Sir: sorge${plur(o) ? "no" : ""} ${domani(s)}${oraVoce(s)}, ${aVerso(az)}.`; }

  return { A, S, N, H, MAG, TINTA, AL, NOME, STELLA, FIG, T, D, LUOGO, CORPI, ORBITE, CASE, INVISIBILI, NOTTATA, aggiorna, muovi, azAlt, daAzAlt, angolo, vettore, centroFigura, costellazioneIn, nome, scheda, elenco, dettaElenco, posizione, dettaPosizione, giroInCielo, passaggi, prossimo, dettaPassaggio, nottata, detta, dettaQuanto, dettaSenso, mito, senso, stanotte, eventi, sciami, trova, assente, notte, finestra, ospiti, verso, aVerso, SIGLE, ott, ora, pianeta, nel, ilC, ilP, maiu, minu, rango: D.r, con: (o) => (o.tipo === "stella" ? D.k[o.id] : o.tipo === "pianeta" ? pianeta(o.id).in : o.tipo === "satellite" ? costellazioneIn(vettore(o) || [1, 0, 0]) : o.id), J2 };
})();
