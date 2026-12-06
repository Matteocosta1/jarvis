-- 6 dic · LE PROMESSE DI FARE DOPO DIVENTANO VERE: «avvisami quando compare il ramo / finisce il controllo» (strumento avvisami_quando del cervello).
-- Il cervello scrive la fotografia di adesso (base); jarvis-briefing ogni 2 minuti confronta con GitHub, manda la notifica e segna avvisato;
-- il turno dopo il cervello la mette nel contesto ([Avvisi GitHub]) e segna detto. Dopo 6 ore senza novità: scaduto.
create table if not exists public.jarvis_attese (
  id bigserial primary key,
  creato timestamptz not null default now(),
  tipo text not null check (tipo in ('ramo', 'controllo')),
  repo text not null,
  ramo text not null default '',
  base text not null default '',
  nota text,
  avvisato timestamptz,
  esito text,
  detto timestamptz
);
create index if not exists jarvis_attese_aperte on public.jarvis_attese (creato) where avvisato is null;
alter table public.jarvis_attese enable row level security;
revoke all on public.jarvis_attese from anon, authenticated;
grant select, insert, update, delete on public.jarvis_attese to service_role;
grant usage, select on sequence public.jarvis_attese_id_seq to service_role;

-- Il giro chiama jarvis-briefing SOLO se c'è un avviso aperto: senza attese non parte nessuna chiamata (costo zero).
create or replace function public.sveglia_jarvis_attese()
returns bigint language plpgsql security definer set search_path to 'public', 'extensions' as $$
begin
  if not exists (select 1 from public.jarvis_attese where avvisato is null) then return null; end if;
  return net.http_post(
    url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-briefing',
    headers := public.intestazioni_interne(),
    body := '{"attese": true}'::jsonb,
    timeout_milliseconds := 30000);
end; $$;
revoke all on function public.sveglia_jarvis_attese() from public, anon, authenticated;
grant execute on function public.sveglia_jarvis_attese() to service_role;
-- da accendere col via, dopo la pubblicazione di jarvis-briefing:
-- select cron.schedule('jarvis-attese', '*/2 * * * *', 'select public.sveglia_jarvis_attese()');
