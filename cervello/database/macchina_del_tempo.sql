-- La macchina del tempo del clone (24 dic 2026): la memoria com'era a una certa ora, per le domande dell'esame tipo «ieri sera cosa ho detto?».
-- Legge solo la COPIA (clone_…). Nessuna tabella di JARVIS viene letta o toccata.
-- · i fatti nati dopo quell'ora non ci sono; quelli cambiati dopo tornano nella versione di allora; quelli scaduti dopo tornano;
-- · quello che il signore (o JARVIS) ha cancellato NON torna: cancellato vuol dire via.

create or replace function public.clone_impronta_riga(testo text) returns text language sql immutable set search_path to 'public','extensions' as $$
  select encode(sha256(convert_to('gemini-embedding-001|RETRIEVAL_DOCUMENT|768|' || left(btrim(regexp_replace(testo, '\s+', ' ', 'g')), 6000), 'UTF8')), 'hex') $$;

create or replace function public.clone_memoria_al(p_al timestamptz)
returns table(id bigint, fatto text, categoria text, creata timestamptz, vettore vector, vettore_g vector, scade date, chiavi text[])
language sql stable set search_path to 'public','extensions' as $$
  with allora as (          -- la prima versione tolta DOPO quell'ora è quella che valeva allora
    select distinct on (s.memoria_id) s.memoria_id, s.fatto, s.categoria, s.scade, s.creata
      from clone_memoria_storia s
     where s.quando > p_al and s.creata <= p_al
       and (exists (select 1 from clone_memoria m where m.id = s.memoria_id)
            or not exists (select 1 from clone_memoria_storia c where c.memoria_id = s.memoria_id and (c.motivo like 'cancellato%' or c.motivo like 'pulizia%')))
     order by s.memoria_id, s.quando, s.id)
  select m.id, m.fatto, m.categoria, m.creata, m.vettore, m.vettore_g, m.scade, m.chiavi
    from clone_memoria m where m.creata <= p_al and not exists (select 1 from allora a where a.memoria_id = m.id)
  union all
  select a.memoria_id, a.fatto, coalesce(a.categoria, m.categoria, 'generale'), a.creata, null::vector, coalesce(v.vettore, m.vettore_g), a.scade, m.chiavi
    from allora a left join clone_memoria m on m.id = a.memoria_id
    left join clone_vettori v on v.impronta = clone_impronta_riga(a.fatto) $$;

create or replace function public.clone_episodi_al(p_al timestamptz) returns setof public.clone_episodi
language sql stable set search_path to 'public','extensions' as $$ select e.* from clone_episodi e where e.creato <= p_al $$;
create or replace function public.clone_ricordi_al(p_al timestamptz) returns setof public.clone_ricordi
language sql stable set search_path to 'public','extensions' as $$ select r.* from clone_ricordi r where r.creato <= p_al $$;
create or replace function public.clone_giornata_al(p_al timestamptz) returns setof public.clone_giornata
language sql stable set search_path to 'public','extensions' as $$ select g.* from clone_giornata g where g.creato <= p_al $$;
create or replace function public.clone_memoria_uso_al(p_al timestamptz) returns setof public.clone_memoria_uso
language sql stable set search_path to 'public','extensions' as $$ select u.* from clone_memoria_uso u where u.primo <= p_al $$;

-- la ricerca per significato com'era a quell'ora (stessa regola di clone_significato_g)
create or replace function public.clone_significato_al(tabella text, vettore vector, p_al timestamptz, quanti integer default 10, soglia double precision default 0.7)
returns table(id bigint, somiglianza double precision) language plpgsql stable set search_path to 'public','extensions' as $f$
begin
  if tabella not in ('clone_memoria','clone_ricordi','clone_episodi') then raise exception 'tabella non ammessa: %', tabella; end if;
  return query execute format('select v.id, v.somiglianza from (select t.id, 1 - (t.vettore_g <=> $1) as somiglianza from public.%I($4) t
    where t.vettore_g is not null order by t.vettore_g <=> $1 limit $2) v where v.somiglianza >= $3 order by v.somiglianza desc', tabella || '_al')
    using vettore, least(greatest(coalesce(quanti,10),1),50), coalesce(soglia,0.7), p_al;
end $f$;

-- le righe che aspettano un vettore loro (versioni di allora, frasi corrette dal sonno sulla copia): il clone li calcola una volta sola
create or replace function public.clone_righe_senza_vettore(quante integer default 100) returns table(testo text)
language sql stable set search_path to 'public','extensions' as $$
  select distinct left(btrim(regexp_replace(s.fatto, '\s+', ' ', 'g')), 6000) from clone_memoria_storia s
   where (exists (select 1 from clone_memoria m where m.id = s.memoria_id)
          or not exists (select 1 from clone_memoria_storia c where c.memoria_id = s.memoria_id and (c.motivo like 'cancellato%' or c.motivo like 'pulizia%')))
     and not exists (select 1 from clone_vettori v where v.impronta = clone_impronta_riga(s.fatto))
  union
  select left(btrim(regexp_replace(m.fatto, '\s+', ' ', 'g')), 6000) from clone_memoria m join clone_memoria_storia s on s.memoria_id = m.id and s.motivo like 'corretto dal sonno%'
   where not exists (select 1 from clone_vettori v where v.impronta = clone_impronta_riga(m.fatto))
  limit least(greatest(coalesce(quante, 100), 1), 100) $$;

-- le spese delle prove: un registro del clone. In quello di JARVIS non si scrive più niente
create table if not exists public.clone_consumi (id bigint generated always as identity primary key, creato timestamptz not null default now(), riga jsonb not null);

-- l'esame: domande, risposte giuste, e i risultati delle prove
create table if not exists public.clone_esame (n integer primary key, tipo text not null, meta text not null check (meta in ('aperta','chiusa')), domanda text not null, risposta text not null,
  chiavi text[] not null default '{}', minimo integer not null default 0, prove text[] not null default '{}', ora timestamptz not null, confermata boolean, nota text);

alter table public.clone_consumi enable row level security;
alter table public.clone_esame enable row level security;
revoke all on public.clone_consumi, public.clone_esame from anon, authenticated;
revoke all on function public.clone_impronta_riga(text), public.clone_memoria_al(timestamptz), public.clone_episodi_al(timestamptz), public.clone_ricordi_al(timestamptz), public.clone_giornata_al(timestamptz),
  public.clone_memoria_uso_al(timestamptz), public.clone_significato_al(text, vector, timestamptz, integer, double precision), public.clone_righe_senza_vettore(integer) from public, anon, authenticated;
grant execute on function public.clone_impronta_riga(text), public.clone_memoria_al(timestamptz), public.clone_episodi_al(timestamptz), public.clone_ricordi_al(timestamptz), public.clone_giornata_al(timestamptz),
  public.clone_memoria_uso_al(timestamptz), public.clone_significato_al(text, vector, timestamptz, integer, double precision), public.clone_righe_senza_vettore(integer) to service_role, clone_lettura;
