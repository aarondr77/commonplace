-- Fix: undelivered_song_drops_near returned nothing, disabling the flagship
-- song-drop arrival feature.
--
-- In a `language sql` function the RETURNS TABLE output column names share a
-- namespace with the input parameters. The original definition named both the
-- inputs and the output columns `lat` / `lng` / `radius_m`, so inside the body
-- `st_makepoint(lng, lat)` and the `st_dwithin(..., radius_m)` bound to the
-- (unpopulated) output columns instead of the caller's arguments — the distance
-- predicate matched no rows. Rename the parameters to remove the collision.

drop function if exists public.undelivered_song_drops_near(double precision, double precision, double precision);

create or replace function public.undelivered_song_drops_near(
  in_lat double precision, in_lng double precision, in_radius_m double precision default 5000)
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
                   st_setsrid(st_makepoint(in_lng, in_lat), 4326)::geography,
                   in_radius_m)
  order by s.location <-> st_setsrid(st_makepoint(in_lng, in_lat), 4326)::geography
  limit 20;
$$;
