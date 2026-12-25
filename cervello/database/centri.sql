-- I centri (25 dic 2026, organo 6, la separazione): la media di tutte le frasi, di tutti i fatti, di tutti gli appunti, di tutte le conversazioni.
-- Quasi tutti i ricordi somigliano un po' a tutto («Alessandro vuole che JARVIS…» sta vicino a ogni frase dove c'è JARVIS). Tolta la parte comune, resta quello che lega
-- QUELLA frase a QUEL ricordo: nella mente lo fa il giro dentato, che allontana fra loro i ricordi simili prima di richiamarli (pattern separation).
-- Quattro righe in tutto, rifatte ogni notte, senza modello. Solo sulla copia: niente di JARVIS viene letto o toccato.
create table if not exists public.clone_centri (
  nome text primary key check (nome in ('frasi','fatti','appunti','episodi')),
  vettore extensions.vector(768) not null, n integer not null, aggiornato timestamptz not null default now());
alter table public.clone_centri enable row level security;
revoke all on public.clone_centri from anon, authenticated;
grant select on public.clone_centri to clone_lettura;
grant select, insert, update on public.clone_centri to service_role;

create or replace function public.clone_centri_fai() returns integer language plpgsql security definer set search_path to 'public','extensions' as $$
declare n integer;
begin
  insert into clone_centri(nome, vettore, n)
  select 'frasi', avg(l2_normalize(vettore)), count(*)::int from clone_vettori where tipo = 'RETRIEVAL_QUERY' having count(*) >= 30
  union all select 'fatti', avg(l2_normalize(vettore_g)), count(*)::int from clone_memoria where vettore_g is not null having count(*) >= 30
  union all select 'appunti', avg(l2_normalize(v.vettore)), count(*)::int from clone_notte t join clone_vettori v on v.impronta = t.impronta_riga where t.stato = 'valido' having count(*) >= 30
  union all select 'episodi', avg(l2_normalize(vettore_g)), count(*)::int from clone_episodi where vettore_g is not null and not coalesce(banale, false) having count(*) >= 30
  on conflict (nome) do update set vettore = excluded.vettore, n = excluded.n, aggiornato = now();
  get diagnostics n = row_count; return n;
end $$;
revoke all on function public.clone_centri_fai() from public, anon, authenticated;
grant execute on function public.clone_centri_fai() to service_role;
