-- 29 dic 2026 (il signore 18:49: «mi piace che Jarvis mi avvisi da solo la sera degli eventi, cioè quando c'è un evento celeste»).
-- Ogni 10 minuti jarvis-cielo guarda se dove si trova l'iPhone è sera e se stasera c'è un evento da dire (una volta sola). Nessun modello, 0 $.
-- A tutte le ore, non solo quelle italiane: se è all'estero la sua sera è un'altra. Per spegnerli: select cron.unschedule('jarvis-cielo');
create or replace function public.sveglia_jarvis_cielo()
 returns bigint
 language plpgsql
 security definer
 set search_path to 'public', 'extensions'
as $function$
begin
  return net.http_post(
    url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-cielo',
    headers := public.intestazioni_interne(),
    body := '{"giro": true}'::jsonb,
    timeout_milliseconds := 60000);
end; $function$;
revoke all on function public.sveglia_jarvis_cielo() from public, anon, authenticated;

select cron.schedule('jarvis-cielo', '5-59/10 * * * *', 'select public.sveglia_jarvis_cielo()');
