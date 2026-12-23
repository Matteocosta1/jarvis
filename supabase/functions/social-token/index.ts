// SOCIAL · rinnovo automatico del token Instagram di @kingrusto (dura 60 giorni; si rinnova quando ha almeno 24 ore).
// Lo chiama pg_cron ogni lunedì. Il token sta nella tabella social_token (solo service role) e non esce mai da qui.
// 23 dic 2026 (Meta ha chiuso il collegamento: password cambiata, o sessione chiusa da loro): se quello in tabella non vale più e nel segreto
// INSTAGRAM_TOKEN ce n'è uno nuovo che funziona, si prende quello. Prima il segreto nuovo non veniva mai guardato.
const URL = Deno.env.get("SUPABASE_URL")!, KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const H = { apikey: KEY, Authorization: `Bearer ${KEY}`, "Content-Type": "application/json" };
const IG = "https://graph.instagram.com";
const DURATA = 5184000;   // 60 giorni, in secondi
const salva = (riga: Record<string, unknown>) => fetch(`${URL}/rest/v1/social_token`, { method: "POST", headers: { ...H, Prefer: "resolution=merge-duplicates" }, body: JSON.stringify({ id: 1, ...riga }) });
const rinnova = async (t: string) => await (await fetch(`${IG}/refresh_access_token?grant_type=ig_refresh_token&access_token=${encodeURIComponent(t)}`)).json();
const fra = (ora: Date, secondi: number) => new Date(ora.getTime() + secondi * 1000).toISOString();
const senzaChiave = (t: string) => t.replace(/access_token=[^&\s)"']+/g, "access_token=…");

Deno.serve(async () => {
  const r = await fetch(`${URL}/rest/v1/social_token?id=eq.1&select=token,scade,rinnovato`, { headers: H });
  const riga = (await r.json())?.[0] ?? null;
  const segreto = (Deno.env.get("INSTAGRAM_TOKEN") ?? "").trim();
  const token = riga?.token ?? segreto;
  if (!token) return Response.json({ ok: false, esito: "nessun token" }, { status: 500 });
  const ora = new Date();
  try {
    const j = await rinnova(token);
    if (j.access_token) {
      const scade = fra(ora, j.expires_in ?? DURATA);
      await salva({ token: j.access_token, scade, rinnovato: ora.toISOString(), esito: "rinnovato" });
      return Response.json({ ok: true, esito: "rinnovato", scade });
    }
    const msg = j.error?.message ?? "risposta senza token";
    // il primo giorno Instagram non lo rinnova (token con meno di 24 ore): lo salvo com'è, scade fra 60 giorni
    if (!riga) { const scade = fra(ora, DURATA); await salva({ token, scade, rinnovato: ora.toISOString(), esito: "salvato (rinnovo dal prossimo giro): " + msg }); return Response.json({ ok: true, esito: "salvato", scade, nota: msg }); }
    // quello in tabella è stato annullato: ce n'è uno nuovo nel segreto, e funziona?
    if (Number(j.error?.code) === 190 && segreto && segreto !== token) {
      const io = await (await fetch(`${IG}/me?fields=username&access_token=${encodeURIComponent(segreto)}`)).json();
      if (io?.username) {
        const n = await rinnova(segreto);                       // appena creato non si rinnova ancora: si salva com'è
        const scade = fra(ora, n.access_token ? n.expires_in ?? DURATA : DURATA);
        await salva({ token: n.access_token ?? segreto, scade, rinnovato: ora.toISOString(), esito: "collegamento rifatto, preso dal segreto" });
        return Response.json({ ok: true, esito: "collegamento rifatto", account: io.username, scade });
      }
    }
    await salva({ token: riga.token, scade: riga.scade, rinnovato: riga.rinnovato, esito: "rinnovo non riuscito: " + msg });
    return Response.json({ ok: false, esito: "rinnovo non riuscito", nota: msg, scade: riga.scade }, { status: 502 });
  } catch (e) { return Response.json({ ok: false, esito: "rete", nota: senzaChiave(String(e)) }, { status: 502 }); }
});
