#!/usr/bin/env python3
"""Build Globe Time's geographic resources from Natural Earth (public domain).

Zero third-party dependencies: Python standard library only.

Inputs (downloaded into a cache directory if missing):
  ne_110m_admin_0_countries.geojson
  ne_110m_admin_1_states_provinces.geojson
  ne_110m_geography_marine_polys.geojson
  ne_110m_populated_places_simple.geojson
  ne_50m_populated_places_simple.geojson

Outputs (into GlobeTime/Resources/Geo):
  countries.geojson   country polygons (id, name, continentId, colorIndex)
  us_states.geojson   US state polygons (id, name, postal)
  marine.geojson      ocean/sea polygons mapped onto the five oceans (+ Caspian Sea)
  cities.json         cities with coordinates and parent ids
  catalog.json        every place that has a fact file (id, name, level, parentId)

Usage:  python3 Scripts/build_geo_data.py [--cache DIR]
"""
from __future__ import annotations

import argparse
import collections
import json
import os
import re
import sys
import unicodedata
import urllib.request

NE_BASE = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson"
NE_FILES = [
    "ne_110m_admin_0_countries",
    "ne_110m_admin_1_states_provinces",
    "ne_110m_geography_marine_polys",
    "ne_110m_populated_places_simple",
    "ne_50m_populated_places_simple",
]

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "GlobeTime", "Resources", "Geo")

CONTINENTS = {
    "Africa": "continent-africa",
    "Antarctica": "continent-antarctica",
    "Asia": "continent-asia",
    "Europe": "continent-europe",
    "North America": "continent-north-america",
    "Oceania": "continent-oceania",
    "South America": "continent-south-america",
}
# French Southern & Antarctic Lands is tagged "Seven seas (open ocean)" by NE.
CONTINENT_OVERRIDES = {"ATF": "continent-antarctica"}

OCEANS = {
    "ocean-pacific": "Pacific Ocean",
    "ocean-atlantic": "Atlantic Ocean",
    "ocean-indian": "Indian Ocean",
    "ocean-arctic": "Arctic Ocean",
    "ocean-southern": "Southern Ocean",
    "ocean-caspian-sea": "Caspian Sea",
}

MARINE_TO_OCEAN = {
    "Arctic Ocean": "ocean-arctic",
    "Beaufort Sea": "ocean-arctic",
    "Hudson Bay": "ocean-arctic",
    "Baffin Bay": "ocean-arctic",
    "SOUTHERN OCEAN": "ocean-southern",
    "Weddell Sea": "ocean-southern",
    "Ross Sea": "ocean-southern",
    "North Atlantic Ocean": "ocean-atlantic",
    "South Atlantic Ocean": "ocean-atlantic",
    "Black Sea": "ocean-atlantic",
    "Mediterranean Sea": "ocean-atlantic",
    "Caribbean Sea": "ocean-atlantic",
    "Gulf of Mexico": "ocean-atlantic",
    "Labrador Sea": "ocean-atlantic",
    "North Pacific Ocean": "ocean-pacific",
    "South Pacific Ocean": "ocean-pacific",
    "Philippine Sea": "ocean-pacific",
    "Tasman Sea": "ocean-pacific",
    "South China Sea": "ocean-pacific",
    "Gulf of Alaska": "ocean-pacific",
    "Sea of Okhotsk": "ocean-pacific",
    "Coral Sea": "ocean-pacific",
    "Sea of Japan": "ocean-pacific",
    "INDIAN OCEAN": "ocean-indian",
    "Bay of Bengal": "ocean-indian",
    "Arabian Sea": "ocean-indian",
    "Red Sea": "ocean-indian",
    "Persian Gulf": "ocean-indian",
    "Caspian Sea": "ocean-caspian-sea",
}
# Ocean-class polygons display as the ocean itself (no separate "North/South" sea name).
MARINE_DISPLAY = {
    "SOUTHERN OCEAN": "Southern Ocean",
    "INDIAN OCEAN": "Indian Ocean",
    "North Pacific Ocean": "Pacific Ocean",
    "South Pacific Ocean": "Pacific Ocean",
    "North Atlantic Ocean": "Atlantic Ocean",
    "South Atlantic Ocean": "Atlantic Ocean",
}

# Kid-friendly display names where Natural Earth's long name is awkward.
COUNTRY_NAME_OVERRIDES = {
    "USA": "United States",
    "RUS": "Russia",
    "LAO": "Laos",
    "PRK": "North Korea",
    "KOR": "South Korea",
    "SWZ": "Eswatini",
    "BRN": "Brunei",
    "FLK": "Falkland Islands",
    "CZE": "Czech Republic",
    "CIV": "Ivory Coast",
    "GMB": "The Gambia",
}
# Names that read naturally with "the" in front ("You landed in the Bahamas!").
USES_ARTICLE = {
    "country-usa", "country-gbr", "country-nld", "country-phl", "country-bhs",
    "country-dom", "country-cze", "country-caf", "country-cod", "country-cog",
    "country-are", "country-flk", "country-slb", "country-atf", "country-gmb",
}

# Extra cities not present in the 110m populated-places set. Coordinates are
# approximate city centers (good to ~0.05 degrees), which is far finer than a
# fingertip on a globe.
EXTRA_CITIES = [
    # name, country ADM0_A3, state postal (US only), lat, lon, is national capital
    ("Seattle", "USA", "WA", 47.61, -122.33, False),
    ("Las Vegas", "USA", "NV", 36.17, -115.14, False),
    ("New Orleans", "USA", "LA", 29.95, -90.07, False),
    ("Orlando", "USA", "FL", 28.54, -81.38, False),
    ("Philadelphia", "USA", "PA", 39.95, -75.17, False),
    ("Detroit", "USA", "MI", 42.33, -83.05, False),
    ("Dallas", "USA", "TX", 32.78, -96.80, False),
    ("San Diego", "USA", "CA", 32.72, -117.16, False),
    ("Anchorage", "USA", "AK", 61.22, -149.90, False),
    ("Minneapolis", "USA", "MN", 44.98, -93.27, False),
    ("St. Louis", "USA", "MO", 38.63, -90.20, False),
    ("Portland", "USA", "OR", 45.52, -122.68, False),
    ("Kansas City", "USA", "MO", 39.10, -94.58, False),
    ("Milwaukee", "USA", "WI", 43.04, -87.91, False),
    ("Charlotte", "USA", "NC", 35.23, -80.84, False),
    ("Memphis", "USA", "TN", 35.15, -90.05, False),
    ("Louisville", "USA", "KY", 38.25, -85.76, False),
    ("Columbus", "USA", "OH", 39.96, -83.00, False),
    ("Cleveland", "USA", "OH", 41.50, -81.69, False),
    ("Pittsburgh", "USA", "PA", 40.44, -79.99, False),
    ("Baltimore", "USA", "MD", 39.29, -76.61, False),
    ("Albuquerque", "USA", "NM", 35.08, -106.65, False),
    ("Omaha", "USA", "NE", 41.26, -95.94, False),
    ("Little Rock", "USA", "AR", 34.75, -92.29, False),
    ("Providence", "USA", "RI", 41.82, -71.41, False),
    ("Hartford", "USA", "CT", 41.76, -72.69, False),
    ("Burlington", "USA", "VT", 44.48, -73.21, False),
    ("Manchester", "USA", "NH", 42.99, -71.46, False),
    ("Wilmington", "USA", "DE", 39.75, -75.55, False),
    ("Newark", "USA", "NJ", 40.74, -74.17, False),
    ("Albany", "USA", "NY", 42.65, -73.76, False),
    ("Buffalo", "USA", "NY", 42.89, -78.88, False),
    ("Madison", "USA", "WI", 43.07, -89.40, False),
    ("Nuuk", "GRL", None, 64.18, -51.72, True),
    ("San Juan", "PRI", None, 18.47, -66.11, True),
    ("Noumea", "NCL", None, -22.27, 166.45, True),
    ("Stanley", "FLK", None, -51.69, -57.86, True),
]
# The populated-places file uses a different code for South Sudan.
CITY_COUNTRY_CODE_FIX = {"SSD": "SDS"}
# Easier-to-read (and easier-to-pronounce) city names for young readers.
CITY_NAME_OVERRIDES = {
    "København": "Copenhagen",
    "Ōsaka": "Osaka",
    "Ürümqi": "Urumqi",
    "Chișinău": "Chisinau",
    "Nur-Sultan": "Astana",
    "Port-of-Spain": "Port of Spain",
}
# Tiny or obscure places that are not useful for a children's fact game.
CITY_EXCLUDE = {"Bir Lehlou"}

PASTEL_COLOR_COUNT = 6


def log(msg: str) -> None:
    print(msg, file=sys.stderr)


def slugify(text: str) -> str:
    ascii_text = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()
    slug = re.sub(r"[^a-z0-9]+", "-", ascii_text.lower()).strip("-")
    return slug


def tidy_name(name: str) -> str:
    return re.sub(r"\s+", " ", name).strip()


def round_coords(coords):
    if isinstance(coords[0], (int, float)):
        return [round(coords[0], 3), round(coords[1], 3)]
    return [round_coords(c) for c in coords]


def load_ne(cache: str, name: str) -> dict:
    os.makedirs(cache, exist_ok=True)
    path = os.path.join(cache, f"{name}.geojson")
    if not os.path.exists(path):
        url = f"{NE_BASE}/{name}.geojson"
        log(f"downloading {url}")
        with urllib.request.urlopen(url, timeout=120) as resp, open(path, "wb") as out:
            out.write(resp.read())
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def polygon_rings(geometry) -> list:
    if geometry["type"] == "Polygon":
        return geometry["coordinates"]
    if geometry["type"] == "MultiPolygon":
        return [ring for poly in geometry["coordinates"] for ring in poly]
    raise ValueError(f"unsupported geometry {geometry['type']}")


def color_countries(features: list) -> dict:
    """Greedy graph coloring; two countries are neighbors if they share a vertex."""
    vertex_owner = collections.defaultdict(set)
    for feat in features:
        fid = feat["properties"]["id"]
        for ring in polygon_rings(feat["geometry"]):
            for lon, lat in ring:
                vertex_owner[(lon, lat)].add(fid)
    neighbors = collections.defaultdict(set)
    for owners in vertex_owner.values():
        for a in owners:
            for b in owners:
                if a != b:
                    neighbors[a].add(b)
    order = sorted((f["properties"]["id"] for f in features), key=lambda i: (-len(neighbors[i]), i))
    colors: dict = {}
    for fid in order:
        used = {colors[n] for n in neighbors[fid] if n in colors}
        choice = next((c for c in range(PASTEL_COLOR_COUNT) if c not in used), None)
        if choice is None:
            # Fall back to the least-used color among neighbors (very rare at 110m).
            counts = collections.Counter(colors[n] for n in neighbors[fid] if n in colors)
            choice = min(range(PASTEL_COLOR_COUNT), key=lambda c: counts[c])
        colors[fid] = choice
    return colors


def build_countries(raw: dict) -> tuple[list, dict]:
    features = []
    info = {}
    for feat in raw["features"]:
        props = feat["properties"]
        code = props["ADM0_A3"]
        cid = f"country-{code.lower()}"
        name = COUNTRY_NAME_OVERRIDES.get(code, props["NAME_LONG"])
        continent_id = CONTINENT_OVERRIDES.get(code) or CONTINENTS[props["CONTINENT"]]
        features.append({
            "type": "Feature",
            "properties": {"id": cid, "name": name, "continentId": continent_id},
            "geometry": {"type": feat["geometry"]["type"], "coordinates": round_coords(feat["geometry"]["coordinates"])},
        })
        info[code] = {"id": cid, "name": name, "continentId": continent_id}
    colors = color_countries(features)
    for feat in features:
        feat["properties"]["colorIndex"] = colors[feat["properties"]["id"]]
    features.sort(key=lambda f: f["properties"]["id"])
    return features, info


def build_states(raw: dict) -> tuple[list, dict]:
    features = []
    by_postal = {}
    for feat in raw["features"]:
        props = feat["properties"]
        if props["adm0_a3"] != "USA":
            continue
        postal = props["postal"]
        sid = f"state-us-{postal.lower()}"
        name = "Washington, D.C." if postal == "DC" else props["name"]
        features.append({
            "type": "Feature",
            "properties": {"id": sid, "name": name, "postal": postal, "countryId": "country-usa"},
            "geometry": {"type": feat["geometry"]["type"], "coordinates": round_coords(feat["geometry"]["coordinates"])},
        })
        by_postal[postal] = {"id": sid, "name": name}
    features.sort(key=lambda f: f["properties"]["id"])
    return features, by_postal


def build_marine(raw: dict) -> list:
    features = []
    for feat in raw["features"]:
        name = feat["properties"]["name"]
        ocean_id = MARINE_TO_OCEAN.get(name)
        if ocean_id is None:
            log(f"WARNING: marine polygon {name!r} has no ocean mapping; skipped")
            continue
        features.append({
            "type": "Feature",
            "properties": {"name": MARINE_DISPLAY.get(name, name), "oceanId": ocean_id},
            "geometry": {"type": feat["geometry"]["type"], "coordinates": round_coords(feat["geometry"]["coordinates"])},
        })
    features.sort(key=lambda f: f["properties"]["name"])
    return features


def build_cities(places_110: dict, places_50: dict, countries: dict, states_by_postal: dict) -> list:
    state_by_name = {v["name"]: v for v in states_by_postal.values()}
    state_by_name["District of Columbia"] = states_by_postal["DC"]
    candidates = []

    def add(name, code, adm1name, lat, lon, is_capital):
        code = CITY_COUNTRY_CODE_FIX.get(code, code)
        name = CITY_NAME_OVERRIDES.get(tidy_name(name), tidy_name(name))
        country = countries.get(code)
        if country is None or name in CITY_EXCLUDE:
            return
        state_id = None
        if code == "USA" and adm1name:
            state = state_by_name.get(adm1name)
            state_id = state["id"] if state else None
        candidates.append({
            "name": tidy_name(name), "countryId": country["id"], "stateId": state_id,
            "lat": round(lat, 3), "lon": round(lon, 3), "isCapital": bool(is_capital),
        })

    for feat in places_110["features"]:
        p = feat["properties"]
        add(p["name"], p["adm0_a3"], p.get("adm1name"), p["latitude"], p["longitude"], p["adm0cap"] == 1)
    for feat in places_50["features"]:
        p = feat["properties"]
        if p["adm0_a3"] == "USA" and p["featurecla"] == "Admin-1 capital":
            add(p["name"], "USA", p.get("adm1name"), p["latitude"], p["longitude"], False)
    for name, code, postal, lat, lon, is_capital in EXTRA_CITIES:
        adm1 = states_by_postal[postal]["name"] if postal else None
        if postal == "DC":
            adm1 = "District of Columbia"
        add(name, code, adm1, lat, lon, is_capital)

    # De-duplicate by (name, country); assign ids with collision handling.
    seen = {}
    for city in candidates:
        key = (city["name"].lower(), city["countryId"])
        if key not in seen:
            seen[key] = city
    cities = list(seen.values())
    slug_counts = collections.Counter(slugify(c["name"]) for c in cities)
    for city in cities:
        slug = slugify(city["name"])
        if slug_counts[slug] > 1:
            slug = f"{slug}-{city['countryId'].split('-')[1]}"
        city["id"] = f"city-{slug}"
    ids = collections.Counter(c["id"] for c in cities)
    dupes = [i for i, n in ids.items() if n > 1]
    if dupes:
        raise SystemExit(f"duplicate city ids: {dupes}")
    cities.sort(key=lambda c: c["id"])
    return cities


def build_catalog(countries: list, states: list, cities: list) -> list:
    places = []
    for name, cid in CONTINENTS.items():
        places.append({"id": cid, "name": name, "level": "continent", "parentId": None, "usesArticle": False})
    for oid, name in OCEANS.items():
        places.append({"id": oid, "name": name, "level": "ocean", "parentId": None, "usesArticle": True})
    for feat in countries:
        p = feat["properties"]
        places.append({"id": p["id"], "name": p["name"], "level": "country", "parentId": p["continentId"],
                       "usesArticle": p["id"] in USES_ARTICLE})
    for feat in states:
        p = feat["properties"]
        places.append({"id": p["id"], "name": p["name"], "level": "state", "parentId": "country-usa", "usesArticle": False})
    for city in cities:
        places.append({"id": city["id"], "name": city["name"], "level": "city",
                       "parentId": city["stateId"] or city["countryId"], "usesArticle": False})
    ids = collections.Counter(p["id"] for p in places)
    dupes = [i for i, n in ids.items() if n > 1]
    if dupes:
        raise SystemExit(f"duplicate place ids: {dupes}")
    return places


def write_json(path: str, payload) -> None:
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, ensure_ascii=False, separators=(",", ":"))
        handle.write("\n")
    log(f"wrote {os.path.relpath(path, ROOT)} ({os.path.getsize(path) // 1024} KB)")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--cache", default=os.path.join(ROOT, ".ne-cache"), help="where to keep downloaded Natural Earth files")
    parser.add_argument("--out", default=OUT_DIR)
    args = parser.parse_args()

    raw = {name: load_ne(args.cache, name) for name in NE_FILES}
    countries, country_info = build_countries(raw["ne_110m_admin_0_countries"])
    states, states_by_postal = build_states(raw["ne_110m_admin_1_states_provinces"])
    marine = build_marine(raw["ne_110m_geography_marine_polys"])
    cities = build_cities(raw["ne_110m_populated_places_simple"], raw["ne_50m_populated_places_simple"],
                          country_info, states_by_postal)
    catalog = build_catalog(countries, states, cities)

    os.makedirs(args.out, exist_ok=True)
    write_json(os.path.join(args.out, "countries.geojson"), {"type": "FeatureCollection", "features": countries})
    write_json(os.path.join(args.out, "us_states.geojson"), {"type": "FeatureCollection", "features": states})
    write_json(os.path.join(args.out, "marine.geojson"), {"type": "FeatureCollection", "features": marine})
    write_json(os.path.join(args.out, "cities.json"), {"cities": cities})
    write_json(os.path.join(args.out, "catalog.json"), {"places": catalog})

    counts = collections.Counter(p["level"] for p in catalog)
    log(f"catalog: {dict(counts)} total={len(catalog)}")


if __name__ == "__main__":
    main()
