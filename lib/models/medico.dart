import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';

enum UslArea {
  centro('centro', '1813960', 'Toscana Centro', 'Firenze, Prato, Pistoia, Empoli'),
  nordOvest('nord_ovest', '1813961', 'Toscana Nord-Ovest', 'Pisa, Lucca, Livorno, Massa-Carrara'),
  sudEst('sud_est', '1813962', 'Toscana Sud-Est', 'Arezzo, Siena, Grosseto');

  const UslArea(this.id, this.estarCode, this.label, this.provinces);
  final String id;
  final String estarCode;
  final String label;
  final String provinces;

  static UslArea fromId(String? value) {
    return UslArea.values.firstWhere(
      (e) => e.id == value,
      orElse: () => UslArea.centro,
    );
  }
}

enum DoctorType {
  mmg('MMG', 'Medico di famiglia', 'MMG'),
  pls('PLS', 'Pediatra', 'PLS');

  const DoctorType(this.code, this.label, this.shortLabel);
  final String code;
  final String label;
  final String shortLabel;

  static DoctorType fromCode(String? value) {
    return value?.toUpperCase() == 'PLS' ? DoctorType.pls : DoctorType.mmg;
  }
}

enum Weekday {
  lun('lun', 'Lun', 'Lunedì'),
  mar('mar', 'Mar', 'Martedì'),
  mer('mer', 'Mer', 'Mercoledì'),
  gio('gio', 'Gio', 'Giovedì'),
  ven('ven', 'Ven', 'Venerdì'),
  sab('sab', 'Sab', 'Sabato'),
  dom('dom', 'Dom', 'Domenica');

  const Weekday(this.code, this.shortLabel, this.fullLabel);
  final String code;
  final String shortLabel;
  final String fullLabel;

  static Weekday? tryFromCode(String? code) {
    if (code == null) return null;
    final norm = code.trim().toLowerCase();
    for (final d in Weekday.values) {
      if (d.code == norm) return d;
    }
    return null;
  }
}

enum TimeSlotPeriod {
  all('Qualsiasi orario'),
  morning('Mattina (< 13:30)'),
  afternoon('Pomeriggio (≥ 13:30)');

  const TimeSlotPeriod(this.label);
  final String label;
}

enum GeoPrecision {
  exact,
  street,
  comune,
  none;

  static GeoPrecision fromString(String? value) {
    switch (value) {
      case 'exact':
        return GeoPrecision.exact;
      case 'street':
        return GeoPrecision.street;
      case 'comune':
        return GeoPrecision.comune;
      default:
        return GeoPrecision.none;
    }
  }
}

class FasciaOraria extends Equatable {
  final Weekday giorno;
  final String start;
  final String end;
  final bool appuntamento;

  const FasciaOraria({
    required this.giorno,
    required this.start,
    required this.end,
    required this.appuntamento,
  });

  int get startMinutes => _toMinutes(start);
  int get endMinutes => _toMinutes(end);

  /// Morning slot if it starts before 13:30.
  bool get isMorning => startMinutes < 13 * 60 + 30;

  /// Afternoon slot if it ends after 13:30.
  bool get isAfternoon => endMinutes > 13 * 60 + 30;

  static int _toMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }

  factory FasciaOraria.fromJson(Map<String, dynamic> json) {
    return FasciaOraria(
      giorno: Weekday.tryFromCode(json['giorno'] as String?) ?? Weekday.lun,
      start: (json['start'] as String?) ?? '00:00',
      end: (json['end'] as String?) ?? '00:00',
      appuntamento: (json['appuntamento'] as bool?) ?? false,
    );
  }

  @override
  List<Object?> get props => [giorno, start, end, appuntamento];
}

class Ambulatorio extends Equatable {
  final String comune;
  final String ubicazione;
  final String? indirizzoNormalizzato;
  final String? noteIndirizzo;
  final bool principale;
  final String orarioRaw;
  final List<FasciaOraria> fasce;
  final String? telefono;
  final String? segreteria;
  final double? lat;
  final double? lon;
  final GeoPrecision geoPrecision;

  const Ambulatorio({
    required this.comune,
    required this.ubicazione,
    this.indirizzoNormalizzato,
    this.noteIndirizzo,
    required this.principale,
    required this.orarioRaw,
    required this.fasce,
    this.telefono,
    this.segreteria,
    this.lat,
    this.lon,
    this.geoPrecision = GeoPrecision.none,
  });

  bool get hasCoordinates => lat != null && lon != null;
  LatLng? get point => hasCoordinates ? LatLng(lat!, lon!) : null;

  /// Clean, title-cased street address for display.
  String get displayAddress {
    final norm = indirizzoNormalizzato?.trim();
    if (norm != null && norm.isNotEmpty) return norm;
    return _fallbackPrettyAddress(ubicazione);
  }

  /// Extra human-useful note preserved from raw ESTAR string (e.g. "Torretta", "Casa della Salute").
  String? get extraAddressNote {
    final note = noteIndirizzo?.trim();
    if (note != null && note.isNotEmpty) return note;
    return null;
  }

  String get fullAddress =>
      comune.isEmpty ? displayAddress : '$displayAddress, $comune';

  static String _fallbackPrettyAddress(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return s;
    // Only title-case if raw looks like ALL CAPS or all lowercase
    final isAllCaps = s == s.toUpperCase() && s != s.toLowerCase();
    final isAllLower = s == s.toLowerCase() && s != s.toUpperCase();
    if (!isAllCaps && !isAllLower) return s;
    const lowerWords = {
      'di', 'del', 'della', 'dello', 'dei', 'degli', 'delle',
      'da', 'in', 'a', 'al', 'alla', 'sul', 'sulla', 'e', 'ed', 'con', 'per', 'c/o',
    };
    final words = s.replaceAll(RegExp(r'\s+'), ' ').split(' ');
    final out = <String>[];
    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      final wl = w.toLowerCase();
      if (i > 0 && lowerWords.contains(wl)) {
        out.add(wl);
      } else if (RegExp(r'^[a-z]\.$').hasMatch(wl)) {
        out.add(w.toUpperCase());
      } else if (wl.isNotEmpty) {
        out.add('${wl[0].toUpperCase()}${wl.substring(1)}');
      }
    }
    return out.join(' ');
  }

  /// Stable key for grouping multiple doctors practicing at the same office.
  String get locationKey {
    if (hasCoordinates) {
      return '${lat!.toStringAsFixed(4)},${lon!.toStringAsFixed(4)}';
    }
    return '${comune.toLowerCase()}|${ubicazione.toLowerCase()}';
  }

  factory Ambulatorio.fromJson(Map<String, dynamic> json) {
    final fasceRaw = (json['fasce'] as List<dynamic>?) ?? const [];
    return Ambulatorio(
      comune: (json['comune'] as String?) ?? '',
      ubicazione: (json['ubicazione'] as String?) ?? '',
      indirizzoNormalizzato: json['indirizzoNormalizzato'] as String?,
      noteIndirizzo: json['noteIndirizzo'] as String?,
      principale: (json['principale'] as bool?) ?? false,
      orarioRaw: (json['orario'] as String?) ?? '',
      fasce: fasceRaw
          .map((e) => FasciaOraria.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      telefono: json['telefono'] as String?,
      segreteria: json['segreteria'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lon: (json['lon'] as num?)?.toDouble(),
      geoPrecision: GeoPrecision.fromString(json['geoPrecision'] as String?),
    );
  }

  @override
  List<Object?> get props => [
        comune,
        ubicazione,
        indirizzoNormalizzato,
        noteIndirizzo,
        principale,
        orarioRaw,
        fasce,
        telefono,
        segreteria,
        lat,
        lon,
        geoPrecision,
      ];
}

class Medico extends Equatable {
  final String id;
  final String codiceRegionale;
  final String nome;
  final String cognome;
  final DoctorType tipologia;
  final UslArea usl;
  final String ambito;
  final String? aft;
  final int scelteDisponibili;
  final String? cellulare;
  final List<String> noteContatti;
  final List<Ambulatorio> ambulatori;

  const Medico({
    required this.id,
    required this.codiceRegionale,
    required this.nome,
    required this.cognome,
    required this.tipologia,
    required this.usl,
    required this.ambito,
    this.aft,
    required this.scelteDisponibili,
    this.cellulare,
    this.noteContatti = const [],
    required this.ambulatori,
  });

  String get fullName => '$cognome $nome'.trim();
  String get displayTitle => 'Dott. $nome $cognome'.trim();
  bool get isAvailable => scelteDisponibili > 0;

  factory Medico.fromJson(Map<String, dynamic> json) {
    final ambRaw = (json['ambulatori'] as List<dynamic>?) ?? const [];
    final notesRaw = (json['noteContatti'] as List<dynamic>?) ?? const [];
    return Medico(
      id: (json['id'] as String?) ?? '',
      codiceRegionale: (json['codiceRegionale'] as String?) ?? '',
      nome: (json['nome'] as String?) ?? '',
      cognome: (json['cognome'] as String?) ?? '',
      tipologia: DoctorType.fromCode(json['tipologia'] as String?),
      usl: UslArea.fromId(json['usl'] as String?),
      ambito: (json['ambito'] as String?) ?? '',
      aft: json['aft'] as String?,
      scelteDisponibili: (json['scelteDisponibili'] as num?)?.toInt() ?? 0,
      cellulare: json['cellulare'] as String?,
      noteContatti: notesRaw.map((e) => e.toString()).toList(growable: false),
      ambulatori: ambRaw
          .map((e) => Ambulatorio.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [
        id,
        codiceRegionale,
        nome,
        cognome,
        tipologia,
        usl,
        ambito,
        aft,
        scelteDisponibili,
        cellulare,
        noteContatti,
        ambulatori,
      ];
}

class OfficeEntry extends Equatable {
  final Medico medico;
  final Ambulatorio ambulatorio;
  final double? distanceKm;

  const OfficeEntry({
    required this.medico,
    required this.ambulatorio,
    this.distanceKm,
  });

  String get uniqueKey =>
      '${medico.id}|${ambulatorio.comune}|${ambulatorio.ubicazione}';

  @override
  List<Object?> get props => [medico, ambulatorio, distanceKm];
}

class ClinicGroup extends Equatable {
  final String locationKey;
  final LatLng point;
  final String comune;
  final String ubicazione;
  final String? noteIndirizzo;
  final GeoPrecision geoPrecision;
  final double? distanceKm;
  final List<OfficeEntry> entries;

  const ClinicGroup({
    required this.locationKey,
    required this.point,
    required this.comune,
    required this.ubicazione,
    this.noteIndirizzo,
    required this.geoPrecision,
    required this.distanceKm,
    required this.entries,
  });

  int get availableDoctorsCount =>
      entries.where((e) => e.medico.isAvailable).length;

  bool get hasAnyAvailable => availableDoctorsCount > 0;

  @override
  List<Object?> get props => [
        locationKey,
        point,
        comune,
        ubicazione,
        noteIndirizzo,
        geoPrecision,
        distanceKm,
        entries,
      ];
}

class ToscanaDataset extends Equatable {
  final DateTime? generatedAt;
  final DateTime? lastCheckedAt;
  final List<Medico> medici;
  final List<String> comuni;
  final int totalAmbulatori;

  const ToscanaDataset({
    required this.generatedAt,
    this.lastCheckedAt,
    required this.medici,
    required this.comuni,
    required this.totalAmbulatori,
  });

  /// Most recent timestamp confirming ESTAR data freshness: uses [lastCheckedAt]
  /// when our Pi sync verified ESTAR more recently than the last data change.
  DateTime? get effectiveUpdatedAt {
    if (lastCheckedAt == null) return generatedAt;
    if (generatedAt == null) return lastCheckedAt;
    return lastCheckedAt!.isAfter(generatedAt!) ? lastCheckedAt : generatedAt;
  }

  ToscanaDataset copyWith({DateTime? lastCheckedAt}) {
    return ToscanaDataset(
      generatedAt: generatedAt,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      medici: medici,
      comuni: comuni,
      totalAmbulatori: totalAmbulatori,
    );
  }

  factory ToscanaDataset.fromJson(Map<String, dynamic> json) {
    final mediciRaw = (json['medici'] as List<dynamic>?) ?? const [];
    final medici = mediciRaw
        .map((e) => Medico.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);

    final comuniSet = <String>{};
    var ambCount = 0;
    for (final m in medici) {
      for (final a in m.ambulatori) {
        ambCount++;
        if (a.comune.isNotEmpty) {
          comuniSet.add(a.comune);
        }
      }
    }
    final comuni = comuniSet.toList()..sort();

    DateTime? parsedDate;
    final genRaw = json['generatedAt'] as String?;
    if (genRaw != null) {
      parsedDate = DateTime.tryParse(genRaw);
    }

    return ToscanaDataset(
      generatedAt: parsedDate,
      medici: medici,
      comuni: comuni,
      totalAmbulatori: ambCount,
    );
  }

  @override
  List<Object?> get props => [
        generatedAt,
        lastCheckedAt,
        medici,
        comuni,
        totalAmbulatori,
      ];
}
