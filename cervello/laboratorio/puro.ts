// JARVIS 345 senza nessuna modifica, nel laboratorio: il mondo intorno è finto (vettori salvati, Claude finto che registra la richiesta,
// tabelle lette dalla copia, scritture ferme). Serve solo a controllare che la teca non cambi una virgola.
const vero = globalThis.fetch.bind(globalThis), D = globalThis.Date, serveVero = Deno.serve.bind(Deno);
const U = Deno.env.get("SUPABASE_URL")!, K = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
let sposta = 0; const prese: any[] = [];
class DD extends D { constructor(...a: any[]) { if (!a.length) super(D.now() + sposta); else super(...(a as [any])); } static now() { return D.now() + sposta; } static [Symbol.hasInstance](x: any) { return Object.prototype.toString.call(x) === "[object Date]"; } }
(globalThis as any).Date = DD;
const sha = async (t: string) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(t)))].map((b) => b.toString(16).padStart(2, "0")).join("");
globalThis.fetch = (async (u: any, o?: any) => {
  let url = typeof u === "string" ? u : u.href ?? u.url; const metodo = String(o?.method ?? "GET").toUpperCase();
  if (url.includes("generativelanguage.googleapis.com")) {
    const e: any[] = [];
    for (const r of JSON.parse(o.body).requests) {
      const i = await sha(`gemini-embedding-001|${r.taskType}|${r.outputDimensionality}|${r.content.parts[0].text}`);
      const d = await (await vero(`${U}/rest/v1/clone_vettori?select=vettore&impronta=eq.${i}`, { headers: { apikey: K, authorization: `Bearer ${K}` } })).json();
      e.push({ values: d?.[0] ? JSON.parse(d[0].vettore) : [] });
    }
    return new Response(JSON.stringify({ embeddings: e }), { status: 200, headers: { "content-type": "application/json" } });
  }
  if (url.includes("api.anthropic.com")) {
    const c = JSON.parse(o.body); prese.push(c); const us = { input_tokens: 0, output_tokens: 0 };
    if (!c.stream) return new Response(JSON.stringify({ id: "x", type: "message", role: "assistant", model: c.model, content: [{ type: "text", text: "Va bene, Sir." }], stop_reason: "end_turn", usage: us }), { status: 200, headers: { "content-type": "application/json" } });
    const ev = [{ type: "message_start", message: { id: "x", type: "message", role: "assistant", model: c.model, content: [], usage: us } }, { type: "content_block_start", index: 0, content_block: { type: "text", text: "" } }, { type: "content_block_delta", index: 0, delta: { type: "text_delta", text: "Va bene, Sir." } }, { type: "content_block_stop", index: 0 }, { type: "message_delta", delta: { stop_reason: "end_turn" }, usage: us }, { type: "message_stop" }];
    return new Response(ev.map((x) => `event: ${x.type}\ndata: ${JSON.stringify(x)}\n\n`).join(""), { status: 200, headers: { "content-type": "text/event-stream" } });
  }
  if (!url.startsWith(U)) return new Response("{}", { status: 403 });
  url = url.replace(/jarvis_(memoria_storia|memoria_uso|memoria|ricordi|episodi|giornata)\b(?=[?/]|$)/, "clone_$1").replace("/rpc/jarvis_significato", "/rpc/clone_significato");
  if (metodo !== "GET" && metodo !== "HEAD") {
    if (url.includes("/rpc/clone_significato") || url.includes("/rpc/jarvis_costi") || url.includes("/rpc/jarvis_voce")) { const b = JSON.parse(o.body ?? "{}"); if (b.tabella) b.tabella = b.tabella.replace(/^jarvis_(memoria|ricordi|episodi)$/, "clone_$1"); return vero(url, { ...o, body: JSON.stringify(b) }); }
    return url.includes("/rpc/") ? new Response("null", { status: 200 }) : new Response(null, { status: 204 });
  }
  return vero(url, o);
}) as typeof fetch;
(Deno as any).serve = (h: any) => serveVero(async (r: Request) => {
  const c = await r.json(); sposta = c.adesso ? c.adesso - D.now() : 0; prese.length = 0; delete c.adesso;
  const x = await h(new Request("http://puro/", { method: "POST", headers: { "content-type": "application/json", "x-jarvis-token": Deno.env.get("JARVIS_TOKEN")! }, body: JSON.stringify(c) }));
  const testo = await x.text(); await new Promise((ok) => setTimeout(ok, 60));
  return new Response(JSON.stringify({ stato: x.status, richieste: prese, eventi: testo.split("\n").filter(Boolean).slice(0, 5) }), { headers: { "content-type": "application/json" } });
});
await import("./jarvis_puro.ts");
