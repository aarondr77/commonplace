# Building & running Commonplace

This is a native iOS app, so you need **macOS + Xcode 15 or newer**.

## 1. Provision Supabase

1. Create a project at <https://supabase.com/dashboard> (pick a region close to you,
   set a database password).
2. Install the CLI: `brew install supabase/tap/supabase`.
3. From the repo root, link and push the schema:
   ```bash
   supabase link --project-ref YOUR_PROJECT_REF
   supabase db push          # applies supabase/migrations/*
   ```
   (Or paste `supabase/migrations/0001_init.sql` then `0002_storage.sql` into the
   SQL editor in the dashboard, in order.)
4. **Enable phone auth**: Dashboard → Authentication → Providers → **Phone**.
   Configure an SMS provider (Twilio, MessageBird, Vonage, or Twilio Verify) with
   your credentials. Without this, OTP texts won't be sent.
5. (Optional) Deploy the push stub:
   ```bash
   supabase functions deploy notify-song-drop
   ```

The migrations create: `profiles`, `user_contacts`, `device_tokens`, `photos`,
`reviews`, `song_drops`, `song_drop_deliveries`; PostGIS geo columns + RLS; read
views (`v_photos`, `v_reviews`, `v_song_drops`); write RPCs; and the `photos` /
`avatars` storage buckets.

## 2. Configure the app secrets

```bash
cd ios
cp Secrets.example.xcconfig Secrets.xcconfig
```
Edit `Secrets.xcconfig` with values from **Supabase → Project Settings → API**:

- `SUPABASE_URL` — your project URL. **Note the `//` escaping** in the example
  (`https:/$()/…`) — xcconfig treats a literal `//` as a comment.
- `SUPABASE_ANON_KEY` — the public anon key (safe in a client; RLS gates access).
- `DEVELOPMENT_TEAM` — your Apple Developer Team ID (Xcode → Settings → Accounts).

## 3. Generate the Xcode project

```bash
brew install xcodegen      # once
cd ios
xcodegen generate
open Commonplace.xcodeproj
```
XcodeGen resolves the Supabase Swift SDK via Swift Package Manager automatically.

> If SPM fails to resolve or build with your toolchain, bump the `exactVersion`
> for `Supabase` in `ios/project.yml` to a newer 2.x tag. A few Storage/Auth
> signatures shifted across 2.x; adjust `MediaService`/`SessionStore` call sites
> if the compiler flags them.

## 4. Run

- **Simulator**: pick an iPhone simulator and hit Run. Note: the Simulator can't
  take real photos, and geofence entry must be simulated (Debug → Simulate
  Location, or the Features → Location menu).
- **Real device / TestFlight** (recommended — this app is about being out in the
  city): select your device, set the signing team, and Run. To share with friends:
  1. Xcode → Product → Archive.
  2. Distribute App → App Store Connect → Upload.
  3. In App Store Connect, add testers to **TestFlight**.

## 5. Capabilities & entitlements

In Xcode → target **Commonplace** → *Signing & Capabilities*, add:
- **Push Notifications** (for the APNs path; local notifications work without it).
- **Background Modes** → *Location updates* + *Remote notifications* (already
  declared in `Info.plist`; the capability wires up the entitlement).

## Permissions the app requests

- **Contacts** — mutual matching to find friends.
- **Location (When in Use)** — to pin items and show nearby content.
- **Location (Always)** — required for background song-drop arrival notifications.
- **Camera / Photos** — to capture photos.
- **Notifications** — to deliver song drops.

## Testing the song-drop flow

1. Sign in as two users (two devices/simulators) whose contacts include each other.
2. User A drops a song at a location.
3. User B, with *Always* location permission, physically enters (or simulates)
   that location → receives a local notification and the drop is marked delivered.
