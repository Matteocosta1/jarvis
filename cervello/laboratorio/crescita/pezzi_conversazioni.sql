-- Prova finita, solo laboratorio. Esito del 25 dic mattina: da sole le conversazioni a pezzi non bastano. Ripresa la sera come indice, vedi database/indice.sql.
-- PROVA (25 dic) · Le conversazioni a pezzi, solo sulla copia: ogni riassunto ha 5–6 frasi con argomenti diversi e un vettore solo.
-- Qui diventa pezzi di una o due frasi, ognuno col suo vettore. Se una conversazione sparisce o cambia, i suoi pezzi spariscono con lei.
create table if not exists public.clone_pezzi (
  id_episodio bigint not null references public.clone_episodi(id) on delete cascade,
  n int not null, testo text not null, primary key (id_episodio, n));
alter table public.clone_pezzi enable row level security;
revoke all on public.clone_pezzi from anon, authenticated;
grant select, insert, update, delete on public.clone_pezzi to clone_copia, service_role;

insert into public.clone_pezzi(id_episodio, n, testo)
select e.id, (f.n - 1) / 2, string_agg(f.t, ' ' order by f.n)
  from public.clone_episodi e, lateral regexp_split_to_table(btrim(regexp_replace(e.riassunto, '\s+', ' ', 'g')), '(?<=[.!?;])\s+(?=[A-ZÀ-Ù0-9«"(])') with ordinality f(t, n)
 where not coalesce(e.banale, false) and e.riservato is null and e.vettore_g is not null
 group by 1, 2 on conflict do nothing;

-- i pezzi senza vettore li calcola «vettori_righe», con la chiave Google del clone
create or replace function public.clone_righe_senza_vettore(quante integer default 100) returns table(testo text)
 language sql stable set search_path to 'public', 'extensions' as $function$
  select distinct left(btrim(regexp_replace(s.fatto, '\s+', ' ', 'g')), 6000) from clone_memoria_storia s
   where (exists (select 1 from clone_memoria m where m.id = s.memoria_id)
          or not exists (select 1 from clone_memoria_storia c where c.memoria_id = s.memoria_id and (c.motivo like 'cancellato%' or c.motivo like 'pulizia%')))
     and not exists (select 1 from clone_vettori v where v.impronta = clone_impronta_riga(s.fatto))
  union
  select left(btrim(regexp_replace(m.fatto, '\s+', ' ', 'g')), 6000) from clone_memoria m join clone_memoria_storia s on s.memoria_id = m.id and s.motivo like 'corretto dal sonno%'
   where not exists (select 1 from clone_vettori v where v.impronta = clone_impronta_riga(m.fatto))
  union
  select left(btrim(regexp_replace(z.testo, '\s+', ' ', 'g')), 6000) from clone_pezzi z
   where not exists (select 1 from clone_vettori v where v.impronta = clone_impronta_riga(z.testo))
  limit least(greatest(coalesce(quante, 100), 1), 100) $function$;
