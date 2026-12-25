-- Il modo (25 dic 2026, organo 7, la memoria procedurale): come il signore vuole che gli si parli, per situazione. Ogni riga nasce da correzioni sue già in memoria
-- (fatti = da quali). «sempre» sta in testa a ogni richiesta; le altre tornano solo nella loro situazione. Il testo è roba sua: sta qui, non nel codice.
-- Solo sulla copia: niente di JARVIS viene letto o toccato.
create table if not exists public.clone_modo (
  id bigint generated always as identity primary key,
  situazione text not null check (situazione in ('sempre','congedo','carica','correzione','complimento','stanco','racconta','scherzo','opere','lavoro','parere','esempio')),
  testo text not null check (length(testo) between 10 and 320), fatti bigint[] not null default '{}',   -- le correzioni da cui viene
  peso integer not null default 1,          -- quante volte l'ha dovuto ripetere
  stato text not null default 'valido' check (stato in ('valido','ritirato')), creato timestamptz not null default now(), unique (situazione, testo));
alter table public.clone_modo enable row level security;
revoke all on public.clone_modo from anon, authenticated;
grant select on public.clone_modo to clone_lettura;
grant select, insert, update on public.clone_modo to service_role;
