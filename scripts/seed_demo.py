#!/usr/bin/env python3
"""Seed the LOCAL Supabase instance with demo friends + geotagged content so the
map is populated for testing. Local-only; talks to 127.0.0.1:55321.

- Creates demo auth users (via GoTrue admin API) + profiles.
- Makes everyone mutual friends (mutual phone-contact edges).
- Inserts reviews, song drops (with real iTunes artwork), and photos around SF.
"""
import json, os, re, subprocess, urllib.request, urllib.parse, urllib.error, sys

DB_CONTAINER = os.environ.get("SUPABASE_DB_CONTAINER", "supabase_db_commonplace")


def _status_env():
    out = subprocess.run(["supabase", "status", "-o", "env"],
                         capture_output=True, text=True).stdout
    return dict(re.findall(r'^(\w+)="?([^"\n]*)"?$', out, re.M))


_env = _status_env()
# Override with SUPABASE_API_URL / SUPABASE_SERVICE_ROLE_KEY if the running
# instance differs from `supabase status` (e.g. custom ports).
BASE = os.environ.get("SUPABASE_API_URL") or _env.get("API_URL", "http://127.0.0.1:54321")
SERVICE = os.environ.get("SUPABASE_SERVICE_ROLE_KEY") or _env.get("SERVICE_ROLE_KEY")
if not SERVICE:
    sys.exit("No service role key. Run `supabase start` or set SUPABASE_SERVICE_ROLE_KEY.")

# phone (E.164) -> display name.  First two are the local test-OTP accounts.
USERS = {
    "+15551234567": "Aaron",
    "+15557654321": "Jordan",
    "+14155550111": "Maya Chen",
    "+14155550122": "Leo Martins",
    "+14155550133": "Priya Nair",
    "+14155550144": "Sam Okafor",
}


def req(method, path, body=None, token=SERVICE):
    data = json.dumps(body).encode() if body is not None else None
    r = urllib.request.Request(BASE + path, data=data, method=method)
    r.add_header("apikey", token)
    r.add_header("Authorization", "Bearer " + token)
    r.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(r) as resp:
            return resp.status, json.loads(resp.read() or "null")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or "null")


def psql(sql):
    p = subprocess.run(
        ["docker", "exec", "-i", DB_CONTAINER, "psql", "-U", "postgres", "-v", "ON_ERROR_STOP=1"],
        input=sql.encode(), capture_output=True)
    if p.returncode != 0:
        print(p.stdout.decode(), p.stderr.decode()); sys.exit(1)
    return p.stdout.decode()


def get_or_create_user(phone):
    # Try to find existing (GoTrue stores phone without '+').
    bare = phone.lstrip("+")
    st, body = req("GET", "/auth/v1/admin/users?per_page=200")
    if st == 200:
        for u in body.get("users", []):
            if u.get("phone") in (phone, bare):
                return u["id"]
    st, body = req("POST", "/auth/v1/admin/users",
                   {"phone": phone, "phone_confirm": True})
    if st in (200, 201):
        return body["id"]
    print("failed to create", phone, st, body); sys.exit(1)


def itunes_artwork(term):
    q = urllib.parse.urlencode({"term": term, "entity": "song", "limit": 1})
    try:
        out = subprocess.run(
            ["curl", "-s", "-m", "10", "https://itunes.apple.com/search?" + q],
            capture_output=True).stdout
        res = json.loads(out)["results"]
        if res:
            t = res[0]
            art = (t.get("artworkUrl100") or "").replace("100x100", "600x600")
            return t["trackName"], t["artistName"], art or None, t.get("trackViewUrl")
    except Exception:
        pass
    return None


def esc(s):
    return "null" if s is None else "'" + s.replace("'", "''") + "'"


ids = {phone: get_or_create_user(phone) for phone in USERS}
print("users:", ids)

# Idempotent: clear any prior demo content before re-inserting.
_id_list = ",".join("'" + ids[p] + "'::uuid" for p in USERS)
psql(f"delete from public.reviews where author_id in ({_id_list});"
     f"delete from public.song_drops where author_id in ({_id_list});")

# Profiles.
prof_rows = ",\n".join(
    f"('{ids[p]}'::uuid, {esc(p)}, {esc(n)})" for p, n in USERS.items())
psql(f"""
insert into public.profiles (id, phone, display_name) values
{prof_rows}
on conflict (id) do update set display_name = excluded.display_name, phone = excluded.phone;
""")

# Everyone is mutual friends with everyone (each has all others' phones).
edges = []
phones = list(USERS)
for owner in phones:
    for other in phones:
        if owner != other:
            edges.append(f"('{ids[owner]}'::uuid, {esc(other)})")
psql(f"""
delete from public.user_contacts where owner_id in ({",".join("'"+ids[p]+"'::uuid" for p in phones)});
insert into public.user_contacts (owner_id, phone) values
{",".join(edges)}
on conflict do nothing;
""")

# Content around San Francisco.
REVIEWS = [
    ("+14155550111", 37.7599, -122.4148, "Tartine Manufactory", 5, "The morning bun is life-changing. Get there before 9."),
    ("+14155550122", 37.8021, -122.4187, "Coit Tower", 4, "Worth the climb for the murals and the view over North Beach."),
    ("+14155550133", 37.7694, -122.4862, "Java Beach Cafe", 5, "Foggy-day flat white right by Ocean Beach. Cozy."),
    ("+14155550144", 37.7599, -122.4270, "Bi-Rite Creamery", 5, "Salted caramel, always. The line moves fast."),
    ("+14155550111", 37.7841, -122.4076, "Zuni Cafe", 4, "The roast chicken for two is a classic for a reason."),
]

SONGS = [
    ("+14155550122", 37.8080, -122.4177, "Lovely Day Bill Withers", "Sunrise over the bay from Pier 7 — press play.", 150),
    ("+14155550133", 37.7694, -122.4862, "Redondo Beach Patti Smith", "For grey Ocean Beach afternoons.", 200),
    ("+14155550111", 37.7691, -122.4449, "California Dreamin The Mamas", "Golden Gate Park, on the grass. You'll get it.", 180),
    ("+14155550144", 37.7936, -122.3965, "Harvest Moon Neil Young", "Embarcadero at dusk. Stay for the lights.", 160),
    ("+15557654321", 37.7599, -122.4148, "Dreams Fleetwood Mac", "Whenever you pass Tartine, this one's yours.", 120),
]

review_vals = []
for p, lat, lng, place, rating, body in REVIEWS:
    review_vals.append(
        f"('{ids[p]}'::uuid, st_setsrid(st_makepoint({lng},{lat}),4326)::geography, "
        f"{esc(place)}, {rating}, {esc(body)})")
psql("insert into public.reviews (author_id, location, place_name, rating, body) values\n"
     + ",\n".join(review_vals) + ";")

song_vals = []
for p, lat, lng, term, msg, radius in SONGS:
    meta = itunes_artwork(term)
    if meta:
        title, artist, art, url = meta
    else:
        title, artist, art, url = term, "Unknown", None, None
    song_vals.append(
        f"('{ids[p]}'::uuid, st_setsrid(st_makepoint({lng},{lat}),4326)::geography, "
        f"{esc(title)}, {esc(artist)}, {esc(art)}, {esc(url)}, {esc(msg)}, {radius})")
    print("song:", title, "—", artist)
psql("insert into public.song_drops (author_id, location, song_title, song_artist, "
     "artwork_url, song_url, message, radius_m) values\n" + ",\n".join(song_vals) + ";")

print("\nSeed complete.")
print("counts:", psql(
    "select 'profiles',count(*) from profiles union all select 'reviews',count(*) from reviews "
    "union all select 'song_drops',count(*) from song_drops union all select 'contacts',count(*) from user_contacts;"))
