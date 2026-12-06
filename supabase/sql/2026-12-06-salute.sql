-- 6 dic (il signore 18:15: «effettuare sempre test diagnostici»): la salute del cervello giorno per giorno, solo lettura, 0 $.
-- Si legge con: select * from jarvis_salute order by giorno desc limit 7;
-- Costi stimati come la sezione Costi (scritture della cache a 2×: un po' alti dal 266). La giornata tiene solo gli ultimi 3 giorni.
create or replace view public.jarvis_salute as
with c as (
  select (creato at time zone 'Europe/Rome')::date giorno, servizio, modello, esito, ms_prima_parola, app,
    coalesce(token_in,0) i, coalesce(token_cache,0) r, coalesce(token_cache_scrittura,0) w, coalesce(token_out,0) o
  from public.jarvis_consumi where creato > now() - interval '30 days'),
d as (
  select giorno,
    sum(case when modello ~* 'opus' then i*4+r*0.2+w*8+o*20 when modello ~* 'sonnet' then i*2+r*0.1+w*4+o*10
             when modello ~* 'haiku' then i*0.1+r*0.01+w*0.2+o*0.5 else 0 end) filter (where servizio = 'claude') / 1e6 dollari,
    sum(case when modello ~* 'opus' then i*4+r*0.2+w*8+o*20 else i*2+r*0.1+w*4+o*10 end)
      filter (where servizio = 'claude' and r < 1000 and w >= 40000) / 1e6 dollari_riscritture,
    count(*) filter (where servizio = 'claude' and r < 1000 and w >= 40000) riscritture,
    sum(i*2+r*0.1+w*4+o*10) filter (where servizio = 'claude' and esito = 'interrotta') / 1e6 dollari_interrotte,
    count(*) filter (where servizio = 'claude' and modello ~* 'opus') chiamate_opus,
    percentile_disc(0.5) within group (order by ms_prima_parola) filter (where servizio = 'turno' and esito in ('fine', 'anticipo')) ms_prima_parola_cervello,
    percentile_disc(0.5) within group (order by (app->>'ms_primo_suono')::int) filter (where servizio = 'turno_app' and app ? 'ms_primo_suono') ms_primo_suono_telefono,
    count(*) filter (where servizio = 'turno' and esito = 'interrotto') anticipi_interrotti
  from c group by 1),
g as (
  select (creato at time zone 'Europe/Rome')::date giorno, count(*) frasi,
    round(100.0 * count(*) filter (where coalesce(jarvis_fuori, jarvis) ~* '^(\[[a-z ]+\]\s*)?[^.!?]{0,70}, (quindi|allora|dunque)[.!?…]' or coalesce(jarvis_fuori, jarvis) ~* '^(\[[a-z ]+\]\s*)?(quindi|allora|dunque)\M') / nullif(count(*), 0), 1) eco_pct,
    round(100.0 * count(*) filter (where coalesce(jarvis_fuori, jarvis) ~* '\m(ha|aveva) ragione\M') / nullif(count(*), 0), 1) ha_ragione_pct,
    round(100.0 * count(*) filter (where coalesce(jarvis_fuori, jarvis) ~* '\mpes(a|ano|ante|i)\M') / nullif(count(*), 0), 1) pesa_pct,
    round(100.0 * count(*) filter (where length(coalesce(jarvis_fuori, jarvis, '')) >= 400) / nullif(count(*), 0), 1) lunghe_pct
  from public.jarvis_giornata group by 1)
select d.giorno, g.frasi, round(d.dollari::numeric, 2) dollari, round((d.dollari / nullif(g.frasi, 0))::numeric, 3) dollari_a_frase,
  d.riscritture, round(d.dollari_riscritture::numeric, 2) dollari_riscritture, round(d.dollari_interrotte::numeric, 2) dollari_interrotte,
  d.anticipi_interrotti, d.chiamate_opus, d.ms_prima_parola_cervello, d.ms_primo_suono_telefono,
  g.eco_pct, g.ha_ragione_pct, g.pesa_pct, g.lunghe_pct
from d left join g using (giorno);
revoke all on public.jarvis_salute from anon, authenticated;
