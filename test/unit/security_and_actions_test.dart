import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';
import 'package:scelta_medico_app/services/medici_filter_engine.dart';
import 'package:scelta_medico_app/ui/utils/external_actions.dart';

void main() {
  group('Security: Phone & URI sanitization', () {
    test('extractDialablePhone extracts valid Italian numbers from noisy ESTAR text', () {
      expect(
        ExternalActions.extractDialablePhone('055-7478069 per appuntamenti'),
        '0557478069',
      );
      expect(
        ExternalActions.extractDialablePhone('Segreteria: +39 055 123.4567 (lun-ven)'),
        '+390551234567',
      );
      expect(
        ExternalActions.extractDialablePhone('055 2048000'),
        '0552048000',
      );
    });

    test('splitDisplayPhones splits pure multi-number lists and keeps notes intact', () {
      expect(
        ExternalActions.splitDisplayPhones('050 740374 · 351 9428895'),
        ['050 740374', '351 9428895'],
      );
      expect(
        ExternalActions.splitDisplayPhones('055 6593712 · per appuntamenti: 389 7682463'),
        ['055 6593712 · per appuntamenti: 389 7682463'],
      );
      expect(ExternalActions.splitDisplayPhones(''), isEmpty);
    });

    test('extractDialablePhone blocks URI schemes, injection chars, and invalid lengths', () {
      expect(ExternalActions.extractDialablePhone('javascript:alert(1234567)'), isNull);
      expect(ExternalActions.extractDialablePhone('https://evil.example/12345678'), isNull);
      expect(ExternalActions.extractDialablePhone('12345'), isNull); // too short
      // Semicolon dial-tone injection after phone must NOT leak into extracted number
      final clean = ExternalActions.extractDialablePhone('0551234567;postd=9999');
      expect(clean, '0551234567');
      expect(clean!.contains(';'), isFalse);
    });

    test('buildGoogleMapsUri validates coordinates and safely encodes hostile address text', () {
      final valid = ExternalActions.buildGoogleMapsUri(
        lat: 43.7731,
        lon: 11.2560,
        address: 'Via Roma 1',
      );
      expect(valid.scheme, 'https');
      expect(valid.host, 'www.google.com');
      expect(valid.queryParameters['query'], '43.773100,11.256000');

      // NaN or out-of-range coordinates must fall back safely to encoded address
      final invalidCoords = ExternalActions.buildGoogleMapsUri(
        lat: double.nan,
        lon: 999.0,
        address: 'Via Roma &evil=1 <script>alert(1)</script>',
      );
      expect(invalidCoords.scheme, 'https');
      expect(invalidCoords.host, 'www.google.com');
      expect(invalidCoords.toString(), isNot(contains('<script>')));
      expect(
        invalidCoords.queryParameters['query'],
        'Via Roma &evil=1 <script>alert(1)</script>',
      );
    });

    test('formatDistance rejects negative, NaN, and infinite values', () {
      expect(ExternalActions.formatDistance(0.42), '420 m');
      expect(ExternalActions.formatDistance(3.46), '3,5 km');
      expect(ExternalActions.formatDistance(-1.0), '');
      expect(ExternalActions.formatDistance(double.nan), '');
      expect(ExternalActions.formatDistance(double.infinity), '');
    });

    test('buildBugReportUri builds a safe pre-filled HTTPS GitHub issue URL', () {
      final uri = ExternalActions.buildBugReportUri(
        title: 'Errore dati: Via Roma 1, Firenze',
        body: 'Telefono errato <script>alert(1)</script>',
      );
      expect(uri.scheme, 'https');
      expect(uri.host, 'github.com');
      expect(uri.path, '/quacksort/scelta_medico_app/issues/new');
      expect(uri.queryParameters['title'], 'Errore dati: Via Roma 1, Firenze');
      expect(uri.toString(), isNot(contains('<script>')));
    });

    test('buildContactEmailUri targets quacksort@gmail.com safely', () {
      final uri = ExternalActions.buildContactEmailUri(subject: 'Bug report');
      expect(uri.scheme, 'mailto');
      expect(uri.path, 'quacksort@gmail.com');
      expect(uri.queryParameters['subject'], 'Bug report');
    });
  });

  group('Resilience: Malformed & untrusted JSON payloads', () {
    test('ToscanaDataset.fromJson tolerates missing/unknown fields and literal script strings', () {
      final dataset = ToscanaDataset.fromJson({
        'generatedAt': 'not-a-date',
        'medici': [
          {
            'id': 'x1',
            'nome': '<script>alert(1)</script>',
            'cognome': 'Rossi',
            'tipologia': 'UNKNOWN',
            'usl': 'nonexistent',
            'scelteDisponibili': 5,
            'ambulatori': [
              {
                'comune': 'Firenze',
                'ubicazione': 'Via Test 1',
                'fasce': [
                  {'giorno': 'invalid_day', 'start': 'bad', 'end': '99:99'},
                ],
                'geoPrecision': 'weird',
              },
            ],
          },
        ],
      });

      expect(dataset.generatedAt, isNull);
      expect(dataset.medici.length, 1);
      expect(dataset.medici.first.tipologia, DoctorType.mmg);
      expect(dataset.medici.first.usl, UslArea.centro);
      expect(dataset.medici.first.ambulatori.first.geoPrecision, GeoPrecision.none);
    });
  });

  group('Real generated Tuscany dataset integration check', () {
    test('parses assets/data/toscana_medici.json and filters within 3 km of Firenze', () {
      final file = File('assets/data/toscana_medici.json');
      expect(file.existsSync(), isTrue);
      final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final dataset = ToscanaDataset.fromJson(raw);

      expect(dataset.medici.length, greaterThan(2000));
      expect(dataset.comuni.length, greaterThan(250));

      const firenzeDuomo = UserLocation(
        lat: 43.7731,
        lon: 11.2560,
        label: 'Piazza del Duomo, Firenze',
      );
      final nearFirenze = MediciFilterEngine.filterAndSort(
        medici: dataset.medici,
        filter: const SearchFilter(
          includeMmg: true,
          includePls: true,
          onlyAvailable: true,
          radiusKm: 3.0,
        ),
        userLocation: firenzeDuomo,
      );
      expect(nearFirenze, isNotEmpty);
      expect(nearFirenze.every((e) => (e.distanceKm ?? 99) <= 3.0), isTrue);
      for (var i = 1; i < nearFirenze.length; i++) {
        expect(
          nearFirenze[i].distanceKm!,
          greaterThanOrEqualTo(nearFirenze[i - 1].distanceKm!),
        );
      }
    });
  });
}
