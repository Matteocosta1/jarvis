-- FRIDAY v344 (20 dic 2026): tabelle e colonne che il cervello 344 di JARVIS usa, con i nomi di FRIDAY.
-- Esclusi: archivio, sviluppo, deploy, Instagram, reparto Bea, SOS, attese GitHub automatiche, maggiordomo/novità programmati (nessun cron).

-- colonne nuove sulle tabelle che ci sono già
alter table public.friday_aperti add column if not exists scade date;
alter table public.friday_aperti add column if not exists tenuto boolean not null default false;
alter table public.friday_episodi add column if not exists riservato text;
alter table public.friday_giornata add column if not exists friday_fuori text;

-- cronologia delle foto viste (l'immagine sta nello Storage privato «foto-viste», che il cervello crea da sé)
create table if not exists public.friday_foto (
  id bigint generated always as identity primary key,
  creato timestamptz not null default now(),
  dispositivo text,
  origine text not null default 'occhi',
  percorso text not null,
  impronta text not null unique,
  domanda text,
  descrizione text,
  lat double precision,
  lon double precision,
  vettore extensions.vector(384),
  vettore_g extensions.vector(768)
);
create index if not exists friday_foto_creato on public.friday_foto (creato desc);
create index if not exists friday_foto_vettore on public.friday_foto using hnsw (vettore extensions.vector_cosine_ops);
create index if not exists friday_foto_vettore_g on public.friday_foto using hnsw (vettore_g extensions.vector_cosine_ops);
create index if not exists friday_foto_senza_vettore on public.friday_foto (id) where vettore is null;
create index if not exists friday_foto_senza_vettore_g on public.friday_foto (id) where vettore_g is null;
alter table public.friday_foto enable row level security;
revoke all on public.friday_foto from anon, authenticated;
grant select, insert, update, delete on public.friday_foto to service_role;

-- la ricerca per significato accetta anche friday_foto
create or replace function public.friday_significato(tabella text, vettore extensions.vector, quanti integer default 10, soglia double precision default 0.8)
returns table(id bigint, somiglianza double precision) language plpgsql stable set search_path to 'public', 'extensions' as $function$
begin
  if tabella not in ('friday_memoria', 'friday_ricordi', 'friday_note', 'friday_diario', 'friday_episodi', 'friday_foto') then
    raise exception 'tabella non ammessa: %', tabella;
  end if;
  return query execute format(
    'select v.id, v.somiglianza from (
       select t.id, 1 - (t.vettore <=> $1) as somiglianza from public.%I t
       where t.vettore is not null order by t.vettore <=> $1 limit $2
     ) v where v.somiglianza >= $3 order by v.somiglianza desc', tabella)
  using vettore, least(greatest(coalesce(quanti, 10), 1), 50), coalesce(soglia, 0.8);
end $function$;
create or replace function public.friday_significato_g(tabella text, vettore extensions.vector, quanti integer default 10, soglia double precision default 0.7)
returns table(id bigint, somiglianza double precision) language plpgsql stable set search_path to 'public', 'extensions' as $function$
begin
  if tabella not in ('friday_memoria', 'friday_ricordi', 'friday_note', 'friday_diario', 'friday_episodi', 'friday_foto') then
    raise exception 'tabella non ammessa: %', tabella;
  end if;
  return query execute format(
    'select v.id, v.somiglianza from (
       select t.id, 1 - (t.vettore_g <=> $1) as somiglianza from public.%I t
       where t.vettore_g is not null order by t.vettore_g <=> $1 limit $2
     ) v where v.somiglianza >= $3 order by v.somiglianza desc', tabella)
  using vettore, least(greatest(coalesce(quanti, 10), 1), 50), coalesce(soglia, 0.7);
end $function$;

-- quante volte un fatto della memoria torna nelle frasi di Bea (usi_lui) e nelle risposte di FRIDAY (usi_friday)
create table if not exists public.friday_memoria_uso (
  id_fatto bigint primary key,
  usi_lui int not null default 0,
  usi_friday int not null default 0,
  primo timestamptz not null default now(),
  ultimo timestamptz not null default now()
);
alter table public.friday_memoria_uso enable row level security;
revoke all on public.friday_memoria_uso from anon, authenticated;

create or replace function public.friday_parole_chiave(t text, tutte boolean default false) returns text[]
language sql immutable as $$
  select coalesce(array_agg(distinct s), '{}') from (
    select left(translate(lower(w), 'àáèéìíòóùú', 'aaeeiioouu'), 6) s, w
    from regexp_split_to_table(coalesce(t, ''), '[^A-Za-zÀ-ÿ0-9]+') w
    where (tutte and length(w) >= 3) or length(w) >= 5 or (w ~ '^[A-ZÀ-Ý]' and length(w) >= 3)
  ) x
  where s <> all (array['beatri','friday','sempre','ancora','quando','perche','questo','questa','quello','quella','quelli',
    'quelle','tutto','tutti','tutte','molto','prima','dopo','anche','essere','avere','fatto','fare','della','delle','degli','nella',
    'nelle','sulla','sulle','dalla','dalle','come','dove','cosa','ogni','altro','altra','altri','sono','stato','stata','vuole',
    'piace','preferi','oggi','domani','adesso','allora','quindi','dicemb','novemb','ottobr','italia','cosi','grazie','bene',
    'bea','lei','mio','mia','suo','sua','per','con','non','che','una','uno','gli','del','dei','nel','sul','dal'])
$$;
alter table public.friday_memoria add column if not exists chiavi text[] generated always as (public.friday_parole_chiave(fatto)) stored;
create index if not exists friday_memoria_chiavi on public.friday_memoria using gin (chiavi);

create or replace function public.friday_fatti_toccati(testo text) returns table (id bigint, presi int, totali int)
language sql stable as $$
  with t as (select public.friday_parole_chiave(testo, true) p),
  validi as (select m.id, m.chiavi from public.friday_memoria m where m.scade is null or m.scade >= (now() at time zone 'Europe/Rome')::date),
  df as (select s, ln((select count(*) from validi)::numeric / count(*)) idf from validi, unnest(validi.chiavi) s group by s),
  cand as (select v.id, v.chiavi from validi v, t where v.chiavi && t.p),
  punti as (select c.id, cardinality(c.chiavi) totali,
      count(*) filter (where s = any (t.p))::int presi,
      sum(df.idf) filter (where s = any (t.p)) / nullif(sum(df.idf), 0) peso
    from cand c, t, unnest(c.chiavi) s join df using (s) group by c.id, c.chiavi)
  select id, presi, totali::int from punti
  where (presi >= 3 and peso >= 0.45) or (totali between 2 and 3 and presi = totali)
$$;

create or replace function public.friday_memoria_usata(frase text, risposta text) returns int
language plpgsql set search_path to 'public' as $$
declare n int;
begin
  with lei as (select id from public.friday_fatti_toccati(frase)),
       lei2 as (select id from public.friday_fatti_toccati(risposta)),
       tutti as (select id, bool_or(chi = 'lei') l, bool_or(chi = 'friday') j
                 from (select id, 'lei' chi from lei union all select id, 'friday' from lei2) x group by id)
  insert into public.friday_memoria_uso (id_fatto, usi_lui, usi_friday)
  select id, l::int, j::int from tutti
  on conflict (id_fatto) do update set usi_lui = friday_memoria_uso.usi_lui + excluded.usi_lui,
    usi_friday = friday_memoria_uso.usi_friday + excluded.usi_friday, ultimo = now();
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function public.friday_memoria_usata(text, text) from public, anon, authenticated;
revoke all on function public.friday_fatti_toccati(text) from public, anon, authenticated;

-- le battute della Confidente, finché il riassunto della conversazione non le ha lette
create table if not exists public.friday_riservate (
  id bigserial primary key,
  creato timestamptz not null default now(),
  dispositivo text,
  bea text not null,
  friday text
);
create index if not exists friday_riservate_creato on public.friday_riservate (creato);
alter table public.friday_riservate enable row level security;
revoke all on public.friday_riservate from anon, authenticated;

-- tabelle che il cervello legge nel turno: restano vuote finché non c'è chi le riempie (niente giri programmati)
create table if not exists public.friday_novita (
  id bigint generated always as identity primary key,
  giorno date not null,
  titolo text not null,
  perche text,
  fonte text,
  detta boolean not null default false,
  creato timestamptz not null default now()
);
alter table public.friday_novita enable row level security;
revoke all on public.friday_novita from anon, authenticated;

create table if not exists public.friday_attese (
  id bigserial primary key,
  creato timestamptz not null default now(),
  tipo text not null check (tipo in ('ramo', 'commit', 'ramo_nuovo', 'controllo')),
  repo text not null,
  ramo text not null default '',
  base text not null default '',
  nota text,
  avvisato timestamptz,
  esito text,
  detto timestamptz
);
alter table public.friday_attese enable row level security;
revoke all on public.friday_attese from anon, authenticated;
