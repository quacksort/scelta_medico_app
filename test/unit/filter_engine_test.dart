import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';
import 'package:scelta_medico_app/services/medici_filter_engine.dart';

void main() {
  // Piazza del Duomo, Firenze
  const firenzeDuomo = UserLocation(
    lat: 43.7731,
    lon: 11.2560,
    label: 'Piazza del Duomo, Firenze',
  );

  final sampleMedici = <Medico>[
    const Medico(
      id: '1',
      codiceRegionale: '001',
      nome: 'Mario',
      cognome: 'Rossi',
      tipologia: DoctorType.mmg,
      usl: UslArea.centro,
      ambito: 'Firenze Centro',
      aft: 'AFT Firenze 1',
      scelteDisponibili: 45,
      ambulatori: [
        Ambulatorio(
          comune: 'Firenze',
          ubicazione: 'Via Cavour 10',
          principale: true,
          orarioRaw: 'Lun Mer : 09:00 - 12:00;',
          fasce: [
            FasciaOraria(
              giorno: Weekday.lun,
              start: '09:00',
              end: '12:00',
              appuntamento: false,
            ),
            FasciaOraria(
              giorno: Weekday.mer,
              start: '09:00',
              end: '12:00',
              appuntamento: false,
            ),
          ],
          lat: 43.7760,
          lon: 11.2580,
          geoPrecision: GeoPrecision.exact,
        ),
      ],
    ),
    const Medico(
      id: '2',
      codiceRegionale: '002',
      nome: 'Elena',
      cognome: 'Bianchi',
      tipologia: DoctorType.mmg,
      usl: UslArea.centro,
      ambito: 'Firenze Centro',
      aft: 'AFT Firenze 1',
      scelteDisponibili: 120,
      ambulatori: [
        // Same exact coordinates as Dott. Rossi (shared clinic regression test)
        Ambulatorio(
          comune: 'Firenze',
          ubicazione: 'Via Cavour 10',
          principale: true,
          orarioRaw: 'Mar Gio : 15:00 - 18:00(A);',
          fasce: [
            FasciaOraria(
              giorno: Weekday.mar,
              start: '15:00',
              end: '18:00',
              appuntamento: true,
            ),
            FasciaOraria(
              giorno: Weekday.gio,
              start: '15:00',
              end: '18:00',
              appuntamento: true,
            ),
          ],
          lat: 43.7760,
          lon: 11.2580,
          geoPrecision: GeoPrecision.exact,
        ),
      ],
    ),
    const Medico(
      id: '3',
      codiceRegionale: '003',
      nome: 'Anna',
      cognome: 'Fiesolani',
      tipologia: DoctorType.mmg,
      usl: UslArea.centro,
      ambito: 'Fiesole',
      scelteDisponibili: 15,
      ambulatori: [
        // Neighboring comune (~5.6 km from Duomo) — tests cross-comune radius
        Ambulatorio(
          comune: 'Fiesole',
          ubicazione: 'Piazza Mino 3',
          principale: true,
          orarioRaw: 'Ven : 12:30 - 14:30;',
          fasce: [
            FasciaOraria(
              giorno: Weekday.ven,
              start: '12:30',
              end: '14:30',
              appuntamento: false,
            ),
          ],
          lat: 43.8069,
          lon: 11.2935,
          geoPrecision: GeoPrecision.exact,
        ),
      ],
    ),
    const Medico(
      id: '4',
      codiceRegionale: '004',
      nome: 'Luca',
      cognome: 'Verdi',
      tipologia: DoctorType.pls,
      usl: UslArea.nordOvest,
      ambito: 'Pisa',
      scelteDisponibili: 0,
      ambulatori: [
        Ambulatorio(
          comune: 'Pisa',
          ubicazione: 'Corso Italia 5',
          principale: true,
          orarioRaw: 'Ven : 16:00 - 19:00;',
          fasce: [
            FasciaOraria(
              giorno: Weekday.ven,
              start: '16:00',
              end: '19:00',
              appuntamento: false,
            ),
          ],
          lat: 43.7130,
          lon: 10.4010,
          geoPrecision: GeoPrecision.exact,
        ),
      ],
    ),
    const Medico(
      id: '5',
      codiceRegionale: '005',
      nome: 'Senza',
      cognome: 'Coordinate',
      tipologia: DoctorType.mmg,
      usl: UslArea.sudEst,
      ambito: 'Arezzo',
      scelteDisponibili: 99,
      ambulatori: [
        Ambulatorio(
          comune: 'Arezzo',
          ubicazione: 'Via Ignota 1',
          principale: true,
          orarioRaw: '',
          fasce: [],
        ),
      ],
    ),
  ];

  group('Radius & distance sorting', () {
    test('filters within N km including cross-comune offices and excludes missing coords', () {
      final within2 = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          radiusKm: 2.0,
        ),
        userLocation: firenzeDuomo,
      );
      expect(within2.map((e) => e.medico.cognome).toList(), ['Bianchi', 'Rossi']);

      // Expanding to 7 km brings in neighboring comune Fiesole (~4.8 km)
      final within7 = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          radiusKm: 7.0,
        ),
        userLocation: firenzeDuomo,
      );
      expect(
        within7.map((e) => e.medico.cognome).toList(),
        ['Bianchi', 'Rossi', 'Fiesolani'],
      );
      expect(within7.last.distanceKm, inInclusiveRange(4.0, 6.0));
    });

    test('unlimited radius (null) keeps offices without coordinates at the end', () {
      final all = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          radiusKm: null,
        ),
        userLocation: firenzeDuomo,
      );
      expect(all.length, 5);
      expect(all.last.medico.cognome, 'Coordinate');
      expect(all.last.distanceKm, isNull);
    });

    test('without userLocation sorts by available slots descending then cognome', () {
      final results = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          radiusKm: 5.0,
        ),
      );
      expect(
        results.map((e) => e.medico.cognome).toList(),
        ['Bianchi', 'Coordinate', 'Rossi', 'Fiesolani', 'Verdi'],
      );
    });
  });

  group('Shared clinic grouping & clustering regressions', () {
    test('never drops co-located doctors sharing the same clinic address', () {
      final entries = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(onlyAvailable: true, radiusKm: 2.0),
        userLocation: firenzeDuomo,
      );
      final clinics = MediciFilterEngine.groupByClinic(entries);
      expect(clinics.length, 1);
      expect(clinics.first.entries.length, 2);
      expect(clinics.first.availableDoctorsCount, 2);
      expect(clinics.first.hasAnyAvailable, isTrue);
    });

    test('clusterClinics preserves total doctor count across all zoom levels', () {
      final entries = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          radiusKm: null,
        ),
      );
      final clinics = MediciFilterEngine.groupByClinic(entries);
      // 4 offices with coordinates across 3 unique locations
      expect(clinics.length, 3);

      // Viewport bounds culling excludes off-screen clinics cleanly
      final culled = MediciFilterEngine.clusterClinics(
        clinics,
        15.0,
        minLat: 43.76,
        maxLat: 43.78,
        minLon: 11.24,
        maxLon: 11.27,
      );
      expect(culled.length, 1);
      expect(culled.first.clinics.first.comune, 'Firenze');

      for (final zoom in [8.0, 10.0, 12.0, 15.0, 17.0]) {
        final clusters = MediciFilterEngine.clusterClinics(clinics, zoom);
        final sumDoctors = clusters.fold<int>(0, (s, c) => s + c.totalDoctors);
        expect(sumDoctors, 4, reason: 'zoom $zoom lost doctors');
        if (zoom >= 14.5) {
          expect(clusters.every((c) => c.isSingleClinic), isTrue);
        }
      }
    });
  });

  group('Filters: hours, text search, USL, comune, type & availability', () {
    test('slot spanning 12:30-14:30 matches both morning and afternoon', () {
      final morning = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          onlyAvailable: false,
          timePeriod: TimeSlotPeriod.morning,
          weekday: Weekday.ven,
          radiusKm: null,
        ),
      );
      final afternoon = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          onlyAvailable: false,
          timePeriod: TimeSlotPeriod.afternoon,
          weekday: Weekday.ven,
          radiusKm: null,
        ),
      );
      expect(morning.map((e) => e.medico.cognome), ['Fiesolani']);
      expect(afternoon.map((e) => e.medico.cognome), ['Fiesolani']);
    });

    test('walk-in only excludes appointment-only doctors', () {
      final walkIn = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          onlyAvailable: true,
          onlyWalkIn: true,
          radiusKm: 2.0,
        ),
        userLocation: firenzeDuomo,
      );
      expect(walkIn.map((e) => e.medico.cognome).toList(), ['Rossi']);
    });

    test('multi-token search matches across name, AFT, ambito, and street', () {
      final byAftAndStreet = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          query: 'firenze cavour bianchi',
          onlyAvailable: false,
          radiusKm: null,
        ),
      );
      expect(byAftAndStreet.map((e) => e.medico.cognome).toList(), ['Bianchi']);
    });

    test('USL and comune filters isolate subsets accurately', () {
      final nordOvest = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          usl: UslArea.nordOvest,
          radiusKm: null,
        ),
      );
      expect(nordOvest.map((e) => e.medico.cognome).toList(), ['Verdi']);

      final fiesole = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          onlyAvailable: false,
          comune: 'fiesole',
          radiusKm: null,
        ),
      );
      expect(fiesole.map((e) => e.medico.cognome).toList(), ['Fiesolani']);
    });

    test('Haversine distance helper computes expected Florence-Pisa distance', () {
      final d = MediciFilterEngine.distanceKm(
        const LatLng(43.7731, 11.2560),
        const LatLng(43.7130, 10.4010),
      );
      expect(d, inInclusiveRange(65.0, 75.0));
    });

    test('multi-select selectedDoctorIds isolates only chosen doctors', () {
      final picked = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          radiusKm: null,
          selectedDoctorIds: {'1', '4'},
        ),
      );
      expect(picked.map((e) => e.medico.id).toSet(), {'1', '4'});
    });

    test('explicit sortOrder sorts by name (A-Z) and by availability even with location set', () {
      final byName = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          radiusKm: null,
          sortOrder: SortOrder.name,
        ),
      );
      expect(
        byName.map((e) => e.medico.cognome).toList(),
        ['Bianchi', 'Coordinate', 'Fiesolani', 'Rossi', 'Verdi'],
      );

      // Even with a location set, SortOrder.availability puts most-available first
      final byAvailWithLoc = MediciFilterEngine.filterAndSort(
        medici: sampleMedici,
        userLocation: firenzeDuomo,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: false,
          radiusKm: 10.0,
          sortOrder: SortOrder.availability,
        ),
      );
      expect(
        byAvailWithLoc.map((e) => e.medico.cognome).toList(),
        ['Bianchi', 'Rossi', 'Fiesolani'],
      );
    });
  });
}
