#!/usr/bin/env python3
"""
Fetches Tuscany MMG/PLS doctor & clinic data from ESTAR ADIBA for all 3 USLs,
cleans Italian addresses and opening hours, incrementally geocodes offices via
OpenStreetMap (Photon + Nominatim fallback) with a persistent JSON cache, and
emits a compact static dataset for the Flutter app.

Zero external dependencies (Python 3 standard library only).
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import math
import re
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

USER_AGENT = "SceltaMedicoToscana/2.0 (+https://github.com/scelta-medico-toscana)"

USL_CONFIG = [
    {"code": "1813960", "id": "centro", "label": "AUSL Toscana Centro"},
    {"code": "1813961", "id": "nord_ovest", "label": "AUSL Toscana Nord-Ovest"},
    {"code": "1813962", "id": "sud_est", "label": "AUSL Toscana Sud-Est"},
]

# Bounding box covering Tuscany (including islands)
TUSCANY_BBOX = (9.65, 42.15, 12.45, 44.55)  # min_lon, min_lat, max_lon, max_lat

NON_PHYSICAL_PREFIXES = (
    "CONTATTABIL",
    "CONTTABIL",
    "REPERIBIL",
    "PER RICHIEST",
    "PER PRENOTAZ",
    "PER PRENOTAR",
    "PER APPUNTAMENT",
    "PRENOTAZION",
    "SEGRETERIA",
    "TELEFON",
    "RICHIESTA RICETT",
    "RICHIESTA VISIT",
    "VISITE DOMICILIAR",
    "VISITE E VACCIN",
    "APPUNTAMENT",
    "ORARIO TELEFON",
    "CONTATTO TELEFON",
    "SOLO TELEFON",
    "CELLULARE",
    "EMAIL",
    "MAIL ",
)

DAY_MAP = {
    "lun": "lun",
    "lunedì": "lun",
    "lunedi": "lun",
    "mar": "mar",
    "martedì": "mar",
    "martedi": "mar",
    "mer": "mer",
    "mercoledì": "mer",
    "mercoledi": "mer",
    "gio": "gio",
    "giovedì": "gio",
    "giovedi": "gio",
    "ven": "ven",
    "venerdì": "ven",
    "venerdi": "ven",
    "sab": "sab",
    "sabato": "sab",
    "dom": "dom",
    "domenica": "dom",
}

STREET_HINTS = (
    "VIA ", "VIALE ", "V.LE ", "PIAZZA ", "P.ZZA ", "P.ZA ", "PIAZZALE ",
    "LARGO ", "CORSO ", "C.SO ", "BORGO ", "VICOLO ", "STRADA ", "LOCALITA",
    "LOC.", "FRAZIONE ", "FRAZ.", "F.NE ", "LUNGARNO ", "LUNGOMARE ",
    "GALLERIA ", "PASSEGGIATA ", "TRAVERSA ", "CASELLA ", "PODERE ",
    "COSTA ", "SALITA ", "SCALA ", "CHIASSO ", "RONCO ", "CAMPO ",
)

IT_PHONE_PREFIX_2 = ("02", "06")
IT_PHONE_PREFIX_3 = (
    "010", "011", "015", "019", "030", "031", "035", "039",
    "040", "041", "045", "049", "050", "051", "055", "059",
    "070", "071", "075", "080", "081", "085", "089", "090",
    "091", "095", "099",
)


def _italian_landline_prefix(digits: str) -> str | None:
    if not digits.startswith("0") or len(digits) < 7:
        return None
    for p in IT_PHONE_PREFIX_2:
        if digits.startswith(p):
            return p
    for p in IT_PHONE_PREFIX_3:
        if digits.startswith(p) and len(digits) >= 8:
            return p
    if len(digits) >= 8:
        return digits[:4]
    return None


def format_italian_digits(digits: str) -> str:
    if digits.startswith("0039") and len(digits) >= 10:
        digits = digits[4:]
    elif digits.startswith("39") and len(digits) >= 11 and digits[2] in ("0", "3"):
        digits = digits[2:]
    if len(digits) < 6:
        return digits
    if digits.startswith("3") and 9 <= len(digits) <= 10:
        return f"{digits[:3]} {digits[3:]}"
    if digits.startswith(("800", "803", "840", "848", "199")) and len(digits) >= 6:
        return f"{digits[:3]} {digits[3:]}"
    prefix = _italian_landline_prefix(digits)
    if prefix:
        return f"{prefix} {digits[len(prefix):]}"
    return digits


def _split_concatenated_phones(digits: str) -> list[str]:
    # Split rare concatenated double Italian numbers like 050938497050938122
    if len(digits) >= 16:
        for i in range(8, len(digits) - 7):
            left, right = digits[:i], digits[i:]
            left_ok = (left.startswith("3") and len(left) == 10) or (
                left.startswith("0") and 8 <= len(left) <= 11
            )
            right_ok = (right.startswith("3") and len(right) == 10) or (
                right.startswith("0") and 8 <= len(right) <= 11
            )
            if left_ok and right_ok:
                return [left, right]
    return [digits]


def normalize_phone_text(raw: str) -> str:
    """Normalize noisy ESTAR phone strings into clean Italian format (e.g. '055 2048000 · 333 9939646').

    Removes stray dashes/slashes/dots and placeholders like '-', expands shorthand
    second numbers ('055-6934013/6934015' -> '055 6934013 · 055 6934015'), deduplicates
    repeated numbers, and preserves useful notes (hours, 'interno', Doctolib, emails).
    """
    s = norm_text(raw)
    if not s:
        return ""
    if re.fullmatch(r"[\-\–\—\./,\s]+", s) or s.lower() in ("n/d", "nd", "nessuno", "none"):
        return ""
    s = re.sub(r"^[\-\–\—/,\.\s]+", "", s)
    s = re.sub(r"[\-\–\—/,\.\s]+$", "", s)
    if not s:
        return ""

    # Normalize prefix separators like "055-2048000", "055 - 8430067", "0565/ 855070", "055. 332881", "351-9428895"
    s = re.sub(r"(?<!\d)(0\d{1,3})\s*[\-\./]\s*(\d{5,8})(?!\d)", r"\1 \2", s)
    s = re.sub(r"(?<!\d)(3\d{2})\s*[\-\./]\s*(\d{6,7})(?!\d)", r"\1 \2", s)

    # Expand shorthand slash suffixes on landlines: "055 6934013/6934015", "055 6233422/454"
    def expand_shorthand(m: re.Match[str]) -> str:
        full_d = re.sub(r"\D", "", m.group(1))
        suf = m.group(2)
        if len(full_d) < 8 or len(suf) >= len(full_d) or suf.startswith("0"):
            return m.group(0)
        # If suffix is the same length as subscriber (e.g. 0571 32573 / 489498), attach prefix
        prefix = _italian_landline_prefix(full_d)
        if prefix and len(suf) >= len(full_d) - len(prefix):
            second = prefix + suf
        else:
            second = full_d[:-len(suf)] + suf
        return f"{format_italian_digits(full_d)} · {format_italian_digits(second)}"

    s = re.sub(
        r"(?<!\d)(0\d{1,3}\s?\d{5,8})\s*/\s*(\d{2,7})(?!\d|\s+\d|\s*[:\.\-]\s*\d)",
        expand_shorthand,
        s,
    )

    # Pure phone-number list (no letters, emails, parentheses, colons, or '+ <ext>')
    if not re.search(r"[A-Za-z@():]", s) and not re.search(r"\+\s*\d{1,3}(?!\d)", s):
        tokens: list[str] = []
        last_prefix: str | None = None
        for m in re.finditer(
            r"(?<!\d)(?:\+?39[\s\-]?)?(?:0\d{1,3}[\s\-/\.]?\d{4,8}|3\d{2}[\s\-/\.]?\d{6,7}|8\d{2}[\s\-/\.]?\d{3,7}|\d{5,18})(?!\d)",
            s,
        ):
            d = re.sub(r"\D", "", m.group(0))
            for part in _split_concatenated_phones(d):
                if (
                    last_prefix
                    and not part.startswith(("0", "3", "8"))
                    and 5 <= len(part) <= 7
                ):
                    part = last_prefix + part
                pref = _italian_landline_prefix(part)
                if pref:
                    last_prefix = pref
                fmt = format_italian_digits(part)
                if fmt not in tokens:
                    tokens.append(fmt)
        if tokens:
            return " · ".join(tokens)

    # Mixed text + phone numbers: normalize numbers in-place while preserving notes/hours/emails
    def repl_inline(m: re.Match[str]) -> str:
        raw_tok = m.group(0)
        if re.search(r"\d{1,2}\.\d{2}\s*-\s*\d{1,2}\.\d{2}", raw_tok):
            return raw_tok
        d = re.sub(r"\D", "", raw_tok)
        if len(d) < 7:
            return raw_tok
        return " · ".join(format_italian_digits(p) for p in _split_concatenated_phones(d))

    s = re.sub(
        r"(?<!\d)(?:\+?39[\s\-]?)?(?:0\d{1,3}[\s\-/\.]?\d{5,8}|3\d{2}[\s\-/\.]?\d{6,7}|8\d{2}[\s\-/\.]?\d{5,7})(?!\d)",
        repl_inline,
        s,
    )
    s = re.sub(r"(\d)\s*[-/]\s*(\d{3,4}\s+\d{4,})", r"\1 · \2", s)
    s = re.sub(r"(\d)\s*/\s*(?=[A-Za-z])", r"\1 · ", s)
    s = re.sub(r"(\d)\s+-\s+(?=[A-Za-z])", r"\1 · ", s)
    s = re.sub(r"\s{2,}", " ", s).strip(" -/,.")
    return s


def in_tuscany(lat: float, lon: float) -> bool:
    min_lon, min_lat, max_lon, max_lat = TUSCANY_BBOX
    return min_lat <= lat <= max_lat and min_lon <= lon <= max_lon


def norm_text(s: str) -> str:
    return re.sub(r"\s+", " ", (s or "").strip())


def norm_key(s: str) -> str:
    s = norm_text(s).upper()
    s = re.sub(r"[^A-Z0-9]+", " ", s).strip()
    return s


def is_non_physical_office(ubicazione: str) -> bool:
    u = norm_text(ubicazione).upper()
    if not u:
        return True
    for prefix in NON_PHYSICAL_PREFIXES:
        if u.startswith(prefix):
            return True
    # Also catch entries like "per richiesta visite domiciliari, CASTELFIORENTINO"
    if not any(h in u for h in STREET_HINTS) and any(
        kw in u
        for kw in (
            "CONTATTABIL",
            "VISITE DOMICILIAR",
            "PRENOTAZIONE APPUNTAMENT",
            "RICHIESTA RICETT",
            "REPERIBILITA",
        )
    ):
        return True
    return False


def clean_address_for_display(ubicazione: str, comune: str) -> str:
    s = norm_text(ubicazione)
    # Remove repeated trailing ", COMUNE" / " COMUNE" duplications from live ESTAR
    if comune:
        pattern = re.compile(
            rf"(?:,\s*|\s+){re.escape(comune.strip())}\s*$",
            flags=re.IGNORECASE,
        )
        for _ in range(3):
            nxt = pattern.sub("", s).strip(" ,;-")
            if not nxt or nxt == s:
                break
            s = nxt
    return s or norm_text(ubicazione)


def extract_street_variants(ubicazione: str, comune: str) -> list[str]:
    """Produce ordered candidate address queries from most specific to broader."""
    raw = clean_address_for_display(ubicazione, comune)
    if not raw:
        return []

    s = raw
    # Remove parenthetical notes: "(Casa della Salute)", "(ex ...)", "(1° piano)"
    s = re.sub(r"\([^)]*\)", " ", s)
    # Remove "c/o ..." or "presso ..."
    s = re.sub(r"\b(?:c/o|presso)\b.*$", "", s, flags=re.IGNORECASE)
    # Remove schedule / frequency notes embedded in address
    s = re.sub(
        r"\b(?:\d+[°º]?\s*(?:e\s*\d+[°º]?\s*)?(?:luned[iì]|marted[iì]|mercoled[iì]|gioved[iì]|venerd[iì]|sabato).*)$",
        "",
        s,
        flags=re.IGNORECASE,
    )
    # Remove trailing " - Casa della Salute...", " - Q 2", " - Distretto...", " - Presidio...", " - piano..."
    s = re.sub(
        r"\s*[-–]\s*(?:casa della salute|casa di comunit|presidio|distretto|ambulatorio|centro|poliambulatorio|studio|misericordia|pubblica assistenza|q\s*\d|piano|scala|int\.|interno|frazione|loc\.|localit|\d+[°º]).*$",
        "",
        s,
        flags=re.IGNORECASE,
    )
    # Remove standalone "s.n.c." / "snc"
    s = re.sub(r"\bs\.?\s*n\.?\s*c\.?\b", "", s, flags=re.IGNORECASE)
    # Expand common abbreviations
    s = re.sub(r"\bV\.LE\b", "VIALE", s, flags=re.IGNORECASE)
    s = re.sub(r"\bP\.ZZA\b|\bP\.ZA\b|\bPZA\b", "PIAZZA", s, flags=re.IGNORECASE)
    s = re.sub(r"\bC\.SO\b", "CORSO", s, flags=re.IGNORECASE)
    s = re.sub(r"\bL\.GO\b", "LARGO", s, flags=re.IGNORECASE)
    s = re.sub(r"\bLOC\.\s*", "LOCALITA ", s, flags=re.IGNORECASE)
    s = re.sub(r"\bFRAZ\.\s*|\bF\.NE\s*", "", s, flags=re.IGNORECASE)
    # Normalize commas around house numbers ("VIA ROMA, 65" -> "VIA ROMA 65")
    s = re.sub(r",\s*(\d+)", r" \1", s)
    # Remove anything after a remaining " - " if street+number already appears before it
    if " - " in s:
        left = s.split(" - ", 1)[0].strip()
        if any(ch.isdigit() for ch in left) or any(h in left.upper() + " " for h in STREET_HINTS):
            s = left
    s = norm_text(s).strip(" ,;-/")

    variants: list[str] = []

    def add(v: str) -> None:
        v = norm_text(v).strip(" ,;-")
        if v and v not in variants:
            variants.append(v)

    add(s)

    # Variant without "/R", "/A", "/BIS", etc. on house number (e.g. "33/R" -> "33")
    s_num_clean = re.sub(r"(\d+)\s*/\s*[A-Za-z0-9]+", r"\1", s)
    s_num_clean = re.sub(r"(\d+)\s*(?:bis|ter|rosso|nero|r)\b", r"\1", s_num_clean, flags=re.IGNORECASE)
    add(s_num_clean)

    # Variant with just street name (no house number) for street-level fallback
    s_no_num = re.sub(r"\b\d+[A-Za-z0-9/\-]*\b.*$", "", s_num_clean).strip(" ,;-")
    if len(s_no_num) >= 5:
        add(s_no_num)

    # If the street has single-letter initials like "VIA E. GHERARDI 94" or "VIA G. P. ORSINI 26" -> strip them
    s_no_init = re.sub(r"\b(?:[A-Z]\.\s+)+", "", s_num_clean)
    if s_no_init != s_num_clean:
        add(s_no_init)
        s_no_init_no_num = re.sub(r"\b\d+[A-Za-z0-9/\-]*\b.*$", "", s_no_init).strip(" ,;-")
        if len(s_no_init_no_num) >= 5:
            add(s_no_init_no_num)

    return variants


def parse_orario(orario_raw: str) -> list[dict[str, Any]]:
    """
    Parse ESTAR schedule strings such as:
      "Lun Mer Ven : 10:00 - 13:00(A); Gio : 17:00 - 19:00(A); "
      "Lun Mer : 08:00 - 10:00; 13:00 - 15:00; Mar : 15:00 - 18:00;"
    """
    if not orario_raw:
        return []

    fasce: list[dict[str, Any]] = []
    current_days: list[str] = []

    for chunk in orario_raw.split(";"):
        chunk = chunk.strip()
        if not chunk:
            continue

        if " : " in chunk:
            days_part, hours_part = chunk.split(" : ", 1)
            parsed_days = []
            for tok in re.split(r"[\s,]+", days_part.strip()):
                d = DAY_MAP.get(tok.lower().strip("."))
                if d:
                    parsed_days.append(d)
            if parsed_days:
                current_days = parsed_days
        elif ":" in chunk and re.match(r"^[A-Za-zÀ-ÿ\s,]+:\s*\d{1,2}[:.]\d{2}", chunk):
            days_part, hours_part = chunk.split(":", 1)
            parsed_days = []
            for tok in re.split(r"[\s,]+", days_part.strip()):
                d = DAY_MAP.get(tok.lower().strip("."))
                if d:
                    parsed_days.append(d)
            if parsed_days:
                current_days = parsed_days
        else:
            hours_part = chunk

        hours_part = hours_part.strip()
        appuntamento = "(A)" in hours_part.upper()
        hours_part = re.sub(r"\(A\)", "", hours_part, flags=re.IGNORECASE).strip()

        m = re.search(r"(\d{1,2})[:.](\d{2})\s*[-–]\s*(\d{1,2})[:.](\d{2})", hours_part)
        if not m or not current_days:
            continue

        sh, sm, eh, em = int(m.group(1)), int(m.group(2)), int(m.group(3)), int(m.group(4))
        if not (0 <= sh <= 23 and 0 <= sm <= 59 and 0 <= eh <= 24 and 0 <= em <= 59):
            continue
        start_str = f"{sh:02d}:{sm:02d}"
        end_str = f"{eh:02d}:{em:02d}"

        for day in current_days:
            fasce.append(
                {
                    "giorno": day,
                    "start": start_str,
                    "end": end_str,
                    "appuntamento": appuntamento,
                }
            )

    return fasce


def fetch_json(url: str, timeout: int = 25, retries: int = 3) -> Any:
    last_err: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            req = urllib.request.Request(
                url,
                headers={
                    "User-Agent": USER_AGENT,
                    "Accept": "application/json",
                },
            )
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as e:
            last_err = e
            if attempt < retries:
                time.sleep(1.5 * attempt)
    raise RuntimeError(f"Failed to fetch {url}: {last_err}")


def fetch_all_estar(
    raw_cache_path: Path = Path("data/estar_raw_cache.json"),
    existing_output_path: Path | None = None,
    offline: bool = False,
    require_live: bool = False,
) -> tuple[dict[str, list[dict]], dict[str, Any]]:
    by_usl: dict[str, list[dict]] = {}
    sources_meta: dict[str, Any] = {}

    if not offline:
        try:
            for u in USL_CONFIG:
                url = f"https://servizi.estar.toscana.it/adiba/ambulatori.php?a=0&azienda={u['code']}"
                t0 = time.time()
                payload = fetch_json(url, timeout=25, retries=2)
                medici = payload.get("medici") or []
                if payload.get("esito") != "1" or not medici:
                    raise RuntimeError(f"Unexpected ESTAR response: esito={payload.get('esito')}, count={len(medici)}")
                by_usl[u["id"]] = medici
                sources_meta[u["id"]] = {
                    "code": u["code"],
                    "label": u["label"],
                    "count": len(medici),
                    "status": "ok",
                    "elapsedSec": round(time.time() - t0, 2),
                }
                print(f"[ESTAR] {u['label']} ({u['code']}): {len(medici)} medici in {time.time() - t0:.1f}s", flush=True)
            raw_cache_path.parent.mkdir(parents=True, exist_ok=True)
            raw_cache_path.write_text(
                json.dumps({"by_usl": by_usl, "sources": sources_meta}, ensure_ascii=False),
                encoding="utf-8",
            )
            return by_usl, sources_meta
        except Exception as e:
            if require_live:
                raise RuntimeError(f"ESTAR live fetch failed (--require-live): {e}") from e
            print(f"[ESTAR] Live fetch failed ({e}); checking local snapshot fallback...", file=sys.stderr, flush=True)

    if raw_cache_path.exists():
        cached = json.loads(raw_cache_path.read_text(encoding="utf-8"))
        print(f"[ESTAR] Loaded cached raw snapshot from {raw_cache_path}", flush=True)
        return cached["by_usl"], cached.get("sources", {})

    if existing_output_path and existing_output_path.exists():
        existing = json.loads(existing_output_path.read_text(encoding="utf-8"))
        rehydrated: dict[str, list[dict]] = {u["id"]: [] for u in USL_CONFIG}
        for m in existing.get("medici") or []:
            usl_id = m.get("usl") or "centro"
            ambs = []
            for a in m.get("ambulatori") or []:
                ambs.append({
                    "comune": a.get("comune", ""),
                    "ubicazione": a.get("ubicazione", ""),
                    "principale": "Y" if a.get("principale") else "N",
                    "orario": a.get("orario", ""),
                    "telefono": a.get("telefono", ""),
                    "segreteria": a.get("segreteria", ""),
                })
            if m.get("cellulare"):
                ambs.append({
                    "comune": "",
                    "ubicazione": "CONTATTABILITA' TELEFONICA",
                    "telefono": m["cellulare"],
                    "orario": "",
                    "principale": "N",
                })
            rehydrated.setdefault(usl_id, []).append({
                "id": m.get("id", ""),
                "codice_regionale": m.get("codiceRegionale", ""),
                "nome": m.get("nome", ""),
                "cognome": m.get("cognome", ""),
                "tipologia": m.get("tipologia", "MMG"),
                "ambito": m.get("ambito", ""),
                "aft": m.get("aft", ""),
                "scelte_disponibili": str(m.get("scelteDisponibili", 0)),
                "ambulatori": ambs,
            })
        print(f"[ESTAR] Rehydrated {len(existing.get('medici') or [])} medici from existing {existing_output_path}", flush=True)
        return rehydrated, existing.get("sources", {})

    raise RuntimeError("ESTAR unreachable and no local snapshot available.")


class RateLimiter:
    def __init__(self, min_interval_sec: float):
        self.min_interval = min_interval_sec
        self._lock = threading.Lock()
        self._next_allowed = 0.0

    def wait(self) -> None:
        with self._lock:
            now = time.monotonic()
            if now < self._next_allowed:
                sleep_for = self._next_allowed - now
                self._next_allowed += self.min_interval
            else:
                sleep_for = 0.0
                self._next_allowed = now + self.min_interval
        if sleep_for > 0:
            time.sleep(sleep_for)


class OsmGeocoder:
    def __init__(self, photon_rps: float = 2.0, use_nominatim_fallback: bool = True):
        self.photon_limiter = RateLimiter(1.0 / max(photon_rps, 0.25))
        self.nominatim_limiter = RateLimiter(1.05)
        self.use_nominatim_fallback = use_nominatim_fallback
        self._photon_failures = 0
        self._photon_cooldown_until = 0.0
        self._state_lock = threading.Lock()

    def _query_photon(self, query: str) -> list[dict[str, Any]]:
        with self._state_lock:
            if time.monotonic() < self._photon_cooldown_until:
                return []
        self.photon_limiter.wait()
        min_lon, min_lat, max_lon, max_lat = TUSCANY_BBOX
        params = urllib.parse.urlencode(
            {
                "q": query,
                "bbox": f"{min_lon},{min_lat},{max_lon},{max_lat}",
                "limit": "5",
            }
        )
        url = f"https://photon.komoot.io/api/?{params}"
        try:
            data = fetch_json(url, timeout=8, retries=1)
            with self._state_lock:
                self._photon_failures = 0
            return data.get("features") or []
        except Exception:
            with self._state_lock:
                self._photon_failures += 1
                if self._photon_failures >= 3:
                    self._photon_cooldown_until = time.monotonic() + 60.0
                    self._photon_failures = 0
                    print("[GEO] Photon throttled; cooling down 60s (using Nominatim meanwhile).", flush=True)
            return []

    def _query_nominatim(self, query: str) -> list[dict[str, Any]]:
        if not self.use_nominatim_fallback:
            return []
        self.nominatim_limiter.wait()
        min_lon, min_lat, max_lon, max_lat = TUSCANY_BBOX
        params = urllib.parse.urlencode(
            {
                "q": query,
                "format": "jsonv2",
                "countrycodes": "it",
                "viewbox": f"{min_lon},{max_lat},{max_lon},{min_lat}",
                "bounded": "1",
                "limit": "3",
                "addressdetails": "1",
            }
        )
        url = f"https://nominatim.openstreetmap.org/search?{params}"
        try:
            data = fetch_json(url, timeout=12, retries=2)
            return data if isinstance(data, list) else []
        except Exception:
            return []

    @staticmethod
    def _city_matches(props: dict[str, Any], expected_comune: str, display_name: str = "") -> bool:
        exp = norm_key(expected_comune)
        if not exp:
            return True
        fields = [
            props.get("city", ""),
            props.get("town", ""),
            props.get("village", ""),
            props.get("municipality", ""),
            props.get("county", ""),
            props.get("district", ""),
            props.get("locality", ""),
            props.get("name", ""),
            display_name,
        ]
        joined = " ".join(norm_key(str(f)) for f in fields if f)
        if exp in joined:
            return True
        # Handle compound Tuscan comuni like "BARBERINO TAVARNELLE" or "ABETONE CUTIGLIANO"
        tokens = [t for t in exp.split() if len(t) >= 4]
        return bool(tokens) and any(t in joined for t in tokens)

    def geocode_comune(self, comune: str) -> dict[str, Any] | None:
        features = self._query_photon(f"{comune}, Toscana, Italia")
        for feat in features:
            coords = (feat.get("geometry") or {}).get("coordinates") or []
            props = feat.get("properties") or {}
            if len(coords) != 2:
                continue
            lon, lat = float(coords[0]), float(coords[1])
            if not in_tuscany(lat, lon):
                continue
            if self._city_matches(props, comune):
                return {
                    "lat": round(lat, 6),
                    "lon": round(lon, 6),
                    "precision": "comune",
                    "source": "photon",
                }
        # Nominatim fallback for comune center
        nom = self._query_nominatim(f"{comune}, Toscana, Italia")
        for item in nom:
            lat, lon = float(item["lat"]), float(item["lon"])
            if in_tuscany(lat, lon):
                return {
                    "lat": round(lat, 6),
                    "lon": round(lon, 6),
                    "precision": "comune",
                    "source": "nominatim",
                }
        return None

    def geocode_office(
        self, ubicazione: str, comune: str, comune_center: dict[str, Any] | None
    ) -> dict[str, Any] | None:
        variants = extract_street_variants(ubicazione, comune)

        # Stage 1: Photon with top cleaned address variants (fast & fuzzy)
        for idx, variant in enumerate(variants[:3]):
            query = f"{variant}, {comune}, Toscana" if comune else f"{variant}, Toscana"
            features = self._query_photon(query)
            best = self._pick_best_photon(features, comune, variant, is_street_only=(idx >= 2))
            if best:
                return best

        # Stage 2: Nominatim fallback on cleaned variants (including initial-stripped & street-only)
        if variants and self.use_nominatim_fallback:
            nom_candidates = [variants[0]]
            for v in variants[1:]:
                if v not in nom_candidates:
                    nom_candidates.append(v)
                if len(nom_candidates) >= 3:
                    break
            for variant in nom_candidates:
                query = f"{variant}, {comune}, Toscana, Italia"
                results = self._query_nominatim(query)
                for item in results:
                    lat, lon = float(item["lat"]), float(item["lon"])
                    if not in_tuscany(lat, lon):
                        continue
                    addr = item.get("address") or {}
                    disp = str(item.get("display_name") or "")
                    if self._city_matches(addr, comune, disp):
                        prec = "exact" if addr.get("house_number") else "street"
                        if item.get("addresstype") in ("municipality", "city", "town", "village"):
                            prec = "comune"
                        if prec != "comune":
                            return {
                                "lat": round(lat, 6),
                                "lon": round(lon, 6),
                                "precision": prec,
                                "source": "nominatim",
                            }

        # Stage 3: Fallback to comune center so the doctor is still findable
        if comune_center:
            return {
                "lat": comune_center["lat"],
                "lon": comune_center["lon"],
                "precision": "comune",
                "source": "comune_fallback",
            }
        return None

    def _pick_best_photon(
        self,
        features: list[dict[str, Any]],
        comune: str,
        variant: str,
        is_street_only: bool,
    ) -> dict[str, Any] | None:
        has_number = bool(re.search(r"\b\d+\b", variant))
        for feat in features:
            coords = (feat.get("geometry") or {}).get("coordinates") or []
            props = feat.get("properties") or {}
            if len(coords) != 2:
                continue
            lon, lat = float(coords[0]), float(coords[1])
            if not in_tuscany(lat, lon):
                continue
            if not self._city_matches(props, comune):
                continue
            ptype = (props.get("type") or "").lower()
            # Reject municipality-level hits during street search so we try next fallback
            if ptype in ("city", "town", "village", "municipality", "county", "state", "district"):
                continue
            if ptype == "house" or props.get("housenumber"):
                precision = "exact"
            elif ptype in ("street", "locality") or props.get("street"):
                precision = "street"
            else:
                precision = "exact" if (has_number and not is_street_only) else "street"
            return {
                "lat": round(lat, 6),
                "lon": round(lon, 6),
                "precision": precision,
                "source": "photon",
            }
        return None


def load_cache(path: Path) -> dict[str, Any]:
    if path.exists():
        try:
            return json.loads(path.read_text(encoding="utf-8"))
        except Exception:
            pass
    return {"comuni": {}, "addresses": {}}


def save_cache(path: Path, cache: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(cache, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    tmp.replace(path)


REAL_THOROUGHFARE_RE = re.compile(
    r"\b(?:VIA|VIALE|V\.LE|PIAZZA|P\.ZZA|P\.ZA|P-ZZA|PIAZZALE|PIAZZETTA|"
    r"LARGO|L\.GO|CORSO|C\.SO|BORGO|VICOLO|STRADA|LUNGARNO|LUNGOMARE|"
    r"SALITA|COSTA|CORTE|PARCO|GALLERIA|PASSEGGIATA)\s+",
    re.IGNORECASE,
)

TUSCAN_PROVINCE_CODES = {"ar", "fi", "gr", "li", "lu", "ms", "pi", "po", "pt", "si"}

STOP_NOTE_WORDS = {
    "via", "viale", "vle", "piazza", "pzza", "pza", "piazzale", "piazzetta",
    "largo", "lgo", "corso", "cso", "borgo", "vicolo", "strada", "lungarno",
    "lungomare", "loc", "localita", "fraz", "frazione", "fne", "snc", "n",
    "nr", "num", "civ", "di", "del", "della", "dello", "dei", "degli", "delle",
    "da", "in", "a", "al", "alla", "sul", "sulla", "e", "ed", "con", "per",
    "il", "lo", "la", "le", "i", "gli", "un", "una", "co", "c", "o", "presso",
} | TUSCAN_PROVINCE_CODES

ITALIAN_CONNECTORS = {
    "di", "del", "della", "dello", "dei", "degli", "delle", "da", "in",
    "a", "al", "alla", "sul", "sulla", "e", "ed", "con", "per",
    "il", "lo", "la", "le", "i", "gli", "un", "una",
}

UPPERCASE_TOKENS = {
    "usl", "asl", "ausl", "cdc", "cds", "rsa", "cri", "cup", "mmg", "pls",
    "aft", "sp", "ss", "sr", "i", "ii", "iii", "iv", "v", "vi", "vii", "viii",
    "ix", "x", "xi", "xii", "xx", "xxi", "xxiii", "xxiv", "xxv", "xxvi",
}


def _strip_accents(s: str) -> str:
    import unicodedata
    return "".join(c for c in unicodedata.normalize("NFKD", s) if not unicodedata.combining(c))


def _format_note_casing(s: str) -> str:
    letters = [c for c in s if c.isalpha()]
    if not letters:
        return s
    upper_ratio = sum(1 for c in letters if c.isupper()) / len(letters)
    lower_ratio = sum(1 for c in letters if c.islower()) / len(letters)
    if upper_ratio <= 0.75 and lower_ratio < 1.0:
        return s
    words = s.split(" ")
    lower_keep = ITALIAN_CONNECTORS | {"presso", "c/o", "int.", "loc.", "fraz."}
    out = []
    for i, w in enumerate(words):
        wl = w.lower()
        al = re.sub(r"[^a-z]", "", _strip_accents(wl))
        if wl == "c/o":
            out.append("c/o")
        elif wl in ("a.p.", "c.r.i.", "p.a.", "r.s.a."):
            out.append(w.upper())
        elif al in UPPERCASE_TOKENS and len(al) >= 2:
            out.append(w.upper())
        elif i > 0 and wl in lower_keep:
            out.append(wl)
        elif "'" in wl:
            pre, post = wl.split("'", 1)
            if pre in ("d", "l", "dell", "sull", "all", "nell", "sant"):
                out.append(f"{pre}'{post.capitalize()}")
            else:
                out.append(w.capitalize())
        else:
            out.append(w.capitalize())
    return " ".join(out)


def _extract_clean_note(
    raw_disp: str,
    base_street: str,
    normalized: str,
    comune: str,
) -> str:
    import difflib

    ref_text = f"{normalized} {base_street} {comune}"
    ref_tokens = set(re.findall(r"[a-z0-9]+", _strip_accents(ref_text).lower()))
    if "piazza" in ref_tokens:
        ref_tokens.update({"pzza", "pza"})
    if "viale" in ref_tokens:
        ref_tokens.add("vle")
    if "corso" in ref_tokens:
        ref_tokens.add("cso")
    if "largo" in ref_tokens:
        ref_tokens.add("lgo")
    if "san" in ref_tokens or "santo" in ref_tokens or "santa" in ref_tokens:
        ref_tokens.add("s")
    if "localita" in ref_tokens:
        ref_tokens.add("loc")
    if "frazione" in ref_tokens:
        ref_tokens.update({"fraz", "fne"})
    long_ref = [r for r in ref_tokens if len(r) >= 6]

    rem = raw_disp
    for target in (normalized, base_street):
        if not target:
            continue
        t_words = re.findall(r"[a-zA-ZÀ-ÿ0-9]+", target)
        if t_words:
            pat = r"\b" + r"[\s,./\-–']*".join(re.escape(w) for w in t_words) + r"\b"
            rem = re.sub(pat, " ", rem, count=1, flags=re.IGNORECASE)

    if comune:
        rem = re.sub(rf"\b{re.escape(comune.strip())}\b", " ", rem, flags=re.IGNORECASE)

    # Remove parenthesized/trailing Tuscan province codes like "(AR)", "(LU)", ", PI"
    rem = re.sub(r"\(\s*(?:AR|FI|GR|LI|LU|MS|PI|PO|PT|SI)\s*\)", " ", rem, flags=re.IGNORECASE)
    rem = re.sub(r",\s*(?:AR|FI|GR|LI|LU|MS|PI|PO|PT|SI)\b", " ", rem, flags=re.IGNORECASE)
    # Remove standalone "s.n.c." / "n. 12"
    rem = re.sub(r"\bs\.?\s*n\.?\s*c\.?\b", " ", rem, flags=re.IGNORECASE)
    rem = re.sub(r"\bn\.?\s*\d+(?:\s*[/\-]\s*[A-Za-z0-9]+)?\b", " ", rem, flags=re.IGNORECASE)

    words = [w for w in re.split(r"\s+", rem) if w]
    kept: list[str] = []
    for idx, w in enumerate(words):
        sub_toks = re.findall(r"[a-z0-9]+", _strip_accents(w).lower())
        if not sub_toks:
            continue
        if w.lower().strip(",;:-") == "c/o":
            kept.append("c/o")
            continue

        prev_l = words[idx - 1].lower().strip(".,;:") if idx > 0 else ""
        next_l = words[idx + 1].lower().strip(".,;:") if idx + 1 < len(words) else ""
        is_schedule_or_interior = (
            prev_l in ("int", "interno", "piano", "scala", "q", "quartiere", "lotto", "padiglione", "stanza", "ambulatorio", "e")
            or next_l in ("lunedì", "lunedi", "martedì", "martedi", "mercoledì", "mercoledi", "giovedì", "giovedi", "venerdì", "venerdi", "sabato", "piano", "e")
            or "°" in w
            or "º" in w
            or ":" in w
        )
        # Drop bare house-number tokens (11/A, 10/26, 18-20, 1b/c, 13/R, 128)
        if not is_schedule_or_interior and re.fullmatch(
            r"[\-\–/,\.\(]*\d+[A-Za-z]*(?:[/\-][A-Za-z0-9]+)*[\-\–/,\.\)]*",
            w,
        ):
            continue
        # Strip civic number glued onto the start of a real word (e.g. "128-loc.", "1/B-LOCALITA'")
        m_glued = re.match(r"^\d+[A-Za-z]*(?:[/\-][A-Za-z0-9]+)*[\-\–,]+([A-Za-zÀ-ÿ].*)$", w)
        if m_glued and not is_schedule_or_interior:
            w = m_glued.group(1)
            sub_toks = re.findall(r"[a-z0-9]+", _strip_accents(w).lower())

        # Keep Italian connectors inside phrases; drop tokens already present in address/comune
        if len(sub_toks) == 1 and sub_toks[0] in ITALIAN_CONNECTORS:
            kept.append(w)
            continue
        if all(t in ref_tokens for t in sub_toks):
            continue
        if len(sub_toks) == 1 and len(sub_toks[0]) >= 6 and long_ref:
            if difflib.get_close_matches(sub_toks[0], long_ref, n=1, cutoff=0.84):
                continue
        kept.append(w)

    out = " ".join(kept)
    out = re.sub(r"^[\s,;:\-–/\.]+|[\s,;:\-–/\.]+$", "", out)
    # Strip orphan leading/trailing prepositions and dangling "loc." / "fraz." / "presso"
    for _ in range(4):
        out = re.sub(
            r"\b(?:loc\.?|localit[aà]|fraz\.?|frazione|presso|c/o|di|del|della|dello|dei|degli|delle|in|a|al|alla|e|ed|il|lo|la|le)\s*$",
            "",
            out,
            flags=re.IGNORECASE,
        ).strip(" ,;:-–/.")
        out = re.sub(
            r"^(?:di|del|della|dello|dei|degli|delle|e|ed)\b",
            "",
            out,
            flags=re.IGNORECASE,
        ).strip(" ,;:-–/.")

    # Normalize "loc.X" -> "Loc. X"
    out = re.sub(r"\b(loc|fraz)\.([A-Za-zÀ-ÿ])", r"\1. \2", out, flags=re.IGNORECASE)

    # Strip wrapping outer parentheses when the entire note is inside one pair
    while out.startswith("(") and out.endswith(")") and out.count("(") == 1 and out.count(")") == 1:
        out = out[1:-1].strip()
    if out.count("(") > out.count(")"):
        out = out.lstrip("(").strip() if out.startswith("(") and ")" not in out else out + ")"
    elif out.count(")") > out.count("("):
        out = out.rstrip(")").strip()

    # Collapse duplicated consecutive phrases like "(Casa della Salute) Casa della Salute"
    m_dup = re.fullmatch(r"\(?(.{5,}?)\)?\s+\1", out, flags=re.IGNORECASE)
    if m_dup:
        out = m_dup.group(1).strip()

    out = re.sub(r"\s*[-–]\s*[-–]\s*", " - ", out)
    out = re.sub(r"\s+", " ", out).strip(" ,;:-–/")

    meaningful = [
        t
        for t in re.findall(r"[a-z0-9]+", _strip_accents(out).lower())
        if t not in STOP_NOTE_WORDS
    ]
    if not meaningful or len("".join(meaningful)) < 2:
        return ""
    if all(t in ref_tokens for t in meaningful):
        return ""

    return _format_note_casing(out)


def split_normalized_and_note(
    ubicazione: str,
    comune: str,
    override: dict[str, Any] | None = None,
) -> tuple[str, str]:
    """
    Returns (indirizzoNormalizzato, noteIndirizzo).
    Shows a clean Title Case street+number while preserving any extra useful words
    from ESTAR (e.g. 'Torretta', 'Casa della Salute A.P.', 'c/o Assomedica', 'CDC',
    '1° e 3° mercoledì del mese') without leaking civic numbers or duplicated town names.
    """
    raw_disp = clean_address_for_display(ubicazione, comune)
    variants = extract_street_variants(ubicazione, comune)
    base_street = variants[0] if variants else raw_disp

    # Use override's fixedAddress when it has a real thoroughfare prefix OR when the raw ESTAR
    # entry didn't have a real street (e.g. bare hamlet or facility-only entry).
    chosen = base_street
    if override and override.get("fixedAddress"):
        ov_addr = clean_address_for_display(str(override["fixedAddress"]), comune)
        ov_has_street = bool(REAL_THOROUGHFARE_RE.search(ov_addr))
        base_has_street = bool(REAL_THOROUGHFARE_RE.search(base_street))
        if ov_has_street or not base_has_street:
            chosen = ov_addr

    normalized = title_case_it(chosen) if chosen else title_case_it(raw_disp)
    # Never leave a bare single-word hamlet name without context
    if normalized and " " not in normalized.strip():
        normalized = f"Località {normalized}"
    # Keep short initial groups ("M.P."), Roman numerals ("XX", "XXV"), and house suffixes ("33/R") uppercase
    normalized = re.sub(
        r"\b([A-Za-z]\.(?:\s*[A-Za-z]\.)*)",
        lambda m: m.group(1).upper(),
        normalized,
    )
    normalized = re.sub(
        r"(\d+/)([a-zA-Z]+)\b",
        lambda m: m.group(1) + m.group(2).upper(),
        normalized,
    )

    rem = _extract_clean_note(raw_disp, base_street, normalized, comune)
    return normalized, rem


def title_case_it(s: str) -> str:
    if not s:
        return ""
    lower_words = {"di", "del", "della", "dello", "dei", "degli", "delle", "da", "in", "a", "al", "alla", "sul", "sulla", "e", "ed", "con", "per"}
    parts = norm_text(s).split(" ")
    out = []
    for i, w in enumerate(parts):
        wl = w.lower()
        al = re.sub(r"[^a-z]", "", _strip_accents(wl))
        if al in UPPERCASE_TOKENS and (len(al) >= 2 or (al == "i" and i > 0)):
            out.append(w.upper())
        elif "'" in wl:
            pre, post = wl.split("'", 1)
            out.append(f"{pre}'{post.capitalize()}" if pre in ("d", "l", "dell", "sull", "all", "nell", "sant") else w.capitalize())
        elif i > 0 and wl in lower_words:
            out.append(wl)
        else:
            out.append(wl.capitalize())
    return " ".join(out)


def load_overrides(path: Path) -> dict[str, Any]:
    if path.exists():
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
            if isinstance(data, dict):
                return {k: v for k, v in data.items() if not k.startswith("_") and isinstance(v, dict)}
        except Exception:
            pass
    return {}


def raw_office_key(comune: str, ubicazione: str) -> str:
    return f"{comune.upper()}||{ubicazione.upper()}"


def address_cache_key(comune: str, ubicazione: str) -> str:
    variants = extract_street_variants(ubicazione, comune)
    primary = variants[0] if variants else ubicazione
    return f"{comune.upper()}||{primary.upper()}"


def lookup_override(
    overrides: dict[str, Any],
    comune: str,
    ubicazione: str,
) -> dict[str, Any] | None:
    """Match an override against raw, cleaned, comma-normalized, and variant keys."""
    cu = comune.upper()
    cleaned = clean_address_for_display(ubicazione, comune)
    comma_free = re.sub(r"\s*,\s*", " ", cleaned).strip()
    candidates = [
        raw_office_key(comune, ubicazione),
        address_cache_key(comune, ubicazione),
        raw_office_key(comune, cleaned),
        f"{cu}||{comma_free.upper()}",
    ]
    for v in extract_street_variants(cleaned, comune):
        candidates.append(f"{cu}||{v.upper()}")
        v_cf = re.sub(r"\s*,\s*", " ", v).strip()
        if v_cf != v:
            candidates.append(f"{cu}||{v_cf.upper()}")
    for k in candidates:
        if k in overrides:
            return overrides[k]
    return None


def build_dataset(
    cache_path: Path,
    output_path: Path,
    overrides_path: Path = Path("data/address_overrides.json"),
    review_path: Path = Path("data/needs_review.json"),
    workers: int = 2,
    photon_rps: float = 1.5,
    use_nominatim: bool = True,
    max_new_geocodes: int | None = None,
    priority_comuni: list[str] | None = None,
    retry_comune: bool = False,
    offline_estar: bool = False,
    require_live_estar: bool = False,
) -> None:
    by_usl, sources_meta = fetch_all_estar(
        existing_output_path=output_path,
        offline=offline_estar,
        require_live=require_live_estar,
    )
    cache = load_cache(cache_path)
    overrides = load_overrides(overrides_path)
    comuni_cache: dict[str, Any] = cache.setdefault("comuni", {})
    addr_cache: dict[str, Any] = cache.setdefault("addresses", {})

    # 1. Collect all unique comuni and deduplicated physical (comune, clean_address) pairs
    all_comuni: set[str] = set()
    unique_offices: dict[str, tuple[str, str]] = {}
    office_doctors: dict[str, list[str]] = {}

    for medici in by_usl.values():
        for m in medici:
            doc_name = f"Dott. {title_case_it(m.get('nome') or '')} {title_case_it(m.get('cognome') or '')}".strip()
            for a in m.get("ambulatori") or []:
                comune = norm_text(a.get("comune") or "")
                ubic = norm_text(a.get("ubicazione") or "")
                if comune:
                    all_comuni.add(comune.upper())
                if ubic and not is_non_physical_office(ubic):
                    ckey = address_cache_key(comune, ubic)
                    ov = lookup_override(overrides, comune, ubic)
                    if ov and ov.get("lat") is not None and ov.get("lon") is not None:
                        continue
                    effective_ubic = str(ov["fixedAddress"]) if (ov and ov.get("fixedAddress")) else ubic
                    if ckey not in unique_offices:
                        unique_offices[ckey] = (comune, effective_ubic)
                    docs = office_doctors.setdefault(ckey, [])
                    if doc_name and doc_name not in docs:
                        docs.append(doc_name)

    geocoder = OsmGeocoder(photon_rps=photon_rps, use_nominatim_fallback=use_nominatim)

    # 2. Geocode missing comuni centers first
    missing_comuni = sorted(c for c in all_comuni if c not in comuni_cache)
    if missing_comuni:
        print(f"[GEO] Geocoding {len(missing_comuni)} new comuni...", flush=True)
        cache_lock = threading.Lock()
        done_c = 0

        def do_comune(c: str) -> None:
            nonlocal done_c
            res = geocoder.geocode_comune(c)
            with cache_lock:
                if res:
                    comuni_cache[c] = res
                done_c += 1
                if done_c % 25 == 0 or done_c == len(missing_comuni):
                    print(f"[GEO] Comuni {done_c}/{len(missing_comuni)}", flush=True)
                    save_cache(cache_path, cache)

        with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as ex:
            list(ex.map(do_comune, missing_comuni))
        save_cache(cache_path, cache)

    # 3. Geocode missing physical office addresses (optionally prioritizing key cities)
    if retry_comune:
        stale = [k for k, v in addr_cache.items() if isinstance(v, dict) and v.get("precision") == "comune"]
        for k in stale:
            del addr_cache[k]
        if stale:
            print(f"[GEO] Retrying {len(stale)} previously comune-fallback addresses with updated cleaner...", flush=True)

    all_missing_offices = sorted(k for k in unique_offices if k not in addr_cache)
    cached_count = len(unique_offices) - len(all_missing_offices)
    missing_offices = list(all_missing_offices)
    if priority_comuni:
        prio = {c.strip().upper(): i for i, c in enumerate(priority_comuni)}
        missing_offices.sort(
            key=lambda k: (prio.get(unique_offices[k][0].upper(), 9999), k)
        )
    if max_new_geocodes is not None:
        missing_offices = missing_offices[:max_new_geocodes]

    if missing_offices:
        print(f"[GEO] Geocoding {len(missing_offices)} of {len(all_missing_offices)} remaining unique office addresses (cached: {cached_count}/{len(unique_offices)})...", flush=True)
        cache_lock = threading.Lock()
        done_o = 0
        t_start = time.time()

        def do_office(key: str) -> None:
            nonlocal done_o
            comune, ubic = unique_offices[key]
            c_center = comuni_cache.get(comune.upper())
            res = geocoder.geocode_office(ubic, comune, c_center)
            with cache_lock:
                if res:
                    addr_cache[key] = res
                done_o += 1
                if done_o % 50 == 0 or done_o == len(missing_offices):
                    elapsed = time.time() - t_start
                    rate = done_o / max(elapsed, 0.1)
                    eta = (len(missing_offices) - done_o) / max(rate, 0.01)
                    print(f"[GEO] Offices {done_o}/{len(missing_offices)} ({rate:.2f}/s, ETA {eta:.0f}s)", flush=True)
                    save_cache(cache_path, cache)

        with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as ex:
            list(ex.map(do_office, missing_offices))
        save_cache(cache_path, cache)
    else:
        print(f"[GEO] All {len(unique_offices)} unique office addresses already cached!", flush=True)

    # 4. Assemble final clean dataset
    clean_medici: list[dict[str, Any]] = []
    precision_counts = {"exact": 0, "street": 0, "comune": 0, "none": 0}
    total_physical_offices = 0

    for u in USL_CONFIG:
        usl_id = u["id"]
        for m in by_usl.get(usl_id, []):
            cellulare = ""
            note_contatti: list[str] = []
            ambulatori_out: list[dict[str, Any]] = []

            for a in m.get("ambulatori") or []:
                comune = norm_text(a.get("comune") or "")
                ubic = norm_text(a.get("ubicazione") or "")
                tel = normalize_phone_text(a.get("telefono") or "")
                seg = normalize_phone_text(a.get("segreteria") or "")
                orario_raw = norm_text(a.get("orario") or "")

                if is_non_physical_office(ubic):
                    if not cellulare and (tel or seg):
                        cellulare = tel or seg
                    if ubic:
                        info = f"{ubic}: {tel or seg} {orario_raw}".strip(" :")
                        if info not in note_contatti:
                            note_contatti.append(info)
                    continue

                key = address_cache_key(comune, ubic)
                ov = lookup_override(overrides, comune, ubic)
                if ov and ov.get("lat") is not None and ov.get("lon") is not None:
                    geo = {
                        "lat": float(ov["lat"]),
                        "lon": float(ov["lon"]),
                        "precision": str(ov.get("precision") or "exact"),
                        "source": str(ov.get("source") or "override"),
                    }
                else:
                    geo = addr_cache.get(key) or comuni_cache.get(comune.upper())
                prec = (geo or {}).get("precision", "none")
                precision_counts[prec] = precision_counts.get(prec, 0) + 1
                total_physical_offices += 1

                norm_addr, note_addr = split_normalized_and_note(ubic, comune, ov)
                amb_obj: dict[str, Any] = {
                    "comune": title_case_it(comune),
                    "ubicazione": clean_address_for_display(ubic, comune),
                    "indirizzoNormalizzato": norm_addr,
                    "principale": (a.get("principale") or "").upper() == "Y",
                    "orario": orario_raw,
                    "fasce": parse_orario(orario_raw),
                }
                if note_addr:
                    amb_obj["noteIndirizzo"] = note_addr
                if tel:
                    amb_obj["telefono"] = tel
                if seg:
                    amb_obj["segreteria"] = seg
                if geo and geo.get("lat") is not None and geo.get("lon") is not None:
                    amb_obj["lat"] = geo["lat"]
                    amb_obj["lon"] = geo["lon"]
                    amb_obj["geoPrecision"] = prec

                ambulatori_out.append(amb_obj)

            try:
                scelte = int(str(m.get("scelte_disponibili") or "0").strip())
            except ValueError:
                scelte = 0

            doc_obj: dict[str, Any] = {
                "id": str(m.get("id") or ""),
                "codiceRegionale": str(m.get("codice_regionale") or ""),
                "nome": title_case_it(m.get("nome") or ""),
                "cognome": title_case_it(m.get("cognome") or ""),
                "tipologia": (m.get("tipologia") or "MMG").upper(),
                "usl": usl_id,
                "ambito": title_case_it(m.get("ambito") or ""),
                "scelteDisponibili": scelte,
                "ambulatori": ambulatori_out,
            }
            aft = norm_text(m.get("aft") or "")
            if aft:
                doc_obj["aft"] = title_case_it(aft)
            if cellulare:
                doc_obj["cellulare"] = cellulare
            if note_contatti:
                doc_obj["noteContatti"] = note_contatti

            clean_medici.append(doc_obj)

    dataset = {
        "schemaVersion": 1,
        "generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "sources": sources_meta,
        "stats": {
            "totalMedici": len(clean_medici),
            "mmg": sum(1 for m in clean_medici if m["tipologia"] == "MMG"),
            "pls": sum(1 for m in clean_medici if m["tipologia"] == "PLS"),
            "conPostiDisponibili": sum(1 for m in clean_medici if m["scelteDisponibili"] > 0),
            "totalAmbulatori": total_physical_offices,
            "geocodePrecision": precision_counts,
        },
        "medici": clean_medici,
    }

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(
        json.dumps(dataset, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )

    # 5. Export addresses that were attempted via OSM but fell back to comune center
    needs_review: list[dict[str, Any]] = []
    seen_review: set[str] = set()
    for ckey, (comune, ubic) in sorted(unique_offices.items()):
        cached = addr_cache.get(ckey)
        if not cached or cached.get("precision") != "comune":
            continue
        if ckey in seen_review:
            continue
        seen_review.add(ckey)
        docs = office_doctors.get(ckey, [])
        doc_hint = docs[0] if docs else ""
        q = urllib.parse.quote_plus(f"{doc_hint} {clean_address_for_display(ubic, comune)} {comune} ambulatorio".strip())
        needs_review.append(
            {
                "key": ckey,
                "comune": title_case_it(comune),
                "ubicazione": ubic,
                "cleanedVariants": extract_street_variants(ubic, comune),
                "doctors": docs[:5],
                "googleSearchUrl": f"https://www.google.com/search?q={q}",
            }
        )
    review_path.parent.mkdir(parents=True, exist_ok=True)
    review_path.write_text(
        json.dumps(
            {
                "generatedAt": dataset["generatedAt"],
                "count": len(needs_review),
                "items": needs_review,
            },
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )

    size_kb = output_path.stat().st_size / 1024
    print(f"\n[DONE] Wrote {output_path} ({size_kb:.1f} KB)")
    print(f"[REVIEW] {len(needs_review)} geocoded addresses fell back to comune -> {review_path}")
    print(f"[STATS] {json.dumps(dataset['stats'], ensure_ascii=False)}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Sync Tuscany doctors from ESTAR ADIBA and geocode with OSM.")
    parser.add_argument("--cache", type=Path, default=Path("data/geocode_cache.json"))
    parser.add_argument("--overrides", type=Path, default=Path("data/address_overrides.json"))
    parser.add_argument("--review", type=Path, default=Path("data/needs_review.json"))
    parser.add_argument("--output", type=Path, default=Path("assets/data/toscana_medici.json"))
    parser.add_argument("--workers", type=int, default=2)
    parser.add_argument("--photon-rps", type=float, default=1.5)
    parser.add_argument("--no-nominatim", action="store_true", help="Skip Nominatim fallback")
    parser.add_argument("--max-new", type=int, default=None, help="Optional cap on new office geocode requests")
    parser.add_argument("--priority-comuni", type=str, default="", help="Comma-separated comuni to geocode first")
    parser.add_argument("--retry-comune", action="store_true", help="Retry addresses previously cached only at comune precision")
    parser.add_argument("--offline-estar", action="store_true", help="Skip live ESTAR fetch and reuse local snapshot")
    parser.add_argument("--require-live", action="store_true", help="Fail instead of falling back to local snapshot if ESTAR is unreachable")
    args = parser.parse_args()

    prio = [c.strip() for c in args.priority_comuni.split(",") if c.strip()] or None
    build_dataset(
        cache_path=args.cache,
        output_path=args.output,
        overrides_path=args.overrides,
        review_path=args.review,
        workers=args.workers,
        photon_rps=args.photon_rps,
        use_nominatim=not args.no_nominatim,
        max_new_geocodes=args.max_new,
        priority_comuni=prio,
        retry_comune=args.retry_comune,
        offline_estar=args.offline_estar,
        require_live_estar=args.require_live,
    )


if __name__ == "__main__":
    main()
