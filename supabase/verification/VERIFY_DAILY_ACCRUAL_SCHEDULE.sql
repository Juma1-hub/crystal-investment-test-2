-- Read-only scheduler verification. Does not create, change or delete jobs.
select jobid,jobname,schedule,command,active
from cron.job
where jobname='crystal-daily-accrual';

select id,status_code,created,timed_out,error_msg
from net._http_response
order by created desc
limit 20;

select max(accrual_date) as latest_kes_accrual_date,
       count(*) filter(where accrual_date=(now() at time zone 'Africa/Nairobi')::date-1) as yesterday_rows
from public.investment_daily_accruals
where currency='KES';
