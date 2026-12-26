-- 26 dic 2026 · 16.0 (1): LE CHIAMATE FISSE (il signore: «ogni mattina alle 8, una data come il 28, sposta la chiamata: falle tutte»).
-- Una colonna sola, come in jarvis_obiettivi e jarvis_automazioni: null = una volta sola (com'erano tutte); se no
-- { giorni: [0..6] (0 = domenica), h, m (l'ora di Roma), fino?: "2026-12-31" (compreso), salta?: ["2026-12-28"] }.
-- `quando` resta la prossima volta, così la sveglia di ogni minuto (sveglia_jarvis_auto) e l'indice delle chiamate in attesa non cambiano.
alter table public.jarvis_chiamate add column if not exists regola jsonb;
-- Per tornare indietro: alter table public.jarvis_chiamate drop column regola; (dopo aver annullato le fisse)
