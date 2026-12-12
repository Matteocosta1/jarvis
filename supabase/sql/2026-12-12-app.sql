-- 12 dic 2026 · Sezione App, pezzo 1 (il signore, 12:02: «sì»): i progetti, le loro versioni, i dati delle app, le automazioni.
-- Tabelle con RLS senza regole: le legge e le scrive solo la funzione jarvis-app (service role), come le altre di JARVIS.

create table if not exists public.jarvis_app (
  id          text primary key,                       -- il nome in minuscolo, senza spazi: «mostra», «inventario-pc»
  nome        text not null,
  tipo        text not null check (tipo in ('APP', 'SITO', 'NEGOZIO', 'PORTFOLIO', 'PROGRAMMA')),
  descrizione text not null default '',               -- quello che ha chiesto il signore, con le sue parole
  stato       text not null default 'costruzione' check (stato in ('costruzione', 'notte', 'pronta', 'errore')),
  pct         int  not null default 0,                -- avanzamento della costruzione, 0–100
  passo       text,                                   -- Capisco · Progetto · Codice · Prova · Pronta (o il motivo dell'errore)
  versione    int  not null default 0,                -- la versione in uso (0 = non ancora costruita)
  online      text,                                   -- l'indirizzo pubblico, se è online
  dove        text,                                   -- GitHub · Supabase · Archivio
  lingua      text,                                   -- HTML · JS, Python
  costo       numeric(10, 4) not null default 0,      -- dollari spesi in tutto per questo progetto
  creata      timestamptz not null default now(),
  aggiornata  timestamptz not null default now()
);

create table if not exists public.jarvis_app_versioni (
  id      bigint generated always as identity primary key,
  app     text not null references public.jarvis_app (id) on delete cascade,
  numero  int  not null,
  codice  text not null,
  nota    text,                                       -- cosa è cambiato in questa versione
  costo   numeric(10, 4) not null default 0,
  creata  timestamptz not null default now(),
  unique (app, numero)
);

create table if not exists public.jarvis_app_dati (
  app        text primary key references public.jarvis_app (id) on delete cascade,
  dati       jsonb not null default '{}'::jsonb,      -- tutti i dati di un'app in un oggetto solo (es. gli ordini di Denim)
  aggiornata timestamptz not null default now()
);

create table if not exists public.jarvis_automazioni (
  id       bigint generated always as identity primary key,
  nome     text not null,
  frase    text not null,                             -- «ogni lunedì alle 9 mandami il riepilogo delle vendite»
  orario   text,                                      -- l'orario capito (es. espressione cron)
  accesa   boolean not null default true,
  prossima timestamptz,
  ultima   timestamptz,
  esito    text,
  creata   timestamptz not null default now()
);

alter table public.jarvis_app enable row level security;
alter table public.jarvis_app_versioni enable row level security;
alter table public.jarvis_app_dati enable row level security;
alter table public.jarvis_automazioni enable row level security;

-- I costi della sezione Costi: anche quelli delle app (servizio «app»), che non passano dal cervello
create or replace function public.jarvis_costi(p_da timestamp with time zone, p_a timestamp with time zone default now())
  returns table(modello text, chiamate bigint, token_in bigint, token_cache bigint, token_scrittura bigint, token_out bigint)
  language sql stable set search_path to 'public'
as $function$
  select coalesce(modello, '?'), count(*), coalesce(sum(token_in),0)::bigint, coalesce(sum(token_cache),0)::bigint,
         coalesce(sum(token_cache_scrittura),0)::bigint, coalesce(sum(token_out),0)::bigint
  from public.jarvis_consumi where servizio in ('claude', 'app') and creato >= p_da and creato < p_a group by 1;
$function$;

-- ── Pezzo 2 (12 dic): il giro delle 3 per le app «Stanotte» ──
-- pg_cron alle 1 e alle 2 UTC; jarvis-app lavora solo quando a Roma sono le 3 (d'inverno 2 UTC, d'estate 1 UTC).
create or replace function public.sveglia_jarvis_app_notte() returns bigint
language plpgsql security definer set search_path to 'public', 'extensions' as $$
begin
  return net.http_post(
    url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-app',
    headers := public.intestazioni_interne(),
    body := '{"azione": "notte"}'::jsonb,
    timeout_milliseconds := 60000);
end; $$;
revoke all on function public.sveglia_jarvis_app_notte() from public, anon, authenticated;
select cron.schedule('jarvis-app-notte', '0 1,2 * * *', 'select public.sveglia_jarvis_app_notte()');

-- ── Pezzo 3 (12 dic): l'app aperta · quale versione è online (migrazione jarvis_app_pezzo3_pubblicata) ──
alter table public.jarvis_app add column if not exists pubblicata integer;
comment on column public.jarvis_app.pubblicata is 'La versione messa online su GitHub Pages (null: mai pubblicata)';

-- ── Pezzo 6 (12 dic, il signore 14:01: «falle insieme», scelte: repository privato + passi fissi): automazioni e AVVIA ──
-- (migrazione jarvis_app_pezzo6_automazioni)
-- Un'automazione: l'orario capito dalla frase (regola: ogni ora/giorno/settimana/mese, ora e minuto, giorno della settimana) e
-- i passi fissi scritti da JARVIS (avvisa · sito · dati · chiedi · programma); memoria: quello che serve per «nuovi» e «cambiato».
alter table public.jarvis_automazioni add column if not exists regola  jsonb;
alter table public.jarvis_automazioni add column if not exists passi   jsonb not null default '[]'::jsonb;
alter table public.jarvis_automazioni add column if not exists memoria jsonb not null default '{}'::jsonb;
alter table public.jarvis_automazioni add column if not exists giri    integer not null default 0;
alter table public.jarvis_automazioni add column if not exists costo   numeric not null default 0;   -- creazione e giri, in $

-- Gli avvii dei programmi (GitHub, repository privato jarvis-programmi): il registro, l'esito, i minuti
create table if not exists public.jarvis_avvii (
  id          uuid primary key default gen_random_uuid(),
  app         text not null references public.jarvis_app (id) on delete cascade,
  automazione bigint references public.jarvis_automazioni (id) on delete set null,
  stato       text not null default 'coda',     -- coda, corsa, fatto, errore
  token       text not null,                    -- la chiave di un avvio solo (per il runner di GitHub)
  log         text not null default '',
  caricati    integer not null default 0,       -- i file rimessi nell'Archivio
  minuti      integer,
  creato      timestamptz not null default now(),
  inizio      timestamptz,
  fine        timestamptz
);
create index if not exists jarvis_avvii_app on public.jarvis_avvii (app, creato desc);
alter table public.jarvis_avvii enable row level security;

-- Il giro delle automazioni: ogni minuto il database guarda se qualcuna deve partire (o se un avvio è fermo da 20 minuti);
-- solo allora chiama la funzione (niente chiamate a vuoto)
create or replace function public.sveglia_jarvis_auto() returns bigint
language plpgsql security definer set search_path to 'public', 'extensions' as $$
begin
  if exists (select 1 from public.jarvis_automazioni where accesa and prossima <= now())
     or exists (select 1 from public.jarvis_avvii where stato in ('coda', 'corsa') and creato < now() - interval '20 minutes') then
    return net.http_post(
      url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-app',
      headers := public.intestazioni_interne(),
      body := '{"azione": "giro"}'::jsonb,
      timeout_milliseconds := 120000);
  end if;
  return 0;
end; $$;
revoke all on function public.sveglia_jarvis_auto() from public, anon, authenticated;
select cron.schedule('jarvis-app-auto', '* * * * *', 'select public.sveglia_jarvis_auto()');
