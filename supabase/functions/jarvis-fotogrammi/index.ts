// JARVIS — LA MISURA DEI FOTOGRAMMI (10 dic, 15.0 (1) · MARK XV; il signore: «sì al pezzo 1» della fluidità a 120 Hz).
// L'app, finito un movimento delle pagine (su dal basso, PILA, bordi, aggancio nel reattore; 15.0 (4): le tab), manda quanti fotogrammi sono arrivati,
// quanti persi, il buco più lungo e a che frequenza andava lo schermo. Qui si salvano e basta: niente crediti API.
// POST, header x-jarvis-token (l'app) o x-chiave-interna (le prove dal database).
//   { build: "15.0 (1)", dispositivo: "iphone"|"mac", righe: [{ movimento, durata_ms, fotogrammi, persi, buco_max_ms, hz, sezioni }] } → { ok, salvate }
// Tabella jarvis_fotogrammi (RLS senza regole: solo il service role). Il cervello non cambia.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });
function uguali(a: string, b: string) {
  if (!a || a.length !== b.length) return false;
  let x = 0; for (let k = 0; k < a.length; k++) x |= a.charCodeAt(k) ^ b.charCodeAt(k);
  return x === 0;
}
const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
// 15.0 (4): anche le due tab che escono e rientrano, e da dove parte ogni REC del Wiretap (una riga senza fotogrammi)
const MOVIMENTI = new Set(["tira", "pila", "bordo", "aggancio", "alta", "alta-via", "bassa", "bassa-via"]);
// 15.0 (24) (15 dic, pezzo 1 della fluidità degli X-RAY): ogni 10 s di raggi X, quattro righe misurate dall'app a 60 Hz;
// 15.0 (27) (16 dic): la quinta, «-mani» (le analisi delle mani di Vision: quante, quante oltre 50 ms dalla foto, la più lenta);
// 15.0 (29) (16 dic): «-persone» (le analisi delle persone di Vision) e «-aggancio» (immagini con ARKit, senza persona, tratto più lungo senza)
// 15.0 (32) (17 dic): «-viso» (il viso del selfie identico all'immagine prima) e «-ritardo» (le immagini arrivate oltre 50 ms dopo la foto);
// prima non erano in questa lista e il server le scartava senza dirlo. 15.0 (33) (18 dic): «-profondita» (le mappe del sensore TrueDepth,
// quelle col viso di ARKit fuori posto, la testa nascosta più a lungo; sezioni = la lettura scelta), «-scartate» (le mani del selfie
// controllate sul viso, quelle scartate) e «-calore» (le immagini, quelle col telefono caldo; sezioni = il calore più alto, 0–3)
// 16.0 (35) (23 dic, MARK XVI): la schermata nuova: le icone, i cinque cerchi, un cerchio che si apre, la ruota, il rullo dei nomi
const ammessa = (m: string) => MOVIMENTI.has(m) || /^rec-[a-z]{1,12}$/.test(m) || /^palco-(icone|cerchi|cerchio|ruota|rullo)$/.test(m) ||
  /^xray-(selfie|corpo)-(disegno|camera|lavoro|nomi|mani|persone|aggancio|viso|ritardo|profondita|scartate|calore)$/.test(m) ||
  // 16.0 (1) (29 dic, CIELO negli Occhi): quanto ci mette ad aprirsi (sezioni = 1 con la bussola, 0 a mano) e ogni 10 secondi di cielo in movimento
  // il disegno (i fotogrammi arrivati e persi) e il lavoro (persi = quelli in cui l'app ha lavorato più di 4 ms, buco = il più lungo)
  /^cielo-(apertura|(mano|telefono)-(disegno|lavoro))$/.test(m);
const intero = (v: unknown, max: number) => { const n = Math.round(Number(v)); return Number.isFinite(n) ? Math.max(0, Math.min(max, n)) : null; };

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
  const righe = Array.isArray(corpo?.righe) ? corpo.righe.slice(0, 200) : [];
  const build = String(corpo?.build ?? "").slice(0, 40), dispositivo = corpo?.dispositivo === "mac" ? "mac" : "iphone";
  const buone = righe.filter((r: Record<string, unknown>) => ammessa(String(r?.movimento))).map((r: Record<string, unknown>) => ({
    build, dispositivo, movimento: String(r.movimento),
    durata_ms: intero(r.durata_ms, 600_000), fotogrammi: intero(r.fotogrammi, 1_000_000), persi: intero(r.persi, 1_000_000),
    buco_max_ms: intero(r.buco_max_ms, 600_000), hz: intero(r.hz, 240), sezioni: intero(r.sezioni, 200),
  }));
  if (!buone.length) return json({ ok: true, salvate: 0 });
  const { error } = await db.from("jarvis_fotogrammi").insert(buone);
  if (error) return json({ errore: error.message }, 500);
  return json({ ok: true, salvate: buone.length });
});
