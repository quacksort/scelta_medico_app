import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:scelta_medico_app/cubit/medici_state.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';
import 'package:scelta_medico_app/services/dataset_repository.dart';
import 'package:scelta_medico_app/services/geocoding_service.dart';
import 'package:scelta_medico_app/services/location_service.dart';
import 'package:scelta_medico_app/services/medici_filter_engine.dart';

class MediciCubit extends Cubit<MediciState> {
  MediciCubit({
    required DatasetRepository repository,
    required GeocodingService geocodingService,
    required LocationService locationService,
  })  : _repository = repository,
        _geocoding = geocodingService,
        _location = locationService,
        super(const MediciState());

  final DatasetRepository _repository;
  final GeocodingService _geocoding;
  final LocationService _location;

  Future<void> loadData() async {
    emit(state.copyWith(status: LoadStatus.loading, clearError: true));
    try {
      final result = await _repository.loadDataset();
      final offices = MediciFilterEngine.filterAndSort(
        medici: result.dataset.medici,
        filter: state.filter,
        userLocation: state.userLocation,
      );
      final clinics = MediciFilterEngine.groupByClinic(offices);
      emit(state.copyWith(
        status: LoadStatus.ready,
        dataset: result.dataset,
        loadedFromRemote: result.fromRemote,
        filteredOffices: offices,
        filteredClinics: clinics,
      ));
      // Fetch lightweight last-checked timestamp in the background (non-blocking)
      _refreshSyncStatus();
    } catch (e) {
      emit(state.copyWith(
        status: LoadStatus.error,
        errorMessage: 'Impossibile caricare i dati dei medici: $e',
      ));
    }
  }

  Future<void> _refreshSyncStatus() async {
    final checkedAt = await _repository.fetchLastCheckedAt();
    if (checkedAt == null || isClosed) return;
    final ds = state.dataset;
    if (ds == null) return;
    if (ds.generatedAt != null && !checkedAt.isAfter(ds.generatedAt!)) return;
    emit(state.copyWith(dataset: ds.copyWith(lastCheckedAt: checkedAt)));
  }

  void updateFilter(SearchFilter nextFilter) {
    // Ensure at least one of MMG / PLS stays selected if user tries to uncheck both
    var effective = nextFilter;
    if (!effective.includeMmg && !effective.includePls) {
      effective = effective.copyWith(includeMmg: true);
    }
    _recompute(filter: effective, userLocation: state.userLocation);
  }

  void setRadiusKm(double? radiusKm) {
    final next = radiusKm == null || radiusKm <= 0
        ? state.filter.copyWith(clearRadius: true)
        : state.filter.copyWith(radiusKm: radiusKm);
    _recompute(filter: next, userLocation: state.userLocation);
  }

  void setSortOrder(SortOrder sortOrder) {
    if (sortOrder == SortOrder.distance && state.userLocation == null) return;
    _recompute(
      filter: state.filter.copyWith(sortOrder: sortOrder),
      userLocation: state.userLocation,
    );
  }

  void setUserLocation(UserLocation location) {
    // Default to 5 km radius if none was set yet, and auto-switch to distance
    // when transitioning from no location -> has location.
    var nextFilter = state.filter.radiusKm == null
        ? state.filter.copyWith(radiusKm: 5.0)
        : state.filter;
    if (state.userLocation == null) {
      nextFilter = nextFilter.copyWith(clearSortOrder: true);
    }
    _recompute(
      filter: nextFilter,
      userLocation: location,
      clearLocationError: true,
    );
  }

  void clearUserLocation() {
    final nextFilter = state.filter.sortOrder == SortOrder.distance
        ? state.filter.copyWith(clearSortOrder: true)
        : state.filter;
    _recompute(
      filter: nextFilter,
      userLocation: null,
      clearUserLocation: true,
      clearLocationError: true,
    );
  }

  Future<void> locateWithGps() async {
    emit(state.copyWith(locatingGps: true, clearLocationError: true));
    try {
      final pos = await _location.getCurrentPosition();
      final label = await _geocoding.reverseGeocode(pos.lat, pos.lon);
      final loc = UserLocation(
        lat: pos.lat,
        lon: pos.lon,
        label: label,
        isGps: true,
      );
      var nextFilter = state.filter.radiusKm == null
          ? state.filter.copyWith(radiusKm: 5.0)
          : state.filter;
      if (state.userLocation == null) {
        nextFilter = nextFilter.copyWith(clearSortOrder: true);
      }
      _recompute(
        filter: nextFilter,
        userLocation: loc,
        locatingGps: false,
      );
    } catch (e) {
      emit(state.copyWith(
        locatingGps: false,
        locationError: e.toString(),
      ));
    }
  }

  Future<void> setCustomMapLocation(double lat, double lon) async {
    final fallbackLabel =
        'Posizione sulla mappa (${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)})';
    final initialLoc = UserLocation(
      lat: lat,
      lon: lon,
      label: fallbackLabel,
    );
    var nextFilter = state.filter.radiusKm == null
        ? state.filter.copyWith(radiusKm: 5.0)
        : state.filter;
    if (state.userLocation == null) {
      nextFilter = nextFilter.copyWith(clearSortOrder: true);
    }
    _recompute(
      filter: nextFilter,
      userLocation: initialLoc,
      clearLocationError: true,
    );
    try {
      final label = await _geocoding.reverseGeocode(lat, lon);
      if (state.userLocation?.lat == lat && state.userLocation?.lon == lon) {
        emit(state.copyWith(
          userLocation: UserLocation(lat: lat, lon: lon, label: label),
        ));
      }
    } catch (_) {
      // Keep coordinate label if reverse geocode fails
    }
  }

  void selectClinic(ClinicGroup? clinic) {
    if (clinic == null) {
      emit(state.copyWith(clearSelectedClinic: true));
    } else {
      emit(state.copyWith(selectedClinic: clinic));
    }
  }

  void resetFilters() {
    _recompute(
      filter: const SearchFilter(),
      userLocation: state.userLocation,
    );
  }

  void _recompute({
    required SearchFilter filter,
    UserLocation? userLocation,
    bool clearUserLocation = false,
    bool? locatingGps,
    bool clearLocationError = false,
  }) {
    final medici = state.dataset?.medici ?? const <Medico>[];
    final offices = MediciFilterEngine.filterAndSort(
      medici: medici,
      filter: filter,
      userLocation: userLocation,
    );
    final clinics = MediciFilterEngine.groupByClinic(offices);

    // Keep selected clinic only if it's still in the filtered list
    ClinicGroup? keptSelected;
    if (state.selectedClinic != null) {
      for (final c in clinics) {
        if (c.locationKey == state.selectedClinic!.locationKey) {
          keptSelected = c;
          break;
        }
      }
    }

    emit(state.copyWith(
      filter: filter,
      userLocation: userLocation,
      clearUserLocation: clearUserLocation,
      locatingGps: locatingGps,
      clearLocationError: clearLocationError,
      filteredOffices: offices,
      filteredClinics: clinics,
      selectedClinic: keptSelected,
      clearSelectedClinic: keptSelected == null,
    ));
  }
}
