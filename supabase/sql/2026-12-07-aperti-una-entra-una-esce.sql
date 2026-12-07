-- 7 dic 2026 (il signore 03:38: tenute la 5, 6, 7, 10, 17 e 26 della lista; le altre chiuse): le cose in sospeso con la regola
-- «una entra, una esce». `scade` = il giorno in cui la cosa va fatta o succede (il giorno dopo esce da sola); `tenuto` = tenuta dal
-- signore: non esce per età, solo quando è fatta (l'archivista la chiude) o se la toglie lui.
alter table public.jarvis_aperti add column if not exists scade date;
alter table public.jarvis_aperti add column if not exists tenuto boolean not null default false;

-- la pulizia: restano aperte solo le sue (13 righe: differenziata, FRIDAY a Bea, Messina, i pezzi per lo stile, i flussi di lavoro,
-- l'analisi delle spese); le altre 99 chiuse (restano nel database, si possono riaprire)
update public.jarvis_aperti set tenuto = true where id in (19, 33, 34, 38, 61, 40, 72, 73, 74, 51, 65, 84, 114) and not chiuso;
update public.jarvis_aperti set chiuso = true where not chiuso and id not in (19, 33, 34, 38, 61, 40, 72, 73, 74, 51, 65, 84, 114);
