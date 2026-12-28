// il filtro delle due parole: qualunque sia il modo in cui il testo arriva a pezzi, esce sempre la stessa cosa
const T: [string, string, string][] = [
 ["[ascolto, stanco] [warm] Bene, Sir.", "[warm] Bene, Sir.", "ascolto stanco"], ["[Dato, neutro]\n[slightly amused] Le tre.", "[slightly amused] Le tre.", "dato neutro"], ["[parere · carico] Sì.", "Sì.", "parere carico"],
 ["Bene, Sir.", "Bene, Sir.", ""], ["[warm] Bene [amused] dai.", "[warm] Bene [amused] dai.", ""], ["[aspetto]", "[aspetto]", ""], ["[silenzio]", "[silenzio]", ""], ["[stanco] Piano.", "Piano.", " stanco"], ["[compagnia] Eccomi.", "Eccomi.", "compagnia "],
 ["[vuole: ascolto, sta: giù] Ci sono.", "Ci sono.", "ascolto giù"], ["Ci sono. [ascolto, giù] Dica.", "Ci sono. Dica.", "ascolto giù"], ["Il file [allegato 3] è qui.", "Il file [allegato 3] è qui.", ""], ["[ascolto, stanco", "", "ascolto stanco"], ["[", "[", ""], ["[ascolto, stanco: Bene.", "Bene.", "ascolto stanco"],
 ["[ascolto, stanco]", "", "ascolto stanco"], ["[laughs] Questa è buona [ma non troppo, davvero, ci pensavo da ieri sera e poi ancora oggi] eh.", "[laughs] Questa è buona [ma non troppo, davvero, ci pensavo da ieri sera e poi ancora oggi] eh.", ""],
];
let ok = 0, n = 0, male = 0; let s = 5; const r = () => (s = (s * 48271) % 2147483647) / 2147483647;
for (const [t, a, m] of T) for (let k = 0; k < 300; k++) { let letta = ""; const f = menteFiltro((x) => { letta ||= `${x.vuole} ${x.sta}`; }); let o = "", i = 0; while (i < t.length) { const l = k === 0 ? t.length : 1 + Math.floor(r() * (k % 9 + 1)); o += f(t.slice(i, i + l)); i += l; } o += f("", true); n++; if (o === a && letta === m) ok++; else if (male++ < 6) console.log("✗", JSON.stringify(t), "→", JSON.stringify(o), letta, "| atteso", JSON.stringify(a), m); }
console.log(ok, "su", n);
