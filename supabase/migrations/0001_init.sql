-- Commonplace — initial schema
-- Map-based social app: friends share photos, reviews, and "song drops" pinned to
-- locations around their city. Friendship is derived from *mutual* phone-contact matches.

-- ---------------------------------------------------------------------------
-- Extensions
-- ---------------------------------------------------------------------------
create extension if not exists "postgis";
create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------------
-- Profiles (1:1 with auth.users)
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  phone         text unique not null,           -- normalized E.164, e.g. +14155550123
  display_name  text not null default 'Friend',
  avatar_url    text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Address-book contacts uploaded by each user (normalized E.164 phone numbers).
-- Used purely to compute *mutual* friendships. A user may only read/write its own.
-- ---------------------------------------------------------------------------
create table if not exists public.user_contacts (
  owner_id    uuid not null references public.profiles (id) on delete cascade,
  phone       text not null,                    -- normalized E.164
  created_at  timestamptz not null default now(),
  primary key (owner_id, phone)
);
create index if not exists user_contacts_phone_idx on public.user_contacts (phone);

-- ---------------------------------------------------------------------------
-- Device push tokens (APNs) — for future server-driven notifications.
-- ---------------------------------------------------------------------------
create table if not exists public.device_tokens (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  token       text not null,
  platform    text not null default 'ios',
  updated_at  timestamptz not null default now(),
  primary key (user_id, token)
);

-- ---------------------------------------------------------------------------
-- Content tables. Every item is pinned to a geographic point.
-- ---------------------------------------------------------------------------
create table if not exists public.photos (
  id          uuid primary key default gen_random_uuid(),
  author_id   uuid not null references public.profiles (id) on delete cascade,
  location    geography(Point, 4326) not null,
  image_path  text not null,                    -- path within the `photos` storage bucket
  caption     text,
  place_name  text,
  created_at  timestamptz not null default now()
);
create index if not exists photos_author_idx on public.photos (author_id);
create index if not exists photos_location_idx on public.photos using gist (location);

create table if not exists public.reviews (
  id          uuid primary key default gen_random_uuid(),
  author_id   uuid not null references public.profiles (id) on delete cascade,
  location    geography(Point, 4326) not null,
  place_name  text not null,
  rating      smallint not null check (rating between 1 and 5),
  body        text,
  created_at  timestamptz not null default now()
);
create index if not exists reviews_author_idx on public.reviews (author_id);
create index if not exists reviews_location_idx on public.reviews using gist (location);

create table if not exists public.song_drops (
  id            uuid primary key default gen_random_uuid(),
  author_id     uuid not null references public.profiles (id) on delete cascade,
  location      geography(Point, 4326) not null,
  song_title    text not null,
  song_artist   text not null,
  artwork_url   text,
  song_url      text,                           -- Apple Music / Spotify link
  message       text,
  radius_m      double precision not null default 120,
  place_name    text,
  created_at    timestamptz not null default now()
);
create index if not exists song_drops_author_idx on public.song_drops (author_id);
create index if not exists song_drops_location_idx on public.song_drops using gist (location);

-- Tracks that a recipient has been notified about a song drop (dedupe).
create table if not exists public.song_drop_deliveries (
  song_drop_id  uuid not null references public.song_drops (id) on delete cascade,
  recipient_id  uuid not null references public.profiles (id) on delete cascade,
  delivered_at  timestamptz not null default now(),
  primary key (song_drop_id, recipient_id)
);

-- ---------------------------------------------------------------------------
-- Friendship: two users are friends iff each has the other's phone in contacts.
-- ---------------------------------------------------------------------------
create or replace function public.friend_ids(uid uuid)
returns table (friend_id uuid)
language sql
stable
security definer
set search_path = public
as $$
  select p.id
  from public.profiles me
  join public.user_contacts my_contacts on my_contacts.owner_id = me.id
  join public.profiles p on p.phone = my_contacts.phone          -- my contacts who have accounts
  join public.user_contacts their_contacts
        on their_contacts.owner_id = p.id
       and their_contacts.phone = me.phone                        -- ...and who also have me
  where me.id = uid
    and p.id <> uid;
$$;

-- Convenience: friends of the currently authenticated user.
create or replace function public.my_friend_ids()
returns table (friend_id uuid)
language sql
stable
security definer
set search_path = public
as $$
  select friend_id from public.friend_ids(auth.uid());
$$;

-- True when `other` is visible to the current user (self or mutual friend).
create or replace function public.is_visible_author(other uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select other = auth.uid()
      or exists (select 1 from public.friend_ids(auth.uid()) f where f.friend_id = other);
$$;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.profiles            enable row level security;
alter table public.user_contacts       enable row level security;
alter table public.device_tokens       enable row level security;
alter table public.photos              enable row level security;
alter table public.reviews             enable row level security;
alter table public.song_drops          enable row level security;
alter table public.song_drop_deliveries enable row level security;

-- profiles: readable by self + mutual friends; a matched contact is also readable so
-- that contact matching can resolve names. Writable only by self.
create policy profiles_select on public.profiles
  for select using (
    id = auth.uid()
    or public.is_visible_author(id)
    or exists (select 1 from public.user_contacts c
               where c.owner_id = auth.uid() and c.phone = profiles.phone)
  );
create policy profiles_insert on public.profiles
  for insert with check (id = auth.uid());
create policy profiles_update on public.profiles
  for update using (id = auth.uid()) with check (id = auth.uid());

-- user_contacts: fully private to the owner.
create policy contacts_all on public.user_contacts
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- device_tokens: private to the owner.
create policy tokens_all on public.device_tokens
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- content: authors manage their own rows; friends may read.
create policy photos_select on public.photos
  for select using (public.is_visible_author(author_id));
create policy photos_write on public.photos
  for all using (author_id = auth.uid()) with check (author_id = auth.uid());

create policy reviews_select on public.reviews
  for select using (public.is_visible_author(author_id));
create policy reviews_write on public.reviews
  for all using (author_id = auth.uid()) with check (author_id = auth.uid());

create policy song_drops_select on public.song_drops
  for select using (public.is_visible_author(author_id));
create policy song_drops_write on public.song_drops
  for all using (author_id = auth.uid()) with check (author_id = auth.uid());

-- deliveries: the recipient owns their delivery receipts.
create policy deliveries_all on public.song_drop_deliveries
  for all using (recipient_id = auth.uid()) with check (recipient_id = auth.uid());

-- ---------------------------------------------------------------------------
-- Read views exposing lat/lng + author info (security_invoker → honor RLS).
-- ---------------------------------------------------------------------------
create or replace view public.v_photos
  with (security_invoker = on) as
  select p.id, p.author_id, pr.display_name as author_name, pr.avatar_url as author_avatar,
         st_y(p.location::geometry) as lat, st_x(p.location::geometry) as lng,
         p.image_path, p.caption, p.place_name, p.created_at
  from public.photos p
  join public.profiles pr on pr.id = p.author_id;

create or replace view public.v_reviews
  with (security_invoker = on) as
  select r.id, r.author_id, pr.display_name as author_name, pr.avatar_url as author_avatar,
         st_y(r.location::geometry) as lat, st_x(r.location::geometry) as lng,
         r.place_name, r.rating, r.body, r.created_at
  from public.reviews r
  join public.profiles pr on pr.id = r.author_id;

create or replace view public.v_song_drops
  with (security_invoker = on) as
  select s.id, s.author_id, pr.display_name as author_name, pr.avatar_url as author_avatar,
         st_y(s.location::geometry) as lat, st_x(s.location::geometry) as lng,
         s.song_title, s.song_artist, s.artwork_url, s.song_url, s.message,
         s.radius_m, s.place_name, s.created_at
  from public.song_drops s
  join public.profiles pr on pr.id = s.author_id;

-- ---------------------------------------------------------------------------
-- Write RPCs (build geography from lat/lng; enforce author = caller).
-- ---------------------------------------------------------------------------
create or replace function public.create_photo(
  lat double precision, lng double precision,
  image_path text, caption text default null, place_name text default null)
returns uuid
language sql
security invoker
set search_path = public
as $$
  insert into public.photos (author_id, location, image_path, caption, place_name)
  values (auth.uid(), st_setsrid(st_makepoint(lng, lat), 4326)::geography, image_path, caption, place_name)
  returning id;
$$;

create or replace function public.create_review(
  lat double precision, lng double precision,
  place_name text, rating smallint, body text default null)
returns uuid
language sql
security invoker
set search_path = public
as $$
  insert into public.reviews (author_id, location, place_name, rating, body)
  values (auth.uid(), st_setsrid(st_makepoint(lng, lat), 4326)::geography, place_name, rating, body)
  returning id;
$$;

create or replace function public.create_song_drop(
  lat double precision, lng double precision,
  song_title text, song_artist text,
  artwork_url text default null, song_url text default null,
  message text default null, radius_m double precision default 120,
  place_name text default null)
returns uuid
language sql
security invoker
set search_path = public
as $$
  insert into public.song_drops
    (author_id, location, song_title, song_artist, artwork_url, song_url, message, radius_m, place_name)
  values
    (auth.uid(), st_setsrid(st_makepoint(lng, lat), 4326)::geography,
     song_title, song_artist, artwork_url, song_url, message, radius_m, place_name)
  returning id;
$$;

-- Nearby friends' song drops the caller has NOT yet been notified about.
-- Used by the app to register geofences for background arrival notifications.
create or replace function public.undelivered_song_drops_near(
  lat double precision, lng double precision, radius_m double precision default 5000)
returns table (
  id uuid, author_id uuid, author_name text,
  lat double precision, lng double precision,
  song_title text, song_artist text, artwork_url text, song_url text,
  message text, radius_m double precision, place_name text, created_at timestamptz)
language sql
stable
security invoker
set search_path = public
as $$
  select s.id, s.author_id, pr.display_name,
         st_y(s.location::geometry), st_x(s.location::geometry),
         s.song_title, s.song_artist, s.artwork_url, s.song_url,
         s.message, s.radius_m, s.place_name, s.created_at
  from public.song_drops s
  join public.profiles pr on pr.id = s.author_id
  where s.author_id <> auth.uid()
    and public.is_visible_author(s.author_id)
    and not exists (
      select 1 from public.song_drop_deliveries d
      where d.song_drop_id = s.id and d.recipient_id = auth.uid())
    and st_dwithin(s.location,
                   st_setsrid(st_makepoint(lng, lat), 4326)::geography,
                   radius_m)
  order by s.location <-> st_setsrid(st_makepoint(lng, lat), 4326)::geography
  limit 20;
$$;

-- Marks a song drop as delivered to the caller (idempotent).
create or replace function public.mark_song_drop_delivered(drop_id uuid)
returns void
language sql
security invoker
set search_path = public
as $$
  insert into public.song_drop_deliveries (song_drop_id, recipient_id)
  values (drop_id, auth.uid())
  on conflict do nothing;
$$;

-- ---------------------------------------------------------------------------
-- Contact sync: replace the caller's uploaded contact list in one call.
-- ---------------------------------------------------------------------------
create or replace function public.sync_contacts(phones text[])
returns integer
language plpgsql
security invoker
set search_path = public
as $$
declare
  n integer;
begin
  delete from public.user_contacts where owner_id = auth.uid();
  insert into public.user_contacts (owner_id, phone)
  select auth.uid(), distinct_phone
  from (select distinct unnest(phones) as distinct_phone) s
  where distinct_phone is not null and distinct_phone <> ''
  on conflict do nothing;
  select count(*) into n from public.user_contacts where owner_id = auth.uid();
  return n;
end;
$$;

-- Returns the caller's mutual friends as full profile rows.
create or replace function public.my_friends()
returns table (id uuid, display_name text, avatar_url text, phone text)
language sql
stable
security invoker
set search_path = public
as $$
  select p.id, p.display_name, p.avatar_url, p.phone
  from public.friend_ids(auth.uid()) f
  join public.profiles p on p.id = f.friend_id;
$$;

-- ---------------------------------------------------------------------------
-- Keep updated_at fresh on profiles.
-- ---------------------------------------------------------------------------
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end;
$$;
drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before update on public.profiles
  for each row execute function public.touch_updated_at();
