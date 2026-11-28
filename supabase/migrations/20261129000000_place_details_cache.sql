-- Cache of the Destination Expert's details for our own places (performance batch 2).
-- Only the agents Edge Function reads and writes it, with the service role on the
-- server. RLS is on and there are NO policies and NO grants for anon/authenticated,
-- so the app (and any user token) can neither read nor change it.
-- Rows are rebuilt after 30 days, or earlier when the place's name/description
-- (source_hash) or the Expert prompt version changes. Idempotent.

create table if not exists public.place_details (
  place_id    text not null check (char_length(place_id) between 1 and 80),
  lang        text not null check (lang in ('ar', 'en')),
  details     jsonb not null check (jsonb_typeof(details) = 'object' and octet_length(details::text) <= 8192),
  source_hash text not null check (char_length(source_hash) between 1 and 128),
  updated_at  timestamptz not null default now(),
  primary key (place_id, lang)
);

alter table public.place_details enable row level security;

revoke all on public.place_details from public, anon, authenticated;
grant select, insert, update, delete on public.place_details to service_role;

-- A cached row may only belong to a place that exists in our content tables.
create or replace function private.place_details_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from public.landmarks where id = new.place_id)
     and not exists (select 1 from public.hotels where id = new.place_id)
     and not exists (select 1 from public.events where id = new.place_id) then
    raise exception 'unknown place' using errcode = '23503';
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function private.place_details_guard() from public, anon, authenticated;

drop trigger if exists place_details_guard on public.place_details;
create trigger place_details_guard
  before insert or update on public.place_details
  for each row execute function private.place_details_guard();

comment on table public.place_details is
  'Expert details cache for catalog places; agents function only (service role). Refreshed after 30 days.';
