-- Storage buckets for user media.
-- `photos`  : user-captured photos shown on the map.
-- `avatars` : profile pictures.

insert into storage.buckets (id, name, public)
values ('photos', 'photos', true)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do nothing;

-- Objects are stored under a per-user prefix: "<auth.uid()>/<uuid>.jpg".
-- Anyone authenticated can read (buckets are public for simple map rendering),
-- but only the owner may write/update/delete within their own prefix.

create policy "photos read"
  on storage.objects for select
  using (bucket_id = 'photos');

create policy "photos insert own"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "photos update own"
  on storage.objects for update to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "photos delete own"
  on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "avatars read"
  on storage.objects for select
  using (bucket_id = 'avatars');

create policy "avatars insert own"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "avatars update own"
  on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "avatars delete own"
  on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
