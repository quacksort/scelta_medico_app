import 'package:equatable/equatable.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';

enum LoadStatus { initial, loading, ready, error }

class MediciState extends Equatable {
  final LoadStatus status;
  final String? errorMessage;
  final ToscanaDataset? dataset;
  final bool loadedFromRemote;
  final SearchFilter filter;
  final UserLocation? userLocation;
  final bool locatingGps;
  final String? locationError;
  final List<OfficeEntry> filteredOffices;
  final List<ClinicGroup> filteredClinics;
  final ClinicGroup? selectedClinic;

  const MediciState({
    this.status = LoadStatus.initial,
    this.errorMessage,
    this.dataset,
    this.loadedFromRemote = false,
    this.filter = const SearchFilter(),
    this.userLocation,
    this.locatingGps = false,
    this.locationError,
    this.filteredOffices = const [],
    this.filteredClinics = const [],
    this.selectedClinic,
  });

  int get uniqueDoctorsCount =>
      filteredOffices.map((e) => e.medico.id).toSet().length;

  MediciState copyWith({
    LoadStatus? status,
    String? errorMessage,
    bool clearError = false,
    ToscanaDataset? dataset,
    bool? loadedFromRemote,
    SearchFilter? filter,
    UserLocation? userLocation,
    bool clearUserLocation = false,
    bool? locatingGps,
    String? locationError,
    bool clearLocationError = false,
    List<OfficeEntry>? filteredOffices,
    List<ClinicGroup>? filteredClinics,
    ClinicGroup? selectedClinic,
    bool clearSelectedClinic = false,
  }) {
    return MediciState(
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      dataset: dataset ?? this.dataset,
      loadedFromRemote: loadedFromRemote ?? this.loadedFromRemote,
      filter: filter ?? this.filter,
      userLocation:
          clearUserLocation ? null : (userLocation ?? this.userLocation),
      locatingGps: locatingGps ?? this.locatingGps,
      locationError:
          clearLocationError ? null : (locationError ?? this.locationError),
      filteredOffices: filteredOffices ?? this.filteredOffices,
      filteredClinics: filteredClinics ?? this.filteredClinics,
      selectedClinic:
          clearSelectedClinic ? null : (selectedClinic ?? this.selectedClinic),
    );
  }

  @override
  List<Object?> get props => [
        status,
        errorMessage,
        dataset,
        loadedFromRemote,
        filter,
        userLocation,
        locatingGps,
        locationError,
        filteredOffices,
        filteredClinics,
        selectedClinic,
      ];
}
