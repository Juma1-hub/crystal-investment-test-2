-- Daily earnings scheduler for CRYSTAL INVESTMENTS.
-- Prerequisites: deploy crystal-daily-accrual Edge Function and create Vault secrets:
--   crystal_supabase_url  -> https://<project-ref>.supabase.co
--   crystal_cron_secret  -> same random value as the Edge Function CRON_SECRET
-- The Edge Function must also have SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY set as private secrets.

create extension if not exists pg_cron;
create extension if not exists pg_net;

do $$
declare
  v_url text;
  v_secret text;
  v_timezone text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name='crystal_supabase_url' limit 1;
  select decrypted_secret into v_secret from vault.decrypted_secrets where name='crystal_cron_secret' limit 1;
  if coalesce(trim(v_url),'')='' or coalesce(trim(v_secret),'')='' then
    raise exception 'Create Vault secrets crystal_supabase_url and crystal_cron_secret before scheduling';
  end if;
  v_timezone:=coalesce(current_setting('cron.timezone',true),'UTC');
  if v_timezone not in ('UTC','Etc/UTC','GMT') then
    raise exception 'This schedule expects cron.timezone UTC; current value is %',v_timezone;
  end if;
  if not exists(select 1 from cron.job where jobname='crystal-daily-accrual') then
    perform cron.schedule(
      'crystal-daily-accrual',
      '5 22 * * *',
      $job$
        select net.http_post(
          url := (select rtrim(decrypted_secret,'/') from vault.decrypted_secrets where name='crystal_supabase_url' limit 1)
                 || '/functions/v1/crystal-daily-accrual',
          headers := jsonb_build_object(
            'Content-Type','application/json',
            'x-cron-secret',(select decrypted_secret from vault.decrypted_secrets where name='crystal_cron_secret' limit 1)
          ),
          body := jsonb_build_object('scheduled_at',now())
        );
      $job$
    );
  end if;
end;
$$;
