-- Read-only verification for 202612270001 administrator security correction.

select
  p.oid::regprocedure as function_signature,
  p.prosecdef as security_definer,
  p.proacl as execute_acl,
  pg_get_functiondef(p.oid) as function_definition
from pg_proc p
join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public'
  and p.proname in ('crystal_is_admin','crystal_is_supa_admin','rls_auto_enable')
order by p.proname;

select tablename,policyname,roles,cmd,qual
from pg_policies
where schemaname='public'
  and tablename='crystal_admin_conversations'
order by policyname;
