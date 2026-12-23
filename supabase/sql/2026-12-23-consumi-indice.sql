-- 23 dic 2026 (MARK XVI) · APPLICATO il 23 dic, 21:31 (migrazione jarvis_consumi_servizio_creato)
-- A ogni frase detta all'iPhone il cervello cerca le ultime 4 righe «silenzio_sbagliato» e aspetta la risposta prima di chiamare il modello.
-- Righe così non ce ne sono: il database scorreva tutta la tabella (35.336 righe) per scoprirlo. Misurato: 104 ms di media su 3.538 letture,
-- fino a 5,6 s col database carico. Con l'indice: da 1.069 pagine lette a 2, 0,08 ms. Il risultato è identico, il cervello non cambia.
-- Per tornare indietro: drop index public.jarvis_consumi_servizio_creato;
create index if not exists jarvis_consumi_servizio_creato on public.jarvis_consumi using btree (servizio, creato);
analyze public.jarvis_consumi;
