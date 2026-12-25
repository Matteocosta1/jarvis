-- La ricerca per parole del banco sulla copia: senza indice il tempo cresce coi ricordi (a 3.750 fatti circa 0,07 s per parola).
create index if not exists clone_memoria_parole_idx on public.clone_memoria using gin (to_tsvector('italian'::regconfig, fatto));
create index if not exists clone_episodi_parole_idx on public.clone_episodi using gin (to_tsvector('italian'::regconfig, riassunto));
create index if not exists clone_ricordi_parole_idx on public.clone_ricordi using gin (to_tsvector('italian'::regconfig, testo));
