-- Security batch 2 (docs/audits/security_report.md: F8, F11, F12, F14).
-- Idempotent: safe to run again. RLS stays the main guard; this adds limits
-- and removes privileges the app never uses.

-- ---------- F8: profile-media bucket ----------
-- The bucket stays public, so /storage/v1/object/public/... links keep working
-- (public downloads do not read these policies). Listing is no longer open to
-- everyone: a signed-in user can only see their own folder (needed to delete
-- their old picture). New files must use the app's name pattern, and a user
-- may keep at most 6 files (the app keeps 2: avatar + banner).
drop policy if exists "profile media read" on storage.objects;
drop policy if exists "profile media read own" on storage.objects;
create policy "profile media read own" on storage.objects
  for select to authenticated
  using (bucket_id = 'profile-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- The count runs in a security definer function: a policy on storage.objects
-- cannot query storage.objects itself (Postgres: infinite recursion). It lives
-- in schema "private", which the Data API does not expose, and only counts the
-- caller's own folder.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create or replace function private.profile_media_count()
returns integer language sql stable security definer set search_path = '' as $$
  select count(*)::integer from storage.objects o
   where o.bucket_id = 'profile-media'
     and (storage.foldername(o.name))[1] = (select auth.uid())::text;
$$;
revoke all on function private.profile_media_count() from public, anon;
grant execute on function private.profile_media_count() to authenticated;

drop policy if exists "profile media insert own" on storage.objects;
create policy "profile media insert own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'profile-media'
    and name ~ ('^' || (select auth.uid())::text || '/(avatar|banner)-[0-9]{1,16}\.jpg$')
    and private.profile_media_count() < 6
  );

-- The app never overwrites a file (a new name every time), so no update.
drop policy if exists "profile media update own" on storage.objects;

-- ---------- F11: size limits on direct writes ----------
alter table public.trips drop constraint if exists trips_request_size;
alter table public.trips add constraint trips_request_size
  check (octet_length(request::text) <= 16384);
alter table public.trips drop constraint if exists trips_plan_size;
alter table public.trips add constraint trips_plan_size
  check (plan_json is null or octet_length(plan_json::text) <= 262144);
alter table public.trips drop constraint if exists trips_trace_size;
alter table public.trips add constraint trips_trace_size
  check (agent_trace_json is null or octet_length(agent_trace_json::text) <= 262144);

-- Only user / assistant turns; "system" is not allowed from anyone.
alter table public.chat_messages drop constraint if exists chat_messages_role_check;
alter table public.chat_messages add constraint chat_messages_role_check
  check (role in ('user', 'assistant'));
alter table public.chat_messages drop constraint if exists chat_messages_content_len;
alter table public.chat_messages add constraint chat_messages_content_len
  check (char_length(content) between 1 and 8000);

alter table public.favorites drop constraint if exists favorites_item_id_len;
alter table public.favorites add constraint favorites_item_id_len
  check (char_length(item_id) between 1 and 80);

-- ---------- F14: profiles ----------
-- avatar_url was never used (pictures use avatar_path); drop it.
-- The sign-up trigger trims the name to 60 characters, so a long name can
-- never make sign-up fail (the app also refuses it with an Arabic message).
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, nullif(left(btrim(coalesce(new.raw_user_meta_data->>'full_name', '')), 60), ''))
  on conflict (id) do nothing;
  return new;
end $$;

alter table public.profiles drop column if exists avatar_url;

-- ---------- F12: only the privileges the app uses ----------
-- Revoking table privileges also removes the column privileges.
revoke all on public.cities, public.landmarks, public.hotels, public.events,
  public.profiles, public.favorites, public.trips, public.chat_messages
  from anon, authenticated;

-- Content: read only.
grant select on public.cities, public.landmarks, public.hotels, public.events to anon, authenticated;

-- Profiles: the app reads its own row and upserts name / picture paths
-- (PostgREST's upsert also sets id; RLS keeps id = auth.uid()).
grant select on public.profiles to authenticated;
grant insert (id, full_name, avatar_path, banner_path) on public.profiles to authenticated;
grant update (id, full_name, avatar_path, banner_path) on public.profiles to authenticated;

-- Favorites: list, add (user_id comes from the default auth.uid()), remove.
grant select, delete on public.favorites to authenticated;
grant insert (item_type, item_id) on public.favorites to authenticated;

-- Trips: saved by the agents function with the user's token; the app lists and deletes.
grant select, delete on public.trips to authenticated;
grant insert (request, plan_json, agent_trace_json) on public.trips to authenticated;

-- Chat: saved by the agents function with the user's token; the app lists.
grant select on public.chat_messages to authenticated;
grant insert (role, content) on public.chat_messages to authenticated;

-- New tables made by postgres are no longer opened to anon/authenticated
-- automatically: every new table needs its own explicit grants.
alter default privileges for role postgres in schema public
  revoke all on tables from anon, authenticated;
