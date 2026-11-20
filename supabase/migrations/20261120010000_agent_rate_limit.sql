-- YEMAI per-user limit: max 20 agent requests per rolling hour.
-- The `agents` Edge Function calls agent_use_quota() with the user's own token
-- before running any agent. The table has RLS on and no policies, so users
-- cannot read, add or delete rows directly; only the function below writes it.

create table if not exists public.agent_requests (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references auth.users(id) on delete cascade,
  created_at  timestamptz not null default now()
);
create index if not exists agent_requests_user_time on public.agent_requests (user_id, created_at desc);

alter table public.agent_requests enable row level security;
revoke all on public.agent_requests from anon, authenticated;

-- Counts the caller's requests in the last hour. Under the limit: records one
-- and returns allowed = true. Over it: allowed = false and the minutes until
-- the oldest counted request leaves the window. The limit is fixed here so a
-- client cannot raise it.
create or replace function public.agent_use_quota()
returns table (allowed boolean, used integer, max_per_hour integer, retry_after_minutes integer)
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  lim constant integer := 20;
  n integer;
  oldest timestamptz;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  -- One request at a time per user, so two parallel calls cannot both pass.
  perform pg_advisory_xact_lock(hashtext(uid::text));
  select count(*), min(r.created_at) into n, oldest
    from public.agent_requests r
   where r.user_id = uid and r.created_at > now() - interval '1 hour';
  if n >= lim then
    return query select false, n, lim,
      greatest(1, ceil(extract(epoch from (oldest + interval '1 hour' - now())) / 60))::integer;
    return;
  end if;
  insert into public.agent_requests (user_id) values (uid);
  -- Keep the table small: drop this user's rows older than a day.
  delete from public.agent_requests where user_id = uid and created_at < now() - interval '1 day';
  return query select true, n + 1, lim, 0;
end;
$$;

revoke all on function public.agent_use_quota() from public, anon;
grant execute on function public.agent_use_quota() to authenticated;
