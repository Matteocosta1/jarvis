// domande già fatte in coda, e «ripeti»: il freno toglie le prime e lascia ridire la seconda
let ok = 0, n = 0; const di = (nome: string, f: string, c: any, prima: boolean, atteso: string | null) => { n++; const r = cingoloGuarda(f, { davanti: "", sua: "", mie: [], strumenti: ["uno"], parole: [], ora: null, ...c }, prima)[0]; const ha = r ? r.perche : null; if (ha === atteso) ok++; else console.log("NO", nome, "atteso", atteso, "avuto", JSON.stringify(r)); };
const M = ["Bella giornata, Sir. A che punto è il vocale per la compagna?", "Domani alle otto c'è il volo da Linate. L'auto passa alle sei e mezza in piazza."];
di("domanda rifatta in coda", "E il vocale per la compagna, a che punto è?", { sua: "sono al bar", mie: M }, false, "ripete");
di("stessa domanda, prima frase", "A che punto è il vocale per la compagna?", { sua: "sono al bar", mie: M }, true, null);
di("domanda nuova", "Quale colore sceglie per la cassa?", { sua: "sono al bar", mie: M }, false, null);
di("domanda corta", "E Lei?", { sua: "sono al bar", mie: [...M, "Io bene. E Lei?"] }, false, null);
di("domanda corta uguale di tre parole vere", "Le va un caffè?", { sua: "sono al bar", mie: [...M, "Le va un caffè?"] }, false, null);
di("ripeti: la seconda frase resta", "L'auto passa alle sei e mezza in piazza.", { sua: "non ho sentito, ripeti", mie: M }, false, null);
di("come?: la seconda frase resta", "L'auto passa alle sei e mezza in piazza.", { sua: "come?", mie: M }, false, null);
di("senza ripeti si toglie", "L'auto passa alle sei e mezza in piazza.", { sua: "ok grazie", mie: M }, false, "ripete");
di("riassumi: resta", "L'auto passa alle sei e mezza in piazza.", { sua: "riassumi tutto", mie: M }, false, null);
di("un'affermazione non è una domanda", "Il vocale per la compagna è a buon punto.", { sua: "sono al bar", mie: M }, false, null);
di("corpo: non si toglie niente", "A che punto è il vocale per la compagna?", { sua: "mi fa male il petto", salute: true, mie: M }, false, null);
di("«di nuovo» detto per altro: al massimo ridice", "Quale colore sceglie per la cassa?", { sua: "sono di nuovo qui", mie: M }, false, null);
console.log(`domande e ripeti: ${ok} su ${n}`);
