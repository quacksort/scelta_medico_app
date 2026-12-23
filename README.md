# Scelta Medico Toscana

**Live Web App:** https://quacksort.github.io/scelta_medico_app/

App Flutter (Web + Mobile, **Italiano / English**) per cercare **Medici di Medicina Generale (MMG)** e **Pediatri di Libera Scelta (PLS)** in tutta la **Toscana** (AUSL Toscana Centro, Nord-Ovest e Sud-Est) su mappa interattiva e ordinarli per distanza dal proprio indirizzo.

> **Nota:** Progetto civico indipendente e open-source (licenza MIT), non affiliato a Regione Toscana o ESTAR. Per confermare ufficialmente il cambio medico utilizza il [Portale Cambio Medico della Regione Toscana](https://cambiomedico.sanita.toscana.it/portale/scrivania) con SPID/CIE/CNS.

## Funzionalità
- **Copertura regionale al 100%:** 2.538 medici e 4.104 ambulatori da **ESTAR ADIBA**, tutti geocodificati a livello di indirizzo/strada/frazione.
- **Ricerca indirizzo + GPS + long-press sulla mappa:** Autocompletamento indirizzi OpenStreetMap (Photon + fallback Nominatim, senza chiavi API), pulsante GPS e possibilità di tenere premuto sulla mappa per impostare manualmente la posizione di riferimento.
- **Filtro "Entro N km":** Preset rapidi (`1 / 2 / 5 / 10 / 20 km`) + input numerico personalizzato, con cerchio di raggio visibile sulla mappa e ordinamento dal più vicino.
- **Filtri completi:** MMG / Pediatri, Solo disponibili (`scelte_disponibili > 0`), selezione multipla di singoli medici, AUSL (con confini territoriali sulla mappa), Comune, ricerca testuale (nome, ambito, AFT, via), giorno della settimana, fascia oraria e solo accesso libero.
- **Mappa accessibile con clustering e studi condivisi:** Pin con colori e forme distinguibili, orari settimanali, telefoni italiani normalizzati e cliccabili, link diretto a **Google Maps** e segnalazione errori per singolo ambulatorio.
- **Bilingue (IT / EN) e responsive:** Cambio lingua istantaneo; mappa full-screen con bottom sheet trascinabile su mobile e vista split su desktop.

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
flutter run --dart-define=DATA_URL=https://quacksort.github.io/scelta_medico_app/toscana_medici.json
```

## Licenze, fonti dati e contatti
- **Codice sorgente:** rilasciato con [Licenza MIT](LICENSE).
- **Dati medici e ambulatori:** fonte pubblica ESTAR ADIBA (Regione Toscana), aggiornata automaticamente ogni giorno.
- **Mappa e geocodifica:** © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors (licenza **ODbL 1.0**).
- **Confini territoriali AUSL Toscana:** derivati dai confini comunali ufficiali **ISTAT** (tramite `openpolis/geojson-italy`), licenza **CC BY 4.0**.
- **Contatti e segnalazioni:** [quacksort@gmail.com](mailto:quacksort@gmail.com) o [GitHub Issues](https://github.com/quacksort/scelta_medico_app/issues).
