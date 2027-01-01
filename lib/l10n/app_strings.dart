import 'package:flutter/material.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';

enum AppLanguage {
  it('it', 'IT', 'Italiano'),
  en('en', 'EN', 'English');

  const AppLanguage(this.code, this.shortCode, this.nativeName);
  final String code;
  final String shortCode;
  final String nativeName;

  Locale get locale => Locale(code);
}

class LocaleScope extends InheritedNotifier<ValueNotifier<AppLanguage>> {
  const LocaleScope({
    super.key,
    required ValueNotifier<AppLanguage> super.notifier,
    required super.child,
  });

  static ValueNotifier<AppLanguage>? maybeNotifierOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<LocaleScope>()
        ?.notifier;
  }

  static AppLanguage languageOf(BuildContext context) {
    return maybeNotifierOf(context)?.value ?? AppLanguage.it;
  }

  static void setLanguage(BuildContext context, AppLanguage lang) {
    final notifier = context
        .getInheritedWidgetOfExactType<LocaleScope>()
        ?.notifier;
    if (notifier != null) {
      notifier.value = lang;
    }
  }

  static void toggleLanguage(BuildContext context) {
    final current = languageOf(context);
    setLanguage(
      context,
      current == AppLanguage.it ? AppLanguage.en : AppLanguage.it,
    );
  }
}

/// Complete Italian / English strings for Scelta Medico Toscana.
class AppStrings {
  const AppStrings(this.lang);

  final AppLanguage lang;

  bool get isEn => lang == AppLanguage.en;

  static AppStrings of(BuildContext context) =>
      AppStrings(LocaleScope.languageOf(context));

  String _t(String it, String en) => isEn ? en : it;

  // App chrome
  String get appTitle => _t('Scelta Medico Toscana', 'Tuscany Doctor Finder');
  String get cambioMedicoPortal =>
      _t('Portale Cambio Medico', 'Change Doctor Portal');
  String get cambioMedicoShort => _t('Cambio Medico', 'Change Doctor');
  String get reportBug => _t('Segnala bug', 'Report bug');
  String get infoTooltip =>
      _t('Informazioni e fonte dati', 'Info & data source');
  String get infoShortTooltip => _t('Informazioni', 'Info');
  String get languageTooltip =>
      _t('Cambia lingua (IT / EN)', 'Switch language (IT / EN)');
  String get loadingLabel =>
      _t('Caricamento medici della Toscana...', 'Loading Tuscany doctors...');
  String get retry => _t('Riprova', 'Retry');
  String get close => _t('Chiudi', 'Close');
  String get apply => _t('Applica', 'Apply');
  String get reset => _t('Ripristina', 'Reset');
  String get resetFilters => _t('Ripristina filtri', 'Reset filters');
  String get mapPinUpdated => _t(
        'Posizione di riferimento aggiornata sulla mappa',
        'Reference location updated on the map',
      );

  // Info & contact dialog
  String get infoDescription => _t(
        'Mappa interattiva per trovare il medico di famiglia (MMG) o pediatra (PLS) più vicino in tutta la Toscana.',
        'Interactive map to find the nearest general practitioner (GP) or pediatrician across Tuscany.',
      );
  String infoMeta({
    required String updatedDate,
    String? lastDataChangeDate,
    required int doctorsCount,
    required int clinicsCount,
  }) {
    final hasSeparateChange =
        lastDataChangeDate != null && lastDataChangeDate != updatedDate;
    if (isEn) {
      return 'Data source: ESTAR ADIBA (Regione Toscana)\n'
          '${hasSeparateChange ? 'Last ESTAR check: $updatedDate\nLast data change: $lastDataChangeDate' : 'Last updated: $updatedDate'}\n'
          'Doctors in catalog: $doctorsCount\n'
          'Clinics: $clinicsCount';
    }
    return 'Fonte dati: ESTAR ADIBA (Regione Toscana)\n'
        '${hasSeparateChange ? 'Ultimo controllo ESTAR: $updatedDate\nUltima variazione dati: $lastDataChangeDate' : 'Ultimo aggiornamento: $updatedDate'}\n'
        'Medici nel catalogo: $doctorsCount\n'
        'Ambulatori: $clinicsCount';
  }
  String get longPressTip => _t(
        'Suggerimento: puoi tenere premuto un punto sulla mappa per impostare manualmente la tua posizione di riferimento.',
        'Tip: long-press anywhere on the map to manually drop or adjust your reference home pin.',
      );
  String get officialPortalNote => _t(
        'Progetto civico indipendente e open-source (licenza MIT), non affiliato a Regione Toscana o ESTAR. Per confermare ufficialmente il cambio medico usa il portale regionale con SPID/CIE/CNS.',
        'Independent open-source civic project (MIT license), not affiliated with Regione Toscana or ESTAR. To officially switch doctors, use the Regione Toscana portal with SPID/CIE/CNS.',
      );
  String get licensesAttribution => _t(
        'Mappa e geocodifica: © OpenStreetMap contributors (ODbL). Confini AUSL: ISTAT (via openpolis/geojson-italy), licenza CC BY 4.0.',
        'Map & geocoding: © OpenStreetMap contributors (ODbL). AUSL borders: ISTAT (via openpolis/geojson-italy), CC BY 4.0.',
      );
  String get contactsAndReportsTitle =>
      _t('Contatti e segnalazioni', 'Contact & bug reports');
  String get contactsAndReportsDesc => _t(
        'Hai trovato un indirizzo sbagliato, un numero errato o un bug del sito? Scrivici o apri una segnalazione su GitHub (anche dalla scheda di un ambulatorio).',
        'Spotted a wrong address, phone number, or website bug? Email us or open an issue on GitHub (or directly from any clinic card).',
      );
  String get reportBugOrError =>
      _t('Segnala bug o errore', 'Report bug or error');
  String get emailContact => _t('Scrivi email', 'Email us');
  String get githubProject => _t('Progetto su GitHub', 'GitHub project');
  String get openCambioMedico =>
      _t('Apri Cambio Medico', 'Open Change Doctor Portal');
  String get howToSwitchButton =>
      _t('Come cambiare medico', 'How to switch');
  String get howToSwitchDetailLink => _t(
        'Come fare il cambio medico? (anche fuori comune, familiari o fuorisede)',
        'How to switch doctors? (out-of-area, family or temporary residence)',
      );
  String get howToSwitchTitle =>
      _t('Come fare il cambio medico in Toscana', 'How to switch doctors in Tuscany');
  String get howToSwitchSubtitle => _t(
        'Seleziona la tua Azienda USL per vedere i passaggi e aprire direttamente le pagine ufficiali con i moduli aggiornati.',
        'Select your Health Authority (AUSL) to see step-by-step instructions and direct links to the official forms.',
      );
  String clinicBelongsToUsl(String uslLabel) => isEn
      ? 'This clinic belongs to AUSL $uslLabel (pre-selected below).'
      : 'Questo ambulatorio appartiene all\'AUSL $uslLabel (già selezionata sotto).';
  String get guideSelectUslLabel =>
      _t('Azienda USL di riferimento:', 'Select your AUSL:');
  String get guideStandardTitle =>
      _t('1. Cambio standard (stesso comune / ambito)', '1. Standard switch (same municipality / district)');
  List<String> get guideStandardSteps => isEn
      ? const [
          'Check that the doctor is in your residence district and has open slots, and note their name / regional code.',
          'Sign in with SPID, CIE, or Tessera Sanitaria (CNS) on the Regione Toscana Change Doctor Portal or the Toscana Salute app: the switch takes effect immediately.',
          'Prefer in person? You can also switch at participating pharmacies, PuntoSì kiosks, or your AUSL Anagrafe Sanitaria desk (standard switches only).',
        ]
      : const [
          'Verifica che il medico sia nel tuo ambito di residenza e abbia posti disponibili, e annota nome e codice regionale.',
          'Accedi con SPID, CIE o Tessera Sanitaria (CNS) sul Portale Cambio Medico o sull\'App Toscana Salute: il cambio è immediato.',
          'Preferisci di persona? Puoi farlo anche nelle farmacie convenzionate, ai Totem PuntoSì o agli sportelli Anagrafe Sanitaria (solo cambio standard).',
        ];
  String get guideOutOfAreaTitle =>
      _t('2. Medico fuori comune / fuori ambito (scelta in deroga)', '2. Doctor outside your town / district (deroga)');
  String get guideOutOfAreaWarning => _t(
        'Non si può fare sul portale online standard né in farmacia.',
        'Cannot be done on the standard online portal or at a pharmacy.',
      );
  List<String> guideOutOfAreaSteps(UslArea usl) {
    final formHintIt = switch (usl) {
      UslArea.centro => 'scarica il modulo di deroga territoriale aggiornato (es. modello TPX 2199) dalla pagina ufficiale AUSL Toscana Centro qui sotto.',
      UslArea.nordOvest => 'scarica il modulo "Scelta medico in deroga" aggiornato dalla pagina ufficiale AUSL Toscana Nord-Ovest qui sotto.',
      UslArea.sudEst => 'scarica il modulo corretto (attenzione: AUSL Sud-Est distingue tra "residenti" e "non residenti") dalla pagina ufficiale qui sotto.',
    };
    final formHintEn = switch (usl) {
      UslArea.centro => 'download the latest deroga form (e.g. form TPX 2199) from the official AUSL Toscana Centro page below.',
      UslArea.nordOvest => 'download the latest "Scelta medico in deroga" form from the official AUSL Toscana Nord-Ovest page below.',
      UslArea.sudEst => 'download the right form (note: AUSL Sud-Est separates "residents" vs "non-residents") from the official page below.',
    };
    return isEn
        ? [
            'Download the official form: $formHintEn',
            'Get the doctor\'s acceptance: ask the chosen doctor to sign and stamp the form before submitting it (confirming they can accept you).',
            'Submit to Anagrafe Sanitaria: send the signed form + valid ID + Tessera Sanitaria via your district email/PEC or in person at the AUSL desk. The AUSL reviews and confirms the request.',
          ]
        : [
            'Scarica il modulo ufficiale: $formHintIt',
            'Chiedi la firma al medico: fai apporre firma e timbro di accettazione al medico scelto sul modulo corretto prima di presentarlo.',
            'Invia all\'Anagrafe Sanitaria: trasmetti modulo firmato + documento d\'identità + tessera sanitaria via email/PEC o allo sportello della tua Zona-Distretto. La richiesta è soggetta a valutazione AUSL.',
          ];
  }
  String guideDerogaLinkLabel(String uslLabel) => isEn
      ? 'Official "Scelta in deroga" page & form ($uslLabel)'
      : 'Pagina e modulo "Scelta in deroga" ($uslLabel)';
  String get guideFamilyTitle =>
      _t('3. Hai un familiare convivente con quel medico (ricongiungimento)', '3. Living with a relative who has that doctor (family reunification)');
  String get guideFamilyWarning => _t(
        'Valido per coniuge, convivente e figli nello stesso stato di famiglia anche se il medico risulta "Completo" (non disponibile online/farmacia).',
        'Available for spouse, partner, and children in the same household even if the doctor shows as "Full" (not available online or at pharmacies).',
      );
  List<String> get guideFamilySteps => isEn
      ? const [
          'Check your AUSL\'s official "Scelta e revoca / Deroga" page below for the right form and indicate the household relative already registered with that doctor.',
          'Ask the doctor for their signed acceptance on the form (when required by your AUSL, especially if the doctor is at full capacity or outside your district).',
          'Send the form + valid ID + Tessera Sanitaria (+ household self-certification if requested) via email/PEC or at your district Anagrafe Sanitaria desk.',
        ]
      : const [
          'Apri la pagina ufficiale della tua AUSL qui sotto per verificare il modulo corretto e indica i dati del familiare convivente già assistito da quel medico.',
          'Chiedi al medico firma e timbro di accettazione sul modulo (richiesti in particolare per massimale raggiunto o fuori ambito).',
          'Invia modulo + documento d\'identità + tessera sanitaria (+ eventuale autocertificazione stato di famiglia) via email/PEC o allo sportello Anagrafe Sanitaria.',
        ];
  String guideAnagrafeLinkLabel(String uslLabel) => isEn
      ? 'Anagrafe Sanitaria emails & desks ($uslLabel)'
      : 'Email, moduli e sportelli Anagrafe Sanitaria ($uslLabel)';
  String get guideTemporaryTitle =>
      _t('4. Studenti fuorisede, lavoratori o motivi di salute (domicilio sanitario)', '4. Students, workers, or medical stay (temporary health domicile)');
  String get guideTemporaryWarning => _t(
        'Durata da 3 mesi a 1 anno (rinnovabile); sospende temporaneamente il medico del comune di residenza.',
        'Valid for 3 months to 1 year (renewable); temporarily suspends your doctor in your home municipality.',
      );
  List<String> get guideTemporarySteps => isEn
      ? const [
          'Prepare proof of your stay: university enrollment (study), work contract / transfer letter (work), or ASL specialist medical certificate (health), plus ID and Tessera Sanitaria.',
          'Download the temporary health domicile ("domicilio sanitario") form from the official AUSL page below.',
          'Submit everything via email/PEC or in person to the Anagrafe Sanitaria desk of the AUSL where you temporarily live.',
        ]
      : const [
          'Prepara i documenti giustificativi: iscrizione universitaria (studio), contratto/lettera di lavoro (lavoro) o certificazione specialistica ASL (salute), oltre a documento d\'identità e tessera sanitaria.',
          'Scarica il modulo di domicilio sanitario dalla pagina ufficiale della tua AUSL qui sotto.',
          'Invia tutto via email/PEC o consegna allo sportello Anagrafe Sanitaria della AUSL del comune in cui vivi temporaneamente.',
        ];
  String guideDomicilioLinkLabel(String uslLabel) => isEn
      ? 'Official "Domicilio sanitario" guide & form ($uslLabel)'
      : 'Guida e moduli "Domicilio sanitario" ($uslLabel)';
  String get guideFormsHeadsUp => _t(
        'Attenzione ai moduli: ciascuna AUSL usa moduli propri (e spesso li aggiorna o distingue tra residenti, non residenti e ricongiungimento). Scarica sempre il modulo direttamente dal link ufficiale della tua AUSL qui sopra prima di farlo firmare al medico.',
        'Watch out for outdated forms: each AUSL uses its own forms (and updates or splits them between residents, non-residents, and family reunification). Always download the latest form directly from your AUSL\'s official link above before asking the doctor to sign it.',
      );
  String get guideWhereToGoTitle =>
      _t('Tutte le pagine ufficiali "Scelta e cambio medico"', 'All official "Choose / switch doctor" pages');
  String get guideWhereToGoBody => _t(
        'Link diretti alle sezioni ufficiali di ciascuna Azienda USL della Toscana:',
        'Direct links to the official doctor-switch sections of all 3 Tuscan Health Authorities:',
      );
  String get dataInfoTooltip =>
      _t('Dettagli aggiornamento dati', 'Data freshness & source info');

  // Address search bar
  String get searchAddressSemantic =>
      _t('Cerca il tuo indirizzo in Toscana', 'Search your address in Tuscany');
  String get searchAddressHint => _t(
        'Inserisci il tuo indirizzo (es. Via Cavour, Firenze)',
        'Enter your address (e.g. Via Cavour, Firenze)',
      );
  String get clearAddressTooltip => _t('Rimuovi indirizzo', 'Clear address');
  String get useGpsTooltip =>
      _t('Usa la mia posizione GPS', 'Use my GPS location');
  String suggestionsFoundSemantic(int count) => isEn
      ? '$count address suggestions found'
      : '$count indirizzi suggeriti trovati';
  String get noAddressFound => _t(
        'Nessun indirizzo trovato. Prova aggiungendo il comune o senza numero civico.',
        'No address found. Try adding the town name or omitting the house number.',
      );

  // Filter bar
  String get filtersSemantic =>
      _t('Filtri di ricerca medici', 'Doctor search filters');
  String get mmgShort => _t('MMG', 'GP (MMG)');
  String get mmgTooltip => _t(
        'Medici di Medicina Generale (medici di famiglia)',
        'General Practitioners (family doctors)',
      );
  String get pediatriShort => _t('Pediatri', 'Pediatricians');
  String get pediatriTooltip =>
      _t('Pediatri di Libera Scelta', 'Pediatricians (PLS)');
  String get onlyAvailable => _t('Solo disponibili', 'Available only');
  String get onlyAvailableSemantic => _t(
        'Mostra solo medici con posti disponibili',
        'Show only doctors with available patient slots',
      );
  String get onlyAvailableTooltip => _t(
        'Mostra solo medici con posti liberi',
        'Show only doctors accepting new patients',
      );
  String radiusChipLabel(String? kmStr) => kmStr != null
      ? (isEn ? 'Within $kmStr km' : 'Entro $kmStr km')
      : (isEn ? 'Radius: all' : 'Raggio: tutti');
  String get radiusTooltip => _t(
        'Imposta la distanza massima in chilometri',
        'Set maximum distance in kilometers',
      );
  String doctorsChipLabel(int count) => count > 0
      ? (isEn ? 'Doctors ($count)' : 'Medici ($count)')
      : (isEn ? 'Doctors' : 'Medici');
  String get doctorsTooltip => _t(
        'Seleziona uno o più medici specifici da confrontare',
        'Select one or more specific doctors to compare',
      );
  String filtersChipLabel(int count) => count > 0
      ? (isEn ? 'Filters ($count)' : 'Filtri ($count)')
      : (isEn ? 'Filters' : 'Filtri');
  String get filtersTooltip => _t(
        'Apri filtri avanzati: USL, comune, nome medico e orari',
        'Open advanced filters: USL, town, doctor name & hours',
      );
  String uslChipLabel(UslArea? usl) => switch (usl) {
        null => 'USL',
        UslArea.centro => _t('USL Centro', 'USL Center'),
        UslArea.nordOvest => _t('USL Nord-Ovest', 'USL North-West'),
        UslArea.sudEst => _t('USL Sud-Est', 'USL South-East'),
      };
  String get uslPickerTooltip => _t(
        'Filtra per Azienda USL della Toscana',
        'Filter by Tuscany Health Authority (AUSL)',
      );
  String get uslModalTitle => _t(
        'Filtra per Azienda USL',
        'Filter by Health Authority (AUSL)',
      );
  String uslProvincesDesc(UslArea usl) => switch (usl) {
        UslArea.centro => _t(
            'Firenze, Prato, Pistoia, Empolese-Valdelsa',
            'Florence, Prato, Pistoia, Empoli area',
          ),
        UslArea.nordOvest => _t(
            'Massa-Carrara, Lucca, Pisa, Livorno, Elba',
            'Massa-Carrara, Lucca, Pisa, Livorno, Elba',
          ),
        UslArea.sudEst => _t(
            'Arezzo, Siena, Grosseto',
            'Arezzo, Siena, Grosseto',
          ),
      };

  // Doctor picker modal
  String doctorPickerTitle(int selectedCount) => selectedCount == 0
      ? _t('Filtra per medico', 'Filter by doctor')
      : (isEn
          ? 'Selected doctors ($selectedCount)'
          : 'Medici selezionati ($selectedCount)');
  String get clearSelection => _t('Deseleziona tutti', 'Clear all');
  String get searchDoctorHint => _t(
        'Cerca cognome, nome o comune...',
        'Search surname, name, or town...',
      );
  String onlySelectedCount(int count) => isEn
      ? 'Selected only ($count)'
      : 'Solo selezionati ($count)';
  String get noDoctorFound => _t('Nessun medico trovato.', 'No doctors found.');
  String showDoctorsAction(int count) {
    if (count == 0) return _t('Mostra tutti i medici', 'Show all doctors');
    if (isEn) return 'Show $count ${count == 1 ? "doctor" : "doctors"}';
    return 'Mostra $count ${count == 1 ? "medico" : "medici"}';
  }

  // Radius modal
  String get radiusModalTitle => _t(
        'Mostra ambulatori entro N km',
        'Show clinics within N km',
      );
  String radiusModalSubtitle(bool hasLocation) => hasLocation
      ? _t(
          'Filtra gli ambulatori in linea d\'aria rispetto al tuo indirizzo.',
          'Filter clinics by straight-line distance from your address.',
        )
      : _t(
          'Imposta un raggio ora: verrà applicato appena inserisci il tuo indirizzo o attivi il GPS.',
          'Set a radius now: it will apply as soon as you enter your address or tap GPS.',
        );
  String get noLimit => _t('Nessun limite', 'No limit');
  String get customDistanceLabel =>
      _t('Distanza personalizzata (km)', 'Custom distance (km)');
  String get customDistanceHint => _t('es. 3.5', 'e.g. 3.5');

  // Advanced filters modal
  String get advancedFiltersTitle => _t('Filtri avanzati', 'Advanced filters');
  String get searchTextLabel => _t(
        'Cerca medico, ambito, AFT o via',
        'Search doctor, district, AFT, or street',
      );
  String get uslLabel => _t('Azienda USL', 'Health Authority (AUSL)');
  String get allTuscany => _t('Tutta la Toscana', 'All of Tuscany');
  String get comuneLabel => _t('Comune', 'Municipality');
  String get allComuni => _t('Tutti i comuni', 'All municipalities');
  String get hoursLabel => _t('Orari di ricevimento', 'Opening hours');
  String get allDays => _t('Tutti i giorni', 'Any day');
  String get walkInOnly => _t(
        'Solo accesso libero (senza appuntamento)',
        'Walk-in only (no appointment required)',
      );
  String get applyFilters => _t('Applica filtri', 'Apply filters');

  // Results summary & empty state
  String resultsCount(int doctors, int offices) => isEn
      ? '$doctors ${doctors == 1 ? "doctor" : "doctors"} · $offices ${offices == 1 ? "clinic" : "clinics"}'
      : '$doctors ${doctors == 1 ? "medico" : "medici"} · $offices ${offices == 1 ? "ambulatorio" : "ambulatori"}';
  String sortLabel(bool hasLoc) =>
      sortLabelFor(hasLoc ? SortOrder.distance : SortOrder.availability);
  String sortLabelFor(SortOrder order) => switch (order) {
        SortOrder.distance => _t('Per distanza', 'By distance'),
        SortOrder.availability => _t('Per posti liberi', 'By open slots'),
        SortOrder.name => _t('Per nome (A–Z)', 'By name (A–Z)'),
      };
  String sortOptionTitle(SortOrder order) => switch (order) {
        SortOrder.distance => _t('Distanza (più vicini)', 'Distance (nearest)'),
        SortOrder.availability => _t('Posti liberi', 'Open slots'),
        SortOrder.name => _t('Nome (A–Z)', 'Name (A–Z)'),
      };
  String get sortDistanceNeedsAddress =>
      _t('Inserisci prima un indirizzo', 'Enter an address first');
  String get sortMenuTooltip => _t('Ordina elenco', 'Sort list');
  String dataUpdatedAt(String formatted) => isEn
      ? 'Data updated on $formatted'
      : 'Dati aggiornati al $formatted';
  String get enterAddressTip => _t(
        'Inserisci il tuo indirizzo o premi il GPS per ordinare per distanza e filtrare entro N km.',
        'Enter your address, tap GPS, or long-press the map to sort by distance and filter within N km.',
      );
  String get noOfficesFound => _t(
        'Nessun ambulatorio trovato con i filtri attuali.',
        'No clinics match the current filters.',
      );
  String get noOfficesHint => _t(
        'Prova ad aumentare il raggio in km, disattivare "Solo disponibili" o ampliare gli orari.',
        'Try increasing the km radius, turning off "Available only", or widening opening hours.',
      );
  String doubleRadius(double nextKm) => isEn
      ? 'Double radius (${nextKm.toStringAsFixed(0)} km)'
      : 'Raddoppia il raggio (${nextKm.toStringAsFixed(0)} km)';

  // Office card & badges
  String get approxLocationWarning => _t(
        'Posizione indicativa sul centro del comune',
        'Approximate pin on town center',
      );
  String get approxLocationDetail => _t(
        'Indirizzo non trovato esattamente su OpenStreetMap: il pin è posizionato sul centro del comune.',
        'Exact address not found on OpenStreetMap: pin is placed on the town center.',
      );
  String get mapsButton => 'Maps';
  String get openInGoogleMaps =>
      _t('Apri su Google Maps', 'Open in Google Maps');
  String get callButton => _t('Chiama', 'Call');
  String get detailsButton => _t('Dettagli', 'Details');
  static const int lowSlotsThreshold = 10;

  String get noSlots => _t('Completo', 'Full');
  String get fullStatus => _t('Completo', 'Full');
  String get availableStatus => _t('Disponibile', 'Available');
  String get limitedSlotsStatus => _t('Pochi posti', 'Limited slots');
  String availabilityTier(int slots) {
    if (slots <= 0) return fullStatus;
    if (slots < lowSlotsThreshold) return limitedSlotsStatus;
    return availableStatus;
  }
  String get indicativeAvailabilityNote => _t(
        'Disponibilità indicativa da dati ESTAR aggiornati più volte al giorno: conferma sempre i posti effettivi (ed eventuali deroghe familiari) sul portale ufficiale Cambio Medico.',
        'Indicative availability from ESTAR data synced multiple times daily: always confirm live slots (and family exceptions) on the official Cambio Medico portal.',
      );
  String slotsCount(int slots) {
    if (slots <= 0) return noSlots;
    if (isEn) return '$slots ${slots == 1 ? "slot" : "slots"}';
    return '$slots ${slots == 1 ? "posto" : "posti"}';
  }
  String openSlotsCount(int slots) {
    if (slots <= 0) return fullStatus;
    if (isEn) return '$slots open ${slots == 1 ? "slot" : "slots"}';
    return '$slots ${slots == 1 ? "posto libero" : "posti liberi"}';
  }

  // Clinic detail sheet
  String doctorsInClinicHeader(int count) => count == 1
      ? _t('Medico in questo ambulatorio', 'Doctor at this clinic')
      : (isEn
          ? '$count doctors at this clinic'
          : '$count medici in questo ambulatorio');
  String get mainClinic => _t('Ambulatorio principale', 'Main clinic');
  String ambitoChip(String v) => isEn ? 'Area: $v' : 'Ambito: $v';
  String get hoursNotProvided =>
      _t('Orari non comunicati', 'Opening hours not provided');
  String get hoursNotAvailable =>
      _t('Orari non disponibili', 'Hours not available');
  String get byAppointmentTag => _t(' · App.', ' · Appt.');
  String get walkInTag => _t(' · Libero', ' · Walk-in');
  String get contactsHeader => _t('Contatti', 'Contacts');
  String get studioLabel => _t('Studio', 'Clinic');
  String get segreteriaLabel => _t('Segreteria', 'Desk');
  String get studioAndDeskLabel => _t('Studio / Segreteria', 'Clinic / Desk');
  String get contactabilityLabel => _t('Contattabilità', 'Direct line');
  String regionalCode(String code) =>
      isEn ? 'Regional code: $code' : 'Codice regionale: $code';
  String get reportDataError => _t(
        'Segnala errore indirizzo o telefono',
        'Report wrong address or phone',
      );

  // Map legend & controls
  String get mapLegendClinic => _t('Ambulatorio', 'Clinic');
  String get mapLegendCluster => _t('Gruppo', 'Cluster');
  String get mapLegendSelected => _t('Selezionato', 'Selected');
  String get mapLegendFull => _t('Completo', 'Full');
  String get mapLegendYou => _t('Tu', 'You');
  String get mapCenterTooltip =>
      _t('Centra sul tuo indirizzo', 'Center on your location');
  String get mapZoomInTooltip => _t('Zoom avanti', 'Zoom in');
  String get mapZoomOutTooltip => _t('Zoom indietro', 'Zoom out');
  String mapClinicSemantic({
    required String address,
    required String comune,
    required int count,
    required int availCount,
  }) =>
      isEn
          ? 'Clinic at $address, $comune. $count ${count == 1 ? "doctor" : "doctors"}, $availCount with open slots.'
          : 'Ambulatorio in $address, $comune. $count ${count == 1 ? "medico" : "medici"}, $availCount con posti disponibili.';

  // Model enum helpers
  String doctorTypeLabel(DoctorType t) => switch (t) {
        DoctorType.mmg =>
          _t('Medico di Medicina Generale', 'General Practitioner (GP)'),
        DoctorType.pls =>
          _t('Pediatra di Libera Scelta', 'Pediatrician (PLS)'),
      };

  String doctorTypeShort(DoctorType t) => switch (t) {
        DoctorType.mmg => _t('MMG', 'GP'),
        DoctorType.pls => _t('Pediatra', 'Pediatrician'),
      };

  String weekdayShort(Weekday d) => isEn
      ? switch (d) {
          Weekday.lun => 'Mon',
          Weekday.mar => 'Tue',
          Weekday.mer => 'Wed',
          Weekday.gio => 'Thu',
          Weekday.ven => 'Fri',
          Weekday.sab => 'Sat',
          Weekday.dom => 'Sun',
        }
      : d.shortLabel;

  String weekdayFull(Weekday d) => isEn
      ? switch (d) {
          Weekday.lun => 'Monday',
          Weekday.mar => 'Tuesday',
          Weekday.mer => 'Wednesday',
          Weekday.gio => 'Thursday',
          Weekday.ven => 'Friday',
          Weekday.sab => 'Saturday',
          Weekday.dom => 'Sunday',
        }
      : d.fullLabel;

  String timePeriodLabel(TimeSlotPeriod p) => switch (p) {
        TimeSlotPeriod.all => _t('Qualsiasi orario', 'Any time'),
        TimeSlotPeriod.morning => _t('Mattina (< 13:30)', 'Morning (< 13:30)'),
        TimeSlotPeriod.afternoon =>
          _t('Pomeriggio (≥ 13:30)', 'Afternoon (≥ 13:30)'),
      };
}
