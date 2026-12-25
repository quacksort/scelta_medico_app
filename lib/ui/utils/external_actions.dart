import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:url_launcher/url_launcher.dart';

class ExternalActions {
  static const String cambioMedicoUrl =
      'https://cambiomedico.sanita.toscana.it/portale/scrivania';
  static const String repositoryUrl =
      'https://github.com/quacksort/scelta_medico_app';
  static const String contactEmail = 'quacksort@gmail.com';

  static Uri buildContactEmailUri({String? subject}) {
    return Uri(
      scheme: 'mailto',
      path: contactEmail,
      queryParameters: {
        if (subject != null && subject.trim().isNotEmpty)
          'subject': subject.trim(),
      },
    );
  }

  static Future<void> openContactEmail({String? subject}) async {
    final uri = buildContactEmailUri(subject: subject);
    await launchUrl(uri);
  }

  /// Builds a pre-filled GitHub Issue URI for reporting bugs or wrong clinic data.
  static Uri buildBugReportUri({
    String? title,
    String? body,
    String? label,
  }) {
    final params = <String, String>{
      if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
      if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
      if (label != null && label.trim().isNotEmpty) 'labels': label.trim(),
    };
    return Uri.https(
      'github.com',
      '/quacksort/scelta_medico_app/issues/new',
      params.isEmpty ? null : params,
    );
  }

  static Future<void> openBugReport({
    String? title,
    String? body,
    String? label,
  }) async {
    final uri = buildBugReportUri(title: title, body: body, label: label);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<void> openRepository() async {
    final uri = Uri.parse(repositoryUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Builds a safe HTTPS Google Maps search URI with validated coordinates
  /// (rejecting NaN, Infinity, or out-of-range coordinates).
  static Uri buildGoogleMapsUri({
    required double? lat,
    required double? lon,
    required String address,
  }) {
    final validCoords = lat != null &&
        lon != null &&
        lat.isFinite &&
        lon.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lon >= -180 &&
        lon <= 180;

    final query = validCoords
        ? '${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)}'
        : address.trim();

    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
  }

  static Future<void> openGoogleMaps({
    required double? lat,
    required double? lon,
    required String address,
  }) async {
    final uri = buildGoogleMapsUri(lat: lat, lon: lon, address: address);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<void> openCambioMedico() async {
    final uri = Uri.parse(cambioMedicoUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Uri uslPortalUri(UslArea usl) => switch (usl) {
        UslArea.centro => Uri.parse(
            'https://www.uslcentro.toscana.it/medico-di-famiglia-e-pediatra-scelta/scelta-e-cambio-del-medico-di-famiglia-o-del-pediatra',
          ),
        UslArea.nordOvest => Uri.parse(
            'https://www.uslnordovest.toscana.it/come-fare-per/scegliere-medico-o-pediatra-di-famiglia',
          ),
        UslArea.sudEst => Uri.parse(
            'https://www.uslsudest.toscana.it/come-fare-per/scegliere-il-medico-o-il-pediatra',
          ),
      };

  static Uri uslDerogaUri(UslArea usl) => switch (usl) {
        UslArea.centro => Uri.parse(
            'https://www.uslcentro.toscana.it/medico-di-famiglia-e-pediatra-scelta/scelta-e-cambio-del-medico-di-famiglia-o-del-pediatra/cose-e-la-scelta-in-deroga',
          ),
        UslArea.nordOvest => Uri.parse(
            'https://www.uslnordovest.toscana.it/moduli/227-medico/9192-scelta-medico-in-deroga',
          ),
        UslArea.sudEst => Uri.parse(
            'https://www.uslsudest.toscana.it/come-fare-per/scegliere-il-medico-o-il-pediatra/scelta-in-deroga-territoriale-del-medico-pediatra-di-famiglia',
          ),
      };

  static Uri uslDomicilioUri(UslArea usl) => switch (usl) {
        UslArea.centro => Uri.parse(
            'https://www.uslcentro.toscana.it/medico-di-famiglia-e-pediatra-scelta/scelta-e-cambio-del-medico-di-famiglia-o-del-pediatra/cambio-medico-pediatra-via-email',
          ),
        UslArea.nordOvest => Uri.parse(
            'https://www.uslnordovest.toscana.it/come-fare-per/982-avere-il-domicilio-sanitario',
          ),
        UslArea.sudEst => Uri.parse(
            'https://www.uslsudest.toscana.it/come-fare-per/scegliere-il-medico-o-il-pediatra/domicilio-sanitario-temporaneo',
          ),
      };

  static Uri uslAnagrafeUri(UslArea usl) => switch (usl) {
        UslArea.centro => Uri.parse(
            'https://www.uslcentro.toscana.it/medico-di-famiglia-e-pediatra-scelta/scelta-e-cambio-del-medico-di-famiglia-o-del-pediatra/cambio-medico-pediatra-via-email',
          ),
        UslArea.nordOvest => Uri.parse(
            'https://www.uslnordovest.toscana.it/come-fare-per/scegliere-medico-o-pediatra-di-famiglia',
          ),
        UslArea.sudEst => Uri.parse(
            'https://www.uslsudest.toscana.it/come-fare-per/scegliere-il-medico-o-il-pediatra',
          ),
      };

  static Future<void> openExternalUri(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<void> openUslPortal(UslArea usl) async {
    await openExternalUri(uslPortalUri(usl));
  }

  /// Extracts a safe, dialable phone number (digits only, optional leading '+').
  /// Prevents tel: URI injection characters (such as ';', ',', '#', '*', or schemes).
  static String? extractDialablePhone(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    // Reject obvious URI schemes or script strings
    final lower = raw.toLowerCase();
    if (lower.contains('javascript:') ||
        lower.contains('http:') ||
        lower.contains('https:') ||
        lower.contains('data:')) {
      return null;
    }

    final match = RegExp(r'(?<!\d)\+?\d[\d\s\-/\.]{5,18}\d(?!\d)').firstMatch(raw);
    if (match == null) return null;
    final matched = match.group(0)!;
    final hasLeadingPlus = matched.startsWith('+');
    final digits = matched.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 6 || digits.length > 15) return null;
    return hasLeadingPlus ? '+$digits' : digits;
  }

  static Future<void> callPhone(String rawPhone) async {
    final clean = extractDialablePhone(rawPhone);
    if (clean == null) return;
    final uri = Uri(scheme: 'tel', path: clean);
    await launchUrl(uri);
  }

  /// Splits a normalized multi-number string (e.g. "050 740374 · 351 9428895")
  /// into individual phone strings when every segment is a pure dialable number.
  /// If extra notes/hours/emails are present, returns the original string intact.
  static List<String> splitDisplayPhones(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    final trimmed = raw.trim();
    if (!trimmed.contains('·')) return [trimmed];
    final parts = trimmed
        .split('·')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length < 2) return [trimmed];
    final allPurePhones = parts.every(
      (p) => RegExp(r'^\+?[\d\s]+$').hasMatch(p) && extractDialablePhone(p) != null,
    );
    return allPurePhones ? parts : [trimmed];
  }

  static String formatDistance(
    double? km, {
    AppLanguage lang = AppLanguage.it,
  }) {
    if (km == null || !km.isFinite || km < 0) return '';
    if (km < 1.0) {
      final meters = (km * 1000).round();
      return '$meters m';
    }
    final formatted = lang == AppLanguage.en
        ? km.toStringAsFixed(1)
        : km.toStringAsFixed(1).replaceAll('.', ',');
    return '$formatted km';
  }

  static String formatDateIt(DateTime? dt) {
    if (dt == null) return 'n/d';
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d/$m/${local.year} $h:$min';
  }

  static String summarizeSchedule(
    Ambulatorio a, {
    AppStrings strings = const AppStrings(AppLanguage.it),
  }) {
    if (a.fasce.isEmpty) {
      return a.orarioRaw.isEmpty ? strings.hoursNotAvailable : a.orarioRaw;
    }
    final byDay = <Weekday, List<String>>{};
    for (final f in a.fasce) {
      final tag = f.appuntamento
          ? (strings.isEn ? ' (Appt.)' : ' (App.)')
          : '';
      byDay.putIfAbsent(f.giorno, () => []).add('${f.start}-${f.end}$tag');
    }
    final parts = <String>[];
    for (final day in Weekday.values) {
      final slots = byDay[day];
      if (slots != null && slots.isNotEmpty) {
        parts.add('${strings.weekdayShort(day)} ${slots.join(", ")}');
      }
    }
    return parts.join(' · ');
  }
}
