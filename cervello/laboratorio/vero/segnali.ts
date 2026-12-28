// «[aspetto]» e «[silenzio]» insieme alle due parole della mente: 588 richieste vere sono finite con «[aspetto]». Qualunque forma scriva Claude, il segnale deve arrivare all'app e la risposta normale non deve perdere niente
const segnale = (t: string, a: boolean, z: boolean): string => { const resto = t.replace(/^(?:\[(?![^\]]*(?:aspett|silenz))[a-z][a-z \-]{0,23}\]\s*)+/i, ""); if (a && /^\[[a-z \-]{0,24}aspett/i.test(resto)) return "aspetto"; if (z && /^\[[a-z \-]{0,24}silenz/i.test(resto)) return "silenzio"; if (t.length < 48 && /^(?:\[[a-z][a-z \-]{0,23}\]\s*)*(?:\[\s*[a-z \-]{0,23})?$/i.test(t)) return "forse"; return "no"; };
let ok = 0, tot = 0;
function giro(testo: string, atteso: string, resta = "") {
  for (const passo of [1, 3, 7, 999]) {
    let letta: any = null, tenuto = "", s = "forse", fuori = ""; const f = menteFiltro((m) => { letta ??= m; });
    const pezzo = (d: string) => { if (!d) return; if (s === "aspetto" || s === "silenzio") return; if (s === "no") { fuori += d; return; } tenuto += d; const r = segnale(tenuto.trimStart(), true, true); s = r; if (r === "no") { fuori += tenuto; tenuto = ""; } };
    for (let i = 0; i < testo.length; i += passo) pezzo(f(testo.slice(i, i + passo))); pezzo(f("", true));
    const esito = s === "aspetto" || s === "silenzio" ? s : `testo:${(fuori + (s === "forse" ? tenuto : "")).trim()}`, giusto = atteso === "testo" ? `testo:${resta}` : atteso; tot++; if (esito === giusto) ok++; else if (passo === 1 || passo === 999) console.log("  ✗", JSON.stringify(testo), "→", esito, "invece di", giusto, `(a pezzi di ${passo})`);
  }
}
for (const t of ["[aspetto]", "[continua, neutro] [aspetto]", "[continua, neutro][aspetto]", "[aspetto, neutro]", "[aspetto] [continua, neutro]", "[continua, neutro]\n[aspetto]", "[continua, aspetto]", "[Aspetto]", "[aspetto, concentrato]", "[softly] [aspetto]"]) giro(t, "aspetto");
for (const t of ["[silenzio]", "[chiudere, neutro] [silenzio]", "[silenzio, neutro]", "[silenzio, bene]", "[slightly silenzio]"]) giro(t, "silenzio");
giro("[ascolto, stanco] [slightly warm] Ci sono, Sir.", "testo", "[slightly warm] Ci sono, Sir."); giro("[dato, neutro] Le nove.", "testo", "Le nove."); giro("Le nove.", "testo", "Le nove."); giro("[warm] [ascolto, giù] Ci sono.", "testo", "[warm] Ci sono."); giro("[continua, neutro] Aspetto, Sir.", "testo", "Aspetto, Sir.");
console.log(`${ok} su ${tot}`);
