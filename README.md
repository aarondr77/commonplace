# Commonplace

A map-based social app for close friend groups. Instead of a feed, your friends'
life shows up on a shared map of the city you live in together:

- 📸 **Photos** — snap a photo and it pins to the map where you took it.
- 🍽️ **Reviews** — rate a restaurant or spot; friends discover it on the map.
- 🎵 **Song drops** — leave a song at a place. When a friend physically arrives,
  they get a notification: *"Alex left ‘…’ here and thinks you'll love it."*

Friendship is derived from **mutual phone-contact matches** — you become friends
with someone only when each of you has the other's number saved.

## Stack

| Layer     | Choice                                                       |
|-----------|--------------------------------------------------------------|
| App       | Native iOS, Swift + SwiftUI (iOS 17+)                         |
| Maps      | Apple MapKit                                                 |
| Backend   | Supabase (Postgres + PostGIS, Auth, Storage, Edge Functions) |
| Auth      | Phone number + SMS OTP                                       |
| Notifs    | On-device geofencing → local notification (primary); APNs edge function (stub) |

## Repository layout

```
ios/                     SwiftUI app (generated with XcodeGen)
  project.yml            Xcode project definition
  Secrets.example.xcconfig
  Commonplace/
    App/                 App entry, AppDelegate, RootView
    Core/                Config, Supabase client, shared UI
    Models/              Codable models + map annotations
    Services/            Auth, Contacts, Location, Notifications, Content, Media, Music
    Features/            Auth, Map, Photo, Review, SongDrop, Friends
supabase/
  migrations/            SQL schema (PostGIS, RLS, RPCs, views)
  functions/             Edge functions (notify-song-drop)
  config.toml
docs/
  BUILD.md               How to build & run on a Mac + set up Supabase
  ARCHITECTURE.md        How the pieces fit together
```

## Getting started

See **[docs/BUILD.md](docs/BUILD.md)** — it covers provisioning Supabase, applying
migrations, filling in `Secrets.xcconfig`, generating the Xcode project, and running
on a device via TestFlight.

> **Note:** this project must be built on **macOS with Xcode** — a native iOS app
> can't be compiled on Linux. All code here is ready to open and run on a Mac.

## Run locally on your Mac (for testing)

Prerequisites: **macOS + Xcode 15 or newer**, and [Homebrew](https://brew.sh).

1. **Clone the repo**
   ```bash
   git clone https://github.com/aarondr77/commonplace.git
   cd commonplace
   ```

2. **Set up Supabase** (one time)
   ```bash
   brew install supabase/tap/supabase
   supabase link --project-ref YOUR_PROJECT_REF   # from your Supabase project's URL
   supabase db push                               # applies supabase/migrations/*
   ```
   Then in the Supabase dashboard → **Authentication → Providers → Phone**, enable
   phone auth and configure an SMS provider (e.g. Twilio) so OTP codes can be sent.
   (No Supabase project yet? Create one at <https://supabase.com/dashboard>.)

3. **Add your secrets**
   ```bash
   cd ios
   cp Secrets.example.xcconfig Secrets.xcconfig
   ```
   Edit `ios/Secrets.xcconfig` with values from **Supabase → Project Settings → API**:
   - `SUPABASE_URL` — your project URL (keep the `//` escaping shown in the example).
   - `SUPABASE_ANON_KEY` — the public anon key.
   - `DEVELOPMENT_TEAM` — your Apple Developer Team ID (Xcode → Settings → Accounts).

   `Secrets.xcconfig` is gitignored, so your keys stay out of git.

4. **Generate & open the Xcode project**
   ```bash
   brew install xcodegen
   cd ios
   xcodegen generate
   open Commonplace.xcodeproj
   ```

5. **Run**
   - **iPhone Simulator** — pick a simulator and press ▶. Good for the map, auth,
     and creating items. Note the simulator can't take real photos, and you must
     fake location via **Features → Location** (or **Debug → Simulate Location**)
     to test song-drop arrival.
   - **Real iPhone** (recommended — this app is about being out in the city) — in
     the **Commonplace** target → *Signing & Capabilities*, select your team and add
     **Push Notifications** and **Background Modes** (*Location updates* + *Remote
     notifications*). Plug in your phone, select it, and press ▶.

### Testing the song-drop flow

You need two accounts whose contacts include each other (so they're mutual friends):

1. Sign in as User A and User B (two devices, or a device + simulator).
2. User A drops a song at a location.
3. User B — with **Always** location permission — enters (or simulates) that
   location and receives the notification. The drop is then marked delivered so it
   won't fire again.

For full details (TestFlight distribution, capabilities, permissions), see
**[docs/BUILD.md](docs/BUILD.md)**.
