-- 292 (6 dic, piano «memoria come un cervello», pezzo 1a; il signore 18:19: «procedi, poi test e poi analizza»)
-- Si conta soltanto: quante volte un ricordo torna in una frase del signore (usi_lui) o in una risposta di JARVIS (usi_jarvis).
-- Nessun effetto sul comportamento: servirà al pezzo 1b (i posti fissi, una entra e una esce per importanza).
create table if not exists public.jarvis_memoria_uso (
  id_fatto bigint primary key,
  usi_lui int not null default 0,
  usi_jarvis int not null default 0,
  primo timestamptz not null default now(),
  ultimo timestamptz not null default now()
);
alter table public.jarvis_memoria_uso enable row level security;   -- solo il cervello (service_role)

-- Le «parole chiave» di un testo: parole di almeno 5 lettere o nomi con la maiuscola (Bea, Pier), tagliate a 6 lettere, senza
-- le parole di tutti i giorni.
create or replace function public.jarvis_parole_chiave(t text, tutte boolean default false) returns text[]
language sql immutable as $$
  select coalesce(array_agg(distinct s), '{}') from (
    select left(translate(lower(w), 'àáèéìíòóùú', 'aaeeiioouu'), 6) s, w
    from regexp_split_to_table(coalesce(t, ''), '[^A-Za-zÀ-ÿ0-9]+') w
    where (tutte and length(w) >= 3) or length(w) >= 5 or (w ~ '^[A-ZÀ-Ý]' and length(w) >= 3)
  ) x
  where s <> all (array['alessa','jarvis','signor','sempre','ancora','quando','perche','questo','questa','quello','quella','quelli',
    'quelle','tutto','tutti','tutte','molto','prima','dopo','anche','essere','avere','fatto','fare','della','delle','degli','nella',
    'nelle','sulla','sulle','dalla','dalle','come','dove','cosa','ogni','altro','altra','altri','sono','stato','stata','vuole',
    'piace','preferi','oggi','domani','adesso','allora','quindi','dicemb','novemb','ottobr','italia','cosi','grazie','bene',
    'sir','lei','mio','mia','suo','sua','per','con','non','che','una','uno','gli','del','dei','nel','sul','dal'])
$$;

-- Le parole chiave di ogni ricordo sono calcolate una volta e tenute nella colonna `chiavi` (si aggiornano da sole col fatto).
alter table public.jarvis_memoria add column if not exists chiavi text[] generated always as (public.jarvis_parole_chiave(fatto)) stored;
create index if not exists jarvis_memoria_chiavi on public.jarvis_memoria using gin (chiavi);

-- Le parole rare contano di più (come «brioche» o «Messina» rispetto a «cliente»): peso = parole rare in comune / tutte le sue.
-- Prova sulla giornata (3 giorni, 723 turni): con «2 parole e un terzo» molti falsi (il compleanno toccato da «confermo»,
-- «Cloud Code» da frasi qualsiasi); con almeno 3 parole e metà del peso quasi tutti giusti: 0,06 ricordi a frase sua, 0,13 a
-- risposta, 86 ricordi diversi in 3 giorni. Circa 13 ms a chiamata.
create or replace function public.jarvis_fatti_toccati(testo text) returns table (id bigint, presi int, totali int)
language sql stable as $$
  with t as (select public.jarvis_parole_chiave(testo, true) p),
  validi as (select m.id, m.chiavi from public.jarvis_memoria m where m.scade is null or m.scade >= (now() at time zone 'Europe/Rome')::date),
  df as (select s, ln((select count(*) from validi)::numeric / count(*)) idf from validi, unnest(validi.chiavi) s group by s),
  cand as (select v.id, v.chiavi from validi v, t where v.chiavi && t.p),
  punti as (select c.id, cardinality(c.chiavi) totali,
      count(*) filter (where s = any (t.p))::int presi,
      sum(df.idf) filter (where s = any (t.p)) / nullif(sum(df.idf), 0) peso
    from cand c, t, unnest(c.chiavi) s join df using (s) group by c.id, c.chiavi)
  select id, presi, totali::int from punti
  where (presi >= 3 and peso >= 0.45) or (totali between 2 and 3 and presi = totali)
$$;

-- Una chiamata a fine turno (in sottofondo): conta i ricordi toccati dalla frase e dalla risposta. Restituisce quanti ne ha contati.
create or replace function public.jarvis_memoria_usata(frase text, risposta text) returns int
language plpgsql as $$
declare n int;
begin
  with lui as (select id from public.jarvis_fatti_toccati(frase)),
       lui2 as (select id from public.jarvis_fatti_toccati(risposta)),
       tutti as (select id, bool_or(chi = 'lui') l, bool_or(chi = 'jarvis') j
                 from (select id, 'lui' chi from lui union all select id, 'jarvis' from lui2) x group by id)
  insert into public.jarvis_memoria_uso (id_fatto, usi_lui, usi_jarvis)
  select id, l::int, j::int from tutti
  on conflict (id_fatto) do update set usi_lui = jarvis_memoria_uso.usi_lui + excluded.usi_lui,
    usi_jarvis = jarvis_memoria_uso.usi_jarvis + excluded.usi_jarvis, ultimo = now();
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function public.jarvis_memoria_usata(text, text) from anon, authenticated;
revoke all on function public.jarvis_fatti_toccati(text) from anon, authenticated;
