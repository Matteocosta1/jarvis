-- Le frasi della giornata per 30 giorni, solo sulla copia (il signore, 24 dic: «sì, 30 giorni»). JARVIS le tiene 3 giorni e resta com'è.
-- Stanno in una tabella a parte: il clone di oggi continua a vedere 3 giorni come JARVIS; servono solo alla macchina del tempo
-- (a una certa ora il clone vede le frasi dei 3 giorni prima, come JARVIS allora).
create table if not exists public.clone_frasi (like public.clone_giornata including defaults including constraints including indexes);
alter table public.clone_frasi enable row level security;
revoke all on public.clone_frasi from anon, authenticated;

create or replace function public.clone_frasi_aggiorna() returns jsonb language plpgsql security definer set search_path to 'public','extensions' as $$
declare v_nuove int; v_tolte int; v_private int; v_vecchie int; v_esito jsonb;
begin
  -- 1) le frasi di questi 3 giorni, com'erano nella copia di stanotte
  insert into clone_frasi select g.* from clone_giornata g
    on conflict (id) do update set signore = excluded.signore, jarvis = excluded.jarvis, letto = excluded.letto, jarvis_fuori = excluded.jarvis_fuori;
  get diagnostics v_nuove = row_count;
  -- 2) quelle tolte da JARVIS prima dei 3 giorni sono state cancellate apposta: via anche da qui
  delete from clone_frasi f where f.creato > now() - interval '3 days' and not exists (select 1 from clone_giornata g where g.id = f.id);
  get diagnostics v_tolte = row_count;
  -- 3) dopo 3 giorni restano solo le frasi di conversazioni riassunte e senza parte privata
  delete from clone_frasi f where f.creato <= now() - interval '3 days'
     and (exists (select 1 from clone_episodi e where f.creato between e.inizio and e.fine and e.riservato is not null)
          or not exists (select 1 from clone_episodi e where f.creato between e.inizio and e.fine));
  get diagnostics v_private = row_count;
  -- 4) dopo 30 giorni via tutto
  delete from clone_frasi f where f.creato < now() - interval '30 days';
  get diagnostics v_vecchie = row_count;
  v_esito := jsonb_build_object('frasi', jsonb_build_object('salvate', v_nuove, 'cancellate_da_jarvis', v_tolte, 'private_o_senza_riassunto', v_private, 'oltre_30_giorni', v_vecchie, 'in_tutto', (select count(*) from clone_frasi)));
  insert into clone_aggiornamenti (esito) values (v_esito);
  return v_esito;
end $$;
revoke all on function public.clone_frasi_aggiorna() from public, anon, authenticated;
-- la fa l'utente della copia, che su JARVIS può solo leggere
grant select, insert, update, delete on public.clone_frasi to clone_copia;
alter function public.clone_frasi_aggiorna() owner to clone_copia;

-- a quell'ora JARVIS aveva le frasi dei 3 giorni prima
create or replace function public.clone_giornata_al(p_al timestamptz) returns setof public.clone_giornata
language sql stable set search_path to 'public','extensions' as $$
  select f.id, f.creato, f.dispositivo, f.signore, f.jarvis, f.letto, f.jarvis_fuori from clone_frasi f where f.creato <= p_al and f.creato > p_al - interval '3 days' $$;

-- la notte della copia: prima le tabelle, poi le frasi
create or replace function public.sveglia_clone_aggiorna() returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare v_esito jsonb;
begin
  if extract(hour from now() at time zone 'Europe/Rome') <> 4 then return null; end if;
  v_esito := public.clone_aggiorna();
  if v_esito ? 'fermo' then return v_esito; end if;
  return v_esito || public.clone_frasi_aggiorna();
end $$;
