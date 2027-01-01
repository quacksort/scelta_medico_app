import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scelta_medico_app/main.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/services/dataset_repository.dart';
import 'package:scelta_medico_app/services/geocoding_service.dart';
import 'package:scelta_medico_app/services/location_service.dart';

class _FakeDatasetRepository extends DatasetRepository {
  _FakeDatasetRepository() : super(statusUrl: '');

  @override
  Future<DateTime?> fetchLastCheckedAt() async => null;

  @override
  Future<({ToscanaDataset dataset, bool fromRemote})> loadDataset() async {
    return (
      fromRemote: false,
      dataset: ToscanaDataset(
        generatedAt: DateTime.utc(2026, 12, 23, 10, 0),
        comuni: const ['Firenze', 'Prato'],
        totalAmbulatori: 3,
        medici: const [
          Medico(
            id: '1',
            codiceRegionale: '001',
            nome: 'Giulia',
            cognome: 'Neri',
            tipologia: DoctorType.mmg,
            usl: UslArea.centro,
            ambito: 'Firenze',
            scelteDisponibili: 80,
            ambulatori: [
              Ambulatorio(
                comune: 'Firenze',
                ubicazione: 'Via Roma 12',
                principale: true,
                orarioRaw: 'Lun : 09:00 - 12:00;',
                telefono: '055-1234567',
                fasce: [
                  FasciaOraria(
                    giorno: Weekday.lun,
                    start: '09:00',
                    end: '12:00',
                    appuntamento: false,
                  ),
                ],
                lat: 43.773,
                lon: 11.256,
                geoPrecision: GeoPrecision.exact,
              ),
            ],
          ),
          Medico(
            id: '2',
            codiceRegionale: '002',
            nome: 'Marco',
            cognome: 'Verdi',
            tipologia: DoctorType.mmg,
            usl: UslArea.centro,
            ambito: 'Firenze',
            scelteDisponibili: 35,
            ambulatori: [
              // Co-located with Dott. Giulia Neri
              Ambulatorio(
                comune: 'Firenze',
                ubicazione: 'Via Roma 12',
                principale: true,
                orarioRaw: 'Mar : 15:00 - 18:00(A);',
                fasce: [
                  FasciaOraria(
                    giorno: Weekday.mar,
                    start: '15:00',
                    end: '18:00',
                    appuntamento: true,
                  ),
                ],
                lat: 43.773,
                lon: 11.256,
                geoPrecision: GeoPrecision.exact,
              ),
            ],
          ),
          Medico(
            id: '3',
            codiceRegionale: '003',
            nome: 'Paolo',
            cognome: 'Conti',
            tipologia: DoctorType.pls,
            usl: UslArea.centro,
            ambito: 'Prato',
            scelteDisponibili: 0,
            ambulatori: [
              Ambulatorio(
                comune: 'Prato',
                ubicazione: 'Viale Montegrappa 5',
                principale: true,
                orarioRaw: 'Mar : 15:00 - 18:00(A);',
                fasce: [
                  FasciaOraria(
                    giorno: Weekday.mar,
                    start: '15:00',
                    end: '18:00',
                    appuntamento: true,
                  ),
                ],
                lat: 43.877,
                lon: 11.102,
                geoPrecision: GeoPrecision.exact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

GeocodingService _fakeGeocoding() {
  return GeocodingService(
    httpClient: MockClient((req) async {
      if (req.url.host.contains('photon')) {
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'coordinates': [11.2558, 43.7731],
                },
                'properties': {
                  'street': 'Via Roma',
                  'housenumber': '1',
                  'city': 'Firenze',
                  'postcode': '50123',
                },
              },
            ],
          }),
          200,
        );
      }
      return http.Response('[]', 200);
    }),
  );
}

void main() {
  testWidgets(
      'End-to-end flow: address Enter search, custom N km radius, shared clinic sheet',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      SceltaMedicoApp(
        repository: _FakeDatasetRepository(),
        geocodingService: _fakeGeocoding(),
        locationService: LocationService(),
      ),
    );
    await tester.pumpAndSettle();

    // Default filters: MMG=true, PLS=false, onlyAvailable=false (shows all MMG including 0-slot)
    expect(find.text('Dott. Giulia Neri'), findsOneWidget);
    expect(find.text('Dott. Marco Verdi'), findsOneWidget);
    expect(find.text('Dott. Paolo Conti'), findsNothing); // PLS is unchecked initially

    // Enable Pediatri -> full Prato pediatrician appears right away because onlyAvailable=false by default
    await tester.tap(find.text('Pediatri'));
    await tester.pumpAndSettle();
    expect(find.text('Dott. Paolo Conti'), findsOneWidget);

    // Turning ON "Solo disponibili" hides the 0-slot pediatrician, turning it OFF shows them again
    await tester.tap(find.text('Solo disponibili'));
    await tester.pumpAndSettle();
    expect(find.text('Dott. Paolo Conti'), findsNothing);
    await tester.tap(find.text('Solo disponibili'));
    await tester.pumpAndSettle();
    expect(find.text('Dott. Paolo Conti'), findsOneWidget);

    // Type an address and press Enter immediately -> auto-selects Firenze & filters out Prato (~17 km)
    await tester.enterText(find.byType(TextField).first, 'via roma 1 firenze');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Dott. Paolo Conti'), findsNothing);
    expect(find.text('Per distanza'), findsOneWidget);

    // Open "Entro 5 km" modal and enter a custom numeric radius (2.5 km)
    await tester.ensureVisible(find.text('Entro 5 km'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entro 5 km'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '2.5');
    await tester.tap(find.text('Applica'));
    await tester.pumpAndSettle();
    expect(find.text('Entro 2.5 km'), findsOneWidget);

    // Tap Dott. Giulia Neri card -> opens shared clinic detail sheet with BOTH doctors
    await tester.tap(find.text('Dott. Giulia Neri'));
    await tester.pumpAndSettle();
    expect(find.text('2 medici in questo ambulatorio'), findsOneWidget);
    expect(find.text('Apri su Google Maps'), findsOneWidget);
    expect(find.text('Cambio Medico'), findsOneWidget);
  });

  testWidgets('Renders mobile layouts (390x844 and narrow 360x740) without overflow',
      (tester) async {
    for (final size in const [Size(390, 844), Size(360, 740)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        SceltaMedicoApp(
          repository: _FakeDatasetRepository(),
          geocodingService: _fakeGeocoding(),
          locationService: LocationService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dott. Giulia Neri'), findsOneWidget);
      expect(find.text('Entro 5 km'), findsOneWidget);
    }
    tester.view.reset();
  });

  testWidgets('Exposes accessible semantic labels for screen readers',
      (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    try {
      await tester.pumpWidget(
        SceltaMedicoApp(
          repository: _FakeDatasetRepository(),
          geocodingService: _fakeGeocoding(),
          locationService: LocationService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(RegExp('Cerca il tuo indirizzo in Toscana')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Medici di Medicina Generale')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Legenda mappa')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Apri su Google Maps')),
        findsWidgets,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('Switches UI between Italian and English and displays contact email',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      SceltaMedicoApp(
        repository: _FakeDatasetRepository(),
        geocodingService: _fakeGeocoding(),
        locationService: LocationService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Scelta Medico Toscana'), findsOneWidget);
    expect(find.text('Solo disponibili'), findsOneWidget);

    // Toggle to English
    await tester.tap(find.text('IT'));
    await tester.pumpAndSettle();

    expect(find.text('Tuscany Doctor Finder'), findsOneWidget);
    expect(find.text('Available only'), findsOneWidget);
    expect(find.text('Pediatricians'), findsOneWidget);
    expect(find.text('Report bug'), findsOneWidget);

    // Open info dialog and verify email + English copy
    await tester.tap(find.byIcon(Icons.info_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('quacksort@gmail.com'), findsOneWidget);
    expect(find.text('Contact & bug reports'), findsOneWidget);
  });

  testWidgets(
      'Shows data update timestamp and opens How to switch doctor guide with all 4 cases',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      SceltaMedicoApp(
        repository: _FakeDatasetRepository(),
        geocodingService: _fakeGeocoding(),
        locationService: LocationService(),
      ),
    );
    await tester.pumpAndSettle();

    // Summary strip displays data freshness timestamp
    expect(find.textContaining('Dati aggiornati al'), findsOneWidget);

    // Tap Dott. Giulia Neri card -> opens detail sheet with timestamp immediately visible (no scroll!) & guide CTA
    await tester.tap(find.text('Dott. Giulia Neri'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dati aggiornati al'), findsNWidgets(2));
    expect(find.textContaining('indicativa'), findsOneWidget);
    expect(find.textContaining('Come fare il cambio medico?'), findsOneWidget);

    await tester.tap(find.textContaining('Come fare il cambio medico?'));
    await tester.pumpAndSettle();

    expect(find.text('Come fare il cambio medico in Toscana'), findsOneWidget);
    expect(find.textContaining('Toscana Centro'), findsWidgets);
    expect(find.textContaining('1. Cambio standard'), findsOneWidget);
    expect(find.textContaining('2. Medico fuori comune'), findsOneWidget);
    expect(find.textContaining('TPX 2199'), findsOneWidget);

    // Switching AUSL chip updates the form guidance and deep link labels
    await tester.tap(find.widgetWithText(ChoiceChip, 'Toscana Sud-Est'));
    await tester.pumpAndSettle();
    expect(find.textContaining('non residenti'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('3. Hai un familiare convivente'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('3. Hai un familiare convivente'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('4. Studenti fuorisede'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('4. Studenti fuorisede'), findsOneWidget);
  });

  testWidgets('Sort dropdown lets user switch between Open slots, Name (A-Z), and Distance',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      SceltaMedicoApp(
        repository: _FakeDatasetRepository(),
        geocodingService: _fakeGeocoding(),
        locationService: LocationService(),
      ),
    );
    await tester.pumpAndSettle();

    // Default without address: Per posti liberi (Neri 80 before Verdi 35)
    expect(find.text('Per posti liberi'), findsOneWidget);

    // Open sort menu and switch to Nome (A–Z)
    await tester.tap(find.text('Per posti liberi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nome (A–Z)'));
    await tester.pumpAndSettle();
    expect(find.text('Per nome (A–Z)'), findsOneWidget);

    // Entering an address auto-switches back to Per distanza
    await tester.enterText(find.byType(TextField).first, 'via roma 1 firenze');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Per distanza'), findsOneWidget);

    // User can override to Per posti liberi while keeping the address radius
    await tester.tap(find.text('Per distanza'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Posti liberi'));
    await tester.pumpAndSettle();
    expect(find.text('Per posti liberi'), findsOneWidget);
  });
}
