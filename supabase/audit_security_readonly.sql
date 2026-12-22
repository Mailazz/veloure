-- VELOURE READ-ONLY SECURITY AUDIT
-- Run in Supabase SQL Editor. This file makes no changes.
-- Save the results (do not include API keys or passwords) for review.

-- 1) RLS status for public tables.
select n.nspname as schema_name,
       c.relname as table_name,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by c.relname;

-- 2) Column-level privileges on profiles (check internal fields carefully).
select grantee, privilege_type, column_name
from information_schema.column_privileges
where table_schema = 'public' and table_name = 'profiles'
order by grantee, column_name, privilege_type;

-- 3) Policies on public tables.
select schemaname, tablename, policyname, permissive, roles,
       cmd, qual, with_check
from pg_policies
where schemaname in ('public', 'storage')
order by schemaname, tablename, policyname;

-- 4) SECURITY DEFINER functions and their configured search_path.
select n.nspname as schema_name,
       p.proname as function_name,
       pg_get_function_identity_arguments(p.oid) as arguments,
       p.prosecdef as security_definer,
       p.proconfig as function_settings,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prosecdef
order by p.proname;

-- 5) Storage bucket visibility and restrictions.
select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
order by id;

-- 6) Check whether pg_cron is installed. If cron.job exists, inspect scheduled jobs
-- separately with: select * from cron.job;
select to_regclass('cron.job') as cron_job_table_available;

-- 7) Check whether the expected migration versions are recorded in the source files.
-- Migration history itself is project-specific; confirm schema_v3 through schema_v13
-- were run in the correct order in the actual Supabase project.
