-- 28 dic 2026 (il signore 15:29: «si chiudi»): i due giri del 7 dicembre erano rimasti senza la riga che toglie il permesso agli altri,
-- come hanno invece tutte le altre sveglie. pg_cron gira come postgres e service_role resta: i giri programmati continuano.
revoke all on function public.sveglia_jarvis_build() from public, anon, authenticated;
revoke all on function public.sveglia_jarvis_maggiordomo() from public, anon, authenticated;
