# Daily investment accrual schedule

The isolated test project uses Supabase's database-native `pg_cron` scheduler. It calls the protected database accrual function directly; no Edge Function secret, service-role key or public HTTP endpoint is used by the scheduled job.

## Current test-project configuration

- Job name: `crystal-daily-investment-accrual`
- Schedule: `5 22 * * *` (22:05 UTC / 01:05 Africa/Nairobi)
- Database role: `postgres`
- Command sets the service-role JWT claim only inside the trusted cron execution, then calls `public.crystal_accrue_all_daily_earnings()`.
- The accrual function processes the previous completed Kenya-local day and is idempotent for each allocation/day.
- The job is active on the isolated test project only. Production has not been modified.

## Verification

Run:

```sql
select jobid, jobname, schedule, active, username
from cron.job
where jobname = 'crystal-daily-investment-accrual';

select jobid, status, start_time, end_time, return_message
from cron.job_run_details
where jobid = (select jobid from cron.job where jobname = 'crystal-daily-investment-accrual')
order by start_time desc
limit 20;
```

The first scheduled run should be checked after 22:05 UTC. The job may correctly return zero accruals while all investment divisions remain Draft and there are no active allocations.

## Safety

- Do not enable the eight divisions until their terms and transaction-specific risk disclosures are approved.
- Do not call the accrual function from an investor browser.
- Do not copy this test job to Production until a separately reviewed production deployment is approved.
- The legacy `crystal-daily-accrual` Edge Function remains deployed as a protected fallback; it is not the active scheduler.
