import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';
import 'package:scelta_medico_app/models/medico.dart';

class UserLocation extends Equatable {
  final double lat;
  final double lon;
  final String label;
  final bool isGps;

  const UserLocation({
    required this.lat,
    required this.lon,
    required this.label,
    this.isGps = false,
  });

  LatLng get point => LatLng(lat, lon);

  @override
  List<Object?> get props => [lat, lon, label, isGps];
}

class SearchFilter extends Equatable {
  final UslArea? usl;
  final String? comune;
  final String query;
  final bool includeMmg;
  final bool includePls;
  final bool onlyAvailable;

  /// If non-null and [UserLocation] is set, only show offices within this radius (km).
  final double? radiusKm;

  final Weekday? weekday;
  final TimeSlotPeriod timePeriod;
  final bool onlyWalkIn;
  final Set<String> selectedDoctorIds;

  const SearchFilter({
    this.usl,
    this.comune,
    this.query = '',
    this.includeMmg = true,
    this.includePls = false,
    this.onlyAvailable = false,
    this.radiusKm = 5.0,
    this.weekday,
    this.timePeriod = TimeSlotPeriod.all,
    this.onlyWalkIn = false,
    this.selectedDoctorIds = const {},
  });

  int get activeAdvancedFilterCount {
    var c = 0;
    if (usl != null) c++;
    if (comune != null && comune!.isNotEmpty) c++;
    if (weekday != null) c++;
    if (timePeriod != TimeSlotPeriod.all) c++;
    if (onlyWalkIn) c++;
    return c;
  }

  SearchFilter copyWith({
    UslArea? usl,
    bool clearUsl = false,
    String? comune,
    bool clearComune = false,
    String? query,
    bool? includeMmg,
    bool? includePls,
    bool? onlyAvailable,
    double? radiusKm,
    bool clearRadius = false,
    Weekday? weekday,
    bool clearWeekday = false,
    TimeSlotPeriod? timePeriod,
    bool? onlyWalkIn,
    Set<String>? selectedDoctorIds,
  }) {
    return SearchFilter(
      usl: clearUsl ? null : (usl ?? this.usl),
      comune: clearComune ? null : (comune ?? this.comune),
      query: query ?? this.query,
      includeMmg: includeMmg ?? this.includeMmg,
      includePls: includePls ?? this.includePls,
      onlyAvailable: onlyAvailable ?? this.onlyAvailable,
      radiusKm: clearRadius ? null : (radiusKm ?? this.radiusKm),
      weekday: clearWeekday ? null : (weekday ?? this.weekday),
      timePeriod: timePeriod ?? this.timePeriod,
      onlyWalkIn: onlyWalkIn ?? this.onlyWalkIn,
      selectedDoctorIds: selectedDoctorIds ?? this.selectedDoctorIds,
    );
  }

  @override
  List<Object?> get props => [
        usl,
        comune,
        query,
        includeMmg,
        includePls,
        onlyAvailable,
        radiusKm,
        weekday,
        timePeriod,
        onlyWalkIn,
        selectedDoctorIds,
      ];
}
