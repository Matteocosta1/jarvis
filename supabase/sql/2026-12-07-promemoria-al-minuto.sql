-- 7 dic 2026 (il signore 03:12: «procedi»): i promemoria con l'ora li dice JARVIS con la sua voce, al minuto.
-- Prima il giro delle promesse partiva ogni 15 minuti (fino a 14 minuti di ritardo). Ora il controllo è ogni minuto, ma la
-- funzione jarvis-briefing parte solo quando c'è davvero una promessa in scadenza: nessuna chiamata a vuoto.
create or replace function public.sveglia_jarvis_promesse()
 returns bigint
 language plpgsql
 security definer
 set search_path to 'public', 'extensions'
as $function$
begin
  if not exists (
    select 1 from public.jarvis_ricordi
    where tipo = 'promessa' and fatto = false and avvisato is null
      and quando <= now() and quando >= now() - interval '6 hours'
  ) then
    return null;
  end if;
  return net.http_post(
    url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-briefing',
    headers := public.intestazioni_interne(),
    body := '{"promesse": true}'::jsonb,
    timeout_milliseconds := 30000);
end; $function$;

select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'jarvis-promesse'), schedule := '* * * * *');
