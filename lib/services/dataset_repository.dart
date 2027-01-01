import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:scelta_medico_app/models/medico.dart';

class DatasetRepository {
  static const String defaultStatusUrl =
      'https://raw.githubusercontent.com/quacksort/scelta_medico_app/status/sync_status.json';

  DatasetRepository({
    http.Client? httpClient,
    this.remoteDataUrl = const String.fromEnvironment('DATA_URL', defaultValue: ''),
    this.statusUrl = const String.fromEnvironment(
      'STATUS_URL',
      defaultValue: defaultStatusUrl,
    ),
    this.assetPath = 'assets/data/toscana_medici.json',
  }) : _http = httpClient ?? http.Client();

  final http.Client _http;
  final String remoteDataUrl;
  final String statusUrl;
  final String assetPath;

  /// Fetches the lightweight sync_status.json published on every scheduled ESTAR
  /// check (even when no doctor/slot counts changed). Returns null on error.
  Future<DateTime?> fetchLastCheckedAt() async {
    final trimmed = statusUrl.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    try {
      final response = await _http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final map = jsonDecode(response.body);
        if (map is Map<String, dynamic>) {
          final raw = map['lastCheckedAt'] as String?;
          if (raw != null) return DateTime.tryParse(raw);
        }
      }
    } catch (_) {
      // Non-fatal: UI gracefully uses dataset.generatedAt.
    }
    return null;
  }

  /// Tries remote JSON first (if configured or hosted alongside web build),
  /// and cleanly falls back to the bundled asset so the app works offline too.
  Future<({ToscanaDataset dataset, bool fromRemote})> loadDataset() async {
    final remoteUri = _resolveRemoteUri();
    if (remoteUri != null) {
      try {
        final response = await _http
            .get(remoteUri, headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200 && response.body.isNotEmpty) {
          final parsed = await compute(_parseDatasetJson, response.body);
          if (parsed.medici.isNotEmpty) {
            return (dataset: parsed, fromRemote: true);
          }
        }
      } catch (_) {
        // Fall back to bundled asset seamlessly.
      }
    }

    final rawAsset = await rootBundle.loadString(assetPath);
    final parsed = await compute(_parseDatasetJson, rawAsset);
    return (dataset: parsed, fromRemote: false);
  }

  Uri? _resolveRemoteUri() {
    if (remoteDataUrl.trim().isNotEmpty) {
      return Uri.tryParse(remoteDataUrl.trim());
    }
    if (kIsWeb) {
      return Uri.base.resolve('toscana_medici.json');
    }
    return null;
  }
}

ToscanaDataset _parseDatasetJson(String body) {
  final map = jsonDecode(body) as Map<String, dynamic>;
  return ToscanaDataset.fromJson(map);
}
