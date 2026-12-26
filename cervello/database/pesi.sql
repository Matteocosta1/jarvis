-- Organo 10, l'amigdala (26 dic 2026): quanto ha pesato per lui ogni appunto della notte, da -3 (una perdita) a +3 (una conquista); 0 = un'informazione e basta.
-- Lo scrive il sonno insieme all'appunto. Serve a due cose: ritrovare com'è andata quando dice come sta, e non lasciar sbiadire quello che conta (oblio). Solo sulla COPIA.
alter table public.clone_notte add column if not exists peso smallint not null default 0 check (peso between -3 and 3);
