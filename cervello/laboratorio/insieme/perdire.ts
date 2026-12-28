const src = await Deno.readTextFile("/home/claude/jarvis/cervello/banco.ts");
const pezzo = src.split("\n").filter((r) => /^const BANCO_(PER_DIRE|LUTTO|PERSO) = |^function bancoPerDire/.test(r)).join("\n").replace(/: string|: boolean/g, "");
const { bancoPerDire, BANCO_LUTTO } = new Function(`${pezzo}\nreturn { bancoPerDire, BANCO_LUTTO };`)();
const SI = ["Sono stanco morto", "Morto sono stanco morto", "sto morendo di fame", "ho un freddo da morire", "mi fai morire", "sono morto di sonno", "muoio dal ridere", "sto morendo dal ridere", "siamo a un punto morto", "sono cotto morto", "stanca morta", "ho una sete da morire", "è una lingua morta"];
const NO = ["è morta mia zia", "quando è morto mio zio", "sono stanco morto, oggi è l anniversario di mio nonno", "mi manca mio nonno da morire", "il giorno che è morto il cane", "parlami di mia nonna", "come sto secondo te", "sono stanco", "è morto un mio amico", "ti ricordi del funerale", "è morta la batteria", "sono stanco morto da quando è morto il mio cane"];
let ok = 0; for (const f of SI) bancoPerDire(f) ? ok++ : console.log("PERSO", f); for (const f of NO) !bancoPerDire(f) ? ok++ : console.log("DI TROPPO", f);
const L = ["Il nonno è morto un paio d anni fa; la nonna è mancata.", "Il 2 maggio è la ricorrenza del nonno.", "Ha detto di essere orfano"], N = ["È mancato il tempo", "La consegna è mancata per un ritardo", "Il lavoro nuovo", "Ha mancato un treno", "gli è mancato poco"];
for (const f of L) BANCO_LUTTO.test(f) ? ok++ : console.log("LUTTO PERSO", f); for (const f of N) !BANCO_LUTTO.test(f) ? ok++ : console.log("LUTTO DI TROPPO", f);
console.log(ok, "su", SI.length + NO.length + L.length + N.length);
