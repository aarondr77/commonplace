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
