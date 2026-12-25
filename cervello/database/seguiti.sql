-- Il seguito (25 dic 2026, organo 5): di ogni appunto della notte, che cosa è stato detto DOPO sulla stessa cosa (un altro appunto, o un fatto di JARVIS).
-- «Con chi vado al cinema?»: il 2 dicembre con uno, il 3 con un altro. Chi ritrova solo il primo ricordo risponde con una cosa vecchia. Nella mente, chi ricorda
-- anche il CAMBIAMENTO non confonde le due versioni, chi non lo ricorda sì (Wahlheim e Jacoby 2013). I legami li prepara la notte, senza modello e senza spesa.
-- Solo sulla copia: niente di JARVIS viene letto o toccato.
-- vale = vicinanza di significato + la spinta della parola più rara che hanno in comune (la stessa formula del banco: 0,02 + 0,06·w²). Letti 150 legami a campione:
-- da 0,90 in su 9 su 10 parlano della stessa cosa, fra 0,87 e 0,90 circa 6 su 10 (per questo, quando si usa, deve c'entrare anche con la domanda).
create table if not exists public.clone_seguiti (
  da bigint not null references public.clone_notte(id) on delete cascade,
  a_tipo text not null check (a_tipo in ('appunto','fatto')), a bigint not null, a_impronta text not null,   -- l'impronta: un fatto riscritto dopo non vale più finché la notte non lo rilega
  quando timestamptz not null,              -- quando è stata detta la cosa nuova
  vale real not null, creato timestamptz not null default now(),
  primary key (da, a_tipo, a));
alter table public.clone_seguiti enable row level security;
revoke all on public.clone_seguiti from anon, authenticated;
grant select on public.clone_seguiti to clone_lettura;
grant select, insert, update, delete on public.clone_seguiti to service_role;

-- p_dal: solo quello che è nato o cambiato da quel momento (ogni notte); -infinity rifà tutto
create or replace function public.clone_seguiti_fai(p_giro text, p_dal timestamptz default '-infinity', p_soglia real default 0.87) returns integer
language plpgsql security definer set search_path to 'public','extensions' as $$
declare n integer;
begin
  create temp table if not exists _cose (tipo text, id bigint, gruppo bigint, quando timestamptz, nata timestamptz, impronta text, v vector, w text[]) on commit drop;
  create temp table if not exists _rare (tipo text, id bigint, gruppo bigint, quando timestamptz, nata timestamptz, impronta text, v vector, w text[], p float8[]) on commit drop;
  truncate _cose; truncate _rare;
  insert into _cose
    select 'appunto', n.id, n.episodio, n.quando, n.creata, n.impronta_riga, v.vettore, tsvector_to_array(to_tsvector('italian', n.testo))
      from clone_notte n join clone_vettori v on v.impronta = n.impronta_riga where n.giro = p_giro and n.stato = 'valido'
    union all
    select 'fatto', m.id, -m.id, greatest(m.creata, coalesce(s.quando, m.creata)), greatest(m.creata, coalesce(s.quando, m.creata)), clone_impronta_riga(m.fatto), coalesce(v.vettore, m.vettore_g),
           tsvector_to_array(to_tsvector('italian', m.fatto))
      from clone_memoria m left join clone_vettori v on v.impronta = clone_impronta_riga(m.fatto)
      left join lateral (select max(s.quando) as quando from clone_memoria_storia s where s.memoria_id = m.id) s on true   -- un fatto riscritto vale da quando è stato riscritto
     where m.categoria <> 'jarvis' and coalesce(v.vettore, m.vettore_g) is not null;
  -- di ogni cosa restano solo le parole rare (in meno di √N cose), ognuna col suo peso: ln(N/df) / ln(N)
  insert into _rare
  with tot as (select greatest(count(*), 3)::float8 as t from _cose),
       peso as materialized (select u.w, ln(max(tot.t) / count(*)) / ln(max(tot.t)) as p from _cose c cross join lateral unnest(c.w) as u(w) cross join tot
                 where length(u.w) >= 3 and u.w !~ '^[0-9]' group by u.w having ln(max(tot.t) / count(*)) / ln(max(tot.t)) >= 0.5)
  select c.tipo, c.id, c.gruppo, c.quando, c.nata, c.impronta, c.v, array_agg(p.w order by p.w), array_agg(p.p order by p.w)
    from _cose c cross join lateral unnest(c.w) as u(w) join peso p on p.w = u.w group by c.tipo, c.id, c.gruppo, c.quando, c.nata, c.impronta, c.v;
  -- via i legami di quello che è cambiato o non c'è più
  delete from clone_seguiti g using clone_notte d where d.id = g.da and d.giro = p_giro and (p_dal = '-infinity'
    or not exists (select 1 from _cose c where c.tipo = 'appunto' and c.id = g.da and c.nata < p_dal)
    or not exists (select 1 from _cose c where c.tipo = g.a_tipo and c.id = g.a and c.impronta = g.a_impronta and c.nata < p_dal));
  insert into clone_seguiti (da, a_tipo, a, a_impronta, quando, vale)
  with nuove as materialized (select * from _rare where nata >= p_dal), vecchi as materialized (select * from _rare where nata < p_dal and tipo = 'appunto'),   -- ogni notte si parte dalle novità
  coppie as (
    select a.id as ai, b.tipo as bt, b.id as bi, b.impronta as bm, b.quando, 1 - (a.v <=> b.v) as sem, (select max(x.p) from unnest(a.w, a.p) as x(w, p) where x.w = any(b.w)) as p
      from nuove a join _rare b on a.tipo = 'appunto' and a.gruppo <> b.gruppo and b.quando > a.quando + (case when b.tipo = 'appunto' then interval '10 minutes' else interval '1 hour' end)
       and a.w && b.w and 1 - (a.v <=> b.v) >= p_soglia - 0.08
    union all
    select a.id, b.tipo, b.id, b.impronta, b.quando, 1 - (a.v <=> b.v), (select max(x.p) from unnest(a.w, a.p) as x(w, p) where x.w = any(b.w))
      from vecchi a join nuove b on a.gruppo <> b.gruppo and b.quando > a.quando + (case when b.tipo = 'appunto' then interval '10 minutes' else interval '1 hour' end)
       and a.w && b.w and 1 - (a.v <=> b.v) >= p_soglia - 0.08)
  select ai, bt, bi, bm, quando, sem + 0.02 + 0.06 * p * p from coppie where sem + 0.02 + 0.06 * p * p >= p_soglia
  on conflict (da, a_tipo, a) do update set quando = excluded.quando, vale = excluded.vale, a_impronta = excluded.a_impronta, creato = now();
  get diagnostics n = row_count; return n;
end $$;
revoke all on function public.clone_seguiti_fai(text, timestamptz, real) from public, anon, authenticated;
grant execute on function public.clone_seguiti_fai(text, timestamptz, real) to service_role;
