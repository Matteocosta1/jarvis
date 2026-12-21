-- 21 dic 2026 · OBIETTIVI (il signore: «mi piace come sezione, producila»; mockup MARK XV, sezione Obiettivi con l'icona in alto)
-- Le ricerche che JARVIS porta avanti da solo nel tempo: cosa cercare, la regola, l'orario. Il giro lo fa jarvis-app (azione «giro»,
-- la stessa sveglia delle automazioni): cerca sul web, confronta coi giri prima, avvisa solo se c'è una buona nuova.
create table if not exists public.jarvis_obiettivi (
  id          bigint generated always as identity primary key,
  nome        text not null,
  descrizione text not null default '',          -- la frase del signore, com'era
  cerca       text not null,                     -- cosa cercare sul web, in poche parole
  soglia      numeric,                           -- il numero della regola (prezzo in euro o giorni), null = nessuno
  meglio      text not null default 'sotto' check (meglio in ('sotto', 'sopra')),
  unita       text not null default '' check (unita in ('€', 'giorni', '')),
  regole      jsonb not null default '[]',       -- le altre condizioni in parole («Da 5 pezzi»)
  frase       text not null,                     -- l'orario detto («ogni giorno alle 8»)
  orario      text not null default '',          -- come si scrive nella riga («ogni giorno 8:00»)
  regola      jsonb,                             -- l'orario capito (come jarvis_automazioni)
  accesa      boolean not null default true,
  gira        boolean not null default false,    -- un giro in corso
  prossima    timestamptz,
  ultima      timestamptz,
  giri        integer not null default 0,
  costo       numeric not null default 0,        -- dollari spesi in tutto (capire, modifiche, giri)
  voci        jsonb not null default '[]',       -- quello che ha trovato: {n, v, no, r, url, nuova, via, vista, quando}
  log         jsonb not null default '[]',       -- i giri: {q, b (buone nuove), t (trovate), c (costo)}, dal più recente
  esito       text not null default '',
  creata      timestamptz not null default now()
);
create index if not exists jarvis_obiettivi_prossima on public.jarvis_obiettivi (prossima) where accesa;
alter table public.jarvis_obiettivi enable row level security;   -- solo la funzione (chiave di servizio), come le altre tabelle di JARVIS

-- La sveglia di ogni minuto guarda anche gli obiettivi (prima solo automazioni e avvii fermi): chiama la funzione solo se serve
create or replace function public.sveglia_jarvis_auto() returns bigint
language plpgsql security definer set search_path to 'public', 'extensions' as $$
begin
  if exists (select 1 from public.jarvis_automazioni where accesa and prossima <= now())
     or exists (select 1 from public.jarvis_obiettivi where accesa and not gira and prossima <= now())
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
