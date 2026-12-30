-- 30 dic 2026 · IL LABORATORIO DEL WORKSHOP, seconda parte: l'isola (Dynamic Island e schermata bloccata) la aggiorna il server
-- Il gettone dell'attività accesa dall'iPhone per il lavoro in corso (azione «isola» di jarvis-app). Vuoto: nessuna isola accesa.
-- La tabella è chiusa (RLS senza regole): lo legge solo la funzione, e all'app non torna mai.
alter table public.jarvis_app add column if not exists isola text;
