#!/usr/bin/env python3
"""
Resolves stubborn misspelled/abbreviated addresses in `data/needs_review.json`
by fetching all real OpenStreetMap roads and hamlets around each affected
Tuscan municipality via the free Overpass API (1 query per municipality) and
performing high-confidence fuzzy matching locally.

Verified matches are saved permanently into `data/address_overrides.json`.
Zero external dependencies (Python 3 stdlib only), zero API keys.
"""

from __future__ import annotations

import argparse
import collections
import difflib
import json
import math
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).parent))
import sync_toscana_medici as sync

STREET_PREFIX_RE = re.compile(
    r"^(?:via|viale|v\.le|piazza|piazzale|p\.zza|p\.za|corso|c\.so|largo|borgo|vicolo|strada|lungarno|lungomare|traversa|localita|loc\.?|frazione|fraz\.?)\s+",
    re.IGNORECASE,
)

ROMAN_NUM_MAP = {
    " i ": " primo ",
    " ii ": " secondo ",
    " iii ": " terzo ",
    " iv ": " quarto ",
    " v ": " quinto ",
    " xxv ": " 25 ",
    " xx ": " 20 ",
    " xxiii ": " 23 ",
    " xiv ": " 14 ",
    " 1 ": " primo ",
    " 2 ": " due ",
}


def strip_accents(s: str) -> str:
    return "".join(
        ch for ch in unicodedata.normalize("NFKD", s) if not unicodedata.combining(ch)
    )


def norm_road(s: str) -> str:
    s = strip_accents(s or "").lower()
    s = re.sub(r"\bs\.\s*", "san ", s)
    s = re.sub(r"\bss\.?\s*", "santi ", s)
    s = re.sub(r"\bf\.lli\b", "fratelli", s)
    s = re.sub(r"[^a-z0-9]+", " ", s).strip()
    padded = f" {s} "
    for k, v in ROMAN_NUM_MAP.items():
        if k in padded:
            padded = padded.replace(k, v)
    return re.sub(r"\s+", " ", padded).strip()


def core_name(s: str) -> str:
    n = norm_road(s)
    # Remove house numbers and trailing notes
    n = re.sub(r"\b\d+[a-z]?\b", " ", n)
    n = re.sub(r"\s+", " ", n).strip()
    stripped = STREET_PREFIX_RE.sub("", n).strip()
    return stripped if len(stripped) >= 4 else n


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def fetch_overpass_places(lat: float, lon: float, radius_m: int = 12000) -> list[tuple[str, float, float, str]]:
    q = f"""[out:json][timeout:25];
(
  way["highway"]["name"](around:{radius_m},{lat:.5f},{lon:.5f});
  node["place"~"hamlet|village|suburb|neighbourhood|locality|quarter"]["name"](around:{radius_m},{lat:.5f},{lon:.5f});
);
out center tags;"""
    endpoints = [
        "https://overpass-api.de/api/interpreter",
        "https://overpass.kumi.systems/api/interpreter",
    ]
    for ep in endpoints:
        try:
            req = urllib.request.Request(
                ep,
                data=("data=" + urllib.parse.quote(q)).encode("utf-8"),
                headers={"User-Agent": sync.USER_AGENT},
            )
            with urllib.request.urlopen(req, timeout=30) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            out: list[tuple[str, float, float, str]] = []
            for el in data.get("elements") or []:
                tags = el.get("tags") or {}
                name = (tags.get("name") or "").strip()
                c = el.get("center") or el
                if not name or "lat" not in c or "lon" not in c:
                    continue
                kind = "place" if "place" in tags else "highway"
                out.append((name, float(c["lat"]), float(c["lon"]), kind))
            return out
        except Exception:
            time.sleep(1.0)
    return []


def match_item_to_overpass(
    item: dict[str, Any],
    elements: list[tuple[str, float, float, str]],
    comune_lat: float,
    comune_lon: float,
) -> dict[str, Any] | None:
    # Build deduplicated lookup by normalized full name and core name (keeping closest to comune center)
    by_full: dict[str, tuple[str, float, float, str, float]] = {}
    by_core: dict[str, tuple[str, float, float, str, float]] = {}

    for name, lat, lon, kind in elements:
        if not sync.in_tuscany(lat, lon):
            continue
        dist = haversine_km(comune_lat, comune_lon, lat, lon)
        fn = norm_road(name)
        cn = core_name(name)
        if fn and (fn not in by_full or dist < by_full[fn][4]):
            by_full[fn] = (name, lat, lon, kind, dist)
        if cn and len(cn) >= 5 and (cn not in by_core or dist < by_core[cn][4]):
            by_core[cn] = (name, lat, lon, kind, dist)

    # Candidate query strings from cleanedVariants + raw ubicazione
    candidates = list(item.get("cleanedVariants") or [])
    raw = sync.clean_address_for_display(item.get("ubicazione", ""), item.get("comune", ""))
    if raw and raw not in candidates:
        candidates.append(raw)

    # 1. Exact full-name match (normalized)
    for cand in candidates:
        fn = norm_road(re.sub(r"\b\d+[A-Za-z/\-]*\b", " ", cand))
        if fn in by_full:
            name, lat, lon, kind, _ = by_full[fn]
            return {
                "fixedAddress": name,
                "lat": round(lat, 6),
                "lon": round(lon, 6),
                "precision": "street",
                "source": f"overpass_exact_{kind}",
                "note": f"Exact normalized OSM match: {name}",
            }

    # 2. Exact core-name match (ignoring via/viale/piazza & house numbers, e.g. 'Viale I Maggio' -> 'Via Primo Maggio')
    for cand in candidates:
        cn = core_name(cand)
        if len(cn) >= 5 and cn in by_core:
            name, lat, lon, kind, _ = by_core[cn]
            return {
                "fixedAddress": name,
                "lat": round(lat, 6),
                "lon": round(lon, 6),
                "precision": "street",
                "source": f"overpass_core_{kind}",
                "note": f"Core OSM match: {name}",
            }

    # 3. High-confidence fuzzy match (cutoff >= 0.84) on full normalized road name
    full_keys = list(by_full.keys())
    for cand in candidates:
        fn = norm_road(re.sub(r"\b\d+[A-Za-z/\-]*\b", " ", cand))
        if len(fn) < 7:
            continue
        close = difflib.get_close_matches(fn, full_keys, n=1, cutoff=0.84)
        if close:
            name, lat, lon, kind, _ = by_full[close[0]]
            ratio = difflib.SequenceMatcher(None, fn, close[0]).ratio()
            return {
                "fixedAddress": name,
                "lat": round(lat, 6),
                "lon": round(lon, 6),
                "precision": "street",
                "source": f"overpass_fuzzy_{kind}",
                "note": f"Fuzzy OSM match ({ratio:.2f}): {name}",
            }

    # 4. High-confidence fuzzy match on core name (cutoff >= 0.86, min length 7)
    core_keys = list(by_core.keys())
    for cand in candidates:
        cn = core_name(cand)
        if len(cn) < 7:
            continue
        close = difflib.get_close_matches(cn, core_keys, n=1, cutoff=0.86)
        if close:
            name, lat, lon, kind, _ = by_core[close[0]]
            ratio = difflib.SequenceMatcher(None, cn, close[0]).ratio()
            return {
                "fixedAddress": name,
                "lat": round(lat, 6),
                "lon": round(lon, 6),
                "precision": "street",
                "source": f"overpass_fuzzy_core_{kind}",
                "note": f"Fuzzy core OSM match ({ratio:.2f}): {name}",
            }

    return None


def main() -> None:
    parser = argparse.ArgumentParser(description="Fuzzy-match unresolved addresses against local Overpass OSM roads/hamlets.")
    parser.add_argument("--review", type=Path, default=Path("data/needs_review.json"))
    parser.add_argument("--cache", type=Path, default=Path("data/geocode_cache.json"))
    parser.add_argument("--overrides", type=Path, default=Path("data/address_overrides.json"))
    parser.add_argument("--max-comuni", type=int, default=None)
    args = parser.parse_args()

    review = json.loads(args.review.read_text(encoding="utf-8"))
    items = review.get("items") or []
    cache = json.loads(args.cache.read_text(encoding="utf-8"))
    comuni_cache = cache.get("comuni") or {}
    overrides = json.loads(args.overrides.read_text(encoding="utf-8")) if args.overrides.exists() else {}

    by_comune: dict[str, list[dict[str, Any]]] = collections.defaultdict(list)
    for it in items:
        if it["key"] not in overrides:
            by_comune[it["comune"].upper()].append(it)

    comuni_list = sorted(by_comune.keys(), key=lambda c: -len(by_comune[c]))
    if args.max_comuni:
        comuni_list = comuni_list[: args.max_comuni]

    print(f"[OVERPASS] Checking {sum(len(by_comune[c]) for c in comuni_list)} unresolved addresses across {len(comuni_list)} comuni...", flush=True)
    resolved = 0

    for idx, comune_up in enumerate(comuni_list, 1):
        c_geo = comuni_cache.get(comune_up)
        if not c_geo:
            continue
        elements = fetch_overpass_places(float(c_geo["lat"]), float(c_geo["lon"]))
        if not elements:
            print(f"[{idx}/{len(comuni_list)}] {comune_up}: Overpass empty/timeout", flush=True)
            time.sleep(2.0)
            continue

        hits = 0
        for it in by_comune[comune_up]:
            res = match_item_to_overpass(it, elements, float(c_geo["lat"]), float(c_geo["lon"]))
            if res:
                overrides[it["key"]] = res
                resolved += 1
                hits += 1
                print(f"  [OK] [{it['comune']}] '{it['ubicazione']}' -> '{res['fixedAddress']}' ({res['source']})", flush=True)

        if hits:
            args.overrides.write_text(json.dumps(overrides, ensure_ascii=False, indent=2), encoding="utf-8")
        if idx % 10 == 0 or idx == len(comuni_list):
            print(f"[OVERPASS] Progress {idx}/{len(comuni_list)} comuni — {resolved} resolved so far", flush=True)
        time.sleep(1.2)

    print(f"\n[DONE] Overpass fuzzy resolver added {resolved} verified overrides to {args.overrides}.", flush=True)


if __name__ == "__main__":
    main()
