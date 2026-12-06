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
-- le parole di tutti i giorni. Un ricordo è «toccato» da un testo se ne ritrova almeno 2 parole chiave e almeno un terzo
-- (o tutte, se il ricordo ne ha 1 o 2).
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

create or replace function public.jarvis_fatti_toccati(testo text) returns table (id bigint, presi int, totali int)
language sql stable as $$
  with t as (select public.jarvis_parole_chiave(testo, true) p),
  f as (select m.id, public.jarvis_parole_chiave(m.fatto) k from public.jarvis_memoria m
        where m.scade is null or m.scade >= (now() at time zone 'Europe/Rome')::date)
  select f.id, cardinality(array(select unnest(f.k) intersect select unnest(t.p)))::int presi, cardinality(f.k)::int totali
  from f, t
  where cardinality(f.k) > 0
    and (cardinality(array(select unnest(f.k) intersect select unnest(t.p))) >= greatest(2, ceil(cardinality(f.k) / 3.0))
      or (cardinality(f.k) <= 2 and cardinality(array(select unnest(f.k) intersect select unnest(t.p))) = cardinality(f.k)))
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
