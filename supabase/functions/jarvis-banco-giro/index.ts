// jarvis-banco-giro (6 dic, banco del dialogo): rifà una conversazione vera, frase per frase, su una copia del cervello
// (jarvis-banco-*), con le risposte della copia stessa nella storia. Niente scritture: le copie girano in prova_generale.
// I risultati vanno in jarvis_cache (chiave scelta da chi chiama), aggiornati a ogni frase.
// Uso: POST ?codice=<usa-e-getta> { slug: "jarvis-banco-a", chiave: "banco_a_colazione", frasi: ["…", "…"] }
import { createClient } from "npm:@supabase/supabase-js@2";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const BASE = Deno.env.get("SUPABASE_URL") ?? "";
const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ errore: "metodo non ammesso" }, 405);
  const codice = new URL(req.url).searchParams.get("codice") ?? "";
  if (!/^[a-f0-9]{32,64}$/.test(codice)) return json({ errore: "parola d'ordine errata" }, 401);
  const { data: c } = await db.from("jarvis_deploy_codici").delete().eq("codice", codice).gt("scade", new Date().toISOString()).select("codice");
  if (!c?.length) return json({ errore: "parola d'ordine errata" }, 401);

  let corpo: any;
  try { corpo = await req.json(); } catch { return json({ errore: "richiesta non valida" }, 400); }
  const slug = String(corpo?.slug ?? ""), chiave = String(corpo?.chiave ?? "");
  const frasi: string[] = Array.isArray(corpo?.frasi) ? corpo.frasi.map(String).slice(0, 40) : [];
  if (!/^jarvis-banco-[a-z0-9]+$/.test(slug) || !/^banco_[a-z0-9_]+$/.test(chiave) || !frasi.length) return json({ errore: "slug, chiave o frasi mancanti" }, 400);

  const storia: { role: string; content: string; quando: number }[] = [];
  const esiti: any[] = [];
  for (const frase of frasi) {
    storia.push({ role: "user", content: frase, quando: Date.now() });
    const t0 = Date.now();
    let primaParola = 0, testo = "", errore = "", modello = "";
    try {
      const r = await fetch(`${BASE}/functions/v1/${slug}`, {
        method: "POST", signal: AbortSignal.timeout(90_000),
        headers: { "content-type": "application/json", "x-jarvis-token": Deno.env.get("JARVIS_TOKEN") ?? "" },
        body: JSON.stringify({ messaggi: storia, dispositivo: "iphone", prova_generale: true }),
      });
      if (!r.ok || !r.body) throw new Error(`HTTP ${r.status}`);
      const lettore = r.body.pipeThrough(new TextDecoderStream()).getReader();
      let resto = "";
      for (;;) {
        const { value, done } = await lettore.read();
        if (done) break;
        resto += value;
        const righe = resto.split("\n");
        resto = righe.pop() ?? "";
        for (const l of righe) {
          if (!l.trim()) continue;
          let x: any; try { x = JSON.parse(l); } catch { continue; }
          if (x?.t === "testo" && !primaParola && String(x.d ?? "").trim()) primaParola = Date.now() - t0;
          if (x?.t === "fine") testo = String(x.testo ?? "");
          if (x?.t === "errore") errore = String(x.tecnico ?? x.d ?? "errore");
          if (x?.t === "modello" || x?.modello) modello = String(x.modello ?? x.d ?? modello);
        }
      }
    } catch (e) { errore = (e as Error).message; }
    esiti.push({ frase, risposta: testo, errore: errore || undefined, ms_prima_parola: primaParola, ms_totale: Date.now() - t0, modello: modello || undefined });
    storia.push({ role: "assistant", content: testo || "…", quando: Date.now() });
    await db.from("jarvis_cache").upsert({ chiave, valore: { slug, fatte: esiti.length, di: frasi.length, esiti }, aggiornato: new Date().toISOString() });
  }
  return json({ ok: true, slug, chiave, fatte: esiti.length });
});
