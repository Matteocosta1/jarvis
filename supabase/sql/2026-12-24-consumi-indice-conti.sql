-- 24 dic 2026 (il signore: «sì»). La sezione Costi: jarvis_costi() somma i consumi di un periodo, una trentina di volte a ogni
-- apertura. Con questo indice legge solo le righe che servono, senza aprire la tabella: un mese da 15.501 pagine a 104,
-- stesso risultato (impronta uguale prima e dopo).
create index if not exists jarvis_consumi_conti on public.jarvis_consumi
  using btree (servizio, creato) include (modello, token_in, token_cache, token_cache_scrittura, token_out, caratteri);
-- la pulizia automatica passa più spesso: è quella che permette di leggere dal solo indice
alter table public.jarvis_consumi set (autovacuum_vacuum_insert_scale_factor = 0.02, autovacuum_vacuum_insert_threshold = 800, autovacuum_analyze_scale_factor = 0.05);
-- Non ancora tolto (serve la conferma del signore su Supabase): jarvis_consumi_servizio_creato, che questo già copre.
--   drop index public.jarvis_consumi_servizio_creato;
-- Per tornare indietro:
--   drop index public.jarvis_consumi_conti;
--   alter table public.jarvis_consumi reset (autovacuum_vacuum_insert_scale_factor, autovacuum_vacuum_insert_threshold, autovacuum_analyze_scale_factor);
