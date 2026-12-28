-- organi 14, 15 e 16 (28 dic): una tabella sola, solo etichette, mai il testo di quello che dice il signore.
--   mente     {vuole, sta, mosse, momento}     che cosa voleva e come stava, che mosse ha fatto JARVIS
--   dopamina  {mosse, momento, premio}          come ha preso quella risposta (-2…2)
--   freno     {perche, che}                     che cosa ha fermato il freno prima che diventasse voce, e come (togli, riscrivi, passa)
create table if not exists public.clone_dialogo (
  id bigint generated always as identity primary key,
  creato timestamptz not null default now(),
  organo text not null check (organo in ('mente', 'dopamina', 'freno')),
  dati jsonb not null
);
create index if not exists clone_dialogo_quando on public.clone_dialogo (organo, creato);
alter table public.clone_dialogo enable row level security;
revoke all on public.clone_dialogo from anon, authenticated;
grant select on public.clone_dialogo to clone_lettura;
grant select, insert, delete on public.clone_dialogo to service_role;
