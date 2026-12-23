import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:http/http.dart' as http;

class AddressSuggestion extends Equatable {
  final String title;
  final String subtitle;
  final double lat;
  final double lon;

  const AddressSuggestion({
    required this.title,
    required this.subtitle,
    required this.lat,
    required this.lon,
  });

  String get fullLabel => subtitle.isEmpty ? title : '$title, $subtitle';

  @override
  List<Object?> get props => [title, subtitle, lat, lon];
}

class GeocodingService {
  GeocodingService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  // Tuscany bounding box (minLon, minLat, maxLon, maxLat)
  static const String _tuscanyBbox = '9.65,42.15,12.45,44.55';
  // Nominatim viewbox (left, top, right, bottom)
  static const String _nominatimViewbox = '9.65,44.55,12.45,42.15';
  static const double _centerLat = 43.55;
  static const double _centerLon = 11.20;

  DateTime? _photonCooldownUntil;

  bool get _canUsePhoton {
    final until = _photonCooldownUntil;
    return until == null || DateTime.now().isAfter(until);
  }

  /// Searches Tuscany addresses via Nominatim + Photon (free OSM, no API key).
  /// Uses simple CORS requests (no custom headers) so browser fetches never stall
  /// on preflights, and automatically strips house numbers as a fallback.
  Future<List<AddressSuggestion>> searchAddresses(
    String query, {
    bool english = false,
  }) async {
    final q = query.trim();
    if (q.length < 3) return const [];

    // Try Photon first when healthy (great fuzzy autocomplete), with short timeout
    if (_canUsePhoton) {
      final photonResults = await _searchPhoton(q);
      if (photonResults.isNotEmpty) {
        return _annotateStreetFallback(q, photonResults, english: english);
      }
    }

    // Nominatim exact query inside Tuscany
    final nomExact = await _searchNominatim('$q, Toscana', bounded: true);
    if (nomExact.isNotEmpty) {
      return _annotateStreetFallback(q, nomExact, english: english);
    }

    // Fallback 1: without appending ", Toscana" (in case user already wrote region/province)
    final nomRaw = await _searchNominatim(q, bounded: true);
    if (nomRaw.isNotEmpty) {
      return _annotateStreetFallback(q, nomRaw, english: english);
    }

    // Fallback 2: strip house number (e.g. "via lavagnini 17 sieci" -> "via lavagnini sieci")
    final withoutNumber = q
        .replaceAll(RegExp(r'\b\d+[A-Za-z0-9/\-]*\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (withoutNumber.length >= 3 && withoutNumber != q) {
      final nomStreet =
          await _searchNominatim('$withoutNumber, Toscana', bounded: true);
      if (nomStreet.isNotEmpty) {
        return _annotateStreetFallback(q, nomStreet, english: english);
      }
    }

    return const [];
  }

  /// Extracts a standalone house number typed by the user (ignoring 5-digit Italian CAPs).
  static String? _extractTypedHouseNumber(String query) {
    for (final m in RegExp(r'\b(\d{1,4}(?:[/-]?[A-Za-z])?)\b').allMatches(query)) {
      final tok = m.group(1)!;
      // Ignore 5-digit postal codes (already excluded by {1,4}) and lone "0"
      if (tok == '0') continue;
      return tok;
    }
    return null;
  }

  /// When the user typed a house number (e.g. "via lavagnini 17 sieci") and OSM only
  /// mapped the street itself without civic numbers, annotate the subtitle clearly so
  /// the user knows selecting it places them on that street (and they can long-press the map).
  static List<AddressSuggestion> _annotateStreetFallback(
    String query,
    List<AddressSuggestion> items, {
    bool english = false,
  }) {
    final typedNum = _extractTypedHouseNumber(query);
    if (typedNum == null) return items;

    return items.map((item) {
      final hasNumber = RegExp(r'\b\d+[A-Za-z0-9/\-]*\b').hasMatch(item.title);
      if (hasNumber) return item;
      final hint = english
          ? 'no. $typedNum not on OSM · street center'
          : 'civico $typedNum non su OSM · centro via';
      final nextSub = item.subtitle.isEmpty ? hint : '${item.subtitle} · $hint';
      return AddressSuggestion(
        title: item.title,
        subtitle: nextSub,
        lat: item.lat,
        lon: item.lon,
      );
    }).toList();
  }

  Future<List<AddressSuggestion>> _searchPhoton(String q) async {
    final uri = Uri.https('photon.komoot.io', '/api/', {
      'q': q,
      'bbox': _tuscanyBbox,
      'lat': '$_centerLat',
      'lon': '$_centerLon',
      'limit': '6',
    });

    try {
      final res = await _http.get(uri).timeout(const Duration(seconds: 2));
      if (res.statusCode != 200) {
        _photonCooldownUntil =
            DateTime.now().add(const Duration(minutes: 5));
        return const [];
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final features = (data['features'] as List<dynamic>?) ?? const [];

      final seen = <String>{};
      final results = <AddressSuggestion>[];
      for (final raw in features) {
        final feat = raw as Map<String, dynamic>;
        final coords =
            ((feat['geometry'] as Map<String, dynamic>?)?['coordinates']
                    as List<dynamic>?) ??
                const [];
        if (coords.length != 2) continue;
        final lon = (coords[0] as num).toDouble();
        final lat = (coords[1] as num).toDouble();
        final props = (feat['properties'] as Map<String, dynamic>?) ?? const {};
        final state = (props['state'] as String?)?.toLowerCase() ?? '';
        // Bounding box overlaps Emilia-Romagna/Umbria/Lazio/Liguria: filter to Tuscany
        if (state.isNotEmpty &&
            !state.contains('toscana') &&
            !state.contains('tuscany')) {
          continue;
        }

        final street = props['street'] as String?;
        final house = props['housenumber'] as String?;
        final name = props['name'] as String?;
        final locality =
            (props['locality'] ?? props['district'] ?? props['village'])
                as String?;
        final city = (props['city'] ?? props['town'] ?? props['municipality'])
            as String?;
        final postcode = props['postcode'] as String?;

        String title;
        if (street != null && street.isNotEmpty) {
          title = house != null && house.isNotEmpty ? '$street $house' : street;
        } else if (name != null && name.isNotEmpty) {
          title = name;
        } else if (city != null && city.isNotEmpty) {
          title = city;
        } else {
          continue;
        }

        final subParts = <String>[
          if (postcode != null && postcode.isNotEmpty) postcode,
          if (locality != null &&
              locality.isNotEmpty &&
              locality != title &&
              locality != city)
            locality,
          if (city != null && city.isNotEmpty && city != title) city,
        ];
        final subtitle = subParts.join(' · ');
        if (seen.add('$title|$subtitle')) {
          results.add(AddressSuggestion(
            title: title,
            subtitle: subtitle,
            lat: lat,
            lon: lon,
          ));
        }
      }
      return results;
    } catch (_) {
      _photonCooldownUntil = DateTime.now().add(const Duration(minutes: 5));
      return const [];
    }
  }

  Future<List<AddressSuggestion>> _searchNominatim(
    String q, {
    required bool bounded,
  }) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': q,
      'format': 'jsonv2',
      'countrycodes': 'it',
      'viewbox': _nominatimViewbox,
      if (bounded) 'bounded': '1',
      'addressdetails': '1',
      'accept-language': 'it',
      'limit': '6',
    });

    try {
      final res = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const [];
      return parseNominatimResults(jsonDecode(res.body) as List<dynamic>);
    } catch (_) {
      return const [];
    }
  }

  static List<AddressSuggestion> parseNominatimResults(List<dynamic> list) {
    final seen = <String>{};
    final results = <AddressSuggestion>[];
    for (final raw in list) {
      final item = raw as Map<String, dynamic>;
      final lat = double.tryParse('${item['lat']}');
      final lon = double.tryParse('${item['lon']}');
      if (lat == null || lon == null) continue;

      final addr = (item['address'] as Map<String, dynamic>?) ?? const {};
      final road = (addr['road'] ??
              addr['pedestrian'] ??
              addr['square'] ??
              addr['footway'])
          as String?;
      final house = addr['house_number'] as String?;
      final village =
          (addr['village'] ?? addr['hamlet'] ?? addr['suburb']) as String?;
      final town = (addr['city'] ?? addr['town']) as String?;
      final county = addr['county'] as String?;
      final postcode = addr['postcode'] as String?;
      final displayName = (item['display_name'] as String?) ?? '';

      String title;
      if (road != null && road.isNotEmpty) {
        title = house != null && house.isNotEmpty ? '$road $house' : road;
      } else if (displayName.isNotEmpty) {
        title = displayName.split(',').first.trim();
      } else {
        continue;
      }

      final subParts = <String>[
        if (postcode != null && postcode.isNotEmpty) postcode,
        if (village != null &&
            village.isNotEmpty &&
            village != title &&
            village != town)
          village,
        if (town != null && town.isNotEmpty && town != title) town,
        if (town == null &&
            county != null &&
            county.isNotEmpty &&
            county != title)
          county,
      ];
      final subtitle = subParts.join(' · ');
      if (seen.add('$title|$subtitle')) {
        results.add(AddressSuggestion(
          title: title,
          subtitle: subtitle,
          lat: lat,
          lon: lon,
        ));
      }
    }
    return results;
  }

  /// Reverse-geocodes GPS coordinates to a readable street/city label.
  Future<String> reverseGeocode(double lat, double lon) async {
    if (_canUsePhoton) {
      try {
        final uri = Uri.https('photon.komoot.io', '/reverse', {
          'lat': lat.toStringAsFixed(6),
          'lon': lon.toStringAsFixed(6),
        });
        final res = await _http.get(uri).timeout(const Duration(seconds: 2));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final features = (data['features'] as List<dynamic>?) ?? const [];
          if (features.isNotEmpty) {
            final props =
                ((features.first as Map<String, dynamic>)['properties']
                        as Map<String, dynamic>?) ??
                    const {};
            final label = _formatLabel(
              street: props['street'] as String?,
              house: props['housenumber'] as String?,
              city: (props['city'] ??
                      props['town'] ??
                      props['village'] ??
                      props['municipality'])
                  as String?,
            );
            if (label != null) return label;
          }
        }
      } catch (_) {
        _photonCooldownUntil = DateTime.now().add(const Duration(minutes: 5));
      }
    }

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': lat.toStringAsFixed(6),
        'lon': lon.toStringAsFixed(6),
        'format': 'jsonv2',
        'addressdetails': '1',
        'accept-language': 'it',
      });
      final res = await _http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final addr = (data['address'] as Map<String, dynamic>?) ?? const {};
        final label = _formatLabel(
          street: (addr['road'] ?? addr['pedestrian']) as String?,
          house: addr['house_number'] as String?,
          city: (addr['city'] ??
                  addr['town'] ??
                  addr['village'] ??
                  addr['municipality'])
              as String?,
        );
        if (label != null) return label;
      }
    } catch (_) {
      // Use coordinate fallback below
    }

    return 'La tua posizione (${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)})';
  }

  static String? _formatLabel({String? street, String? house, String? city}) {
    final parts = <String>[
      if (street != null && street.isNotEmpty)
        house != null && house.isNotEmpty ? '$street $house' : street,
      if (city != null && city.isNotEmpty) city,
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }
}
