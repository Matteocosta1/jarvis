-- 21 dic 2026 · 16.0 (35) MARK XVI: JARVIS CHE CHIAMA AL TELEFONO (il signore: «aggiungiamo Jarvis che chiama al telefono»;
-- mockup MARK XVI approvato: «ok confermo»). La chiamata parte dall'app JARVIS sull'iPhone (PushKit + CallKit), con la stessa
-- chiave Apple delle notifiche. Quando non squilla (iPhone spento, build vecchia, voce spenta) arriva la notifica di sempre.

-- I gettoni VoIP degli iPhone con la 35 in su (uno per iPhone). A parte da jarvis_dispositivi: quelli sono delle notifiche.
create table if not exists public.jarvis_voip (
  token       text primary key,
  dispositivo text not null default '',
  aggiornato  timestamptz not null default now()
);
alter table public.jarvis_voip enable row level security;   -- solo le funzioni (chiave di servizio), come le altre tabelle di JARVIS

-- Impostazioni › CHIAMATE: le voci per cui JARVIS chiama invece della notifica (tutte accese, come il mockup).
create table if not exists public.jarvis_chiamate_voci (
  voce       text primary key check (voce in ('briefing', 'bea', 'obiettivi', 'pioggia')),
  accesa     boolean not null default true,
  aggiornato timestamptz not null default now()
);
insert into public.jarvis_chiamate_voci (voce) values ('briefing'), ('bea'), ('obiettivi'), ('pioggia') on conflict (voce) do nothing;
alter table public.jarvis_chiamate_voci enable row level security;

-- Le chiamate: quelle chieste a voce («Jarvis, chiamami alle 8»: stato «attesa» fino all'ora) e quelle partite (il registro).
-- stato: attesa → partita (mandata ad Apple) → squilla (l'iPhone l'ha ricevuta) → risposta | persa; annullata; notifica (non è
-- squillata: è partita la notifica di sempre).
create table if not exists public.jarvis_chiamate (
  id      bigint generated always as identity primary key,
  tipo    text not null default 'richiesta' check (tipo in ('richiesta', 'prova', 'briefing', 'bea', 'obiettivi', 'pioggia')),
  quando  timestamptz not null default now(),
  motivo  text not null default '',
  detto   text not null default '',          -- la frase che JARVIS dice rispondendo
  stato   text not null default 'attesa' check (stato in ('attesa', 'partita', 'squilla', 'risposta', 'persa', 'annullata', 'notifica')),
  esito   text not null default '',
  creata  timestamptz not null default now()
);
create index if not exists jarvis_chiamate_attesa on public.jarvis_chiamate (quando) where stato = 'attesa';
alter table public.jarvis_chiamate enable row level security;

-- La sveglia di ogni minuto guarda anche le chiamate in programma (prima automazioni, obiettivi e avvii fermi): chiama la
-- funzione solo se serve, come sempre
create or replace function public.sveglia_jarvis_auto()
 returns bigint
 language plpgsql
 security definer
 set search_path to 'public', 'extensions'
as $function$
begin
  if exists (select 1 from public.jarvis_automazioni where accesa and prossima <= now())
     or exists (select 1 from public.jarvis_obiettivi where accesa and not gira and prossima <= now())
     or exists (select 1 from public.jarvis_chiamate where stato = 'attesa' and quando <= now() + interval '5 seconds')   -- la sveglia parte al secondo 0
     or exists (select 1 from public.jarvis_avvii where stato in ('coda', 'corsa') and creato < now() - interval '20 minutes') then
    return net.http_post(
      url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-app',
      headers := public.intestazioni_interne(),
      body := '{"azione": "giro"}'::jsonb,
      timeout_milliseconds := 120000);
  end if;
  return 0;
end; $function$;
