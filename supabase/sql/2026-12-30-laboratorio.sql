-- 30 dic 2026 · IL LABORATORIO DEL WORKSHOP (il signore, 07:50 e 07:56: «tutto», «deve diventare un vero laboratorio efficiente e preciso»)
-- Quello che JARVIS costruisce o cambia si prova davvero (macchina di GitHub, jarvis-programmi) prima di dirlo pronto. Funzione: jarvis-app.

-- «parziale»: ha una versione e si apre, ma non tutte le prove passano (NON FINITA) o non si è potuta provare (DA PROVARE)
alter table public.jarvis_app drop constraint if exists jarvis_app_stato_check;
alter table public.jarvis_app add constraint jarvis_app_stato_check check (stato in ('costruzione', 'notte', 'pronta', 'parziale', 'errore'));
alter table public.jarvis_app add column if not exists fase        text;          -- capisco · codice · prova · correggo · pronta · nonfinita · daprovare
alter table public.jarvis_app add column if not exists scheda      jsonb;         -- le prove scritte dalla sua richiesta, prima del codice
alter table public.jarvis_app add column if not exists prove       jsonb;         -- l'esito della versione in uso: {ok, tot, giri, secondi, costo, manca, elenco: [{n, ok, detto}]}
alter table public.jarvis_app add column if not exists esempio     jsonb;         -- dati finti nella forma giusta, usciti dalle prove (per VOCE)
alter table public.jarvis_app add column if not exists lavora      jsonb;         -- una modifica in corso: {cosa, passo, pct, dal, corsa}; null: niente
alter table public.jarvis_app add column if not exists inizio      timestamptz;   -- quando è cominciata l'ultima costruzione
alter table public.jarvis_app add column if not exists avvisa_alle timestamptz;   -- costruita di notte: si dice a quest'ora (le 7)
alter table public.jarvis_app add column if not exists online_ok   timestamptz;   -- la pagina online letta e uguale a quella pubblicata
alter table public.jarvis_app_versioni add column if not exists prove jsonb;

-- Una corsa: una macchina delle prove, per tutti i giri di un progetto. provato < giro: c'è un file da provare; provato = giro: si corregge
create table if not exists public.jarvis_prove (
  id            uuid primary key default gen_random_uuid(),
  app           text not null references public.jarvis_app (id) on delete cascade,
  lavoro        text not null default 'crea' check (lavoro in ('crea', 'modifica', 'riprova', 'correggi')),
  token         text not null,                         -- la chiave di questa corsa sola (per la macchina)
  stato         text not null default 'aperta' check (stato in ('aperta', 'finita')),
  giro          integer not null default -1,           -- il giro da provare (-1: il file non c'è ancora)
  provato       integer not null default -1,
  codice        text,                                  -- il file del giro (via a corsa finita)
  migliore      text,                                  -- il file del giro migliore (via a corsa finita)
  migliore_giro integer,
  scheda        jsonb,
  base          jsonb,                                 -- modifiche: l'esito della versione di prima (gli errori vecchi non contano)
  base_codice   text,                                  -- modifiche: la versione di prima, se com'è messa non si sa ancora
  giri          jsonb not null default '[]'::jsonb,    -- [{giro, ok, tot, s, elenco}]
  richiesta     text,
  fatto         text,                                  -- modifiche: cosa è cambiato, in poche parole
  dati          jsonb,                                 -- dati finti usciti dalle prove (la forma, per VOCE)
  risposta      jsonb,                                 -- modifiche: quello che JARVIS risponde
  manca         jsonb,                                 -- quello che non ha inventato (mail, telefono…)
  motivo        text,
  costo         numeric not null default 0,
  minuti        integer,
  creata        timestamptz not null default now(),
  arrivata      timestamptz,                           -- la macchina è arrivata
  vista         timestamptz not null default now(),    -- l'ultimo segno di vita
  fine          timestamptz
);
create index if not exists jarvis_prove_app on public.jarvis_prove (app, creata desc);
create index if not exists jarvis_prove_aperte on public.jarvis_prove (vista) where stato = 'aperta';
alter table public.jarvis_prove enable row level security;

-- Automazioni: il giro di prova alla creazione e i giri andati male di fila
alter table public.jarvis_automazioni add column if not exists prove  jsonb;
alter table public.jarvis_automazioni add column if not exists guasti integer not null default 0;

-- Avvisi: «workshop» (JARVIS chiama a lavoro finito) e «workshop_avvisi» (la notifica con l'andamento); «automazione»: il passo «chiama»
alter table public.jarvis_chiamate_voci drop constraint if exists jarvis_chiamate_voci_voce_check;
alter table public.jarvis_chiamate_voci add constraint jarvis_chiamate_voci_voce_check check (voce in ('briefing', 'bea', 'obiettivi', 'pioggia', 'workshop', 'workshop_avvisi'));
alter table public.jarvis_chiamate drop constraint if exists jarvis_chiamate_tipo_check;
alter table public.jarvis_chiamate add constraint jarvis_chiamate_tipo_check check (tipo in ('richiesta', 'prova', 'briefing', 'bea', 'obiettivi', 'pioggia', 'workshop', 'automazione'));

-- Finché le leve non sono nell'app (IMPOSTAZIONI › CHIAMATE, 16.0 (2)) la telefonata del Workshop resta spenta; e il laboratorio parte acceso solo per
-- i progetti di prova («prova-…»). Si accende tutto con la build nuova.
insert into public.jarvis_chiamate_voci (voce, accesa) values ('workshop', false) on conflict (voce) do nothing;
insert into public.jarvis_cache (chiave, valore) values ('workshop_prove', '{"accese": false, "solo": "prova-"}'::jsonb) on conflict (chiave) do nothing;

-- La sveglia di ogni minuto: anche le corse ferme (la macchina non arriva o si è rotta) e gli avvisi delle 7
create or replace function public.sveglia_jarvis_auto() returns bigint
language plpgsql security definer set search_path to 'public', 'extensions' as $$
begin
  if exists (select 1 from public.jarvis_automazioni where accesa and prossima <= now())
     or exists (select 1 from public.jarvis_obiettivi where accesa and not gira and prossima <= now())
     or exists (select 1 from public.jarvis_chiamate where stato = 'attesa' and quando <= now() + interval '5 seconds')   -- la sveglia parte al secondo 0
     or exists (select 1 from public.jarvis_prove where stato = 'aperta' and vista < now() - interval '90 seconds')
     or exists (select 1 from public.jarvis_app where avvisa_alle <= now() and stato in ('pronta', 'parziale', 'errore'))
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
