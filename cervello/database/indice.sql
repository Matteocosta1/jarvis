-- L'indice delle conversazioni (25 dic 2026, la parte gratis dell'organo 4): ogni riassunto, a coppie di frasi, ognuna col suo vettore. Una frase vicina alla domanda
-- richiama la conversazione intera (Teyler e DiScenna 1986: l'ippocampo tiene l'indice, non il ricordo). Nessun modello: i riassunti JARVIS li scrive già.
-- Solo sulla copia, e solo la parte del riassunto che si può dire (mai quella riservata). Se il riassunto cambia o sparisce, le sue frasi vanno via.
create table if not exists public.clone_pezzi (
  id_episodio bigint not null references public.clone_episodi(id) on delete cascade,
  n int not null, testo text not null, primary key (id_episodio, n));
alter table public.clone_pezzi enable row level security;
revoke all on public.clone_pezzi from anon, authenticated;
grant select on public.clone_pezzi to clone_lettura;
grant select, insert, update, delete on public.clone_pezzi to clone_copia, service_role;

create or replace function public.clone_pezzi_fai(out nuovi integer, out tolti integer) language plpgsql security definer set search_path to 'public','extensions' as $$
begin
  -- le frasi di una conversazione, rimesse in fila, devono ridare il suo riassunto di adesso: se no si rifanno tutte (quelle sparite se ne vanno da sole con la conversazione)
  delete from clone_pezzi z where z.id_episodio in (select e.id from clone_episodi e join (select p.id_episodio, string_agg(p.testo, ' ' order by p.n) as t from clone_pezzi p group by 1) p on p.id_episodio = e.id
    where coalesce(e.banale, false) or p.t <> btrim(regexp_replace(e.riassunto, '\s+', ' ', 'g')));
  get diagnostics tolti = row_count;
  insert into clone_pezzi(id_episodio, n, testo)
  select e.id, (f.n - 1) / 2, string_agg(f.t, ' ' order by f.n)
    from clone_episodi e, lateral regexp_split_to_table(btrim(regexp_replace(e.riassunto, '\s+', ' ', 'g')), '(?<=[.!?;])\s+(?=[A-ZÀ-Ù0-9«"(])') with ordinality f(t, n)
   where not coalesce(e.banale, false) and e.vettore_g is not null and not exists (select 1 from clone_pezzi p where p.id_episodio = e.id)
   group by 1, 2 on conflict do nothing;
  get diagnostics nuovi = row_count;
end $$;
revoke all on function public.clone_pezzi_fai() from public, anon, authenticated;
grant execute on function public.clone_pezzi_fai() to service_role;

-- le righe che aspettano un vettore loro: anche le frasi dell'indice (con la chiave Google del clone, circa 10-20 al giorno)
create or replace function public.clone_righe_senza_vettore(quante integer default 100) returns table(testo text)
language sql stable set search_path to 'public','extensions' as $$
  select distinct left(btrim(regexp_replace(s.fatto, '\s+', ' ', 'g')), 6000) from clone_memoria_storia s
   where (exists (select 1 from clone_memoria m where m.id = s.memoria_id)
          or not exists (select 1 from clone_memoria_storia c where c.memoria_id = s.memoria_id and (c.motivo like 'cancellato%' or c.motivo like 'pulizia%')))
     and not exists (select 1 from clone_vettori v where v.impronta = clone_impronta_riga(s.fatto))
  union
  select left(btrim(regexp_replace(m.fatto, '\s+', ' ', 'g')), 6000) from clone_memoria m join clone_memoria_storia s on s.memoria_id = m.id and s.motivo like 'corretto dal sonno%'
   where not exists (select 1 from clone_vettori v where v.impronta = clone_impronta_riga(m.fatto))
  union
  select btrim(regexp_replace(n.testo, '\s+', ' ', 'g')) from clone_notte n where n.stato = 'valido' and not exists (select 1 from clone_vettori v where v.impronta = n.impronta_riga)
  union
  select left(btrim(regexp_replace(z.testo, '\s+', ' ', 'g')), 6000) from clone_pezzi z where not exists (select 1 from clone_vettori v where v.impronta = clone_impronta_riga(z.testo))
  limit least(greatest(coalesce(quante, 100), 1), 100) $$;
