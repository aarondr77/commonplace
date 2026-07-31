#!/usr/bin/env bash
# Smoke-tests the local Supabase API surface end to end as a signed-in user
# (auth OTP -> profile -> create review/song -> read views -> friends/contacts).
# Override the API URL with SUPABASE_API_URL when running on custom ports.
set -euo pipefail
BASE="${SUPABASE_API_URL:-http://127.0.0.1:54321}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ANON=$(grep SUPABASE_ANON_KEY "$REPO_ROOT/ios/Secrets.xcconfig" | sed 's/.*= //')
TOK=$(curl -s -X POST "$BASE/auth/v1/verify" -H "apikey: $ANON" -H "Content-Type: application/json" \
  -d '{"type":"sms","phone":"15551234567","token":"123456"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')
CUID=$(python3 -c "import base64,json; p='$TOK'.split('.')[1]; p+='='*(-len(p)%4); print(json.loads(base64.urlsafe_b64decode(p))['sub'])")
echo "CUID=$CUID"
AUTH="Authorization: Bearer $TOK"
echo "-- profile upsert --"
curl -s -X POST "$BASE/rest/v1/profiles" -H "apikey: $ANON" -H "$AUTH" -H "Content-Type: application/json" \
  -H "Prefer: resolution=merge-duplicates" -d "{\"id\":\"$CUID\",\"phone\":\"+15551234567\",\"display_name\":\"Aaron\"}" -w ' [HTTP %{http_code}]\n'
echo "-- create_review --"
curl -s -X POST "$BASE/rest/v1/rpc/create_review" -H "apikey: $ANON" -H "$AUTH" -H "Content-Type: application/json" \
  -d '{"lat":37.7749,"lng":-122.4194,"place_name":"Tartine Bakery","rating":5,"body":"Best morning bun"}' -w ' [HTTP %{http_code}]\n'
echo "-- create_song_drop --"
curl -s -X POST "$BASE/rest/v1/rpc/create_song_drop" -H "apikey: $ANON" -H "$AUTH" -H "Content-Type: application/json" \
  -d '{"lat":37.7699,"lng":-122.4469,"song_title":"Dreams","song_artist":"Fleetwood Mac","radius_m":120}' -w ' [HTTP %{http_code}]\n'
echo "-- v_reviews --"
curl -s "$BASE/rest/v1/v_reviews?select=*" -H "apikey: $ANON" -H "$AUTH" -w ' [HTTP %{http_code}]\n'
echo "-- v_song_drops --"
curl -s "$BASE/rest/v1/v_song_drops?select=*" -H "apikey: $ANON" -H "$AUTH" -w ' [HTTP %{http_code}]\n'
echo "-- my_friends --"
curl -s -X POST "$BASE/rest/v1/rpc/my_friends" -H "apikey: $ANON" -H "$AUTH" -H "Content-Type: application/json" -d '{}' -w ' [HTTP %{http_code}]\n'
echo "-- sync_contacts --"
curl -s -X POST "$BASE/rest/v1/rpc/sync_contacts" -H "apikey: $ANON" -H "$AUTH" -H "Content-Type: application/json" -d '{"phones":["+15557654321"]}' -w ' [HTTP %{http_code}]\n'
