-- 6 dic (cervello 271, il signore: «procedi»): la cache tenuta calda.
-- Ogni 5 minuti il giro programmato chiede al cervello di riscaldare la cache delle istruzioni (con la chiave interna del database,
-- che sul cervello vale solo per questo). Il cervello decide da sé: se c'è stata una chiamata a Sonnet negli ultimi 45 minuti non fa
-- niente; se no, una richiesta con max_tokens 0 rilegge istruzioni e strumenti dell'iPhone (≈0,007 $). Due riscritture di fila → fermo per il giorno.
create or replace function public.sveglia_jarvis_riscaldo()
returns bigint language plpgsql security definer set search_path = public, extensions as $$
begin
  return net.http_post(
    url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis',
    headers := public.intestazioni_interne(),
    body := '{"riscalda": true}'::jsonb,
    timeout_milliseconds := 60000);
end; $$;
-- select cron.schedule('jarvis-riscaldo', '*/5 * * * *', 'select public.sveglia_jarvis_riscaldo()');
-- per spegnerlo: select cron.unschedule('jarvis-riscaldo');
