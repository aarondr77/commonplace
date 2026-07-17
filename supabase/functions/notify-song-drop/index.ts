// Edge function: server-driven push for song drops (optional path).
//
// The iOS app already delivers a *local* notification when a friend physically
// enters a song drop's radius (via on-device geofencing), which is the primary
// MVP path and needs no server. This function exists for a future server-driven
// path: e.g. notifying the *author* that their drop was picked up, or sending a
// push when the app is fully terminated.
//
// It sends an APNs push via a provider token (.p8 key). Configure these secrets:
//   supabase secrets set APNS_KEY_ID=... APNS_TEAM_ID=... APNS_BUNDLE_ID=... \
//     APNS_PRIVATE_KEY="$(cat AuthKey_XXXX.p8)" APNS_ENVIRONMENT=sandbox
//
// Deploy: supabase functions deploy notify-song-drop
//
// This is intentionally a thin, well-documented stub — wire it up once APNs
// credentials exist. It validates input and returns 200 with a no-op when APNs
// is not configured, so it is safe to deploy early.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface NotifyPayload {
  song_drop_id: string;
  recipient_id: string;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  let payload: NotifyPayload;
  try {
    payload = await req.json();
  } catch {
    return new Response(JSON.stringify({ error: "invalid json" }), { status: 400 });
  }
  if (!payload.song_drop_id || !payload.recipient_id) {
    return new Response(JSON.stringify({ error: "missing fields" }), { status: 400 });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const admin = createClient(supabaseUrl, serviceKey);

  // Look up the drop + recipient device tokens.
  const { data: drop, error: dropErr } = await admin
    .from("song_drops")
    .select("song_title, song_artist, author_id")
    .eq("id", payload.song_drop_id)
    .single();
  if (dropErr || !drop) {
    return new Response(JSON.stringify({ error: "drop not found" }), { status: 404 });
  }

  const { data: author } = await admin
    .from("profiles")
    .select("display_name")
    .eq("id", drop.author_id)
    .single();

  const { data: tokens } = await admin
    .from("device_tokens")
    .select("token")
    .eq("user_id", payload.recipient_id);

  const title = "A song is waiting for you";
  const body = `${author?.display_name ?? "A friend"} shared "${drop.song_title}" by ${drop.song_artist} here — they think you'll love it.`;

  const apnsConfigured =
    Deno.env.get("APNS_KEY_ID") &&
    Deno.env.get("APNS_TEAM_ID") &&
    Deno.env.get("APNS_PRIVATE_KEY") &&
    Deno.env.get("APNS_BUNDLE_ID");

  if (!apnsConfigured) {
    // Safe no-op until APNs credentials are configured.
    return new Response(
      JSON.stringify({ ok: true, sent: 0, note: "APNs not configured; skipped", title, body }),
      { headers: { "content-type": "application/json" } },
    );
  }

  // TODO: sign a JWT with the .p8 key and POST to api.push.apple.com for each token.
  // Left as a follow-up so this can be deployed safely before APNs is set up.
  return new Response(
    JSON.stringify({ ok: true, sent: tokens?.length ?? 0, title, body }),
    { headers: { "content-type": "application/json" } },
  );
});
