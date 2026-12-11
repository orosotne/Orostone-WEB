-- ===========================================
-- Vzorky: rannú kontrolu spúšťa databáza (pg_cron), nie GitHub
-- ===========================================
-- Kontrolu zaseknutých objednávok vzoriek (funkcia sample-status s telom {"alert": true}) spúšťal
-- len GitHub Actions (.github/workflows/sample-status-alert.yml, rozvrh 5:00 UTC). GitHub spúšťa
-- naplánované behy tohto repozitára čoraz neskôr, pri každej minúte rozvrhu: v apríli 2026
-- o pol hodiny, v decembri 2026 o 12 hodín (10. 12. bežala o 20:36 UTC). Upozornenie na
-- zaseknutú objednávku tak prišlo večer alebo na druhý deň, nie ráno.
--
-- pg_cron beží v databáze projektu a funkciu volá o 5:00 UTC (6:00 SEČ / 7:00 SELČ).
-- Workflow na GitHube ostáva ako záloha: jeho beh sčervenie, keď funkcia neodpovie 200,
-- a ten istý e-mail v ten istý deň neodíde druhý raz (Idempotency-Key vo funkcii).
-- pg_net odpoveď funkcie nekontroluje, len ju 6 hodín drží v net._http_response.
--
-- PRED PRVÝM BEHOM uložiť tajný kľúč do Vaultu (raz, v SQL editore; hodnota nepatrí do repa).
-- Je to tajný kľúč `default`, ten istý ako GitHub secret SUPABASE_SECRET_KEY:
--   select vault.create_secret('sb_secret_…', 'supabase_secret_key',
--     'Volanie edge funkcií z pg_cron (hlavička apikey, _shared/auth.ts isServiceRole)');
-- Bez neho funkcia odpovie 401 a nič sa nepošle. Po výmene kľúča:
--   select vault.update_secret((select id from vault.secrets where name = 'supabase_secret_key'), 'sb_secret_…');
--
-- Kontrola po prvom behu:
--   select status, return_message, start_time from cron.job_run_details
--    where jobid = (select jobid from cron.job where jobname = 'sample-status-alert')
--    order by start_time desc limit 3;
--   select status_code, timed_out, error_msg, created from net._http_response
--    order by created desc limit 3;
-- Vypnutie: select cron.unschedule('sample-status-alert');

create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;

-- Do schémy extensions: v predvolenej public na to linter Supabase hlási extension_in_public.
-- Funkcie pg_net sú aj tak v jeho vlastnej schéme net.
create extension if not exists pg_net with schema extensions;

-- Opakované spustenie úlohu s rovnakým názvom prepíše, nepridá druhú.
select cron.schedule(
  'sample-status-alert',
  '0 5 * * *',
  $job$
  select net.http_post(
    url := 'https://xfkznvqufhnrphpdhfnc.supabase.co/functions/v1/sample-status',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', (select decrypted_secret from vault.decrypted_secrets where name = 'supabase_secret_key')
    ),
    body := '{"alert": true}'::jsonb,
    -- Funkcia odpovedá 2 až 3 sekundy, predvolený limit pg_net sú 2 sekundy.
    timeout_milliseconds := 30000
  );
  $job$
);
