-- 291 (6 dic, il signore: «tienile e usale in modo dinamico e a seconda della modalità… anche per più tempo»)
-- La parte riservata di ogni conversazione: le questioni personali con i nomi, che il riassunto normale non dice.
alter table public.jarvis_episodi add column if not exists riservato text;

-- Le battute della Confidente, solo finché il riassunto della conversazione non le ha lette (poi si cancellano; al massimo 7 giorni).
create table if not exists public.jarvis_riservate (
  id bigserial primary key,
  creato timestamptz not null default now(),
  dispositivo text,
  signore text not null,
  jarvis text
);
create index if not exists jarvis_riservate_creato on public.jarvis_riservate (creato);
alter table public.jarvis_riservate enable row level security;   -- come le altre tabelle di JARVIS: solo il cervello (service_role)
