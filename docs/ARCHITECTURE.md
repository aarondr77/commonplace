# Architecture

## Data model (Supabase / Postgres + PostGIS)

```
auth.users ──1:1── profiles(id, phone, display_name, avatar_url)
                       │
       ┌───────────────┼────────────────────────────┐
       │               │                             │
 user_contacts     photos / reviews / song_drops   device_tokens
 (owner_id,        (author_id, location geography,  (user_id, token)
  phone)            + type-specific columns)
```

- **Friendship is computed, not stored.** `friend_ids(uid)` returns users where a
  *mutual* `user_contacts` edge exists (A has B's phone AND B has A's phone). This
  powers both the friends list (`my_friends`) and content visibility.
- **All content is geotagged** with a `geography(Point,4326)` column and a GiST
  index for fast radius queries (`ST_DWithin`, `<->`).

### Security (RLS)

Every table has row-level security. Content `SELECT` policies call
`is_visible_author(author_id)` → true for self or a mutual friend. Writes are
restricted to `author_id = auth.uid()`. `user_contacts` and `device_tokens` are
private to their owner. Reads go through `security_invoker` views (`v_photos`,
etc.) that expose `lat`/`lng` via `ST_Y/ST_X` and join author info — so the Swift
models stay plain `Codable`. Writes go through `SECURITY INVOKER` RPCs that build
the geography from lat/lng.

## iOS app

MVVM-ish with SwiftUI + `ObservableObject` stores:

- `SessionStore` — observes `auth.authStateChanges`; drives the root routing
  (`loading → signedOut → needsProfile → signedIn`).
- `ContentService` — reads the `v_*` views, writes via `create_*` RPCs, resolves
  storage public URLs.
- `MapStore` — loads photos/reviews/song drops and flattens them into
  `AnyMapAnnotation`s for the MapKit map; supports per-kind filtering.
- `ContactsService` — reads the address book, normalizes to E.164
  (`PhoneNumber`), uploads via `sync_contacts`, resolves `my_friends`.
- `LocationManager` — authorization, location updates, and CoreLocation geofence
  monitoring.
- `NotificationManager` — local notifications + APNs token registration.
- `SongDropMonitor` — the glue for the flagship feature (below).

## The song-drop notification flow

The requirement — *"when your friend goes to that location, they get a
notification"* — is implemented **on-device** so it works in the background
without a server round-trip:

1. As the user moves, `LocationManager` reports significant location changes.
2. `SongDropMonitor` calls `undelivered_song_drops_near(lat,lng)` → the 20 nearest
   friend song drops the user hasn't been notified about.
3. Those become `CLCircularRegion` geofences (iOS caps monitored regions at 20).
4. On `didEnterRegion` (fires in the background), `SongDropMonitor` presents a
   local notification and calls `mark_song_drop_delivered` so it won't repeat.

A server-driven APNs path (`supabase/functions/notify-song-drop`) is stubbed for
future needs (e.g. notifying the author, or delivery when the app is terminated);
it's a safe no-op until APNs credentials are configured.

## Config

`Secrets.xcconfig` (gitignored) feeds `SUPABASE_URL` / `SUPABASE_ANON_KEY` into
`Info.plist` at build time; `AppConfig` reads them at runtime.
