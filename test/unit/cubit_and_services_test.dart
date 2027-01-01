import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scelta_medico_app/cubit/medici_cubit.dart';
import 'package:scelta_medico_app/cubit/medici_state.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/services/dataset_repository.dart';
import 'package:scelta_medico_app/services/geocoding_service.dart';
import 'package:scelta_medico_app/services/location_service.dart';

class _StubRepo extends DatasetRepository {
  _StubRepo({this.shouldThrow = false, this.checkedAt}) : super(statusUrl: '');
  final bool shouldThrow;
  final DateTime? checkedAt;

  @override
  Future<DateTime?> fetchLastCheckedAt() async => checkedAt;

  @override
  Future<({ToscanaDataset dataset, bool fromRemote})> loadDataset() async {
    if (shouldThrow) throw Exception('disk error');
    return (
      fromRemote: false,
      dataset: ToscanaDataset(
        generatedAt: DateTime.utc(2026, 12, 23),
        comuni: const ['Firenze', 'Pontassieve'],
        totalAmbulatori: 2,
        medici: const [
          Medico(
            id: '1',
            codiceRegionale: '001',
            nome: 'Maria',
            cognome: 'Biagini',
            tipologia: DoctorType.mmg,
            usl: UslArea.centro,
            ambito: 'Pontassieve',
            scelteDisponibili: 177,
            ambulatori: [
              Ambulatorio(
                comune: 'Pontassieve',
                ubicazione: 'Via Giorgio La Pira 1',
                principale: true,
                orarioRaw: 'Lun : 09:00 - 12:00;',
                fasce: [
                  FasciaOraria(
                    giorno: Weekday.lun,
                    start: '09:00',
                    end: '12:00',
                    appuntamento: false,
                  ),
                ],
                lat: 43.7875,
                lon: 11.3970,
                geoPrecision: GeoPrecision.street,
              ),
            ],
          ),
          Medico(
            id: '2',
            codiceRegionale: '002',
            nome: 'Paolo',
            cognome: 'Neri',
            tipologia: DoctorType.pls,
            usl: UslArea.centro,
            ambito: 'Firenze',
            scelteDisponibili: 12,
            ambulatori: [
              Ambulatorio(
                comune: 'Firenze',
                ubicazione: 'Via Roma 10',
                principale: true,
                orarioRaw: 'Mar : 15:00 - 18:00;',
                fasce: [
                  FasciaOraria(
                    giorno: Weekday.mar,
                    start: '15:00',
                    end: '18:00',
                    appuntamento: false,
                  ),
                ],
                lat: 43.7731,
                lon: 11.2560,
                geoPrecision: GeoPrecision.exact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StubLocationService extends LocationService {
  _StubLocationService({this.error});
  final Exception? error;

  @override
  Future<({double lat, double lon})> getCurrentPosition() async {
    if (error != null) throw error!;
    return (lat: 43.7883, lon: 11.3964);
  }
}

void main() {
  group('MediciCubit state transitions & regressions', () {
    test('loads data, prevents unchecking both MMG and PLS, and manages selection', () async {
      final cubit = MediciCubit(
        repository: _StubRepo(),
        geocodingService: GeocodingService(
          httpClient: MockClient((_) async => http.Response('[]', 200)),
        ),
        locationService: _StubLocationService(),
      );

      await cubit.loadData();
      expect(cubit.state.status, LoadStatus.ready);
      expect(cubit.state.filteredOffices.length, 1);

      // Regression: unchecking both MMG & PLS must fall back to includeMmg=true
      cubit.updateFilter(
        cubit.state.filter.copyWith(includeMmg: false, includePls: false),
      );
      expect(cubit.state.filter.includeMmg, isTrue);

      // Select clinic, then filter it out -> selectedClinic must clear cleanly
      final clinic = cubit.state.filteredClinics.first;
      cubit.selectClinic(clinic);
      expect(cubit.state.selectedClinic, clinic);

      cubit.updateFilter(cubit.state.filter.copyWith(comune: 'Firenze'));
      expect(cubit.state.selectedClinic, isNull);

      await cubit.close();
    });

    test('emits error state on repository failure', () async {
      final cubit = MediciCubit(
        repository: _StubRepo(shouldThrow: true),
        geocodingService: GeocodingService(
          httpClient: MockClient((_) async => http.Response('[]', 200)),
        ),
        locationService: _StubLocationService(),
      );

      await cubit.loadData();
      expect(cubit.state.status, LoadStatus.error);
      expect(cubit.state.errorMessage, isNotNull);
      await cubit.close();
    });

    test('locateWithGps handles success and permission errors cleanly', () async {
      final mockHttp = MockClient((req) async {
        if (req.url.host.contains('photon')) {
          return http.Response(
            jsonEncode({
              'features': [
                {
                  'properties': {
                    'street': 'Via Spartaco Lavagnini',
                    'city': 'Pontassieve',
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final cubitOk = MediciCubit(
        repository: _StubRepo(),
        geocodingService: GeocodingService(httpClient: mockHttp),
        locationService: _StubLocationService(),
      );
      await cubitOk.loadData();
      await cubitOk.locateWithGps();
      expect(cubitOk.state.locatingGps, isFalse);
      expect(cubitOk.state.userLocation?.isGps, isTrue);
      expect(cubitOk.state.userLocation?.label, 'Via Spartaco Lavagnini, Pontassieve');
      expect(cubitOk.state.filteredOffices.first.distanceKm, lessThan(0.5));
      await cubitOk.close();

      final cubitDenied = MediciCubit(
        repository: _StubRepo(),
        geocodingService: GeocodingService(httpClient: mockHttp),
        locationService: _StubLocationService(
          error: const LocationException('Permesso negato'),
        ),
      );
      await cubitDenied.loadData();
      await cubitDenied.locateWithGps();
      expect(cubitDenied.state.locatingGps, isFalse);
      expect(cubitDenied.state.locationError, contains('Permesso negato'));
      await cubitDenied.close();
    });
  });

  group('GeocodingService fallback & circuit breaker', () {
    test('falls back to Nominatim when Photon fails and triggers house-number stripping', () async {
      var photonCalls = 0;
      var nominatimQueries = <String>[];

      final client = MockClient((req) async {
        if (req.url.host.contains('photon')) {
          photonCalls++;
          return http.Response('rate limited', 429);
        }
        final q = req.url.queryParameters['q'] ?? '';
        nominatimQueries.add(q);
        // Simulate house number not found, but street-only succeeds
        if (q.contains('17')) {
          return http.Response('[]', 200);
        }
        return http.Response(
          jsonEncode([
            {
              'lat': '43.7883216',
              'lon': '11.3964275',
              'display_name': 'Via Spartaco Lavagnini, Le Sieci, Pontassieve',
              'address': {
                'road': 'Via Spartaco Lavagnini',
                'village': 'Le Sieci',
                'town': 'Pontassieve',
                'postcode': '50065',
              },
            },
          ]),
          200,
        );
      });

      final geo = GeocodingService(httpClient: client);
      final first = await geo.searchAddresses('via lavagnini 17 sieci');
      expect(first.length, 1);
      expect(first.first.title, 'Via Spartaco Lavagnini');
      expect(first.first.subtitle, contains('50065 · Le Sieci · Pontassieve'));
      expect(first.first.subtitle, contains('civico 17 non su OSM'));
      expect(photonCalls, 1);
      expect(nominatimQueries.last, 'via lavagnini sieci, Toscana');

      // Second search must skip Photon because circuit breaker is in cooldown
      await geo.searchAddresses('via roma firenze');
      expect(photonCalls, 1);
    });

    test('filters out non-Tuscany Photon hits that fall inside the rectangular bbox', () async {
      final client = MockClient((_) async => http.Response(
            jsonEncode({
              'features': [
                {
                  'geometry': {'coordinates': [11.76, 44.21]},
                  'properties': {
                    'street': 'Via Siepi',
                    'housenumber': '17',
                    'city': 'Brisighella',
                    'state': 'Emilia-Romagna',
                  },
                },
                {
                  'geometry': {'coordinates': [11.3964, 43.7883]},
                  'properties': {
                    'name': 'Via Spartaco Lavagnini',
                    'district': 'Le Sieci',
                    'city': 'Pontassieve',
                    'postcode': '50065',
                    'state': 'Toscana',
                  },
                },
              ],
            }),
            200,
          ));

      final geo = GeocodingService(httpClient: client);
      final res = await geo.searchAddresses('via lavagnini 17 sieci');
      expect(res.length, 1);
      expect(res.first.title, 'Via Spartaco Lavagnini');
      expect(res.first.subtitle, contains('Le Sieci · Pontassieve'));
      expect(res.first.subtitle, contains('civico 17 non su OSM'));
    });

    test('handles malformed JSON / server errors gracefully without throwing', () async {
      final client = MockClient((_) async => http.Response('<html>502</html>', 502));
      final geo = GeocodingService(httpClient: client);
      expect(await geo.searchAddresses('via cavour firenze'), isEmpty);
      final rev = await geo.reverseGeocode(43.77, 11.25);
      expect(rev, contains('43.7700'));
    });
  });

  group('DatasetRepository sync status & lastCheckedAt', () {
    test('parses sync_status.json and updates effectiveUpdatedAt when newer than generatedAt', () async {
      final client = MockClient((req) async {
        expect(req.url.toString(), contains('sync_status.json'));
        return http.Response(
          jsonEncode({
            'lastCheckedAt': '2027-01-01T11:16:00Z',
            'lastDataChangeAt': '2027-01-01T05:16:00Z',
            'dataChanged': false,
          }),
          200,
        );
      });
      final repo = DatasetRepository(httpClient: client);
      final checked = await repo.fetchLastCheckedAt();
      expect(checked, DateTime.utc(2027, 1, 1, 11, 16));

      final cubit = MediciCubit(
        repository: _StubRepo(checkedAt: DateTime.utc(2027, 1, 1, 11, 16)),
        geocodingService: GeocodingService(
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        ),
        locationService: LocationService(),
      );
      await cubit.loadData();
      // Let background _refreshSyncStatus() microtask settle
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(
        cubit.state.dataset?.effectiveUpdatedAt,
        DateTime.utc(2027, 1, 1, 11, 16),
      );
      await cubit.close();
    });
  });
}
