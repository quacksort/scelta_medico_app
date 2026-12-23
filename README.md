# Scelta Medico Toscana

App Flutter (Mobile + Web) per cercare **Medici di Medicina Generale (MMG)** e **Pediatri di Libera Scelta (PLS)** in tutta la **Toscana** (AUSL Toscana Centro, Nord-Ovest e Sud-Est) su mappa interattiva e ordinarli per distanza dal proprio indirizzo.

## Funzionalità
- **Copertura regionale completa:** ~2.500 medici e tutti i relativi ambulatori da **ESTAR ADIBA**.
- **Ricerca indirizzo + GPS:** Autocompletamento indirizzi OpenStreetMap (Photon + fallback Nominatim, senza chiavi API) e pulsante GPS "Vicino a me".
- **Filtro "Entro N km":** Preset rapidi (`1 / 2 / 5 / 10 / 20 km`) + input numerico personalizzato, con cerchio di raggio visibile sulla mappa e ordinamento dal più vicino.
- **Filtri completi:** Solo medici con posti disponibili (`scelte_disponibili > 0`), MMG / Pediatri, USL, Comune, ricerca testuale (nome, ambito, AFT, via), giorno della settimana, fascia oraria (mattina / pomeriggio) e solo accesso libero (senza appuntamento).
- **Mappa con clustering e studi condivisi:** I pin raggruppano più medici presenti allo stesso indirizzo e mostrano orari settimanali, contatti cliccabili, link diretto a **Google Maps** e al portale regionale **Cambio Medico**.
- **Layout responsive:** Mappa full-screen con bottom sheet trascinabile su mobile; vista split lista + mappa su web/desktop.

## Pipeline dati a costo \$0 (Option A)

I dati ESTAR vengono scaricati e geocodificati in modo incrementale tramite `scripts/sync_toscana_medici.py` (Python stdlib, zero dipendenze esterne):

```bash
# Aggiorna il dataset completo e geocodifica solo gli indirizzi nuovi
python3 scripts/sync_toscana_medici.py
```

- La cache `data/geocode_cache.json` salva ogni indirizzo già geocodificato (riprendibile in qualsiasi momento, anche a blocchi con `--max-new 300`).
- Gli indirizzi scritti male o non trovati su OpenStreetMap finiscono automaticamente in `data/needs_review.json` (con link diretto a Google Search + nome del medico). Puoi risolverli **una sola volta** inserendoli in `data/address_overrides.json` oppure lanciando lo script AI con Google Search grounding:
  ```bash
  GEMINI_API_KEY=... python3 scripts/resolve_messy_addresses.py --limit 30
  python3 scripts/sync_toscana_medici.py --max-new 0
  ```
  Una volta salvati in `data/address_overrides.json`, non vengono mai più cercati finché ESTAR non modifica la stringa dell'indirizzo.
- Il workflow `.github/workflows/update-data.yml` esegue automaticamente la sincronizzazione ogni giorno su GitHub Actions (e risolve eventuali nuovi indirizzi ambigui se imposti il secret `GEMINI_API_KEY`), aggiorna `assets/data/toscana_medici.json` e pubblica la build Flutter Web su **GitHub Pages** a costo zero.
- Se il server ESTAR è temporaneamente irraggiungibile, l'app continua a funzionare istantaneamente con l'ultimo snapshot salvato.

## Sviluppo locale

```bash
flutter pub get
flutter test
flutter run -d chrome   # oppure su Android / iOS / Linux
```

Per puntare a un JSON aggiornato ospitato altrove su build mobile:

```bash
flutter run --dart-define=DATA_URL=https://<tuo-utente>.github.io/<repo>/toscana_medici.json
```

*(Il vecchio prototipo originale è conservato nel branch Git `legacy-prototype`.)*
