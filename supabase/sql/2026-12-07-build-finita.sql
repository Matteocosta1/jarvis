-- 7 dic 2026 (il signore 03:25: «procedi»): B, pezzo 2. Ogni 2 minuti jarvis-briefing guarda l'ultimo controllo di compilazione
-- finito sul ramo di Xcode di JARVIS e, se è nuovo, lo dice da sé con la voce (verde o rosso). Una lettura a GitHub, nessun modello.
create or replace function public.sveglia_jarvis_build()
 returns bigint
 language plpgsql
 security definer
 set search_path to 'public', 'extensions'
as $function$
begin
  return net.http_post(
    url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-briefing',
    headers := public.intestazioni_interne(),
    body := '{"build": true}'::jsonb,
    timeout_milliseconds := 30000);
end; $function$;

select cron.schedule('jarvis-build', '1-59/2 * * * *', 'select public.sveglia_jarvis_build()');
