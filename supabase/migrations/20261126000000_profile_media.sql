-- Profile picture + banner (batch 1). Idempotent: safe to run again.
--
-- Files live in the public bucket `profile-media` under `<user id>/`:
--   <uid>/avatar-<unix ms>.jpg   (square, 512 px)
--   <uid>/banner-<unix ms>.jpg   (3:1, 1500 px)
-- profiles.avatar_path / banner_path hold the object path (not a URL). The
-- check constraints make sure a user can only point at a file in their own
-- folder, even though the owner may update their own profile row.

alter table public.profiles add column if not exists avatar_path text;
alter table public.profiles add column if not exists banner_path text;

alter table public.profiles drop constraint if exists profiles_avatar_path_own;
alter table public.profiles add constraint profiles_avatar_path_own
  check (avatar_path is null or avatar_path ~ ('^' || id::text || '/avatar-[0-9]{1,16}\.jpg$'));
alter table public.profiles drop constraint if exists profiles_banner_path_own;
alter table public.profiles add constraint profiles_banner_path_own
  check (banner_path is null or banner_path ~ ('^' || id::text || '/banner-[0-9]{1,16}\.jpg$'));

-- Name length limit (the user can now edit it).
alter table public.profiles drop constraint if exists profiles_full_name_len;
alter table public.profiles add constraint profiles_full_name_len
  check (full_name is null or char_length(full_name) <= 60);

-- Bucket: public read, 2 MB max, images only.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-media', 'profile-media', true, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Policies on storage.objects: anyone can view, only the owner can write in
-- their own folder (first path segment = auth.uid()).
drop policy if exists "profile media read" on storage.objects;
create policy "profile media read" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'profile-media');

drop policy if exists "profile media insert own" on storage.objects;
create policy "profile media insert own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'profile-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "profile media update own" on storage.objects;
create policy "profile media update own" on storage.objects
  for update to authenticated
  using (bucket_id = 'profile-media' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'profile-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "profile media delete own" on storage.objects;
create policy "profile media delete own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'profile-media' and (storage.foldername(name))[1] = (select auth.uid())::text);
