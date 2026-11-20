-- YEMTRIP core schema: content tables (public read) + user tables (owner only).
-- No bookings / payments: prices are information only.

-- ---------- Shared helpers ----------
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

-- ---------- Content ----------
create table public.cities (
  id          text primary key,
  name_ar     text not null,
  name_en     text not null,
  image       text,
  lat         double precision not null,
  lng         double precision not null,
  sort_order  int not null default 0,
  created_at  timestamptz not null default now()
);

-- landmarks, hotels and events share the same core columns.
create table public.landmarks (
  id              text primary key,
  name_ar         text not null,
  name_en         text not null,
  city_id         text not null references public.cities(id) on delete restrict,
  area_ar         text,
  area_en         text,
  description_ar  text not null default '',
  description_en  text not null default '',
  category        text not null,              -- key, e.g. history / nature
  category_ar     text,
  category_en     text,
  images          text[] not null default '{}', -- first = card image
  large_image     text,
  lat             double precision not null,
  lng             double precision not null,
  approx_location boolean not null default false,
  is_featured     boolean not null default false,
  rating          numeric(2,1),
  reviews_count   int not null default 0,
  price_yer       int,                         -- info only
  interests       text[] not null default '{}',
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create table public.hotels (like public.landmarks including defaults including constraints);
alter table public.hotels add primary key (id),
  add foreign key (city_id) references public.cities(id) on delete restrict;

create table public.events (like public.landmarks including defaults including constraints);
alter table public.events add primary key (id),
  add foreign key (city_id) references public.cities(id) on delete restrict,
  add column event_date    date,   -- exact date when known
  add column start_time    time,
  add column end_time      time,
  add column date_label_ar text,   -- e.g. "كل جمعة" for recurring events
  add column date_label_en text;

create index on public.landmarks (city_id);
create index on public.hotels (city_id);
create index on public.events (city_id);
create index on public.events (event_date);

create trigger landmarks_updated before update on public.landmarks for each row execute function public.set_updated_at();
create trigger hotels_updated    before update on public.hotels    for each row execute function public.set_updated_at();
create trigger events_updated    before update on public.events    for each row execute function public.set_updated_at();

-- ---------- User tables ----------
create table public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text,
  avatar_url  text,
  locale      text not null default 'ar' check (locale in ('ar','en')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create trigger profiles_updated before update on public.profiles for each row execute function public.set_updated_at();

-- Create a profile row automatically on sign-up.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, full_name, avatar_url)
  values (new.id, new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'avatar_url')
  on conflict (id) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create table public.favorites (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  item_type   text not null check (item_type in ('landmark','hotel','event')),
  item_id     text not null,
  created_at  timestamptz not null default now(),
  unique (user_id, item_type, item_id)
);

create table public.trips (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null default auth.uid() references auth.users(id) on delete cascade,
  request           jsonb not null,             -- what the user asked (city, days, interests, text)
  plan_json         jsonb,                      -- final plan from the agents
  agent_trace_json  jsonb,                      -- steps recorded by _shared/trace.ts
  created_at        timestamptz not null default now()
);
create index on public.trips (user_id, created_at desc);

create table public.chat_messages (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  role        text not null check (role in ('user','assistant','system')),
  content     text not null,
  created_at  timestamptz not null default now()
);
create index on public.chat_messages (user_id, created_at);
create index on public.favorites (user_id);

-- ---------- RLS ----------
alter table public.cities        enable row level security;
alter table public.landmarks     enable row level security;
alter table public.hotels        enable row level security;
alter table public.events        enable row level security;
alter table public.profiles      enable row level security;
alter table public.favorites     enable row level security;
alter table public.trips         enable row level security;
alter table public.chat_messages enable row level security;

-- Public read for content.
create policy "public read" on public.cities    for select to anon, authenticated using (true);
create policy "public read" on public.landmarks for select to anon, authenticated using (true);
create policy "public read" on public.hotels    for select to anon, authenticated using (true);
create policy "public read" on public.events    for select to anon, authenticated using (true);

-- Owner only for user data.
create policy "own profile read"   on public.profiles for select to authenticated using ((select auth.uid()) = id);
create policy "own profile insert" on public.profiles for insert to authenticated with check ((select auth.uid()) = id);
create policy "own profile update" on public.profiles for update to authenticated
  using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

create policy "own rows" on public.favorites for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "own rows" on public.trips for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "own rows" on public.chat_messages for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Explicit grants (newer projects do not auto-expose new tables to the Data API).
grant select on public.cities, public.landmarks, public.hotels, public.events to anon, authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update, delete on public.favorites, public.trips, public.chat_messages to authenticated;
