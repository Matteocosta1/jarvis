// ═══════════════ ORGANO 8 · LA RICERCA VOLONTARIA ═══════════════
// Ricordare ha due strade: quello che torna da solo (il banco) e quello che si va a cercare apposta (la corteccia prefrontale guida la ricerca: Moscovitch 1992). La seconda in
// JARVIS è lo strumento conversazioni_cerca, e ha tre difetti: guarda solo gli ultimi 30 giorni se nessuno gli dice altro (il resto è come se non ci fosse), prende le sei
// conversazioni PIÙ RECENTI che contengono una parola qualsiasi della domanda, e non capisce le date. Qui lo strumento è lo stesso (stesso nome, stessa forma della risposta: le
// istruzioni non cambiano), ma sceglie le sei che c'entrano di più: il significato del riassunto, dei suoi appunti e delle sue frasi, le parole rare, il giorno se è nominato.
async function ricercaVolontaria(i: Record<string, any>, riservatoOk: boolean) {
  const cerca = String(i.cerca ?? "").trim().slice(0, 200);
  if (!cerca) return await conversazioniCerca(i, riservatoOk);
  const [base, nuove] = await Promise.all([conversazioniCerca(i, riservatoOk) as Promise<any>, ricercaScegli(cerca, num(i.giorni), riservatoOk).catch((e) => { console.log(`ricerca volontaria: ${(e as Error).message}`); return [] as any[]; })]);
  if (!nuove.length) return base;      // niente che c'entri, o qualcosa è andato storto: lo strumento di sempre
  const { nota: _n, ...resto } = base;
  return { ...resto, conversazioni: nuove.map((e) => ({ quando: etichettaEpisodio({ ...e, inizio: new Date(e.inizio).toISOString() }), riassunto: e.riassunto, ...(riservatoOk && e.riservato ? { riservato: e.riservato } : {}) })) };
}
async function ricercaScegli(cerca: string, giorni: number, riservatoOk: boolean): Promise<any[]> {
  const q = new Date(), parole = bancoParole(cerca), finestra = tempoFinestra(cerca, q), da = (giorni > 0 ? new Date(q.getTime() - Math.min(giorni, 3650) * 86_400_000) : new Date(0)).toISOString();
  const T = () => !_al ? bancoSql`clone_episodi` : bancoSql`clone_episodi_al(${_al}::timestamptz)`, [v] = await bancoVettori([cerca]), no = bancoSql`select null::bigint as id, null::float8 as s where false`;
  const vicino = (col: any) => bancoSql`1 - (${col} <=> ${v}::extensions.vector)`;
  const r: any[] = await bancoSql`
    with par as (select w from unnest(${parole}::text[]) as w),
    trovate as (select e.id, par.w from par join ${T()} e on to_tsvector('italian', e.riassunto) @@ to_tsquery('italian', par.w)
      ${riservatoOk ? bancoSql`union select e.id, par.w from par join ${T()} e on e.riservato is not null and to_tsvector('italian', e.riservato) @@ to_tsquery('italian', par.w)` : bancoSql``}),
    con_parole as (select id, array_agg(w) as quali from trovate group by id),
    note as (${v && _organi.notte ? bancoSql`select n.episodio as id, max(${vicino(bancoSql`x.vettore`)}) as s from clone_notte n join clone_vettori x on x.impronta = n.impronta_riga where n.giro = ${_organi.notte} and n.stato = 'valido' group by 1` : no}),
    pezzi as (${v && _organi.indice ? bancoSql`select p.id_episodio as id, max(${vicino(bancoSql`x.vettore`)}) as s from clone_pezzi p join clone_vettori x on x.impronta = clone_impronta_riga(p.testo) group by 1` : no})
    select e.id, e.inizio, e.fine, e.umore, e.riassunto, e.riservato, ${v ? vicino(bancoSql`e.vettore_g`) : bancoSql`0::float8`} as sem, coalesce(note.s, 0) as nota, coalesce(pezzi.s, 0) as pezzo, coalesce(con_parole.quali, '{}') as quali
      from ${T()} e left join con_parole on con_parole.id = e.id left join note on note.id = e.id left join pezzi on pezzi.id = e.id
     where ${riservatoOk ? bancoSql`true` : bancoSql`e.riservato is null`} and not coalesce(e.banale, false) and e.fine < ${q.toISOString()}`;
  // ogni parola vale quanto è rara fra le conversazioni; il giorno nominato («il 3 dicembre», «giovedì») passa davanti
  const n = Math.max(3, r.length), df = new Map<string, number>(); for (const e of r) for (const w of e.quali) df.set(w, (df.get(w) ?? 0) + 1);
  const peso = (w: string) => Math.log(n / Math.min(n, df.get(w) ?? n)) / Math.log(n);
  const voto = (e: any) => Math.max(Number(e.sem) || 0, Number(e.nota) - 0.02, Number(e.pezzo) - 0.02) + 0.06 * (e.quali as string[]).reduce((s, w) => s + peso(w) ** 2, 0)
    + (finestra && new Date(e.fine) >= finestra.da && new Date(e.inizio) < finestra.a ? 0.15 : 0);
  return r.filter((e) => new Date(e.fine).toISOString() >= da).map((e) => ({ e, v: voto(e) })).filter((x) => x.v >= 0.6 || (!v && x.v > 0)).sort((a, b) => b.v - a.v || Number(b.e.id) - Number(a.e.id)).slice(0, 6).map((x) => x.e);
}
// ═══════════════ fine dell'organo 8 ═══════════════
