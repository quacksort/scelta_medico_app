part of 'location_cubit.dart';

@immutable
sealed class LocationState {}

final class LocationInitial extends LocationState {}

final class LocationRetrieving extends LocationState {}

final class LocationRetrieved extends LocationState {
  Map<String, MapLocation> ambulatori;
  double cityLat;
  double cityLon;
  LocationRetrieved(
      {required this.cityLat, required this.cityLon, required this.ambulatori});
}

final class LocationAPIError extends LocationState {
  String message;
  LocationAPIError({required this.message});
}
