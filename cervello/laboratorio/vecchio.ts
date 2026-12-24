// il clone di prima (versione 17) nel laboratorio: Google è finto e serve gli stessi vettori salvati che usa il clone nuovo
const vero = globalThis.fetch.bind(globalThis);
const U = Deno.env.get("SUPABASE_URL")!, K = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const sha = async (t: string) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(t)))].map((b) => b.toString(16).padStart(2, "0")).join("");
globalThis.fetch = (async (u: any, o?: any) => {
  const url = typeof u === "string" ? u : u.href ?? u.url;
  if (url.includes("generativelanguage.googleapis.com")) {
    const c = JSON.parse(o.body); const e: any[] = [];
    for (const r of c.requests) {
      const i = await sha(`gemini-embedding-001|${r.taskType}|${r.outputDimensionality}|${r.content.parts[0].text}`);
      const d = await (await vero(`${U}/rest/v1/clone_vettori?select=vettore&impronta=eq.${i}`, { headers: { apikey: K, authorization: `Bearer ${K}` } })).json();
      e.push({ values: d?.[0] ? JSON.parse(d[0].vettore) : [] });
    }
    return new Response(JSON.stringify({ embeddings: e }), { status: 200, headers: { "content-type": "application/json" } });
  }
  if (!url.startsWith(U)) return new Response("{}", { status: 403 });
  return vero(u, o);
}) as typeof fetch;
await import("./clone17.ts");
