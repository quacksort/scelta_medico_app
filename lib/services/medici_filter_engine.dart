import 'dart:math' as math;

import 'package:latlong2/latlong.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';

class MapCluster {
  final LatLng center;
  final List<ClinicGroup> clinics;

  const MapCluster({required this.center, required this.clinics});

  bool get isSingleClinic => clinics.length == 1;

  int get totalDoctors =>
      clinics.fold(0, (acc, c) => acc + c.entries.length);

  int get availableDoctors =>
      clinics.fold(0, (acc, c) => acc + c.availableDoctorsCount);
}

class MediciFilterEngine {
  static const Distance _distance = Distance();

  static double distanceKm(LatLng a, LatLng b) {
    return _distance.as(LengthUnit.Meter, a, b) / 1000.0;
  }

  /// Filters all doctors/offices according to [filter] and [userLocation],
  /// computes distances, and sorts nearest-first (or available-first when no address is set).
  static List<OfficeEntry> filterAndSort({
    required List<Medico> medici,
    required SearchFilter filter,
    UserLocation? userLocation,
  }) {
    final queryTokens = filter.query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList(growable: false);

    final userPoint = userLocation?.point;
    final maxRadius =
        (userPoint != null && filter.radiusKm != null && filter.radiusKm! > 0)
            ? filter.radiusKm!
            : null;

    final results = <OfficeEntry>[];

    for (final m in medici) {
      if (filter.selectedDoctorIds.isNotEmpty &&
          !filter.selectedDoctorIds.contains(m.id)) {
        continue;
      }
      if (m.tipologia == DoctorType.mmg && !filter.includeMmg) continue;
      if (m.tipologia == DoctorType.pls && !filter.includePls) continue;
      if (filter.onlyAvailable && !m.isAvailable) continue;
      if (filter.usl != null && m.usl != filter.usl) continue;

      for (final a in m.ambulatori) {
        if (filter.comune != null &&
            filter.comune!.isNotEmpty &&
            a.comune.toLowerCase() != filter.comune!.toLowerCase()) {
          continue;
        }

        if (queryTokens.isNotEmpty) {
          final searchable =
              '${m.nome} ${m.cognome} ${m.ambito} ${m.aft ?? ''} ${a.comune} ${a.displayAddress} ${a.ubicazione} ${a.extraAddressNote ?? ''}'
                  .toLowerCase();
          final matchesAll = queryTokens.every(searchable.contains);
          if (!matchesAll) continue;
        }

        if (!_matchesHoursFilter(a, filter)) continue;

        double? dist;
        if (userPoint != null && a.hasCoordinates) {
          dist = distanceKm(userPoint, a.point!);
          if (maxRadius != null && dist > maxRadius) continue;
        } else if (maxRadius != null && !a.hasCoordinates) {
          continue;
        }

        results.add(OfficeEntry(medico: m, ambulatorio: a, distanceKm: dist));
      }
    }

    final sortOrder =
        filter.effectiveSortOrder(hasLocation: userPoint != null);

    int compareName(OfficeEntry a, OfficeEntry b) {
      final cCmp =
          a.medico.cognome.toLowerCase().compareTo(b.medico.cognome.toLowerCase());
      if (cCmp != 0) return cCmp;
      return a.medico.nome.toLowerCase().compareTo(b.medico.nome.toLowerCase());
    }

    int compareDistance(OfficeEntry a, OfficeEntry b) {
      final da = a.distanceKm ?? double.infinity;
      final db = b.distanceKm ?? double.infinity;
      return da.compareTo(db);
    }

    switch (sortOrder) {
      case SortOrder.distance:
        results.sort((a, b) {
          final cmp = compareDistance(a, b);
          if (cmp != 0) return cmp;
          final availCmp =
              b.medico.scelteDisponibili.compareTo(a.medico.scelteDisponibili);
          if (availCmp != 0) return availCmp;
          return compareName(a, b);
        });
      case SortOrder.availability:
        results.sort((a, b) {
          final availCmp =
              b.medico.scelteDisponibili.compareTo(a.medico.scelteDisponibili);
          if (availCmp != 0) return availCmp;
          if (userPoint != null) {
            final distCmp = compareDistance(a, b);
            if (distCmp != 0) return distCmp;
          }
          return compareName(a, b);
        });
      case SortOrder.name:
        results.sort((a, b) {
          final nameCmp = compareName(a, b);
          if (nameCmp != 0) return nameCmp;
          if (userPoint != null) {
            final distCmp = compareDistance(a, b);
            if (distCmp != 0) return distCmp;
          }
          return a.ambulatorio.comune
              .toLowerCase()
              .compareTo(b.ambulatorio.comune.toLowerCase());
        });
    }

    return results;
  }

  static bool _matchesHoursFilter(Ambulatorio a, SearchFilter filter) {
    final needDay = filter.weekday != null;
    final needPeriod = filter.timePeriod != TimeSlotPeriod.all;
    final needWalkIn = filter.onlyWalkIn;
    if (!needDay && !needPeriod && !needWalkIn) return true;

    if (a.fasce.isEmpty) return false;
    return a.fasce.any((f) {
      if (needDay && f.giorno != filter.weekday) return false;
      if (filter.timePeriod == TimeSlotPeriod.morning && !f.isMorning) {
        return false;
      }
      if (filter.timePeriod == TimeSlotPeriod.afternoon && !f.isAfternoon) {
        return false;
      }
      if (needWalkIn && f.appuntamento) return false;
      return true;
    });
  }

  /// Groups filtered [entries] by clinic coordinates so shared clinics show
  /// a single map pin with all doctors practicing there.
  static List<ClinicGroup> groupByClinic(List<OfficeEntry> entries) {
    final map = <String, List<OfficeEntry>>{};
    for (final e in entries) {
      if (!e.ambulatorio.hasCoordinates) continue;
      map.putIfAbsent(e.ambulatorio.locationKey, () => []).add(e);
    }

    final groups = <ClinicGroup>[];
    for (final entry in map.entries) {
      final list = entry.value;
      final first = list.first;
      // Collect distinct extra address notes (e.g. "Torretta", "Casa della Salute")
      final notes = list
          .map((e) => e.ambulatorio.extraAddressNote)
          .whereType<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();
      groups.add(ClinicGroup(
        locationKey: entry.key,
        point: first.ambulatorio.point!,
        comune: first.ambulatorio.comune,
        ubicazione: first.ambulatorio.displayAddress,
        noteIndirizzo: notes.isEmpty ? null : notes.join(' · '),
        geoPrecision: first.ambulatorio.geoPrecision,
        distanceKm: first.distanceKm,
        entries: list,
      ));
    }

    groups.sort((a, b) {
      final da = a.distanceKm ?? double.infinity;
      final db = b.distanceKm ?? double.infinity;
      return da.compareTo(db);
    });
    return groups;
  }

  /// Fast zoom-aware spatial grid clustering for smooth map rendering across
  /// all ~2,500 Tuscan offices. When [minLat]/[maxLat]/[minLon]/[maxLon] are
  /// provided, off-screen clinics are culled before clustering so zoomed-in views
  /// only lay out the ~20–60 visible pins instead of all ~2,200 clinics.
  static List<MapCluster> clusterClinics(
    List<ClinicGroup> clinics,
    double zoom, {
    double? minLat,
    double? maxLat,
    double? minLon,
    double? maxLon,
  }) {
    if (clinics.isEmpty) return const [];

    final hasBounds = minLat != null &&
        maxLat != null &&
        minLon != null &&
        maxLon != null;
    final visible = hasBounds
        ? clinics
            .where((c) =>
                c.point.latitude >= minLat &&
                c.point.latitude <= maxLat &&
                c.point.longitude >= minLon &&
                c.point.longitude <= maxLon)
            .toList(growable: false)
        : clinics;
    if (visible.isEmpty) return const [];

    // At zoom >= 14.5 show individual clinics without clustering.
    if (zoom >= 14.5) {
      return visible
          .map((c) => MapCluster(center: c.point, clinics: [c]))
          .toList(growable: false);
    }

    // Cell size in degrees shrinks exponentially with zoom.
    final cellSize = 68.0 / math.pow(2.0, zoom);
    final buckets = <int, List<ClinicGroup>>{};

    for (final c in visible) {
      final gx = (c.point.longitude / cellSize).floor();
      final gy = (c.point.latitude / cellSize).floor();
      // Pack 2D grid coords into one integer key (zero string allocation per clinic)
      final key = (gx * 1000003) ^ gy;
      (buckets[key] ??= []).add(c);
    }

    return buckets.values.map((list) {
      if (list.length == 1) {
        return MapCluster(center: list.first.point, clinics: list);
      }
      var sumLat = 0.0;
      var sumLon = 0.0;
      for (final c in list) {
        sumLat += c.point.latitude;
        sumLon += c.point.longitude;
      }
      return MapCluster(
        center: LatLng(sumLat / list.length, sumLon / list.length),
        clinics: list,
      );
    }).toList(growable: false);
  }
}
