-- 7 dic 2026 (il signore 03:43: «procedi»): B, pezzo 3, il giro del maggiordomo. Alle 10, alle 15 e alle 19 di Roma jarvis-briefing
-- chiede al cervello se c'è UNA cosa da dire adesso (le cose in sospeso, le date di oggi) e, se sì, la manda con la voce.
-- Le ore UTC sono doppie (8-9, 13-14, 17-18) per l'ora legale: la funzione controlla l'ora di Roma e salta le altre.
create or replace function public.sveglia_jarvis_maggiordomo()
 returns bigint
 language plpgsql
 security definer
 set search_path to 'public', 'extensions'
as $function$
begin
  return net.http_post(
    url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-briefing',
    headers := public.intestazioni_interne(),
    body := '{"maggiordomo": true}'::jsonb,
    timeout_milliseconds := 60000);
end; $function$;

select cron.schedule('jarvis-maggiordomo', '0 8,9,13,14,17,18 * * *', 'select public.sveglia_jarvis_maggiordomo()');
