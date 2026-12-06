-- 6 dic (cervello 268): i tipi degli avvisi più chiari; «ramo» resta per gli avvisi già messi col 267
alter table public.jarvis_attese drop constraint if exists jarvis_attese_tipo_check;
alter table public.jarvis_attese add constraint jarvis_attese_tipo_check check (tipo in ('ramo', 'commit', 'ramo_nuovo', 'controllo'));
