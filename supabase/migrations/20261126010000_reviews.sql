-- Real reviews (batch 2). Idempotent: safe to run again.
--
-- * The fake rating / reviews_count columns are dropped from the content tables.
-- * reviews: one per user per place, rating 1–5, comment ≤ 500 chars.
--   RLS: everyone reads; a signed-in user adds, edits and deletes only their own.
-- * place_ratings: average + count per place (what cards and the filter show).
-- * review_feed: reviews + the author's public name/picture (never the email).
-- * public_profiles: name, picture, banner of users who wrote a review.

alter table public.landmarks drop column if exists rating;
alter table public.landmarks drop column if exists reviews_count;
alter table public.hotels    drop column if exists rating;
alter table public.hotels    drop column if exists reviews_count;
alter table public.events    drop column if exists rating;
alter table public.events    drop column if exists reviews_count;

create table if not exists public.reviews (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  item_type   text not null check (item_type in ('landmark', 'hotel', 'event')),
  item_id     text not null check (char_length(item_id) between 1 and 80),
  rating      smallint not null check (rating between 1 and 5),
  comment     text check (comment is null or char_length(comment) <= 500),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  constraint reviews_one_per_place unique (user_id, item_type, item_id)
);
create index if not exists reviews_item_idx on public.reviews (item_type, item_id, created_at desc);
create index if not exists reviews_user_idx on public.reviews (user_id, created_at desc);

-- The place must exist; on edit only rating/comment may change.
create or replace function public.reviews_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if not (
      (new.item_type = 'landmark' and exists (select 1 from public.landmarks where id = new.item_id)) or
      (new.item_type = 'hotel'    and exists (select 1 from public.hotels    where id = new.item_id)) or
      (new.item_type = 'event'    and exists (select 1 from public.events    where id = new.item_id))
    ) then
      raise exception 'unknown place' using errcode = '23503';
    end if;
    new.created_at := now();
  else
    new.user_id    := old.user_id;
    new.item_type  := old.item_type;
    new.item_id    := old.item_id;
    new.created_at := old.created_at;
  end if;
  new.comment := nullif(btrim(new.comment), '');
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists reviews_guard on public.reviews;
create trigger reviews_guard before insert or update on public.reviews
  for each row execute function public.reviews_guard();

alter table public.reviews enable row level security;

drop policy if exists "reviews read"       on public.reviews;
drop policy if exists "reviews insert own" on public.reviews;
drop policy if exists "reviews update own" on public.reviews;
drop policy if exists "reviews delete own" on public.reviews;
create policy "reviews read"       on public.reviews for select to anon, authenticated using (true);
create policy "reviews insert own" on public.reviews for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "reviews update own" on public.reviews for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "reviews delete own" on public.reviews for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.reviews from anon, authenticated;
grant select on public.reviews to anon, authenticated;
grant insert (item_type, item_id, rating, comment) on public.reviews to authenticated;
grant update (rating, comment) on public.reviews to authenticated;
grant delete on public.reviews to authenticated;

-- Average + count per place (reads reviews with the caller's rights).
create or replace view public.place_ratings with (security_invoker = true) as
  select item_type, item_id,
         round(avg(rating)::numeric, 1)::float8 as avg_rating,
         count(*)::int as reviews_count
  from public.reviews
  group by item_type, item_id;

-- Public author info. These two views run with the owner's rights on purpose
-- (profiles are owner-only), and expose only these safe columns — no email,
-- no locale, nothing else.
create or replace view public.review_feed with (security_invoker = false) as
  select r.id, r.user_id, r.item_type, r.item_id, r.rating, r.comment, r.created_at, r.updated_at,
         p.full_name as author_name, p.avatar_path as author_avatar_path
  from public.reviews r
  join public.profiles p on p.id = r.user_id;

create or replace view public.public_profiles with (security_invoker = false) as
  select p.id, p.full_name, p.avatar_path, p.banner_path
  from public.profiles p
  where exists (select 1 from public.reviews r where r.user_id = p.id);

revoke all on public.place_ratings, public.review_feed, public.public_profiles from anon, authenticated;
grant select on public.place_ratings, public.review_feed, public.public_profiles to anon, authenticated;
